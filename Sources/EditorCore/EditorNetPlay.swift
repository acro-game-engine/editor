import Engine
import Foundation

// Network play in the editor (card 671, phase 6): one process, the scene's world as the server
// plus N client worlds, joined by a `LoopbackNetwork` (like the `net` demo scene). With
// out-of-process play that process is the game's (the play host, docs/PlayHost.md): the net.*
// tools run there, the editor's world mirrors the server's, the client world the Game view
// shows is mirrored too (`EditorPlayHost.viewedWorld`) and the Network menu, panel and overlay
// read `EditorPlayHost.net`. A crash on any side ends play there, so it ends network play.
//
// `net.start {clients: 2}` enters play mode (if it isn't already) and makes each client world a
// copy of the scene as play started, i.e. every client loaded the same scene: its entities are
// matched to the server's by `EntityID` (NetHierarchy / phase 4), and what the server spawns,
// moves, reparents or removes reaches them as snapshots. Clients only display: game systems,
// physics and input run on the server (the session's world), as they would on a dedicated
// server whose clients send nothing but their connection traffic.
//
// Replication: entities with a `Replicated` component as the scene sets them up; a scene
// without any (`replicate: "auto"`, the default) gets one on every entity with a Transform,
// sending Transform, MeshRenderer and Name, on the server and on the client copies (so
// entities the server removes before a client connects go away there too), and entities the
// server spawns later get one each frame.
//
// The Game View shows the server or one client (`net.view`), the scene view (Game View off)
// always the server. Per-client link conditions (`net.setConditions`: latency, jitter, loss,
// duplication, each direction) and every connection's numbers (`net.stats`) are tools; the
// viewport draws them as an overlay (`net.overlay`).
//
// Stopping play (or `net.stop`, or reloading game code) ends network play and drops the client
// worlds.
//
// The network debugger (Roadmap 4B): the Network panel (NetworkDebuggerPanel.swift) shows the
// numbers of `net.stats` and `net.bandwidth` (bytes per second by component and by entity,
// relevant entities, budget drops per client), and desync replay (`net.desync.start` /
// `.stop` / `.report`) records the server's and one client's replicated state frame by frame
// (`NetDesyncRecorder`) and reports the first tick where the client's world differs.
//
// Typed messages and gameplay: the server has a `NetServerMessages` and every client a
// `NetClientMessages` (the loaded game module's protocol version and handlers, as on a dedicated
// server), plus the networked gameplay services on both sides (`NetGameplayServer` /
// `NetGameplayClient`, as the module configures them: `GameModule.netGameplay`). Each client is
// given a player entity on the server when it connects: `net.start {players}` in client order,
// else the scene's entities with an `Inventory` in order, else (`avatars: true`) a spawned
// "Player N" cube, else none (its gameplay requests are refused: no player entity). The
// server gives the player what the services need when it lacks it (Inventory, Attributes,
// Caster, Target, Health). Tools act as a client through it with their `client` argument.

/// One client of an editor network play session.
@MainActor
public final class EditorNetClient {
    /// 1, 2, ... in the order they were made (also their `NetClientID` while connected).
    public let index: Int
    public let world: World
    public let net: NetClient
    /// Typed messages (the game module's protocol and handlers) and the gameplay clients.
    public let messages: NetClientMessages
    public let gameplay: NetGameplayClient?
    let transport: LoopbackTransport
    /// Server to client, and client to server.
    public internal(set) var down: LinkConditions
    public internal(set) var up: LinkConditions

    init(index: Int, world: World, net: NetClient, messages: NetClientMessages, gameplay: NetGameplayClient?, transport: LoopbackTransport,
         conditions: LinkConditions) {
        self.index = index
        self.world = world
        self.net = net
        self.messages = messages
        self.gameplay = gameplay
        self.transport = transport
        down = conditions
        up = conditions
    }
}

/// The server, its clients and the simulated network of an editor network play session.
@MainActor
public final class EditorNetPlay {
    /// What gets a `Replicated` component.
    public enum Replication: String, Codable, Sendable {
        /// The scene's own `Replicated` components, or "all" when it has none.
        case auto
        /// Every entity with a Transform (Transform, MeshRenderer and Name).
        case all
        /// Only entities with a `Replicated` component.
        case marked
    }

