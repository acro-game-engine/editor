import Foundation
import Testing
@testable import EditorCore
@testable import EditorGameplay
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineGraphics
@testable import EngineBackends
@testable import EngineText
@testable import EnginePhysics
@testable import EngineAudio
@testable import EngineAssets
@testable import EngineNet
@testable import EngineUI
@testable import EngineRendering

// Network play in the editor (card 671, phase 6), without a window: net.start makes a server of
// the scene's world plus client worlds copied from the scene, matched by id; what the server
// does reaches the clients; per-client conditions, stats, the Game View's world, the overlay,
// the toolbar's Network menu; play.stop ends it all.

@MainActor @Suite struct EditorNetPlayTests {
    private func makeSession() -> EditorSession {
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        return session
    }

    /// The starter scene plus a spinning parent with a child, and a mover the test drives.
    private func setUpScene(_ session: EditorSession) throws -> (spinner: EntityID, child: EntityID) {
        let world = session.world
        let spinner = world.spawn(Transform(position: Vec3(3, 1, 0)), MeshRenderer(mesh: .cube), Name("Spinner"),
                                  Spin(axis: Vec3(0, 1, 0), speed: 2))
        let child = world.spawn(Transform(position: Vec3(1, 0, 0)), MeshRenderer(mesh: .sphere), Name("Moon"))
        world.setParent(child, to: spinner)
        return (world.id(of: spinner)!, world.id(of: child)!)
    }

    private func worldPosition(_ id: EntityID, in world: World) -> Vec3? {
        world.entity(for: id).map { Transform(matrix: world.worldMatrix(of: $0)).position }
    }

    @Test func clientsMirrorTheServer() throws {
        let session = makeSession()
        let (spinner, child) = try setUpScene(session)
        let sceneCount = session.world.entityCount
        #expect(!session.commands.isAvailable(NetStatsCommand.self))

        let state = try session.commands.run(NetStartCommand.self, .init(clients: 2, latencyMs: 50, loss: 0.02))
        #expect(session.isPlaying)
        #expect(state.active && state.clients.count == 2 && state.replicatesAll && state.view == "server")
        let net = try #require(session.netPlay)
        // Every client loaded the scene: the same entities, matched by id, no duplicates.
        for client in net.clients { #expect(client.world.entityCount == sceneCount) }

        try session.commands.run(PlayStepCommand.self, .init(frames: 120))
        let server = session.world
        let spawned = server.spawn(Transform(position: Vec3(-2, 0.5, 0)), MeshRenderer(mesh: .cube), Name("Late"))
        let spawnedID = server.id(of: spawned)!
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))

        for client in net.clients {
            #expect(client.net.clientID != nil)
            #expect(client.world.entityCount == sceneCount + 1)
            let world = client.world
            // The child follows its parent through the replicated hierarchy.
            #expect(world.entity(for: child).flatMap { world.parent(of: $0) }.flatMap { world.id(of: $0) } == spinner)
            #expect(world.entity(for: spawnedID).flatMap { world.get(Name.self, for: $0) }?.value == "Late")
            // Interpolated ~100 ms behind plus latency: the spinner turned, the moon moved with it.
            let moon = try #require(worldPosition(child, in: world))
            #expect(length(moon - Vec3(4, 1, 0)) > 0.1)
            #expect(abs(length(moon - Vec3(3, 1, 0)) - 1) < 0.01)
        }

        // Despawning on the server removes it everywhere.
        server.despawn(spawned)
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        for client in net.clients { #expect(client.world.entity(for: spawnedID) == nil) }

        // play.stop ends network play and restores the scene.
        try session.commands.run(PlayStopCommand.self)
        #expect(session.netPlay == nil && !session.isPlaying)
        #expect(session.world.entityCount == sceneCount)
        #expect(!session.commands.isAvailable(NetViewCommand.self))
    }

