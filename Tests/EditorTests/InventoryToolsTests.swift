import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// The item.* / inventory.* tools as an agent uses them: an item table from item.newTable, an
// entity given items, equip / move / split / sort / drop / destroy, stats from equipment,
// refusals, warnings and undo.

@MainActor
@Suite(.serialized) struct InventoryToolsTests {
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

    private func inventory(_ result: [String: Any]) -> [String: Any] { result["inventory"] as? [String: Any] ?? result }
    private func counts(_ result: [String: Any]) -> [String: Int] { inventory(result)["counts"] as? [String: Int] ?? [:] }
    private func equipment(_ result: [String: Any]) -> [String: String] {
        let slots = inventory(result)["equipment"] as? [[String: Any]] ?? []
        return Dictionary(uniqueKeysWithValues: slots.map { ($0["location"] as! String, $0["item"] as! String) })
    }

    @Test func giveEquipMoveDropAndUndo() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("InventoryToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        let table = try call(session, "item.newTable", ["folder": "Data"])
        #expect(table["path"] as? String == "Data/Items.table")
        #expect((table["warnings"] as? [String])?.isEmpty == true, "\(table["warnings"] ?? "")")
        #expect((table["rows"] as? [String])?.contains("copperSword") == true)

        let world = session.world
        let hero = world.spawn(Name("Hero"), Transform(),
                               Attributes(stats: [StatDefinition(name: "strength", base: 10), StatDefinition(name: "attackPower", base: 0),
                                                  StatDefinition(name: "armor", base: 0), StatDefinition(name: "stamina", base: 0)]))
        world.ensureID(of: hero)
        let id = try #require(world.id(of: hero)).description

        // No inventory: the tool says how to get one; `table` makes one.
        #expect(throws: (any Error).self) { try call(session, "inventory.get", ["entity": id]) }
        var result = try call(session, "inventory.give", ["entity": id, "table": "Data/Items.table",
                                                          "items": [["item": "copperSword"], ["item": "linenCloth", "count": 30], ["item": "smallBag"]]])
        #expect(result["ok"] as? Bool == true)
        #expect(counts(result) == ["copperSword": 1, "linenCloth": 30, "smallBag": 1])
        #expect((inventory(result)["warnings"] as? [String])?.isEmpty == true, "\(inventory(result)["warnings"] ?? "")")
        let refused = try call(session, "inventory.give", ["entity": id, "items": [["item": "noSuchThing"]]])
        #expect(refused["ok"] as? Bool == false && refused["failure"] as? String == "unknownItem")

        // Equip the sword (0:0): stats come from the table's `stats` text.
        result = try call(session, "inventory.equip", ["entity": id, "from": "0:0"])
        #expect(result["ok"] as? Bool == true && equipment(result)["mainHand"] == "copperSword")
        let modifiers = inventory(result)["modifiers"] as? [[String: Any]] ?? []
        #expect(modifiers.map { $0["stat"] as? String } == ["strength", "attackPower"])
        #expect((modifiers.first?["source"] as? String)?.hasPrefix("item:") == true)
        // The robe is for mages and priests.
        try call(session, "inventory.give", ["entity": id, "items": [["item": "apprenticeRobe"]]])
        let robe = try call(session, "inventory.get", ["entity": id])
        let robeLocation = try #require((robe["items"] as? [[String: Any]])?.first { $0["item"] as? String == "apprenticeRobe" }?["location"] as? String)
        let noClass = try call(session, "inventory.equip", ["entity": id, "from": robeLocation])
        #expect(noClass["ok"] as? Bool == false && noClass["failure"] as? String == "requirementsNotMet")

        // Bags, splits and sort.
        let bagLocation = try #require((robe["items"] as? [[String: Any]])?.first { $0["item"] as? String == "smallBag" }?["location"] as? String)
        result = try call(session, "inventory.equip", ["entity": id, "from": bagLocation])
        #expect(equipment(result)["bag1"] == "smallBag" && (inventory(result)["containerSizes"] as? [Int]) == [16, 6, 0, 0, 0])
        result = try call(session, "inventory.move", ["entity": id, "from": "0:1", "to": "1:0", "count": 5])
        #expect(result["ok"] as? Bool == true && counts(result)["linenCloth"] == 30)
        result = try call(session, "inventory.move", ["entity": id, "sort": true])
        #expect(result["ok"] as? Bool == true)
        #expect(try call(session, "inventory.move", ["entity": id, "from": "0:0", "to": "head"])["failure"] as? String == "cannotEquipThere")

        // Destroy part of a stack; drop the robe (a Loot entity appears).
        let cloth = try #require((inventory(result)["items"] as? [[String: Any]])?.first { $0["item"] as? String == "linenCloth" }?["location"] as? String)
        result = try call(session, "inventory.remove", ["entity": id, "at": cloth, "count": 4])
        #expect(result["removed"] as? Int == 4 && counts(result)["linenCloth"] == 26)
        let robeNow = try #require((inventory(result)["items"] as? [[String: Any]])?.first { $0["item"] as? String == "apprenticeRobe" }?["location"] as? String)
        result = try call(session, "inventory.remove", ["entity": id, "at": robeNow, "mode": "drop"])
        #expect(result["ok"] as? Bool == true && counts(result)["apprenticeRobe"] == nil)
        var loot = 0
        world.query(Loot.self) { _, l in loot += l.items.count }
        #expect(loot == 1)

        // Unequip, then undo it: every change was an undo step on the Inventory.
        result = try call(session, "inventory.equip", ["entity": id, "unequip": "mainHand"])
        #expect(equipment(result)["mainHand"] == nil)
        try call(session, "edit.undo")
        #expect(equipment(try call(session, "inventory.get", ["entity": id]))["mainHand"] == "copperSword")
    }
}