    public let network: LoopbackNetwork
    public let server: NetServer
    /// The server's typed messages and gameplay services.
    public let messages: NetServerMessages
    public let gameplay: NetGameplayServer?
    /// Each client's player entity on the server (by client index), once it connected.
    public private(set) var players: [Int: Entity] = [:]
    public private(set) var clients: [EditorNetClient] = []
    /// Whether every entity with a Transform is replicated (see `Replication`).
    public let replicatesAll: Bool
    /// The client the Game View shows (1...), nil for the server.
    public var viewedClient: Int? {
        didSet { if let viewedClient, client(viewedClient) == nil { self.viewedClient = nil } }
    }
    /// Whether the viewport draws the stats overlay.
    public var showsOverlay = true
    /// Seconds of network time (play time since `net.start`).
    public private(set) var time: Double = 0
    /// Per-system and per-phase time per tick of the server (MCP `server.profile`).
    public let profiler: ServerProfiler
    /// Clients whose interest-management viewpoint `net.relevance` set (the others follow the scene's camera).
    private var fixedViewpoints: Set<Int> = []

    /// Desync replay (`net.desync.*`): the client recorded and both recorders (kept after
    /// `stop` for the report).
    public struct Desync {
        public var client: Int
        public let server: NetDesyncRecorder
        public let recorder: NetDesyncRecorder
        public var recording: Bool
    }
    public private(set) var desync: Desync?

    /// Starts recording the server's and client `index`'s replicated state frame by frame
    /// (anything recorded before is dropped).
    func startDesync(client index: Int, frames: Int) throws {
        let client = try client(index).orThrow("No client \(index) (net.stats lists them)")
        stopDesync()
        let server = NetDesyncRecorder(side: .server, maxFrames: frames)
        let recorder = NetDesyncRecorder(side: .client, maxFrames: frames)
        self.server.desyncRecorder = server
        client.net.desyncRecorder = recorder
        desync = Desync(client: index, server: server, recorder: recorder, recording: true)
    }

    /// Stops recording; what was recorded stays for `desyncReport`.
    func stopDesync() {
        guard var current = desync else { return }
        server.desyncRecorder = nil
        client(current.client)?.net.desyncRecorder = nil
        current.recording = false
        desync = current
    }

    /// Compares the recordings (see `NetDesyncReport.compare`), entities named as in the scene.
    func desyncReport(lagFrames: Int) -> NetDesyncReport? {
        guard let desync else { return nil }
        let world = session.world
        return NetDesyncReport.compare(server: desync.server, client: desync.recorder, lagFrames: lagFrames) { id in
            world.entity(for: id).flatMap { world.get(Name.self, for: $0)?.value }
        }
    }

    static let replicatedComponents = [Transform.componentName, MeshRenderer.componentName, Name.componentName]

    /// What the in-play tools' `client` argument does (their docs share it).
    public static let clientToolDoc = "With `client` (network play: net.start) it is sent as that client's typed request through its "
        + "networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) "
        + "and returns the server's state; without it the tool acts on the server's world directly. "
    private let serverEndpoint: LoopbackTransport
    private let scene: WorldSnapshot
    private unowned let session: EditorSession
    private let module: GameModule?
    /// Entities to give clients as players, in client order (`net.start {players}`).
    private var requestedPlayers: [Entity]
    /// Spawn a "Player N" cube for a client no entity is left for (`net.start {avatars: true}`).
    private let spawnsAvatars: Bool
    private var spawnedPlayers = 0
    private var connected: [NetClientID: Int] = [:]

    /// A server on `session.world` and `clients` client worlds copied from `scene` (the scene
    /// as play started).
    init(session: EditorSession, scene: WorldSnapshot, clients count: Int, conditions: LinkConditions, replication: Replication,
         players: [Entity] = [], avatars: Bool = false) {
        spawnsAvatars = avatars
        self.session = session
        self.scene = scene
        requestedPlayers = players
        network = LoopbackNetwork(conditions: conditions, seed: 671)
        serverEndpoint = network.makeEndpoint()
        server = NetServer(world: session.world, transport: serverEndpoint, security: .insecureDevelopment, secret: 671)
        server.maxClients = 64
        let module = session.gameModule.loaded?.module
        self.module = module
        messages = NetServerMessages(server: server, protocolVersion: module?.netProtocolVersion ?? 1)
        module?.registerServerMessages?(messages)
        var configuration = module?.gameplayServerConfiguration() ?? NetGameplayServer.Configuration()
        // Tools send requests in bursts: no rate limits in the editor.
        configuration.rateLimits = .unlimited
        gameplay = configuration.services.isEmpty ? nil
            : NetGameplayServer(messages: messages, world: session.world, stores: .memory(), configuration: configuration)
        let world = session.world
        profiler = ServerProfiler(world: world)
        replicatesAll = replication == .all || (replication == .auto && world.count(of: Replicated.self) == 0)
        if replicatesAll { Self.markReplicated(world) }
        for _ in 0..<count { addClient(conditions: conditions) }
    }

