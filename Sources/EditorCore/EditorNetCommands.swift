import Engine
import Foundation

// Network play commands (EditorNetPlay.swift): start / stop a server with N clients in play mode,
// pick the world the Game View shows, set simulated link conditions per client, read every
// connection's numbers and toggle the viewport's stats overlay.
//
// ```
// net.start {clients: 2, latencyMs: 100, loss: 0.05}
// net.setConditions {client: 2, latencyMs: 250, jitterMs: 40, loss: 0.1, duplicate: 0.02}
// play.step {frames: 120}
// net.stats                                  // RTT, loss, kbit/s, snapshot sizes, buffers
// net.start {clients: 2, relevanceRadius: 40, bandwidth: 8000}
// net.relevance {client: 1}                  // what client 1 gets: entities, distance, rate, bytes
// net.view {target: "client 2"}              // the Game View shows client 2's world
// view.screenshot {source: "game"}
// play.stop                                  // ends network play too
// ```

public enum EditorNetCommands {
    public static let all: [any EditorCommand.Type] = [
        NetStartCommand.self, NetStopCommand.self, NetViewCommand.self, NetSetConditionsCommand.self, NetStatsCommand.self,
        NetOverlayCommand.self, NetRelevanceCommand.self, ServerProfileCommand.self,
    ]
}

/// Link conditions in tool units: milliseconds and fractions.
public struct NetLinkConditions: Codable, Equatable, Sendable {
    /// One-way latency (ms).
    public var latencyMs: Double
    /// Extra random delay, uniform in 0...jitterMs (packets reorder).
    public var jitterMs: Double
    /// Fraction of packets dropped (0-1).
    public var loss: Double
    /// Fraction of packets delivered twice (0-1).
    public var duplicate: Double

    public init(latencyMs: Double = 0, jitterMs: Double = 0, loss: Double = 0, duplicate: Double = 0) {
        self.latencyMs = latencyMs
        self.jitterMs = jitterMs
        self.loss = loss
        self.duplicate = duplicate
    }

    public init(_ conditions: LinkConditions) {
        self.init(latencyMs: conditions.latency * 1000, jitterMs: conditions.jitter * 1000, loss: conditions.loss,
                  duplicate: conditions.duplicate)
    }

    var linkConditions: LinkConditions {
        LinkConditions(latency: latencyMs / 1000, jitter: jitterMs / 1000, loss: loss, duplicate: duplicate)
    }

    static func validated(latencyMs: Double?, jitterMs: Double?, loss: Double?, duplicate: Double?,
                          base: LinkConditions = .perfect) throws -> LinkConditions {
        let latency = latencyMs ?? base.latency * 1000, jitter = jitterMs ?? base.jitter * 1000
        let loss = loss ?? base.loss, duplicate = duplicate ?? base.duplicate
        guard (0...5000).contains(latency), (0...5000).contains(jitter) else {
            throw CommandError.failed("`latencyMs` and `jitterMs` must be between 0 and 5000")
        }
        guard (0...1).contains(loss), (0...1).contains(duplicate) else {
            throw CommandError.failed("`loss` and `duplicate` are fractions between 0 and 1")
        }
        return NetLinkConditions(latencyMs: latency, jitterMs: jitter, loss: loss, duplicate: duplicate).linkConditions
    }
}

public struct NetPlayClientState: Codable, Equatable, Sendable {
    public var index: Int
    public var connected: Bool
    /// Entities replication created or matched in its world.
    public var entities: Int
    /// Server to client, and client to server.
    public var down: NetLinkConditions
    public var up: NetLinkConditions
    /// Its player entity on the server (and, by the same id, in its world), once connected.
    public var player: EntityID?
    /// The networked gameplay services it runs ("abilities", "targeting", "inventory", "loot", "vendors", "quests").
    public var services: [String]
}

