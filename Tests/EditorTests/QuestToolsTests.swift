import Foundation
import Testing
@testable import EditorCore
@testable import EditorGameplay
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineNet

// ACRO_NEEDS 12, "done when": an agent makes a three-step quest chain over MCP (kill wolves →
// collect pelts that drop only for players on the quest, from a .loot table → deliver them to
// an NPC who is phased in only after step 2), and a networked session (an in-process server and
// two clients over a lossy loopback link) plays it to the end through typed quest requests.

@MainActor
@Suite(.serialized) struct QuestToolsTests {
    private func project() throws -> (EditorSession, URL) {
        EditorComponentCatalog.registerBuiltins()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("QuestToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    @discardableResult
    private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
        let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    /// The chain as an agent writes it over MCP.
    private func makeChain(_ session: EditorSession) throws -> [String: Any] {
        try call(session, "item.newTable", ["folder": "Data"])
        let loot = try call(session, "loot.new", ["folder": "Loot", "name": "Wolf", "table": [
            "itemTable": "Data/Items.table", "money": "2-4",
            "entries": [["item": "wolfPelt", "count": "1-2", "quest": "peltsForIlsa"]]]])
        #expect((loot["warnings"] as? [String])?.isEmpty == true, "\(loot["warnings"] ?? "")")
        let first = try call(session, "quest.new", ["folder": "Quests", "quest": [
            "id": "wolfCull", "title": "Wolf Cull", "itemTable": "Data/Items.table", "giver": "Ranger Ilsa", "next": "peltsForIlsa",
            "objectives": [["type": "kill", "target": "Wolf", "count": 3, "text": "Wolves slain"]],
            "rewards": ["xp": 250, "money": 40]]])
        #expect((first["warnings"] as? [String])?.contains("next quest 'peltsForIlsa' isn't in the project") == true, "\(first)")
        try call(session, "quest.new", ["folder": "Quests", "quest": [
            "id": "peltsForIlsa", "title": "Pelts for Ilsa", "itemTable": "Data/Items.table", "giver": "Ranger Ilsa", "prerequisites": ["wolfCull"],
            "next": "brannsDelivery", "objectives": [["type": "collect", "item": "wolfPelt", "count": 4, "keep": true]],
            "rewards": ["xp": 300, "choices": [["item": "copperSword"], ["item": "buckler"]]]]])
        try call(session, "quest.new", ["folder": "Quests", "quest": [
            "id": "brannsDelivery", "title": "Brann's Delivery", "itemTable": "Data/Items.table", "giver": "Ranger Ilsa", "turnIn": "Old Brann",
            "prerequisites": ["peltsForIlsa"], "objectives": [["type": "deliver", "item": "wolfPelt", "count": 4, "target": "Old Brann"]],
            "rewards": ["xp": 400, "money": 120, "items": [["item": "travelersPack"]], "reputation": ["hunters": 250]]]])
        return first
    }

    @Test func agentBuildsAChainOverMCPAndTheToolsCheckIt() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try makeChain(session)
        for id in ["wolfCull", "peltsForIlsa", "brannsDelivery"] {
            let got = try call(session, "quest.get", ["id": id])
            #expect((got["warnings"] as? [String])?.isEmpty == true, "\(id): \(got["warnings"] ?? "")")
        }
        #expect(session.assets?.questIDs == ["brannsDelivery", "peltsForIlsa", "wolfCull"])
        #expect(throws: (any Error).self) { try call(session, "quest.new", ["quest": ["id": "wolfCull", "objectives": [["target": "Bear"]]]]) }

        // Preview: the chain with totals, the quest drop's rate, and the names against the open scene.
        var preview = try call(session, "quest.preview", ["id": "peltsForIlsa"])
        #expect(preview["chain"] as? [String] == ["wolfCull", "*peltsForIlsa", "brannsDelivery"])
        #expect(preview["chainXP"] as? Int == 950 && preview["chainMoney"] as? Int == 160)
        let drop = try #require((preview["drops"] as? [[String: Any]])?.first)
        #expect(drop["table"] as? String == "Loot/Wolf.loot" && abs((drop["perKill"] as? Double ?? 0) - 1.5) < 0.1)
        #expect((preview["warnings"] as? [String])?.contains { $0.contains("giver 'Ranger Ilsa' isn't in the open scene") } == true)
        let world = session.world
        world.spawn(Transform(position: Vec3(0, 0, 3)), Name("Ranger Ilsa"))
        world.spawn(Transform(position: Vec3(3, 0, 0)), Name("Old Brann"), Phase(quest: "peltsForIlsa", state: .turnedIn))
        world.spawn(Transform(), Name("Wolves"), Spawner(SpawnerDefinition(prefab: "Mobs/Wolf.prefab", count: 3)))
        preview = try call(session, "quest.preview", ["id": "brannsDelivery"])
        let refs = preview["references"] as? [[String: Any]] ?? []
        #expect(refs.first { $0["role"] as? String == "turnIn" }?["found"] as? [String] == ["Old Brann (phased: quest peltsForIlsa turnedIn)"])
        #expect((preview["warnings"] as? [String])?.isEmpty == true, "\(preview["warnings"] ?? "")")
        let wolfRefs = try call(session, "quest.preview", ["id": "wolfCull"])["references"] as? [[String: Any]] ?? []
        #expect((wolfRefs.first { $0["name"] as? String == "Wolf" }?["found"] as? [String])?.first?.hasPrefix("spawner Wolves") == true)

        // Edit, undo, examples, open, the Inspector.
        let edited = try call(session, "quest.edit", ["id": "wolfCull", "updateObjectives": ["0": ["count": 5]], "rewards": ["xp": 300],
                                                     "addObjectives": [["type": "reach", "area": "Den"]]])
        #expect((edited["outline"] as? [String])?.prefix(2) == ["0: kill Wolf ×5", "1: reach Den"])
        #expect(session.assets?.quest(id: "wolfCull")?.rewards == QuestRewards(xp: 300, money: 40))
        try call(session, "edit.undo")
        #expect(session.assets?.quest(id: "wolfCull")?.objectives.count == 1)
        let examples = try call(session, "quest.examples")
        #expect((examples["examples"] as? [[String: Any]])?.count == QuestExamples.all.count)
        let made = try call(session, "quest.new", ["folder": "Examples", "example": "Errands"])
        #expect((made["warnings"] as? [String])?.isEmpty == true, "\(made["warnings"] ?? "")")
        let opened = try call(session, "quest.open", ["id": "errands"])
        #expect(opened["path"] as? String == "Examples/Errands.quest")
        let id = try #require(session.assets?.questAsset(id: "wolfCull"))
        #expect(session.inspectedAsset == .asset(try #require(session.assets?.questAsset(id: "errands"))))
        let widgets = try #require(questInspectorWidgets(session: session, asset: id, note: { Label($0) }))
        #expect(widgets.count >= 3)
    }

    @Test func playModeQuestStateActsAsAPlayer() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try makeChain(session)
        let world = session.world
        let hero = world.spawn(Transform(), Name("Hero"), Health(max: 100, team: "players"), Inventory(owner: "hero", table: "Data/Items.table"))
        world.spawn(Transform(position: Vec3(0, 0, 3)), Name("Ranger Ilsa"))
        let heroID = world.ensureID(of: hero)!.description
        #expect(!session.commands.isAvailable("quest.state"), "play mode only")
        session.play()
        defer { session.stop() }
        var state = try call(session, "quest.state", ["entity": heroID, "op": "accept", "quest": "wolfCull"])
        #expect(state["ok"] as? Bool == true, "\(state)")
        #expect((state["log"] as? [[String: Any]])?.first?["objectives"] as? [String] == ["Wolves slain 0/3"])
        #expect((state["statuses"] as? [String: String])?["peltsForIlsa"] == "unavailable")
        state = try call(session, "quest.state", ["entity": heroID, "op": "accept", "quest": "peltsForIlsa"])
        #expect(state["failure"] as? String == "requirementsNotMet")
        state = try call(session, "quest.state", ["entity": heroID, "op": "flag", "name": "metIlsa"])
        #expect(state["flags"] as? [String] == ["metIlsa"])
    }