    /// Adds a client: a copy of the scene, connecting now.
    @discardableResult
    func addClient(conditions: LinkConditions) -> EditorNetClient {
        let index = (clients.last?.index ?? 0) + 1
        let world = World()
        world.restore(scene)
        if replicatesAll { Self.markReplicated(world) }
        world.propagateTransforms()
        let endpoint = network.makeEndpoint()
        let net = NetClient(world: world, transport: endpoint, server: serverEndpoint.id, security: .insecureDevelopment, salt: UInt64(index) &* 0x9E37_79B9)
        let messages = NetClientMessages(client: net, protocolVersion: module?.netProtocolVersion ?? 1)
        module?.registerClientMessages?(messages)
        let configuration = module?.gameplayClientConfiguration() ?? NetGameplayClient.Configuration()
        let gameplay = configuration.services.isEmpty ? nil : NetGameplayClient(messages: messages, world: world, configuration: configuration)
        GameplayHUD.register(gameplay, for: world)
        let client = EditorNetClient(index: index, world: world, net: net, messages: messages, gameplay: gameplay, transport: endpoint,
                                     conditions: conditions)
        clients.append(client)
        return client
    }

    /// The player entity of client `index` on the server (nil: not connected yet).
    public func player(of index: Int) -> Entity? { players[index].flatMap { session.world.isAlive($0) ? $0 : nil } }

    /// Gives the client that just connected as `id` its player (see the notes at the top).
    private func assignPlayer(to id: NetClientID) {
        guard let client = clients.first(where: { $0.net.clientID == id }) else { return }
        let world = session.world
        let taken = Set(players.values)
        var player: Entity?
        while player == nil, !requestedPlayers.isEmpty {
            let next = requestedPlayers.removeFirst()
            if world.isAlive(next), !taken.contains(next) { player = next }
        }
        if player == nil {
            var candidates: [Entity] = []
            world.query(Inventory.self) { entity, _ in if !taken.contains(entity) { candidates.append(entity) } }
            player = candidates.sorted { $0.index < $1.index }.first
        }
        if player == nil, spawnsAvatars {
            spawnedPlayers += 1
            var position = Vec3(Float(spawnedPlayers - 1) * 1.5, 0.5, 0)
            let spawnNames: Set<String> = ["PlayerSpawn", "SpawnPoint", "Spawn"]
            world.query(Name.self, Transform.self) { entity, name, _ in
                if spawnNames.contains(name.value) { position = Transform(matrix: world.worldMatrix(of: entity)).position + Vec3(Float(spawnedPlayers - 1) * 1.5, 0, 0) }
            }
            player = world.spawn(Transform(position: position), Name("Player \(client.index)"), MeshRenderer(mesh: .cube),
                                 Replicated(components: Self.replicatedComponents + [Health.componentName, Target.componentName]))
        }
        guard let player else { return }
        players[client.index] = player
        connected[id] = client.index
        messages.players[id] = player
        let owner = world.get(Inventory.self, for: player)?.owner ?? ""
        gameplay?.preparePlayer(player, owner: owner.isEmpty ? "client-\(client.index)" : owner)
    }

    public func client(_ index: Int) -> EditorNetClient? { clients.first { $0.index == index } }

    /// The world the Game View shows.
    public var viewedWorld: World? { viewedClient.flatMap { client($0)?.world } }

    /// Sets the link conditions between `client` (nil: every client) and the server, in
    /// `direction` "down" (server to client), "up" or both.
    func setConditions(_ conditions: LinkConditions, client index: Int?, up: Bool, down: Bool) throws {
        let targets = try index.map { i in [try client(i).orThrow("No client \(i) (net.stats lists them)")] } ?? clients
        for client in targets {
            if down {
                client.down = conditions
                network.linkOverrides[LoopbackNetwork.Link(from: serverEndpoint.id, to: client.transport.id)] = conditions
            }
            if up {
                client.up = conditions
                network.linkOverrides[LoopbackNetwork.Link(from: client.transport.id, to: serverEndpoint.id)] = conditions
            }
        }
    }