/// Network play's state, which the net commands return.
public struct NetPlayStateResult: Codable, Equatable, Sendable {
    public var active: Bool
    /// What the Game View shows: "server" or "client N".
    public var view: String
    public var overlay: Bool
    /// Every entity with a Transform is replicated (the scene had no `Replicated` components).
    public var replicatesAll: Bool
    public var clients: [NetPlayClientState]

    static let inactive = NetPlayStateResult(active: false, view: "server", overlay: false, replicatesAll: false, clients: [])
}

/// `net.stats`' result.
public struct NetStatsResult: Codable, Equatable, Sendable {
    public struct Network: Codable, Equatable, Sendable {
        public var packetsSent: Int
        public var packetsDropped: Int
        public var packetsDelivered: Int
        public var bytesSent: Int
        init(_ stats: LoopbackNetwork.Stats) {
            packetsSent = stats.sent
            packetsDropped = stats.dropped
            packetsDelivered = stats.delivered
            bytesSent = stats.bytesSent
        }
    }
    /// Seconds since network play started.
    public var time: Double
    /// Each connected client as the server sees it.
    public var server: [NetStatsReport]
    /// Each client's own numbers.
    public var clients: [NetStatsReport]
    /// The simulated network's totals.
    public var network: Network
}

private let notNetPlaying = "network play isn't running (net.start first)"

extension EditorSession {
    var netPlayState: NetPlayStateResult { netPlay?.stateResult ?? .inactive }
}

public enum NetStartCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Clients (1-8, default 2).
        public var clients: Int?
        /// Every client's link, both ways (default perfect).
        public var latencyMs: Double?
        public var jitterMs: Double?
        public var loss: Double?
        public var duplicate: Double?
        /// "auto" (default), "all" or "marked"; see the doc.
        public var replicate: EditorNetPlay.Replication?
        /// Interest management: each client gets the entities within this many meters of its
        /// viewpoint (omitted: everything to everyone).
        public var relevanceRadius: Double?
        /// Snapshot bytes per second per client (omitted: no budget).
        public var bandwidth: Int?
        /// The server-side player entity of each client, in client order (default: the scene's
        /// entities with an Inventory, in order, then spawned "Player N" cubes).
        public var players: [EntityID]?
        /// Spawn a "Player N" cube for a client that no entity is left for (default false: it has no player).
        public var avatars: Bool?
        public init(clients: Int? = nil, latencyMs: Double? = nil, jitterMs: Double? = nil, loss: Double? = nil, duplicate: Double? = nil,
                    replicate: EditorNetPlay.Replication? = nil, relevanceRadius: Double? = nil, bandwidth: Int? = nil,
                    players: [EntityID]? = nil, avatars: Bool? = nil) {
            self.avatars = avatars
            self.clients = clients
            self.latencyMs = latencyMs
            self.jitterMs = jitterMs
            self.loss = loss
            self.duplicate = duplicate
            self.replicate = replicate
            self.relevanceRadius = relevanceRadius
            self.bandwidth = bandwidth
            self.players = players
        }
    }

    public static let id: CommandID = "net.start"
    public static let title = "Play with Clients"
    public static let doc = """
        Plays the scene as a server with `clients` client worlds (1-8, default 2) in this process, on a simulated \
        network (`latencyMs` one way, `jitterMs`, `loss` and `duplicate` fractions; default perfect). Starts play mode \
        if needed; each client loaded the scene as play started, so entities are matched by id, and what the server \
        does reaches them as snapshots (30 Hz, interpolated 100 ms behind). Clients only display: systems, physics and \
        input run on the server. `replicate`: "marked" sends entities with a Replicated component; "all" gives every \
        entity with a Transform one (Transform, MeshRenderer, Name), also ones spawned later; "auto" (default) is \
        "marked" when the scene has Replicated components, else "all". `relevanceRadius` turns on interest management \
        (each client gets the entities within that many meters of its viewpoint, its player or the scene's camera unless \
        net.relevance sets one; 20/10/5 Hz by distance); `bandwidth` caps snapshot bytes per second per client. \
        Restarts network play when it runs. \
        Typed messages and the networked gameplay services (abilities, targeting, inventory, loot, vendors, quests) \
        run on both sides as on a dedicated server (the game module's protocol, handlers and `netGameplay` \
        configuration). Each client gets a player entity on the server as it connects: `players` (entity ids, in \
        client order), else the scene's entities with an Inventory in order, else with `avatars: true` a spawned \
        "Player N" cube (else it has none); the \
        server adds the Inventory, Attributes, Caster, Target and Health it lacks. Tools act as a client with their \
        `client` argument (quest.state, inventory.move, inventory.equip, target.set, ability.cast, vendor.trade). \
        Then: net.view, net.setConditions, net.stats, net.relevance; play.stop ends it.
        """
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetPlayStateResult {
        let count = arguments.clients ?? 2
        guard (1...8).contains(count) else { throw CommandError.failed("`clients` must be between 1 and 8") }
        let conditions = try NetLinkConditions.validated(latencyMs: arguments.latencyMs, jitterMs: arguments.jitterMs,
                                                         loss: arguments.loss, duplicate: arguments.duplicate)
        if let radius = arguments.relevanceRadius, !(radius > 0 && radius <= 1e6) {
            throw CommandError.failed("`relevanceRadius` must be between 0 and 1,000,000 meters")
        }
        if let bandwidth = arguments.bandwidth, bandwidth < 100 { throw CommandError.failed("`bandwidth` must be at least 100 bytes per second") }
        let players = try (arguments.players ?? []).map { try session.world.require($0) }
        let net = session.startNetPlay(clients: count, conditions: conditions, replication: arguments.replicate ?? .auto, players: players,
                             avatars: arguments.avatars ?? false)
        net.server.relevance = arguments.relevanceRadius.map { NetRelevanceSettings(radius: Float($0)) }
        net.server.bandwidthLimit = arguments.bandwidth
        return session.netPlayState
    }
}

