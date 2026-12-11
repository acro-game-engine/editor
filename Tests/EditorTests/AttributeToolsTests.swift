import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// The attributes.* tools as an agent uses them: a stat table from attributes.newTable, an entity
// pointing at it, equip / buff / unequip through modifiers, pool spending, warnings and undo.

@MainActor
@Suite(.serialized) struct AttributeToolsTests {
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

    private func value(_ result: [String: Any], _ stat: String) -> Double? {
        (result["values"] as? [String: Any])?[stat] as? Double
    }

    private func near(_ x: Double?, _ expected: Double) -> Bool { x.map { abs($0 - expected) < 1e-3 } ?? false }

    @Test func equipBuffUnequipSpendAndUndo() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("AttributeToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        let table = try call(session, "attributes.newTable", ["folder": "Data"])
        #expect(table["path"] as? String == "Data/Stats.table")
        #expect((table["warnings"] as? [String])?.isEmpty == true, "\(table["warnings"] ?? "")")

        let world = session.world
        let hero = world.spawn(Name("Hero"), Health(max: 100),
                               Attributes(table: "Data/Stats.table", pools: [ResourcePool(name: "mana", maxStat: "maxMana")],
                                          healthMaxStat: "maxHealth"))
        world.ensureID(of: hero)
        let id = try #require(world.id(of: hero)).description

        var result = try call(session, "attributes.get", ["entity": id, "stats": ["attackPower"]])
        #expect(near(value(result, "attackPower"), 30))
        #expect(value(result, "maxHealth") == 155, "50 + stamina 10 × 10 + level 1 × 5")
        #expect(result["healthMax"] as? Double == 155)
        #expect(((result["breakdowns"] as? [[String: Any]])?.first?["lines"] as? [String])?.last == "= 30")

        // Equip (an item's modifiers) and buff (an aura's).
        result = try call(session, "attributes.addModifier", ["entity": id, "modifiers": [
            ["stat": "strength", "value": 10, "source": "item:sword", "label": "Sword"],
            ["stat": "intellect", "value": 5, "source": "item:sword"],
        ]])
        #expect(near(value(result, "attackPower"), 50))
        result = try call(session, "attributes.addModifier", ["entity": id, "modifiers": [
            ["stat": "attackPower", "kind": "percent", "value": 20, "source": "aura:battleShout"],
        ]])
        #expect(near(value(result, "attackPower"), 60))
        #expect(result["sources"] as? [String] == ["item:sword", "aura:battleShout"])
        let lines = ((result["breakdowns"] as? [[String: Any]])?.first?["lines"] as? [String]) ?? []
        #expect(lines.contains("+20% aura:battleShout"), "\(lines)")

        // Unequip.
        let removed = try call(session, "attributes.removeModifiers", ["entity": id, "source": "item:sword"])
        #expect(removed["removed"] as? Int == 2)
        #expect(near(value(removed["attributes"] as? [String: Any] ?? [:], "attackPower"), 36))

        // Pools: not enough fails cleanly, enough spends.
        let tooMuch = try call(session, "attributes.spend", ["entity": id, "pool": "mana", "amount": 1000])
        #expect(tooMuch["ok"] as? Bool == false)
        let spent = try call(session, "attributes.spend", ["entity": id, "pool": "mana", "amount": 50])
        #expect(spent["ok"] as? Bool == true)
        #expect((spent["pool"] as? [String: Any])?["current"] as? Double == 100)

        // Base values; warnings for a modifier on a stat that doesn't exist.
        result = try call(session, "attributes.set", ["entity": id, "base": ["strength": 20]])
        #expect(near(value(result, "attackPower"), 60))
        result = try call(session, "attributes.addModifier", ["entity": id, "modifiers": [["stat": "strenght", "value": 1, "source": "typo"]]])
        #expect((result["warnings"] as? [String])?.contains { $0.contains("'strenght'") } == true)

        // Every change was an undo step.
        try call(session, "edit.undo")
        try call(session, "edit.undo")
        result = try call(session, "attributes.get", ["entity": id])
        #expect(result["base"] as? [String: Double] == [:])
        #expect(world.get(Attributes.self, for: hero)?.pool("mana")?.current == 100)

        // An entity without Attributes is an error that says what to do.
        let rock = world.spawn(Name("Rock"))
        world.ensureID(of: rock)
        #expect(throws: (any Error).self) { try call(session, "attributes.get", ["entity": world.id(of: rock)!.description]) }
    }
}