    /// Sets `client`'s interest-management viewpoint (it no longer follows the camera).
    func setViewpoint(_ point: Vec3, client index: Int) {
        guard let id = client(index)?.net.clientID else { return }
        fixedViewpoints.insert(index)
        server.viewpoints[id] = point
    }

    /// With interest management on, clients without a player entity or a fixed viewpoint see
    /// from the scene's camera.
    private func followCamera() {
        guard server.relevance != nil else { return }
        var camera: Vec3?
        session.world.query(Camera.self) { entity, _ in
            if camera == nil { let m = session.world.worldMatrix(of: entity); camera = Vec3(m.c3.x, m.c3.y, m.c3.z) }
        }
        for client in clients where !fixedViewpoints.contains(client.index) {
            guard let id = client.net.clientID, server.players[id] == nil else { continue }
            server.viewpoints[id] = camera
        }
    }

    /// One game frame, after the server's world updated: the network's clock, the server's
    /// snapshots, typed messages (players for new clients) and gameplay updates, and every
    /// client's receive / apply / send.
    func advance(dt: Double) {
        time += dt
        network.now = time
        if replicatesAll { Self.markReplicated(session.world) }
        followCamera()
        server.update(time: time)
        profiler.record(net: server.lastTimings)
        for event in messages.update(time: time) {
            switch event {
            case .connected(let id): assignPlayer(to: id)
            case .disconnected(let id, _):
                if let index = connected.removeValue(forKey: id) {
                    gameplay?.playerLeft(players[index])
                    players[index] = nil
                }
            case .message: break
            }
        }
        gameplay?.update()
        for client in clients {
            client.net.update(dt: dt)
            _ = client.messages.update()
            client.gameplay?.update()
            client.world.propagateTransforms()
        }
        followHUD()
    }

    /// Points the game UI layer's gameplay HUD at the world the Game view shows: a client's
    /// (its mirrors, acting through its `NetGameplayClient`) or the server's.
    private func followHUD() {
        guard let layer = session.world.gameUI, let hud = layer.gameplayHUD else { return }
        let viewed = viewedClient.flatMap { client($0) }
        let world = viewed?.world ?? session.world
        guard hud.world !== world else { return }
        let next = GameplayHUD(world: world, client: viewed?.gameplay)
        next.input = hud.input
        next.uiScale = hud.uiScale
        layer.gameplayHUD = next
    }

    /// Gives every entity with a Transform and no `Replicated` one.
    static func markReplicated(_ world: World) {
        var unmarked: [(Entity, [String])] = []
        world.query(Transform.self) { entity, _ in
            guard !world.has(Replicated.self, for: entity) else { return }
            unmarked.append((entity, replicatedComponents))
        }
        for (entity, components) in unmarked { world.add(Replicated(components: components), to: entity) }
    }

    // MARK: Reports

    /// The server's view of each client, then each client's own, in client order and named by
    /// the editor's client numbers (the server numbers them in the order they connected).
    public var statsResult: NetStatsResult {
        NetStatsResult(time: time, server: clients.compactMap(serverReport), clients: clients.map(report),
                       network: .init(network.stats))
    }

    func report(_ client: EditorNetClient) -> NetStatsReport {
        var report = client.net.statsReport()
        report.name = "client \(client.index)"
        return report
    }

    func serverReport(_ client: EditorNetClient) -> NetStatsReport? {
        guard let id = client.net.clientID, var report = server.statsReport(for: id) else { return nil }
        report.name = "server → client \(client.index)"
        return report
    }

    public var stateResult: NetPlayStateResult {
        NetPlayStateResult(active: true, view: viewedClient.map { "client \($0)" } ?? "server", overlay: showsOverlay,
                           replicatesAll: replicatesAll,
                           clients: clients.map { client in
                               NetPlayClientState(index: client.index, connected: client.net.clientID != nil,
                                                  entities: client.net.replicatedEntityCount,
                                                  down: NetLinkConditions(client.down), up: NetLinkConditions(client.up),
                                                  player: player(of: client.index).flatMap { session.world.id(of: $0) },
                                                  services: client.gameplay?.configuration.services.serviceNames ?? [])
                           })
    }

    // MARK: Overlay

    /// The stats lines the viewport overlay shows: the viewed client's (or each client's, as
    /// the server sees it, when the Game View shows the server).
    func overlayLines() -> [String] {
        var lines: [String] = []
        if let index = viewedClient, let client = client(index) {
            lines.append("Game View: client \(index)")
            lines += report(client).overlayLines.dropFirst()
        } else {
            lines.append("Game View: server, \(clients.count) client\(clients.count == 1 ? "" : "s")")
            for client in clients {
                lines += Self.compact(report(client), server: serverReport(client))
            }
        }
        return lines
    }