public enum NetStopCommand: EditorCommand {
    public static let id: CommandID = "net.stop"
    public static let title = "Stop Network Play"
    public static let doc = "Disconnects the clients and drops their worlds; play mode goes on with the server's world alone (play.stop ends both)."
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> NetPlayStateResult {
        session.endNetPlay(reason: nil)
        return session.netPlayState
    }
}

public enum NetViewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// "server", or a client: "client 2" or "2".
        public var target: String
        public init(target: String) { self.target = target }
    }

    public static let id: CommandID = "net.view"
    public static let title = "Game View Source"
    public static let doc = """
        Which world the Game View (view.gameCamera) and view.screenshot {source: "game"} show during network play: \
        "server" (the scene's world) or a client ("client 2", or "2"), through that world's Camera entity. The scene \
        view (Game View off) always shows the server.
        """
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetPlayStateResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        let text = arguments.target.lowercased().trimmingCharacters(in: .whitespaces)
        if text == "server" {
            net.viewedClient = nil
        } else {
            let digits = text.hasPrefix("client") ? String(text.dropFirst(6)).trimmingCharacters(in: .whitespaces) : text
            guard let index = Int(digits), net.client(index) != nil else {
                throw CommandError.failed("No client '\(arguments.target)': use \"server\" or one of \(net.clients.map { "\"client \($0.index)\"" }.joined(separator: ", "))")
            }
            net.viewedClient = index
        }
        session.changed()
        return session.netPlayState
    }
}

