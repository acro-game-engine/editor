import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// The spawner.*, mob.get and encounter.get tools as an agent playtest uses them: make a wolf
// prefab, place a spawner for a pack of three, preview it, play, walk a player into the pack,
// read a mob's state, run away until the pack leashes, and see it reset.

@MainActor
@Suite(.serialized) struct MobToolsTests {
    private func makeSession() -> EditorSession {
        EditorComponentCatalog.registerBuiltins()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        return session
    }

    @discardableResult
    private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
        let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    @Test func spawnAPackPullItLeashItAndPreviewTheSpawner() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MobToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        // A wolf prefab (a unit with MobBehavior; the spawner adds Threat, Target and the MMO Mob tree).
        let world = session.world
        let wolf = world.spawn(Transform(position: Vec3(0, 0, -200)), Name("Wolf"), Health(max: 400, team: "wolves"), MobBehavior(aggroRadius: 10))
        let wolfID = try #require(world.ensureID(of: wolf)).description
        let prefab = try call(session, "prefab.create", ["entity": wolfID, "folder": "Mobs"])
        let prefabPath = try #require(prefab["path"] as? String)

        let placed = try call(session, "spawner.new", ["name": "Wolf Den", "position": [0, 0, 0],
                                                       "settings": ["prefab": prefabPath, "count": 3, "points": [[-6, 0, 0], [0, 0, 0], [6, 0, 0]],
                                                                    "respawnTime": 60, "group": "den",
                                                                    "dynamicRespawn": ["radius": 40, "perPlayer": 0.2]]])
        let spawnerID = try #require(placed["entity"] as? String)
        #expect((placed["warnings"] as? [String])?.isEmpty == true, "\(placed["warnings"] ?? "")")
        #expect((placed["spots"] as? [[Double]])?.count == 3)

        let set = try call(session, "spawner.set", ["entity": spawnerID, "settings": ["respawnTime": 30]])
        #expect((set["settings"] as? [String: Any])?["respawnTime"] as? Double == 30)
        #expect(((set["settings"] as? [String: Any])?["group"] as? String) == "den", "other keys stay")
        #expect(throws: (any Error).self) { try call(session, "spawner.set", ["entity": spawnerID, "settings": ["cuont": 4]]) }

        let preview = try call(session, "spawner.preview", ["entity": spawnerID, "players": 4])
        let times = (preview["respawnTimes"] as? [[String: Any]])?.compactMap { $0["seconds"] as? Double } ?? []
        #expect(times.count == 5 && abs(times[0] - 30) < 0.01 && abs(times[3] - 18) < 0.01, "1 - 0.2 × (3 - 1) = 0.6: \(times)")
        #expect(preview["killsPerHour"] as? Double == 360)

        session.play()
        defer { session.stop() }
        for _ in 0..<3 { session.tick(dt: 1.0 / 30) }
        let live = try call(session, "spawner.get", ["entity": spawnerID])
        #expect(live["alive"] as? Int == 3, "\(live)")
        let mobIDs = (live["slots"] as? [[String: Any]])?.compactMap { $0["entity"] as? String } ?? []
        #expect(mobIDs.count == 3)

        // A player walks up to the middle wolf: the whole den pulls.
        let playWorld = session.world
        let hero = playWorld.spawn(Transform(position: Vec3(0, 0, 9)), Name("Hero"), Health(max: 100_000, team: "players"))
        let heroID = try #require(playWorld.ensureID(of: hero)).description
        let before = try call(session, "mob.get", ["entity": mobIDs[1], "unit": heroID])
        #expect(before["mode"] as? String == "idle")
        #expect(before["aggroRadius"] as? Double == 10 && before["wouldPull"] as? Bool == true && before["unitReaction"] as? String == "hostile")
        for _ in 0..<3 { session.tick(dt: 1.0 / 30) }
        for id in mobIDs {
            let mob = try call(session, "mob.get", ["entity": id])
            #expect(mob["mode"] as? String == "fighting", "\(id): \(mob["mode"] ?? "nil")")
        }

