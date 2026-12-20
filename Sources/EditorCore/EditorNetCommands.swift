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
// net.bandwidth {client: 1}                  // snapshot bytes by component and by entity
// net.desync.start {client: 1}               // record server and client 1 frame by frame
// play.step {frames: 300}
// net.desync.report                          // the first tick where client 1 differs, and where
// play.stop                                  // ends network play too
// net.replicate {entity, component: "Health", fields: ["current"]}   // edit mode: what replicates
// ```

public enum EditorNetCommands {
    public static let all: [any EditorCommand.Type] = [
        NetStartCommand.self, NetStopCommand.self, NetViewCommand.self, NetSetConditionsCommand.self, NetStatsCommand.self,
        NetOverlayCommand.self, NetRelevanceCommand.self, ServerProfileCommand.self, NetBandwidthCommand.self, NetDesyncStartCommand.self,
        NetDesyncStopCommand.self, NetDesyncReportCommand.self, NetReplicateCommand.self,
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
    var netPlayState: NetPlayStateResult { netPlay?.stateResult ?? playHost?.net?.state ?? .inactive }
    /// Whether network play runs (here, or in the game's process when play runs there).
    public var isNetPlaying: Bool { netPlay != nil || playHost?.net != nil }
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
        Plays the scene as a server with `clients` client worlds (1-8, default 2) in the game's process (the \
        editor's own with in-process play), on a simulated \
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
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
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> ServerProfileReport {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        if arguments.reset == true { net.profiler.reset() }
        net.profiler.clients = net.server.clients.count
        return net.profiler.report()
    }
}

// MARK: Network debugger (Roadmap 4B)

/// `net.bandwidth`'s result: where one client's snapshot bytes go.
public struct NetBandwidthResult: Codable, Equatable, Sendable {
    public struct Component: Codable, Equatable, Sendable {
        /// A component name, "(entity)" (entity headers) or "(removed)" (removals).
        public var component: String
        public var bytesPerSecond: Double
        /// Since the client connected.
        public var bytes: Int
    }
    public struct Entity: Codable, Equatable, Sendable {
        public var id: String
        public var name: String?
        public var bytesPerSecond: Double
        /// Since it last entered the client's view.
        public var bytes: Int
    }
    public var client: Int
    /// Snapshot bytes per second to the client (the components' sum) and on the wire (packets).
    public var snapshotBytesPerSecond: Double
    public var wireBytesPerSecond: Double
    public var relevantEntities: Int
    public var droppedByBudget: Int
    /// Most first.
    public var components: [Component]
    /// Most first: the first `limit`.
    public var entities: [Entity]
    public var truncated: Bool
}