public enum NetSetConditionsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The client (1...); omitted: every client.
        public var client: Int?
        /// "both" (default), "down" (server to client) or "up" (client to server).
        public var direction: String?
        /// Omitted fields keep their current value (of the first client given).
        public var latencyMs: Double?
        public var jitterMs: Double?
        public var loss: Double?
        public var duplicate: Double?
        public init(client: Int? = nil, direction: String? = nil, latencyMs: Double? = nil, jitterMs: Double? = nil,
                    loss: Double? = nil, duplicate: Double? = nil) {
            self.client = client
            self.direction = direction
            self.latencyMs = latencyMs
            self.jitterMs = jitterMs
            self.loss = loss
            self.duplicate = duplicate
        }
    }

    public static let id: CommandID = "net.setConditions"
    public static let title = "Set Network Conditions"
    public static let doc = """
        Simulated link between the server and `client` (omitted: every client), `direction` "both" (default), "down" \
        (server to client) or "up": `latencyMs` one way (0-5000), `jitterMs` (extra delay, uniform, so packets \
        reorder), `loss` and `duplicate` (fractions 0-1). Omitted fields keep their value. Applies to packets sent \
        from now on. Returns the network play state with every client's conditions.
        """
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetPlayStateResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        let direction = arguments.direction ?? "both"
        guard ["both", "up", "down"].contains(direction) else { throw CommandError.failed("`direction` is \"both\", \"up\" or \"down\"") }
        let first = arguments.client.flatMap { net.client($0) } ?? net.clients.first
        let base = direction == "up" ? first?.up : first?.down
        let conditions = try NetLinkConditions.validated(latencyMs: arguments.latencyMs, jitterMs: arguments.jitterMs,
                                                         loss: arguments.loss, duplicate: arguments.duplicate, base: base ?? .perfect)
        try net.setConditions(conditions, client: arguments.client, up: direction != "down", down: direction != "up")
        session.changed()
        return session.netPlayState
    }
}