    // MARK: The networked chain

    @MainActor final class Peer {
        let world = World()
        let client: NetClient
        let messages: NetClientMessages
        let inventory: NetInventoryClient
        let loot: NetLootClient
        let quests: NetQuestClient

        init(endpoint: LoopbackTransport, server: PeerID, salt: UInt64) {
            client = NetClient(world: world, transport: endpoint, server: server, security: .insecureDevelopment, salt: salt)
            messages = NetClientMessages(client: client, protocolVersion: 1)
            inventory = NetInventoryClient(messages: messages, world: world)
            loot = NetLootClient(messages: messages, world: world)
            quests = NetQuestClient(messages: messages, world: world)
        }

        func reply(_ request: UInt32) -> QuestReply? { quests.replies[request] }
    }

    @Test func aNetworkedSessionCompletesTheChainWithPhasing() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try makeChain(session)
        let assets = try #require(session.assets)

        // The server: the project's items, loot tables and quests, the item / loot / quest systems.
        let network = LoopbackNetwork(conditions: LinkConditions(latency: 0.08, jitter: 0.02, loss: 0.05), seed: 12)
        let world = World()
        world.useItemTables(from: { assets })
        world.useLootTables(from: { assets })
        world.useQuests(from: { assets })
        let store = MemoryQuestStore()
        world.quests.store = store
        world.addSystem("items") { $0.updateItems() }
        world.addSystem("loot") { $0.updateLoot() }
        world.addSystem("quests") { $0.updateQuests() }
        let serverEnd = network.makeEndpoint()
        let server = NetServer(world: world, transport: serverEnd, security: .insecureDevelopment, secret: 9)
        let serverMessages = NetServerMessages(server: server, protocolVersion: 1)
        let inventoryServer = NetInventoryServer(messages: serverMessages, world: world, rateLimit: .unlimited)
        let lootServer = NetLootServer(messages: serverMessages, world: world, inventory: inventoryServer, rateLimit: .unlimited)
        let questServer = NetQuestServer(messages: serverMessages, world: world, inventory: inventoryServer, rateLimit: .unlimited)
        func player(_ owner: String, _ x: Float) -> Entity {
            world.spawn(Transform(position: Vec3(x, 0, 0)), Name(owner), Health(max: 100, team: "players"),
                        Attributes(stats: [StatDefinition(name: "level", base: 5)]),
                        Inventory(owner: owner, table: "Data/Items.table", backpackSize: 16, bagSlotCount: 0))
        }
        let hero = player("hero", 0), alt = player("alt", 1)
        let ilsa = world.spawn(Transform(position: Vec3(0, 0, 3)), Name("Ranger Ilsa"))
        let brann = world.spawn(Transform(position: Vec3(3, 0, 0)), Name("Old Brann"), Phase(quest: "peltsForIlsa", state: .turnedIn))
        let ilsaID = try #require(world.ensureID(of: ilsa)), brannID = try #require(world.ensureID(of: brann))