public enum NetBandwidthCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The client (1...; default 1).
        public var client: Int?
        /// Entities listed at most, most bytes first (default 50).
        public var limit: Int?
        public init(client: Int? = nil, limit: Int? = nil) {
            self.client = client
            self.limit = limit
        }
    }

    public static let id: CommandID = "net.bandwidth"
    public static let title = "Network Bandwidth"
    public static let doc = """
        Where one client's snapshot bytes go during network play (the network debugger, as the Network panel shows \
        it): bytes per second (smoothed over about a second) and in total by component (entity headers as "(entity)", \
        removals as "(removed)") and by entity (named, most first, at most `limit`, default 50), plus the client's \
        relevant entities and the changed entities its bandwidth budget dropped. An entity counts from when it last \
        entered the client's view. net.stats has every client's totals; net.relevance one client's view.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetBandwidthResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        let index = arguments.client ?? 1
        let client = try net.client(index).orThrow("No client \(index): \(net.clients.map { "\($0.index)" }.joined(separator: ", "))")
        guard let id = client.net.clientID, let stats = net.server.relevanceStats(for: id),
              let report = net.server.statsReport(for: id) else {
            throw CommandError.failed("Client \(index) isn't connected yet (play.step a few frames)")
        }
        let limit = max(1, arguments.limit ?? 50)
        let all = net.server.entityBandwidth(for: id) ?? []
        let world = session.world
        let components = Set(stats.bytesPerSecondByComponent.keys).union(stats.bytesByComponent.keys).map { name in
            NetBandwidthResult.Component(component: name, bytesPerSecond: stats.bytesPerSecondByComponent[name] ?? 0,
                                         bytes: stats.bytesByComponent[name] ?? 0)
        }.sorted { ($0.bytesPerSecond, $1.component) > ($1.bytesPerSecond, $0.component) }
        let entities = all.prefix(limit).map { entry in
            NetBandwidthResult.Entity(id: entry.id.description, name: world.entity(for: entry.id).flatMap { world.get(Name.self, for: $0)?.value },
                                      bytesPerSecond: entry.bytesPerSecond, bytes: entry.bytes)
        }
        return NetBandwidthResult(client: index, snapshotBytesPerSecond: (components.reduce(0) { $0 + $1.bytesPerSecond } * 10).rounded() / 10,
                                  wireBytesPerSecond: (report.bytesOutPerSecond * 10).rounded() / 10, relevantEntities: stats.relevantEntities,
                                  droppedByBudget: stats.droppedByBudget, components: components, entities: Array(entities),
                                  truncated: all.count > limit)
    }
}

/// Desync replay's state, which `net.desync.start` and `.stop` return.
public struct NetDesyncStateResult: Codable, Equatable, Sendable {
    public var recording: Bool
    /// The client recorded (nil: nothing recorded).
    public var client: Int?
    /// Frames (snapshot ticks) recorded on each side, as kept.
    public var serverFrames: Int
    public var clientFrames: Int
    public var maxFrames: Int?

    init(_ desync: EditorNetPlay.Desync?) {
        recording = desync?.recording ?? false
        client = desync?.client
        serverFrames = desync?.server.frames.count ?? 0
        clientFrames = desync?.recorder.frames.count ?? 0
        maxFrames = desync?.server.maxFrames
    }
}

public enum NetDesyncStartCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The client to compare with the server (1...; default 1).
        public var client: Int?
        /// Frames (snapshot ticks) kept on each side, oldest dropped first (default 1800: a minute at 30 Hz).
        public var frames: Int?
        public init(client: Int? = nil, frames: Int? = nil) {
            self.client = client
            self.frames = frames
        }
    }

    public static let id: CommandID = "net.desync.start"
    public static let title = "Record Desync"
    public static let doc = """
        Desync replay during network play: records, frame by frame (one frame per snapshot tick), the server's \
        replicated state and what `client`'s world holds of it (every replicated component it was sent, read back from \
        its world and encoded the same way). Drops an earlier recording. Then play (play.step), and net.desync.report \
        compares the two and names the first diverging tick, entity and component; net.desync.stop stops recording.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetDesyncStateResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        let frames = arguments.frames ?? 1800
        guard (10...36_000).contains(frames) else { throw CommandError.failed("`frames` must be between 10 and 36,000") }
        try net.startDesync(client: arguments.client ?? 1, frames: frames)
        session.changed()
        return NetDesyncStateResult(net.desync)
    }
}

public enum NetDesyncStopCommand: EditorCommand {
    public static let id: CommandID = "net.desync.stop"
    public static let title = "Stop Recording Desync"
    public static let doc = "Stops desync replay's recording (net.desync.start); what was recorded stays for net.desync.report until network play ends or recording starts again."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> NetDesyncStateResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        net.stopDesync()
        session.changed()
        return NetDesyncStateResult(net.desync)
    }
}

/// `net.desync.report`'s result.
public struct NetDesyncReportResult: Codable, Equatable, Sendable {
    public var state: NetDesyncStateResult
    public var report: NetDesyncReport
    /// One line: in sync, or the first divergence.
    public var summary: String
}