    /// One client in two lines, for the server's overview.
    static func compact(_ report: NetStatsReport, server: NetStatsReport?) -> [String] {
        let rtt = report.rttMs.map { String(format: "%.0f ms", $0) } ?? "-"
        let down = String(format: "%.1f", report.bytesInPerSecond * 8 / 1000), up = String(format: "%.1f", report.bytesOutPerSecond * 8 / 1000)
        return [
            "\(report.name.capitalized): RTT \(rtt), loss \(String(format: "%.1f", report.lossPercent))%" + (report.connected ? "" : " (disconnected)"),
            "  in \(down) / out \(up) kbit/s, buffer \(String(format: "%.0f", report.bufferedMs ?? 0)) ms, "
                + "starved \(report.starvedFrames ?? 0)" + (server.map { ", last \($0.lastSnapshotBytes ?? 0) B" } ?? ""),
        ]
    }

    /// Draws `lines` in a dark panel at the top right of `frame` (over the scene, in every theme).
    static func drawOverlay(_ lines: [String], in frame: UIRect, list: UIDrawList, theme: UITheme, context: UIContext?) {
        guard !lines.isEmpty else { return }
        let size = theme.smallFontSize
        let layouts = lines.map { context?.textLayout($0, size: size) ?? TextLayout($0, font: theme.font, size: size) }
        let width = (layouts.map(\.width).max() ?? 0) + 16
        let lineHeight = (layouts.first?.height ?? size) + 2
        let height = lineHeight * Float(layouts.count) + 10
        let panel = UIRect(x: (frame.x + frame.width - width - 8).rounded(), y: (frame.y + 8).rounded(), width: width.rounded(), height: height.rounded())
        list.fillRect(panel, color: UIColor(0, 0, 0, 0.62), radii: UICornerRadii(4))
        for (i, layout) in layouts.enumerated() {
            let color = i == 0 ? UIColor(hex: 0x8fd6a8) : UIColor(hex: 0xf2f4f8)
            list.drawText(layout, font: theme.font, at: Vec2(panel.x + 8, (panel.y + 5 + Float(i) * lineHeight).rounded()), color: color)
        }
    }
}

extension EditorSession {
    /// The world the Game View shows: a network play client's when one is picked (`net.view`),
    /// else the scene's.
    public var gameWorld: World { netPlay?.viewedWorld ?? playHost?.viewedWorld ?? world }

    /// Starts network play: play mode (if not playing) plus `clients` client worlds.
    @discardableResult
    func startNetPlay(clients: Int, conditions: LinkConditions, replication: EditorNetPlay.Replication, players: [Entity] = [],
                      avatars: Bool = false) -> EditorNetPlay {
        if netPlay != nil { endNetPlay(reason: nil) }
        // Out-of-process play runs this in the game's process (net.* commands are forwarded).
        if !isPlaying { play() }
        let scene = playSnapshot ?? world.snapshot()
        let net = EditorNetPlay(session: self, scene: scene, clients: clients, conditions: conditions, replication: replication, players: players, avatars: avatars)
        netPlay = net
        log.info("Network play: server and \(clients) client\(clients == 1 ? "" : "s")"
                 + (conditions == .perfect ? "" : String(format: " (%.0f ms, %.0f%% loss)", conditions.latency * 1000, conditions.loss * 100)))
        changed()
        return net
    }

    /// Ends network play (play mode goes on); `reason` is logged.
    func endNetPlay(reason: String?) {
        guard let net = netPlay else { return }
        for client in net.clients { client.net.disconnect() }
        world.systemTimer = nil  // the server profiler's
        netPlay = nil
        log.info("Network play ended" + (reason.map { " (\($0))" } ?? ""))
        changed()
    }
}

// MARK: Tools acting as a client