    @Test func conditionsStatsViewAndOverlay() throws {
        let session = makeSession()
        _ = try setUpScene(session)
        try session.commands.run(NetStartCommand.self, .init(clients: 2))
        var state = try session.commands.run(NetSetConditionsCommand.self, .init(client: 2, latencyMs: 150, jitterMs: 20, loss: 0.1))
        #expect(state.clients[0].down == NetLinkConditions())
        #expect(state.clients[1].down == NetLinkConditions(latencyMs: 150, jitterMs: 20, loss: 0.1))
        #expect(state.clients[1].up == state.clients[1].down)
        // One direction only, keeping the other fields.
        state = try session.commands.run(NetSetConditionsCommand.self, .init(client: 2, direction: "up", duplicate: 0.05))
        #expect(state.clients[1].up == NetLinkConditions(latencyMs: 150, jitterMs: 20, loss: 0.1, duplicate: 0.05))
        #expect(state.clients[1].down.duplicate == 0)
        #expect(throws: (any Error).self) { try session.commands.run(NetSetConditionsCommand.self, .init(client: 3, latencyMs: 1)) }
        #expect(throws: (any Error).self) { try session.commands.run(NetSetConditionsCommand.self, .init(loss: 2)) }

        try session.commands.run(PlayStepCommand.self, .init(frames: 300))
        let stats = try session.commands.run(NetStatsCommand.self)
        #expect(stats.server.count == 2 && stats.clients.count == 2)
        let fast = stats.clients[0], slow = stats.clients[1]
        let fastRTT = try #require(fast.rttMs), slowRTT = try #require(slow.rttMs)
        #expect(fastRTT < 60)
        #expect(slowRTT > 300 && slowRTT < 420, "RTT \(slowRTT)")
        #expect(slow.lossPercent > 2)
        #expect(fast.bytesInPerSecond > 1000 && fast.snapshots > 100)
        #expect(stats.server[0].lastSnapshotBytes ?? 0 > 0)
        #expect(stats.network.packetsDropped > 0)
        // The JSON tool round trip.
        let json = try session.commands.run(NetStatsCommand.id, json: nil)
        #expect(String(decoding: json, as: UTF8.self).contains("\"rttMs\""))

        // The Game View's world.
        #expect(session.gameWorld === session.world)
        try session.commands.run(NetViewCommand.self, .init(target: "client 2"))
        #expect(session.gameWorld === session.netPlay!.client(2)!.world)
        let shot = try session.resolveView(ViewSpec(source: .game))
        #expect(shot.camera != nil)
        try session.commands.run(NetViewCommand.self, .init(target: "1"))
        #expect(session.gameWorld === session.netPlay!.client(1)!.world)
        #expect(throws: (any Error).self) { try session.commands.run(NetViewCommand.self, .init(target: "client 9")) }
        let lines = session.netPlay!.overlayLines()
        #expect(lines.first == "Game View: client 1")
        #expect(lines.contains { $0.hasPrefix("RTT ") })
        try session.commands.run(NetViewCommand.self, .init(target: "server"))
        #expect(session.netPlay!.overlayLines().count == 1 + 2 * 2)

        state = try session.commands.run(NetOverlayCommand.self, .init())
        #expect(!state.overlay)

        // net.stop: play goes on with the server alone.
        try session.commands.run(NetStopCommand.self)
        #expect(session.netPlay == nil && session.isPlaying)
        #expect(session.gameWorld === session.world)
    }