public enum NetDesyncReportCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Ticks a client value may trail the server's and count as behind (held by the budget or a
        /// distance band), not diverged (default 30).
        public var lagFrames: Int?
        public init(lagFrames: Int? = nil) { self.lagFrames = lagFrames }
    }

    public static let id: CommandID = "net.desync.report"
    public static let title = "Desync Report"
    public static let doc = """
        Compares desync replay's recordings (net.desync.start): pairs the server's and the client's frames by snapshot \
        tick, compares their world hashes (the server's restricted to what the client was sent), and for the first \
        tick that differs names the entity (id and Name), the component ("$parent" for the parent link), how \
        ("value", "missingOnClient", "missingOnServer"), both values, the top-level fields that differ, every other \
        entity and component differing at that tick, and the component on both sides over the ticks around it. \
        Frames compared and matching, and values that were only behind (the server had them within `lagFrames` \
        ticks, default 30: the bandwidth budget or a distance band held them) are counted. Transforms are compared \
        as replicated at the tick; what a client lacks by design (entities outside its relevance, others' owner-only \
        components) isn't a desync. Works while recording and after net.desync.stop.
        """
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.isNetPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notNetPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetDesyncReportResult {
        guard let net = session.netPlay else { throw CommandError.failed(notNetPlaying) }
        let lag = arguments.lagFrames ?? 30
        guard (0...3600).contains(lag) else { throw CommandError.failed("`lagFrames` must be between 0 and 3,600") }
        guard let report = net.desyncReport(lagFrames: lag) else { throw CommandError.failed("Nothing recorded: net.desync.start first") }
        return NetDesyncReportResult(state: NetDesyncStateResult(net.desync), report: report, summary: Self.summary(report))
    }

    static func summary(_ report: NetDesyncReport) -> String {
        guard report.comparedFrames > 0 else { return "No frames to compare yet (play a few frames while recording)" }
        guard let d = report.divergence else {
            return "In sync: \(report.comparedFrames) frames compared (ticks \(report.firstTick ?? 0)-\(report.lastTick ?? 0))"
                + (report.laggingValues > 0 ? ", \(report.laggingValues) values behind" : "")
        }
        let who = d.name.map { "\($0) (\(d.entity.description.prefix(8)))" } ?? String(d.entity.description.prefix(8))
        let what = d.kind == "value" ? (d.fields.map { " fields " + $0.joined(separator: ", ") } ?? "") : " " + d.kind
        return "Diverged at tick \(d.tick): \(who) \(d.component)\(what)" + (d.others.count > 1 ? " (+\(d.others.count - 1) more)" : "")
    }
}

// MARK: Marking replicated components and fields

/// One component of `net.replicate`'s result.
public struct NetReplicatedComponent: Codable, Equatable, Sendable {
    public var component: String
    /// Sent (listed in the entity's `Replicated.components`).
    public var replicated: Bool
    /// The fields sent (nil: the whole component): the entity's choice, else its type's.
    public var fields: [String]?
    /// The fields its type sends by default (`ReplicatedFields`; nil: all of them).
    public var defaultFields: [String]?
    /// The entity has the component (a listed one it lacks is sent once it has it).
    public var onEntity: Bool
    /// Only the entity's owner gets it (`ReplicationScoped` `.owner`).
    public var ownerOnly: Bool
    /// Its top-level fields, which `fields` can pick from (empty: it always goes whole: Transform
    /// and components with their own network encoding).
    public var availableFields: [String]
}

/// `net.replicate`'s result: what the entity replicates.
public struct NetReplicationResult: Codable, Equatable, Sendable {
    public var entity: EntityID
    /// It has a `Replicated` component.
    public var replicated: Bool
    public var priority: Float?
    /// The entity's components (and listed ones it lacks), in the inspector's order.
    public var components: [NetReplicatedComponent]
}

extension EditorSession {
    /// What `id` replicates, component by component (net.replicate, the inspector's Replication section).
    public func replicationState(of id: EntityID) throws -> NetReplicationResult {
        let entity = try world.require(id)
        let replicated = world.get(Replicated.self, for: entity)
        var names = world.components(of: entity).map { type(of: $0) }.filter { type in
            type.isSerialized && type != Replicated.self && type != PrefabInstance.self
        }.map { $0.componentName }
        for name in replicated?.components ?? [] where !names.contains(name) { names.append(name) }
        let components = names.map { name in
            let component = world.component(named: name, of: entity)
            return NetReplicatedComponent(component: name, replicated: replicated?.replicates(name) ?? false,
                                          fields: replicated?.fields(of: name), defaultFields: Replicated.defaultFields(ofComponent: name),
                                          onEntity: component != nil,
                                          ownerOnly: Replicated.audience(ofComponent: name) == .owner,
                                          availableFields: component.map(Self.replicableFields) ?? [])
        }
        return NetReplicationResult(entity: id, replicated: replicated != nil, priority: replicated?.priority, components: components)
    }