extension EditorSession {
    /// For a tool's `client` argument: the gameplay client of network play client `index`, whose
    /// player must be `entity`. Steps play frames (at most 5 s) while the client connects and
    /// learns its player.
    public func netGameplay(client index: Int, player entity: EntityID, _ title: String) throws -> NetGameplayClient {
        guard let net = netPlay else { throw CommandError.failed("\(title): `client` needs network play (net.start first)") }
        guard let client = net.client(index) else {
            throw CommandError.failed("\(title): no client \(index) (clients: \(net.clients.map { String($0.index) }.joined(separator: ", ")))")
        }
        guard let gameplay = client.gameplay else { throw CommandError.failed("\(title): client \(index) runs no gameplay services (the module opted out)") }
        if gameplay.player == nil { _ = step(maxFrames: 300) { gameplay.player != nil } }
        guard let id = gameplay.playerID, gameplay.player != nil else { throw CommandError.failed("\(title): client \(index) has no player entity yet") }
        guard id == entity else { throw CommandError.failed("\(title): entity \(entity) isn't client \(index)'s player (that is \(id))") }
        return gameplay
    }

    /// Steps play frames until `done` (at most `maxFrames`, 10 s by default): a request a tool sent
    /// through a client waiting for the server's answer. Throws when it never comes.
    public func awaitNetAnswer(_ title: String, maxFrames: Int = 600, _ done: () -> Bool) throws {
        if done() { return }
        _ = step(maxFrames: maxFrames, stopAfterFrame: done)
        guard done() else { throw CommandError.failed("\(title): no answer from the server in \(maxFrames) frames") }
    }
}

extension Optional {
    package func orThrow(_ message: String) throws -> Wrapped {
        guard let self else { throw CommandError.failed(message) }
        return self
    }
}

/// The toolbar's Network menu: play with 1-4 clients, then (while network play runs) stop it,
/// the Game View's world, link presets for every client and the stats overlay.
@MainActor
enum EditorNetMenu {
    /// Link presets: name and conditions (both ways).
    static let presets: [(String, LinkConditions)] = [
        ("Perfect Link", .perfect),
        ("LAN (2 ms)", LinkConditions(latency: 0.002)),
        ("Internet (60 ms, 1% Loss)", LinkConditions(latency: 0.06, jitter: 0.01, loss: 0.01)),
        ("Poor (150 ms, 40 ms Jitter, 5% Loss)", LinkConditions(latency: 0.15, jitter: 0.04, loss: 0.05, duplicate: 0.01)),
    ]

    static func show(anchor: Button, session: EditorSession) {
        guard let context = anchor.context else { return }
        var items: [String] = []
        var commands: [String?] = []
        var actions: [() -> Void] = []
        var checked = Set<Int>()
        func add(_ title: String, _ command: CommandID, checked isChecked: Bool = false, _ action: @escaping () -> Void) {
            if isChecked { checked.insert(items.count) }
            items.append(title)
            commands.append(command.rawValue)
            actions.append(action)
        }
        // Here, or (out-of-process play) as the game's process last reported it.
        let state = session.isNetPlaying ? session.netPlayState : nil
        let viewed = session.netPlay.map { $0.viewedClient } ?? session.playHost?.net?.viewedClient
        let showsOverlay = session.netPlay?.showsOverlay ?? session.playHost?.net?.state.overlay ?? false
        for count in 1...4 {
            add("Play with \(count) Client\(count == 1 ? "" : "s")", NetStartCommand.id, checked: state?.clients.count == count) {
                session.run(NetStartCommand.self, .init(clients: count))
            }
        }
        if let state {
            add("Stop Network Play", NetStopCommand.id) { session.run(NetStopCommand.self) }
            add("Game View: Server", NetViewCommand.id, checked: viewed == nil) {
                session.run(NetViewCommand.self, .init(target: "server"))
            }
            for client in state.clients {
                add("Game View: Client \(client.index)", NetViewCommand.id, checked: viewed == client.index) {
                    session.run(NetViewCommand.self, .init(target: "client \(client.index)"))
                }
            }
            for (title, conditions) in presets {
                let link = NetLinkConditions(conditions)
                let all = state.clients.allSatisfy { $0.up == link && $0.down == link }
                add(title, NetSetConditionsCommand.id, checked: all) {
                    session.run(NetSetConditionsCommand.self, .init(latencyMs: link.latencyMs, jitterMs: link.jitterMs, loss: link.loss,
                                                                    duplicate: link.duplicate))
                }
            }
            add("Stats Overlay", NetOverlayCommand.id, checked: showsOverlay) { session.run(NetOverlayCommand.self, .init()) }
        }
        let menu = PopupMenu(items: items, anchor: anchor, name: "networkMenu")
        menu.itemCommandIDs = commands
        menu.checkedIndices = checked
        menu.onSelect = { index in if actions.indices.contains(index) { actions[index]() } }
        context.presentOverlay(menu)
    }
}