        var peers: [Peer] = []
        var waiting = [hero, alt]
        var time = 0.0
        let dt = 1.0 / 60
        func step() {
            network.now = time
            world.update(dt: dt)
            server.update(time: time)
            for event in serverMessages.update(time: time) {
                if case .connected(let id) = event, !waiting.isEmpty { serverMessages.players[id] = waiting.removeFirst() }
            }
            inventoryServer.update()
            lootServer.update()
            questServer.update()
            for peer in peers {
                peer.client.update(dt: dt)
                _ = peer.messages.update()
                peer.world.update(dt: dt)
            }
            time += dt
        }
        func run(until condition: () -> Bool, max seconds: Double = 5) {
            let start = time
            while !condition(), time - start < seconds { step() }
        }
        for i in 0..<2 {
            peers.append(Peer(endpoint: network.makeEndpoint(), server: serverEnd.id, salt: UInt64(20 + i)))
            run(until: { serverMessages.players.count == i + 1 })
        }
        let (me, other) = (peers[0], peers[1])
        func ask(_ peer: Peer, _ send: () -> UInt32) -> QuestReply? {
            let request = send()
            run(until: { peer.reply(request) != nil })
            return peer.reply(request)
        }

        // Step 1: accept at Ilsa, kill three wolves.
        #expect(ask(me) { me.quests.accept("peltsForIlsa", from: ilsaID) }?.failure == QuestFailure.requirementsNotMet.rawValue)
        #expect(ask(me) { me.quests.accept("wolfCull", from: ilsaID) }?.accepted == true)
        #expect(me.quests.progress(of: "wolfCull")?.status == .active, "the owner's log arrives before the reply")
        #expect(other.quests.record?.log.isEmpty != false, "nobody else is sent it")
        func wolf() -> Entity {
            world.spawn(Transform(position: Vec3(0, 0, -2)), Name("Wolf"), Health(max: 20, team: "wolves"), LootDropper(table: "Loot/Wolf.loot"))
        }
        for _ in 0..<3 {
            world.applyDamage(50, to: wolf(), from: hero)
            step()
        }
        run(until: { me.quests.progress(of: "wolfCull")?.status == .ready })
        #expect(me.quests.progress(of: "wolfCull")?.counts == [3])
        let paid = ask(me) { me.quests.turnIn("wolfCull", at: ilsaID) }
        #expect(paid?.accepted == true && paid?.granted == ["250 xp", "40 money"], "\(String(describing: paid))")

