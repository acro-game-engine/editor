import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// The target.*, threat.get, combat.state and factions.* tools as an agent playtest uses them: a
// faction table from factions.newTable, a pack of wolves, tab through it, engage, read the
// threat table and the combat state.

@MainActor
@Suite(.serialized) struct TargetingToolsTests {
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

    @Test func factionTableTabThroughAPackThreatAndCombatState() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("TargetingToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        let table = try call(session, "factions.newTable", ["folder": "Data"])
        #expect(table["path"] as? String == "Data/factions.table")
        #expect((table["warnings"] as? [String])?.isEmpty == true, "\(table["warnings"] ?? "")")

        let world = session.world
        let hunter = world.spawn(Transform(), Name("Hunter"), Health(max: 100, team: "players"), Attributes())
        let guardUnit = world.spawn(Transform(position: Vec3(1, 0, 4)), Name("Guard"), Health(max: 100, team: "guards"))
        var wolves: [Entity] = []
        for (i, z) in [Float(9), 7, 11].enumerated() {
            wolves.append(world.spawn(Transform(position: Vec3(Float(i) - 1, 0, z)), Name("Wolf \(i + 1)"), Health(max: 300, team: "wolves"),
                                      Threat(), Target()))
        }
        func id(_ e: Entity) throws -> String { try #require(world.ensureID(of: e)).description }
        let hunterID = try id(hunter), guardID = try id(guardUnit)
        let wolfIDs = try wolves.map(id)

        let factions = try call(session, "factions.get", ["a": hunterID, "b": guardID])
        #expect(factions["path"] as? String == "Data/factions.table")
        #expect(factions["reaction"] as? String == "friendly")
        #expect(((factions["reactions"] as? [String: Any])?["players"] as? [String: Any])?["wolves"] as? String == "hostile")

        #expect(!session.commands.isAvailable("target.tab"), "play mode only")
        session.play()
        defer { session.stop() }
        let live = session.world
        func liveEntity(_ id: String) -> Entity { live.entity(for: EntityID(id)!)! }
        // Tab three times from behind the hunter: each wolf once, nearest first; never the guard.
        var picked: [String] = []
        for _ in 0..<3 {
            let tab = try call(session, "target.tab", ["entity": hunterID, "eye": [0, 3, -4], "forward": [0, 0, 1]])
            picked.append(tab["selected"] as? String ?? "")
            let candidates = (tab["candidates"] as? [[String: Any]])?.compactMap { $0["entity"] as? String } ?? []
            #expect(candidates.count == 3 && !candidates.contains(guardID), "\(candidates)")
        }
        #expect(picked == [wolfIDs[1], wolfIDs[0], wolfIDs[2]], "\(picked)")

        let set = try call(session, "target.set", ["entity": hunterID, "target": wolfIDs[0]])
        #expect(set["target"] as? String == wolfIDs[0] && set["reaction"] as? String == "hostile")
        #expect(set["lineOfSight"] as? Bool == true && set["inCombat"] as? Bool == false)

        // Engage: hits from game code put the hunter on the wolf's table; the wolf targets it.
        live.applyDamage(40, to: liveEntity(wolfIDs[0]), from: liveEntity(hunterID))
        for _ in 0..<3 { session.tick(dt: 1.0 / 60) }
        let threat = try call(session, "threat.get", ["entity": wolfIDs[0]])
        let own = try #require(threat["table"] as? [String: Any])
        #expect(own["victim"] as? String == hunterID)
        let entries = own["entries"] as? [[String: Any]] ?? []
        #expect(entries.first?["entity"] as? String == hunterID && entries.first?["threat"] as? Double == 40)
        let target = try call(session, "target.get", ["entity": hunterID])
        #expect(target["targetOfTarget"] as? String == hunterID, "the wolf targets the hunter")
        var combat = try call(session, "combat.state", ["entity": hunterID])
        var unit = (combat["units"] as? [[String: Any]])?.first ?? [:]
        #expect(unit["inCombat"] as? Bool == true && unit["reasons"] as? [String] == ["on threat tables"])
        #expect(unit["attributesInCombat"] as? Bool == true)
        #expect(unit["tables"] as? [String] == [wolfIDs[0]])

        // The wolf dies: out of combat at once.
        live.applyDamage(1000, to: liveEntity(wolfIDs[0]), from: liveEntity(hunterID))
        for _ in 0..<3 { session.tick(dt: 1.0 / 60) }
        combat = try call(session, "combat.state", ["entity": hunterID])
        unit = (combat["units"] as? [[String: Any]])?.first ?? [:]
        #expect(unit["inCombat"] as? Bool == false, "\(unit)")
        let everyone = try call(session, "combat.state")
        #expect((everyone["units"] as? [[String: Any]])?.isEmpty == true)
    }
}