    /// A scene with its own `Replicated` components replicates only those ("auto" = "marked").
    @Test func markedSceneReplicatesOnlyMarked() throws {
        let session = makeSession()
        let world = session.world
        let marked = world.spawn(Transform(position: Vec3(0, 2, 0)), Name("Marked"), Spin(),
                                 Replicated(components: [Transform.componentName, Name.componentName]))
        let markedID = world.id(of: marked)!
        let state = try session.commands.run(NetStartCommand.self, .init(clients: 1))
        #expect(!state.replicatesAll)
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))
        let client = session.netPlay!.clients[0]
        #expect(client.net.replicatedEntityCount == 1)
        #expect(client.world.entity(for: markedID) != nil)
        try session.commands.run(PlayStopCommand.self)
    }

    /// Interest management in network play (ACRO_NEEDS item 2): net.start {relevanceRadius},
    /// net.relevance lists what a client gets and moves its viewpoint, net.stats carries the
    /// network debugger's numbers.
    @Test func serverProfileToolReportsSystemsAndPhases() throws {
        let session = makeSession()
        session.world.spawn(Transform(), Name("Prop"), Replicated(components: [Transform.componentName]))
        #expect(!ServerProfileCommand.isAvailable(in: session))
        try session.commands.run(NetStartCommand.self, .init(clients: 2))
        try session.commands.run(PlayStepCommand.self, .init(frames: 20))
        let report = try session.commands.run(ServerProfileCommand.self, .init())
        #expect(report.ticks > 0 && report.clients == 2)
        #expect(report.phases.map(\.name) == ["simulation", "receive", "capture", "relevance", "encode", "send", "other"])
        #expect((report.phases.first { $0.name == "capture" }?.maxMs ?? 0) > 0)
        let reset = try session.commands.run(ServerProfileCommand.self, .init(reset: true))
        #expect(reset.ticks == 0)
        try session.commands.run(PlayStopCommand.self)
        #expect(session.world.systemTimer == nil)
    }

    @Test func relevanceToolShowsWhatAClientGets() throws {
        let session = makeSession()
        let world = session.world
        let components = [Transform.componentName, Name.componentName]
        let near = world.spawn(Transform(position: Vec3(3, 0, 0)), Name("Near"), Replicated(components: components))
        let far = world.spawn(Transform(position: Vec3(300, 0, 0)), Name("Far"), Replicated(components: components))
        let nearID = world.id(of: near)!, farID = world.id(of: far)!
        try session.commands.run(NetStartCommand.self, .init(clients: 1, relevanceRadius: 50, bandwidth: 20_000))
        #expect(throws: (any Error).self) { try session.commands.run(NetStartCommand.self, .init(clients: 1, relevanceRadius: -1)) }
        try session.commands.run(PlayStepCommand.self, .init(frames: 10))
        var result = try session.commands.run(NetRelevanceCommand.self, .init(client: 1, viewpoint: [0, 0, 0]))
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))
        result = try session.commands.run(NetRelevanceCommand.self, .init(client: 1))
        #expect(result.relevance && result.radius == 50 && result.viewpoint == [0, 0, 0])
        let listed = try #require(result.entities.first { $0.id == nearID.description })
        #expect(listed.name == "Near" && listed.reason == "radius" && listed.distance == 3 && listed.acknowledged)
        #expect(listed.components == [Name.componentName, Transform.componentName] && listed.updateInterval == 0.05)
        #expect(!result.entities.contains { $0.id == farID.description })
        let client = session.netPlay!.clients[0]
        #expect(client.world.entity(for: farID) == nil, "the client's copy of the far entity went: the server doesn't send it")
        // The viewpoint moves to the far entity.
        try session.commands.run(NetRelevanceCommand.self, .init(client: 1, viewpoint: [300, 0, 10]))
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))
        result = try session.commands.run(NetRelevanceCommand.self, .init(client: 1))
        #expect(result.entities.contains { $0.id == farID.description } && !result.entities.contains { $0.id == nearID.description })
        #expect(client.world.entity(for: farID) != nil && client.world.entity(for: nearID) == nil)
        #expect(result.stats.entered >= 2 && result.stats.left >= 1 && result.stats.relevantEntities == result.entities.count)
        let stats = try session.commands.run(NetStatsCommand.self)
        #expect(stats.server[0].relevantEntities == result.entities.count)
        #expect(stats.server[0].bytesPerSecondByComponent?.keys.contains(Transform.componentName) == true)
        try session.commands.run(PlayStopCommand.self)
    }

    /// The toolbar's Network button opens a menu whose entries run net commands.
    @Test func networkMenu() throws {
        let app = EditorApp(options: EditorOptions(deterministic: true))
        app.setupWithoutWindow()
        let ui = app.ui!
        func open() throws -> PopupMenu {
            let button = try #require(ui.accessibilityElements().first { $0.label == "Network" && $0.role == .button && $0.isOnScreen })
            #expect(button.command == NetStartCommand.id.rawValue)
            ui.synthesizeClick(at: button.clickPoint)
            app.syncPanels()
            return try #require(ui.overlays.last as? PopupMenu)
        }
        var menu = try open()
        #expect(menu.items == ["Play with 1 Client", "Play with 2 Clients", "Play with 3 Clients", "Play with 4 Clients"])
        menu.onSelect?(1)
        ui.dismissOverlay(menu)
        #expect(app.session.netPlay?.clients.count == 2)
        menu = try open()
        #expect(menu.items.contains("Game View: Client 2") && menu.items.contains("Stats Overlay"))
        let tools = Set(app.session.commands.all.map(\.id.rawValue))
        for id in menu.itemCommandIDs { #expect(id.map(tools.contains) == true) }
        menu.onSelect?(menu.items.firstIndex(of: "Game View: Client 2")!)
        ui.dismissOverlay(menu)
        #expect(app.session.netPlay?.viewedClient == 2)
        app.session.stop()
    }

    /// Network play makes typed messages and the gameplay services on both sides: client 1 gets
    /// the scene's character with an Inventory as its player, and quest.state / inventory.equip /
    /// target.set with `client: 1` go as that client's typed requests, which the server runs.
    @Test func toolsActAsAClientThroughTypedGameplayRequests() throws {
        let session = makeSession()
        let world = session.world
        world.items.register(ItemDefinition(id: "sword", name: "Sword", slot: .oneHand))
        world.quests.register(QuestDefinition(id: "errand", title: "Errand", giver: "Ranger", objectives: [.kill("Wolf")]))
        let hero = world.spawn(Transform(), Name("Hero"), MeshRenderer(mesh: .cube), Inventory(owner: "hero", backpackSize: 8, bagSlotCount: 0))
        let ranger = world.spawn(Transform(position: Vec3(0, 0, 2)), Name("Ranger"), MeshRenderer(mesh: .cube))
        let wolf = world.spawn(Transform(position: Vec3(0, 0, -4)), Name("Wolf"), MeshRenderer(mesh: .cube), Health(max: 20, team: "wolves"))
        let heroID = world.ensureID(of: hero)!, rangerID = world.ensureID(of: ranger)!, wolfID = world.ensureID(of: wolf)!

        let state = try session.commands.run(NetStartCommand.self, .init(clients: 1))
        #expect(state.clients.first?.services == ["abilities", "targeting", "inventory", "loot", "vendors", "quests", "social",
                                                "timeOfDay", "weather", "weapons"])
        let net = try #require(session.netPlay)
        let gameplay = try #require(net.gameplay)

        // A typed quest request from client 1.
        let accepted = try session.commands.run(QuestStateCommand.self, .init(entity: heroID, op: "accept", quest: "errand", npc: rangerID, client: 1))
        #expect(accepted.ok && accepted.log.map(\.quest) == ["errand"], "\(accepted.message)")
        #expect(net.player(of: 1) == hero && net.messages.players.values.contains(hero))
        #expect(gameplay.quests?.stats.accepted == 1, "the server's NetQuestServer handled it")
        let client = try #require(net.client(1)?.gameplay)
        #expect(client.player.flatMap { client.world.id(of: $0) } == heroID)
        session.step(frames: 5)
        #expect(client.quests?.progress(of: "errand")?.status == .active, "the client's log mirrors it")
        #expect(throws: CommandError.self) {
            try session.commands.run(QuestStateCommand.self, .init(entity: rangerID, op: "accept", quest: "errand", client: 1))
        }
        #expect(throws: CommandError.self) {
            try session.commands.run(QuestStateCommand.self, .init(entity: heroID, op: "flag", name: "x", client: 1))
        }

        // A typed inventory request: give (server side), then equip as the client.
        try session.commands.run(InventoryGiveCommand.self, .init(entity: heroID, items: [ItemGrant("sword")]))
        let equipped = try session.commands.run(InventoryEquipCommand.self, .init(entity: heroID, from: "0:0", client: 1))
        #expect(equipped.ok, "\(equipped.message)")
        #expect(world.get(Inventory.self, for: hero)?.equipment["mainHand"]?.item == "sword")
        #expect(gameplay.inventory?.stats.accepted == 1)
        session.step(frames: 5)
        #expect(client.inventory?.inventory?.equipment["mainHand"]?.item == "sword")
        let refused = try session.commands.run(InventoryEquipCommand.self, .init(entity: heroID, from: "0:3", client: 1))
        #expect(!refused.ok && refused.failure != nil)

        // Targeting as the client.
        let target = try session.commands.run(TargetSetCommand.self, .init(entity: heroID, target: wolfID, client: 1))
        #expect(target.target == wolfID && world.target(of: hero) == wolf)
        try session.commands.run(PlayStopCommand.self)
    }

    /// A playtest drives network play: `tool` steps start it and send a quest request as client
    /// 1, checks read the tool's result and the server's world. The JSON is what a playtest file holds.
    @Test func aPlaytestDrivesNetworkPlayWithToolSteps() throws {
        let session = makeSession()
        let world = session.world
        world.quests.register(QuestDefinition(id: "errand", title: "Errand", giver: "Ranger", objectives: [.kill("Wolf")]))
        let hero = world.spawn(Transform(), Name("Hero"), MeshRenderer(mesh: .cube), Inventory(owner: "hero", backpackSize: 8, bagSlotCount: 0))
        let ranger = world.spawn(Transform(position: Vec3(0, 0, 2)), Name("Ranger"), MeshRenderer(mesh: .cube))
        let heroID = world.ensureID(of: hero)!, rangerID = world.ensureID(of: ranger)!
        let text = """
            {"format": "Acro.Playtest", "version": 1, "name": "quest over the network", "steps": [
              {"tool": "net.start", "arguments": {"clients": 1}, "expect": {"active": true}},
              {"frames": 30},
              {"tool": "quest.state", "label": "client 1 accepts the errand",
               "arguments": {"entity": "\(heroID)", "op": "accept", "quest": "errand", "npc": "\(rangerID)", "client": 1},
               "expect": {"ok": true, "log.0.quest": "errand", "log.0.status": "active"}},
              {"frames": 10},
              {"tool": "net.stats"},
              {"assert": {"entity": "Hero", "component": "Target", "exists": true}},
              {"tool": "quest.state", "arguments": {"entity": "\(heroID)", "op": "accept", "quest": "errand", "client": 1},
               "expect": {"ok": false, "failure": "alreadyInLog"}}
            ]}
            """
        let playtest = try JSONDecoder().decode(Playtest.self, from: Data(text.utf8))
        #expect(playtest.steps.first?.tool == "net.start")
        session.play(paused: true)
        let driver = session.makePlaytestDriver(name: nil, record: false)
        let result = driver.run(playtest)
        #expect(result.errors.isEmpty, "\(result.errors)")
        #expect(result.passed && result.checks.count == 4, "\(result.checks.map { "\($0.label): \($0.message)" })")
        #expect(result.checks.contains { $0.label == "client 1 accepts the errand" && $0.passed })
        #expect(session.netPlay?.gameplay?.quests?.stats.accepted == 1)

        // Tool calls an agent makes while recording become such steps.
        #expect(EditorSession.recordsAsPlaytestTool(NetStartCommand.id, ["clients": 1]))
        #expect(EditorSession.recordsAsPlaytestTool(QuestStateCommand.id, ["entity": "x", "client": 1]))
        #expect(!EditorSession.recordsAsPlaytestTool(QuestStateCommand.id, ["entity": "x"]))
        // Hosts without tools (GameRunner --playtest) report tool steps as errors.
        let headless = PlaytestDriver(target: PlaytestTarget(world: { World() }, input: { Input() }, inputPlayer: { InputPlayer() }, frame: { 0 },
                                                             time: { 0 }, fixedStep: { 1 / 60 }, runFrames: { _, _ in }), name: nil, scene: nil)
        #expect(!headless.run(Playtest(steps: [.tool("net.start")])).errors.isEmpty)
        session.stop()
    }

    // MARK: Network debugger (Roadmap 4B)

    @Test func bandwidthAndDesyncTools() throws {
        let session = makeSession()
        let (spinner, _) = try setUpScene(session)
        #expect(!session.commands.isAvailable(NetDesyncStartCommand.self) && !session.commands.isAvailable(NetBandwidthCommand.self))
        try session.commands.run(NetStartCommand.self, .init(clients: 2, latencyMs: 40, loss: 0.02))
        #expect(throws: (any Error).self) { try session.commands.run(NetDesyncReportCommand.self, .init()) }
        var state = try session.commands.run(NetDesyncStartCommand.self, .init(client: 2, frames: 600))
        #expect(state.recording && state.client == 2 && state.maxFrames == 600)
        #expect(throws: (any Error).self) { try session.commands.run(NetDesyncStartCommand.self, .init(client: 9)) }
        try session.commands.run(PlayStepCommand.self, .init(frames: 90))

        // Bandwidth by component and by entity: the spinning entities cost the most.
        let bandwidth = try session.commands.run(NetBandwidthCommand.self, .init(client: 2, limit: 3))
        #expect((bandwidth.components.first { $0.component == Transform.componentName }?.bytesPerSecond ?? 0) > 0, "\(bandwidth)")
        #expect(bandwidth.components.map(\.bytesPerSecond) == bandwidth.components.map(\.bytesPerSecond).sorted(by: >))
        #expect(bandwidth.relevantEntities > 0 && bandwidth.snapshotBytesPerSecond > 0)
        #expect(bandwidth.entities.count == 3 && bandwidth.truncated)
        #expect(bandwidth.entities.contains { $0.name == "Spinner" || $0.name == "Moon" }, "\(bandwidth.entities)")
        #expect(bandwidth.entities.map(\.bytesPerSecond) == bandwidth.entities.map(\.bytesPerSecond).sorted(by: >))
        let stats = try session.commands.run(NetStatsCommand.self)
        #expect(stats.server.allSatisfy { ($0.topEntities?.count ?? 0) > 0 })

        // In sync so far.
        var report = try session.commands.run(NetDesyncReportCommand.self, .init())
        #expect(report.report.inSync && report.report.comparedFrames > 20 && report.summary.hasPrefix("In sync"), "\(report.summary)")

        // Client 2's world renames the spinner behind replication's back: found, named, with both values.
        let client = session.netPlay!.client(2)!
        let copy = try #require(client.world.entity(for: spinner))
        client.world.add(Name("Renamed On The Client"), to: copy)
        try session.commands.run(PlayStepCommand.self, .init(frames: 20))
        report = try session.commands.run(NetDesyncReportCommand.self, .init())
        let divergence = try #require(report.report.divergence)
        #expect(divergence.entity == spinner && divergence.name == "Spinner" && divergence.component == Name.componentName, "\(divergence)")
        #expect(divergence.client?.contains("Renamed On The Client") == true && divergence.server?.contains("Spinner") == true)
        #expect(report.summary.hasPrefix("Diverged at tick \(divergence.tick): Spinner"), "\(report.summary)")

        // Stopping keeps the recording for the report; play.stop drops it all.
        state = try session.commands.run(NetDesyncStopCommand.self)
        let frames = state.serverFrames
        #expect(!state.recording && frames > 0)
        try session.commands.run(PlayStepCommand.self, .init(frames: 10))
        report = try session.commands.run(NetDesyncReportCommand.self, .init())
        #expect(report.state.serverFrames == frames && report.report.divergence?.entity == spinner)
        try session.commands.run(PlayStopCommand.self)
        #expect(session.netPlay == nil)
    }

    @Test func replicateToolMarksComponentsAndFieldsInTheSceneFile() throws {
        let session = makeSession()
        let world = session.world
        let spinner = world.spawn(Transform(), MeshRenderer(mesh: .cube), Name("Spinner"), Spin(axis: Vec3(0, 1, 0), speed: 2))
        let id = world.id(of: spinner)!
        var result = try session.commands.run(NetReplicateCommand.self, .init(entity: id))
        #expect(!result.replicated && result.components.contains { $0.component == Spin.componentName && !$0.replicated })
        let depth = session.undo.undoDepth
        result = try session.commands.run(NetReplicateCommand.self, .init(entity: id, component: Spin.componentName, fields: ["speed"]))
        #expect(session.undo.undoDepth == depth + 1)
        let spin = try #require(result.components.first { $0.component == Spin.componentName })
        #expect(spin.replicated && spin.fields == ["speed"] && spin.availableFields.contains("axis") && spin.onEntity)
        let transform = try #require(result.components.first { $0.component == Transform.componentName })
        #expect(transform.replicated && transform.fields == nil && transform.availableFields.isEmpty, "Transform always goes whole")
        #expect(world.get(Replicated.self, for: spinner) == Replicated(components: [Transform.componentName, Spin.componentName],
                                                                          fields: [Spin.componentName: ["speed"]]))
        #expect(throws: (any Error).self) {
            try session.commands.run(NetReplicateCommand.self, .init(entity: id, component: Spin.componentName, fields: ["nope"]))
        }
        #expect(throws: (any Error).self) {
            try session.commands.run(NetReplicateCommand.self, .init(entity: id, component: Transform.componentName, fields: ["position"]))
        }

        // Saved as the Replicated component's `components` and `fields`, and read back the same.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("NetDebug4B-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("NetDebug4B.scene")
        try session.document.save(to: url)
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.contains("\"fields\"") && text.contains("\"speed\""), "\(text)")
        let loaded = EditorDocument()
        try loaded.open(url)
        var reloaded: [Replicated] = []
        loaded.world.query(Replicated.self) { _, replicated in reloaded.append(replicated) }
        #expect(reloaded.map(\.fields) == [[Spin.componentName: ["speed"]]])

        // Undo puts it back; whole again; off; the entity's Replicated removed.
        #expect(session.performUndo())
        #expect(world.get(Replicated.self, for: spinner) == nil)
        #expect(session.performRedo())
        result = try session.commands.run(NetReplicateCommand.self, .init(entity: id, component: Spin.componentName))
        #expect(result.components.first { $0.component == Spin.componentName }?.fields == nil)
        result = try session.commands.run(NetReplicateCommand.self, .init(entity: id, component: Spin.componentName, replicated: false))
        #expect(world.get(Replicated.self, for: spinner)?.components == [Transform.componentName])
        result = try session.commands.run(NetReplicateCommand.self, .init(entity: id, replicated: false))
        #expect(!result.replicated && world.get(Replicated.self, for: spinner) == nil)

        // Network play sends only the marked field: a client keeps its own axis.
        try session.commands.run(NetReplicateCommand.self, .init(entity: id, component: Spin.componentName, fields: ["speed"]))
        try session.commands.run(NetStartCommand.self, .init(clients: 1))
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        let client = session.netPlay!.clients[0]
        let copy = try #require(client.world.entity(for: id))
        client.world.add(Spin(axis: Vec3(1, 0, 0), speed: 2), to: copy)
        var server = world.get(Spin.self, for: spinner)!
        server.speed = 7
        server.axis = Vec3(0, 0, 1)
        world.add(server, to: spinner)
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        #expect(client.world.get(Spin.self, for: copy)?.speed == 7 && client.world.get(Spin.self, for: copy)?.axis == Vec3(1, 0, 0))
        try session.commands.run(PlayStopCommand.self)
    }

    @Test func inspectorReplicationSectionAndNetworkPanel() throws {
        let app = EditorApp(options: EditorOptions(deterministic: true))
        app.setupWithoutWindow(size: Vec2(1600, 1000), scale: 1)
        let session = app.session
        let world = session.world
        let spinner = world.spawn(Transform(), MeshRenderer(mesh: .cube), Name("Spinner"), Spin(axis: Vec3(0, 1, 0), speed: 2))
        let id = world.id(of: spinner)!
        session.selection.select(id)
        app.syncPanels()
        let section = app.inspector.replicationSection
        #expect(!section.view.isHidden && !section.toggle.isOn)

        // The toggle adds the Replicated component; a component's box sends it; Fields picks fields.
        section.toggle.onChange?(true)
        app.syncPanels()
        #expect(world.get(Replicated.self, for: spinner)?.components == [Transform.componentName])
        let spinBox = try #require(section.view.descendant(named: "replicate.\(Spin.componentName)") as? Checkbox)
        #expect(!spinBox.isOn)
        spinBox.onChange?(true)
        app.syncPanels()
        #expect(world.get(Replicated.self, for: spinner)?.replicates(Spin.componentName) == true)
        let fieldsButton = try #require(section.view.descendant(named: "replicateFields.\(Spin.componentName)") as? Button)
        fieldsButton.activate()
        app.syncPanels()
        let axisBox = try #require(section.view.descendant(named: "replicateField.\(Spin.componentName).axis") as? Checkbox)
        #expect(axisBox.isOn, "whole: every field on")
        axisBox.onChange?(false)
        app.syncPanels()
        let fields = world.get(Replicated.self, for: spinner)?.fields(of: Spin.componentName)
        #expect(fields != nil && fields?.contains("axis") == false && fields?.contains("speed") == true, "\(String(describing: fields))")
        #expect((section.view.descendant(named: "replicateNote.\(Spin.componentName)") as? Label)?.text.contains("fields") == true)
        let all = try #require(section.view.descendant(named: "replicateAll.\(Spin.componentName)") as? Checkbox)
        #expect(!all.isOn)
        all.onChange?(true)
        app.syncPanels()
        #expect(world.get(Replicated.self, for: spinner)?.fields.isEmpty == true)
        section.toggle.onChange?(false)
        app.syncPanels()
        #expect(world.get(Replicated.self, for: spinner) == nil)

        // The Network panel: idle, then the tables during network play, then a desync comparison.
        let panel = app.networkPanel!
        panel.refresh(time: 0, force: true)
        #expect(panel.view.descendant(named: "networkIdle")?.parent?.isHidden == false)
        #expect(EditorLayout.panelIDs.contains(EditorLayout.network))
        panel.startButton.activate()
        #expect(session.netPlay?.clients.count == 2)
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))
        panel.refresh(time: 1, force: true)
        #expect(panel.clientsTable.rowCount == 3 && panel.clientsTable.cells(1).first == "Client 1", "\(panel.clientsTable.cells(1))")
        #expect(panel.componentsTable.rowCount > 1 && panel.entitiesTable.rowCount > 1)
        #expect(panel.componentsTable.cells(0).first == "Component")
        panel.recordButton.activate()
        #expect(session.netPlay?.desync?.recording == true)
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        panel.compareButton.activate()
        panel.refresh(time: 2, force: true)
        #expect(panel.lastDesync?.report.inSync == true)
        #expect((panel.view.descendant(named: "networkDesync") as? Label)?.text.contains("In sync") == true)
        try session.commands.run(PlayStopCommand.self)
        _ = id
    }
}