        // Run away until they leash, then they reset at home.
        var z: Float = 9
        for _ in 0..<(45 * 30) {
            z = min(z + 3.5 / 30, 110)
            playWorld.setWorldPosition(hero, Vec3(0, 0, z))
            session.tick(dt: 1.0 / 30)
        }
        for id in mobIDs {
            let mob = try call(session, "mob.get", ["entity": id])
            #expect(mob["mode"] as? String == "idle")
            #expect((mob["distanceFromHome"] as? Double ?? 99) < 1.01)
            let events = mob["events"] as? [String] ?? []
            #expect(events.contains("evade (leash)") && events.contains("reset"), "\(events)")
        }
        let after = try call(session, "spawner.get", ["entity": spawnerID])
        #expect(after["alive"] as? Int == 3)
    }

    /// A recorded agent playtest: the hero's visual script hits the boss when "attack" is pressed;
    /// the encounter starts (the gate closes), and the area's script hears the phase events
    /// ("On Mob Event", kind encounterPhase) and keeps the last threshold passed. Saved and replayed.
    @Test func agentPlaytestStartsABossEncounterAndAScriptHearsItsPhases() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MobToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let world = session.world
        world.spawn(Transform(position: Vec3(0, 0, -20)), Name("Gate"), Door(open: true))
        let boss = world.spawn(Transform(position: Vec3(0, 0, 10)), Name("Hogger"), Health(max: 1000, team: "gnolls"),
                               MobBehavior(aggressive: false, leashDistance: 0, leashTime: 0))
        let hero = world.spawn(Transform(position: Vec3(0, 0, 5)), Name("Hero"), Health(max: 1000, team: "players"))
        let lair = world.spawn(Transform(), Name("Lair"), EncounterArea(boss: EntityRef(world.ensureID(of: boss)), radius: 25, doors: ["Gate"],
                                                                          phases: [75, 50]))
        let heroID = try #require(world.ensureID(of: hero)).description, lairID = try #require(world.ensureID(of: lair)).description

        try call(session, "vscript.new", ["folder": "Scripts", "name": "Hero"])
        try call(session, "vscript.set", ["path": "Scripts/Hero.vscript", "graph": [
            "actions": ["attack": ["key.f"]],
            "nodes": [["id": "press", "type": "event.actionPressed", "config": ["action": "attack"]],
                      ["id": "boss", "type": "world.findByName", "inputs": ["name": "Hogger"]],
                      ["id": "me", "type": "world.self"],
                      ["id": "hit", "type": "combat.applyDamage", "inputs": ["amount": 600, "knockback": 0]]],
            "links": [["press.out", "hit.in"], ["boss.entity", "hit.entity"], ["me.entity", "hit.attacker"]],
        ] as [String: Any]])
        try call(session, "vscript.attach", ["path": "Scripts/Hero.vscript", "entity": heroID])
        try call(session, "vscript.new", ["folder": "Scripts", "name": "Lair"])
        try call(session, "vscript.set", ["path": "Scripts/Lair.vscript", "graph": [
            "variables": [["name": "phase", "type": "float", "default": 100]],
            "nodes": [["id": "phase", "type": "event.mobEvent", "config": ["kind": "encounterPhase"]],
                      ["id": "keep", "type": "var.set", "config": ["variable": "phase"]]],
            "links": [["phase.out", "keep.in"], ["phase.value", "keep.value"]],
        ] as [String: Any]])
        try call(session, "vscript.attach", ["path": "Scripts/Lair.vscript", "entity": lairID])
        try call(session, "scene.saveAs", ["path": "Scenes/Lair.scene"])

        try call(session, "playtest.start", ["name": "hogger"])
        try call(session, "play.step", ["frames": 1])
        try call(session, "input.action", ["action": "attack"])
        try call(session, "play.step", ["frames": 10])
        let gate = try call(session, "playtest.assert", ["label": "Gate closed", "entity": "Gate", "component": "Door", "field": "open", "equals": false])
        #expect(gate["passed"] as? Bool == true, "\(gate)")
        let health = try call(session, "playtest.assert", ["label": "Hogger hit", "entity": "Hogger", "component": "Health", "field": "current",
                                                           "equals": 400])
        #expect(health["passed"] as? Bool == true, "\(health)")
        let phase = try call(session, "playtest.assert", ["label": "Phase 50", "entity": "Lair", "variable": "phase", "equals": 50])
        #expect(phase["passed"] as? Bool == true, "\(phase)")
        let encounter = try call(session, "encounter.get", ["entity": lairID])
        #expect(encounter["phase"] as? String == "active" && encounter["players"] as? [String] == ["Hero"], "\(encounter)")
        try call(session, "playtest.save", ["path": "Playtests/Hogger"])
        try call(session, "playtest.stop")
        let replay = try call(session, "playtest.run", ["path": "Playtests/Hogger.playtest.json"])
        #expect(replay["passedCount"] as? Int == 3 && replay["failedCount"] as? Int == 0, "\(replay)")
    }

    @Test func encounterGetWarnsAboutMissingDoorsAndBoss() throws {
        let session = makeSession()
        let world = session.world
        let area = world.spawn(Transform(), Name("Lair"), EncounterArea(doors: ["Portcullis"]))
        let id = try #require(world.ensureID(of: area)).description
        let result = try call(session, "encounter.get", ["entity": id])
        let warnings = result["warnings"] as? [String] ?? []
        #expect(warnings.contains { $0.contains("no boss") })
        #expect(warnings.contains { $0.contains("Portcullis") })
    }
}