public enum NetStatsCommand: EditorCommand {
    public static let id: CommandID = "net.stats"
    public static let title = "Network Stats"
    public static let doc = """
        Every connection's numbers during network play: for each client as the server sees it and as the client does, \
        RTT (ms), loss (%), bytes in / out per second (last second) and in total, packets, snapshots, the last \
        snapshot's size and deferred entities (server), the interpolation delay, what is buffered and starved frames \
        (client), its replicated entities and those waiting for their parent; plus the simulated network's totals. \
        The server's side is the network debugger: entities relevant to the client, changed entities dropped by the \
        bandwidth budget, and snapshot bytes per second by component. net.relevance lists one client's entities.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> NetStatsResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        return net.statsResult
    }
}

public enum NetOverlayCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// true shows it, false hides it; omitted toggles.
        public var enabled: Bool?
        public init(enabled: Bool? = nil) { self.enabled = enabled }
    }

    public static let id: CommandID = "net.overlay"
    public static let title = "Network Stats Overlay"
    public static let doc = "Whether the viewport shows the network stats overlay during network play (RTT, loss, kbit/s, interpolation buffer per client). On by default."
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetPlayStateResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        net.showsOverlay = arguments.enabled ?? !net.showsOverlay
        session.changed()
        return session.netPlayState
    }
}

/// `net.relevance`'s result: what one client gets (the network debugger's per-client view).
public struct NetRelevanceResult: Codable, Equatable, Sendable {
    public struct Entity: Codable, Equatable, Sendable {
        public var id: String
        public var name: String?
        public var distance: Double?
        /// "radius", "always", "own", "relevantTo", "parent", or "everything" (no interest management).
        public var reason: String
        public var components: [String]
        /// Seconds between updates for its distance band (0: every snapshot).
        public var updateInterval: Double
        public var acknowledged: Bool
    }
    public var client: Int
    /// Interest management is on (net.start relevanceRadius) and its radius.
    public var relevance: Bool
    public var radius: Double?
    public var viewpoint: [Double]?
    public var stats: NetRelevanceStats
    public var entities: [Entity]
    /// Entities listed (the closest `limit`) out of `stats.relevantEntities`.
    public var truncated: Bool
}

public enum NetRelevanceCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The client (1...).
        public var client: Int
        /// Sets the client's viewpoint [x, y, z] (instead of the scene's camera); omitted: unchanged.
        public var viewpoint: [Double]?
        /// Entities listed at most, closest first (default 200).
        public var limit: Int?
        public init(client: Int, viewpoint: [Double]? = nil, limit: Int? = nil) {
            self.client = client
            self.viewpoint = viewpoint
            self.limit = limit
        }
    }

    public static let id: CommandID = "net.relevance"
    public static let title = "Client Relevance"
    public static let doc = """
        What `client` gets during network play (the network debugger): each entity in its view, closest first, with \
        its name, distance from the viewpoint (m), why it is relevant ("radius", "always", "own", "relevantTo", \
        "parent"; "everything" without interest management), the components it receives (owner-only ones only for \
        the owner), its update interval by distance band and whether the client acknowledged it; plus the client's \
        relevance stats (relevant count, spawns and despawns, entities dropped by the bandwidth budget or held by \
        their band, snapshot bytes per second by component). `viewpoint` [x, y, z] moves the client's viewpoint \
        (it follows the scene's camera otherwise). Turn interest management on with net.start {relevanceRadius}.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetRelevanceResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        guard let client = net.client(arguments.client) else {
            throw CommandError.failed("No client \(arguments.client): \(net.clients.map { "\($0.index)" }.joined(separator: ", "))")
        }
        guard let id = client.net.clientID else { throw CommandError.failed("Client \(arguments.client) isn't connected yet (play.step a few frames)") }
        if let viewpoint = arguments.viewpoint {
            guard viewpoint.count == 3, viewpoint.allSatisfy(\.isFinite) else { throw CommandError.failed("`viewpoint` is [x, y, z]") }
            net.setViewpoint(Vec3(Float(viewpoint[0]), Float(viewpoint[1]), Float(viewpoint[2])), client: arguments.client)
            session.changed()
        }
        let limit = max(1, arguments.limit ?? 200)
        let server = net.server
        let all = server.relevantEntities(of: id) ?? []
        let world = session.world
        let entities = all.prefix(limit).map { entry in
            NetRelevanceResult.Entity(id: entry.id.description, name: world.entity(for: entry.id).flatMap { world.get(Name.self, for: $0)?.value },
                                      distance: entry.distance.map { (Double($0) * 100).rounded() / 100 }, reason: entry.reason,
                                      components: entry.components, updateInterval: entry.updateInterval, acknowledged: entry.acknowledged)
        }
        let viewpoint = server.viewpoints[id] ?? server.players[id].flatMap { world.get(Transform.self, for: $0)?.position }
        return NetRelevanceResult(client: arguments.client, relevance: server.relevance != nil, radius: server.relevance.map { Double($0.radius) },
                                  viewpoint: viewpoint.map { [Double($0.x), Double($0.y), Double($0.z)] },
                                  stats: server.relevanceStats(for: id) ?? NetRelevanceStats(), entities: Array(entities),
                                  truncated: all.count > limit)
    }
}

public enum ServerProfileCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Forget what was recorded so far (start a fresh window after a change).
        public var reset: Bool?
        public init(reset: Bool? = nil) { self.reset = reset }
    }

    public static let id: CommandID = "server.profile"
    public static let title = "Server Profile"
    public static let doc = """
        The server profiler during network play (the same report a dedicated server serves at /profile): over the last \
        200 frames, the server tick's mean / p95 / max milliseconds, its phases ("simulation": the world's systems; the \
        network's "receive", "capture", "relevance", "encode" (deltas, bandwidth budget, encoding on the job system) and \
        "send") and every system's time per tick, slowest first; the job system's threads, clients and entities. \
        `reset` starts a fresh window. Start network play with net.start.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.netPlay != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> ServerProfileReport {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        if arguments.reset == true { net.profiler.reset() }
        net.profiler.clients = net.server.clients.count
        return net.profiler.report()
    }
}