    /// The top-level fields a component can be sent by (none for Transform and components with
    /// their own network encoding: they always go whole).
    static func replicableFields(_ component: any Component) -> [String] {
        if component is Transform || component is any NetCustomEncoding { return [] }
        return component.fields().map(\.name)
    }
}

public enum NetReplicateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The component to send or stop sending; omitted: the entity as a whole (its Replicated component).
        public var component: String?
        /// Send it (default true) or not. Without `component`: false removes the entity's Replicated
        /// component, true adds one (sending Transform) if it has none. Omitted with neither
        /// `component` nor `fields`: only reads.
        public var replicated: Bool?
        /// Send only these top-level fields of `component`; empty: every field; omitted: the
        /// component's default (whole, unless its type marks fields: `ReplicatedFields`).
        public var fields: [String]?
        /// How often it is sent relative to others under a bandwidth budget (Replicated.priority).
        public var priority: Float?
        public init(entity: EntityID, component: String? = nil, replicated: Bool? = nil, fields: [String]? = nil, priority: Float? = nil) {
            self.entity = entity
            self.component = component
            self.replicated = replicated
            self.fields = fields
            self.priority = priority
        }
    }

    public static let id: CommandID = "net.replicate"
    public static let title = "Replicate"
    public static let doc = """
        Marks what an entity replicates in network play, as the inspector's Replication section does (one undo step): \
        `component` with `replicated` (default true) adds it to or removes it from the entity's Replicated component \
        (made with Transform if the entity has none; removing the last component keeps it), `fields` sends only those \
        top-level fields of it (a client keeps its own value of the others; [] every field, omitted the type's default: \
        whole unless the type marks fields in code with ReplicatedFields; Transform and components with their own \
        network encoding always go whole), `priority` sets Replicated.priority. Without `component`, `replicated` \
        false removes the Replicated component and true adds one. Saved in the scene file as the Replicated \
        component's `components` and `fields`. Returns every component of the entity: replicated or not, the fields \
        sent, the fields it has, and whether only its owner gets it.
        """
    public static let isUndoable = true
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NetReplicationResult {
        let world = session.world
        let entity = try world.require(arguments.entity)
        let current = world.get(Replicated.self, for: entity)
        var next = current ?? Replicated()
        var label = "Replicate"
        if let name = arguments.component {
            guard ComponentRegistry.type(named: name) != nil || name == Transform.componentName else {
                throw CommandError.failed("Unknown component '\(name)'")
            }
            let on = arguments.replicated ?? true
            if let fields = arguments.fields, !fields.isEmpty {
                guard on else { throw CommandError.failed("`fields` needs `replicated` true") }
                if let component = world.component(named: name, of: entity) {
                    let available = EditorSession.replicableFields(component)
                    guard !available.isEmpty else { throw CommandError.failed("\(name) always replicates whole (it has its own network encoding)") }
                    let unknown = fields.filter { !available.contains($0) }
                    guard unknown.isEmpty else {
                        throw CommandError.failed("\(name) has no field \(unknown.joined(separator: ", ")) (fields: \(available.joined(separator: ", ")))")
                    }
                }
            }
            var fields = arguments.fields
            if fields == [], Replicated.defaultFields(ofComponent: name) != nil, let component = world.component(named: name, of: entity) {
                // Every field, over the type's default.
                fields = EditorSession.replicableFields(component)
            }
            next.set(name, replicated: on, fields: fields)
            label = on ? "Replicate \(name)" : "Stop Replicating \(name)"
        } else if arguments.replicated == false {
            if current != nil {
                try session.commands.check(session.perform(try RemoveComponentCommand(entity, Replicated.self, in: world, label: "Stop Replicating")), title)
            }
            return try session.replicationState(of: arguments.entity)
        } else if arguments.replicated == nil, arguments.priority == nil {
            return try session.replicationState(of: arguments.entity)
        }
        if let priority = arguments.priority {
            guard priority.isFinite, priority >= 0 else { throw CommandError.failed("`priority` must be 0 or more") }
            next.priority = priority
        }
        if next != current {
            try session.commands.check(session.perform(try AddComponentCommand(entity, next, in: world, label: label)), title)
        }
        return try session.replicationState(of: arguments.entity)
    }
}