        // Step 2: pelts drop only for the player on the quest; loot them over the network.
        #expect(ask(me) { me.quests.accept("peltsForIlsa", from: ilsaID) }?.accepted == true)
        var kills = 0
        while (me.inventory.inventory?.count(of: "wolfPelt") ?? 0) < 4, kills < 10 {
            let corpse = wolf()
            world.applyDamage(50, to: corpse, from: hero)
            step()
            kills += 1
            let loot = try #require(world.get(Loot.self, for: corpse))
            #expect(loot.personal["alt"] == nil, "alt isn't on the quest")
            let corpseID = try #require(world.ensureID(of: corpse))
            let opened = me.loot.open(corpseID)
            run(until: { me.loot.window?.corpse == corpseID })
            _ = opened
            if let pelt = me.loot.window?.items.first(where: { $0.personal && $0.item.item == "wolfPelt" }) {
                let take = me.inventory.loot(from: corpseID, index: Int(pelt.index))
                var done = false
                me.inventory.onReply = { reply, _ in if reply.request == take { done = true } }
                run(until: { done })
            }
        }
        run(until: { me.quests.progress(of: "peltsForIlsa")?.status == .ready })
        #expect(me.quests.progress(of: "peltsForIlsa")?.status == .ready && kills <= 4, "\(kills) kills")

        // Brann is phased out until step 2 is turned in: the server ignores him for the player.
        #expect(!world.isVisible(brann, toPlayer: hero))
        #expect(ask(me) { me.quests.turnIn("peltsForIlsa", at: ilsaID) }?.failure == QuestFailure.badChoice.rawValue)
        let chosen = ask(me) { me.quests.turnIn("peltsForIlsa", at: ilsaID, choice: 1) }
        #expect(chosen?.accepted == true && chosen?.granted.contains("buckler") == true, "\(String(describing: chosen))")
        #expect(world.isVisible(brann, toPlayer: hero) && !world.isVisible(brann, toPlayer: alt), "phased in for the hero only")
        #expect(ask(other) { other.quests.interact(with: brannID) }?.failure == QuestFailure.notNearNPC.rawValue, "alt can't touch him")

        // Step 3: take it from Ilsa, hand the pelts to Brann.
        #expect(ask(me) { me.quests.accept("brannsDelivery", from: ilsaID) }?.accepted == true)
        #expect(me.quests.progress(of: "brannsDelivery")?.status == .ready, "carrying the kept pelts")
        #expect(ask(me) { me.quests.turnIn("brannsDelivery", at: ilsaID) }?.failure == QuestFailure.notNearNPC.rawValue, "turned in to Brann")
        let last = ask(me) { me.quests.turnIn("brannsDelivery", at: brannID) }
        #expect(last?.accepted == true, "\(String(describing: last))")
        run(until: { me.inventory.inventory?.count(of: "travelersPack") == 1 })

        // Everything on the server, in the client's mirror and in the store.
        let record = world.questRecord("hero")
        #expect(record.log.isEmpty && Set(record.completed.keys) == ["wolfCull", "peltsForIlsa", "brannsDelivery"])
        #expect(me.quests.record == record && store.state.players["hero"] == record)
        #expect(me.world.quests.players["hero"] == record, "the client world mirrors it")
        let bags = try #require(me.inventory.inventory)
        #expect(bags.count(of: "wolfPelt") == (world.get(Inventory.self, for: hero)?.count(of: "wolfPelt") ?? -1))
        #expect(bags.count(of: "buckler") == 1 && bags.count(of: "travelersPack") == 1 && bags.count(of: "copperSword") == 0)
        #expect(world.get(Attributes.self, for: hero)?.base["xp"] == 950 && world.get(Attributes.self, for: hero)?.base["reputation.hunters"] == 250)
        // A replayed request is refused; nothing leaked to the other client.
        me.quests.send(QuestRequest(request: 1, op: .accept, quest: "wolfCull", npc: ilsaID))
        run(until: { questServer.stats.duplicates == 1 })
        #expect(questServer.stats.duplicates == 1 && world.questRecord("hero") == record)
        #expect(other.quests.record?.completed.isEmpty != false && questServer.stats.refused >= 4)
    }
}
