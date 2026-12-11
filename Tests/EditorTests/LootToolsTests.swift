import Foundation
import Testing
@testable import EditorCore
@testable import EditorGameplay
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// The loot.* / vendor.* tools as an agent uses them: starter tables, examples, edits by entry
// path, warnings, a drop-rate preview, undo, then in play mode a group roll and vendor trades.

@MainActor
@Suite(.serialized) struct LootToolsTests {
    private func project() throws -> (EditorSession, URL) {
        EditorComponentCatalog.registerBuiltins()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("LootToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    @discardableResult
    private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
        let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    @Test func lootFilesExamplesEditsPreviewAndUndo() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "item.newTable", ["folder": "Data"])
        let examples = try call(session, "loot.examples")
        #expect((examples["examples"] as? [[String: Any]])?.map { $0["name"] as? String } == ["Wolf", "Common Drops", "Ogre Boss", "Class Loot"])
        for name in ["Wolf", "Common Drops", "Ogre Boss", "Class Loot"] {
            let made = try call(session, "loot.new", ["folder": "Loot", "example": name])
            #expect((made["warnings"] as? [String])?.isEmpty == true, "\(name): \(made["warnings"] ?? "")")
        }
        var boss = try call(session, "loot.get", ["path": "Loot/Ogre Boss.loot"])
        #expect((boss["outline"] as? [String])?.first == "money 150-300")
        #expect((boss["outline"] as? [String])?.contains("  0: greatAxe · weight 2") == true, "\(boss["outline"] ?? "")")

        // Edit by entry path: a weight inside the group, remove the pack, add an item to the group.
        boss = try call(session, "loot.edit", ["path": "Loot/Ogre Boss.loot", "fields": ["rolls": 2],
                                               "updateEntries": ["0.1": ["weight": 5]], "removeEntries": ["3"],
                                               "addEntries": [["item": "leatherCap", "weight": 1]], "addTo": "0"])
        let table = try #require(session.assets?.lootTable(path: "Loot/Ogre Boss.loot"))
        #expect(table.rolls == 2 && table.entries.count == 3 && table.entries[0].entries.map(\.weight) == [2, 5, 2, 1])
        #expect(table.entries[0].entries.last?.item == "leatherCap")
        // A typo'd item and a missing table are warned about.
        boss = try call(session, "loot.edit", ["path": "Loot/Ogre Boss.loot", "addEntries": [["item": "copperSwrod"], ["table": "Loot/Nope.loot"]]])
        let warnings = boss["warnings"] as? [String] ?? []
        #expect(warnings.contains { $0.contains("no item 'copperSwrod'") } && warnings.contains { $0.contains("isn't in the project") }, "\(warnings)")
        try call(session, "edit.undo")
        #expect(session.assets?.lootTable(path: "Loot/Ogre Boss.loot")?.entries.count == 3, "undo restores the file")

        // Preview: rates follow the chances, conditions follow the looter.
        let wolf = try call(session, "loot.preview", ["path": "Loot/Wolf.loot", "rolls": 20000, "seed": 4])
        let items = (wolf["preview"] as? [String: Any])?["items"] as? [[String: Any]] ?? []
        let pelt = try #require(items.first { $0["item"] as? String == "wolfPelt" })
        #expect(abs((pelt["rate"] as? Double ?? 0) - 0.7) < 0.015)
        #expect(abs(((wolf["preview"] as? [String: Any])?["moneyRate"] as? Double ?? 0) - 0.6) < 0.015)
        #expect((wolf["lines"] as? [String])?.first?.hasPrefix("wolfPelt 7") == true)
        let mage = try call(session, "loot.preview", ["path": "Loot/Class Loot.loot", "rolls": 2000, "class": "mage", "level": 30])
        let mageItems = ((mage["preview"] as? [String: Any])?["items"] as? [[String: Any]] ?? []).compactMap { $0["item"] as? String }
        #expect(Set(mageItems) == ["apprenticeRobe"], "\(mageItems)")
        let personal = try call(session, "loot.preview", ["path": "Loot/Ogre Boss.loot", "rolls": 200, "pass": "personal", "quests": ["ogreTusks"]])
        let personalItems = ((personal["preview"] as? [String: Any])?["items"] as? [[String: Any]] ?? []).compactMap { $0["item"] as? String }
        #expect(personalItems == ["wolfPelt"], "only the per-player quest entry")

        // Vendor files.
        let smith = try call(session, "vendor.new", ["folder": "Vendors", "example": "Blacksmith"])
        #expect((smith["warnings"] as? [String])?.isEmpty == true, "\(smith["warnings"] ?? "")")
        let edited = try call(session, "vendor.edit", ["path": "Vendors/Blacksmith.vendor", "updateItems": ["0": ["price": 150, "stock": 2]],
                                                      "addItems": [["item": "healingPotion", "price": 20, "count": 5]], "fields": ["buyback": 4]])
        #expect((edited["offers"] as? [String])?.first == "copperSword for 150 (stock 2)")
        #expect(session.assets?.vendorDefinition(path: "Vendors/Blacksmith.vendor")?.items.count == 5)

        // The Inspector shows a loot table's summary, outline and preview button.
        let id = try #require(session.assets?.id(forPath: "Loot/Wolf.loot"))
        let widgets = try #require(lootInspectorWidgets(session: session, asset: id, note: { Label($0) }))
        #expect(widgets.count >= 3)
    }

    @Test func playModeGroupRollsAndVendorTrades() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "item.newTable", ["folder": "Data"])
        try call(session, "loot.new", ["folder": "Loot", "name": "Boss", "table": ["itemTable": "Data/Items.table", "entries": [["item": "greatAxe"]]]])
        try call(session, "vendor.new", ["folder": "Vendors", "example": "Blacksmith"])
        let world = session.world
        func player(_ owner: String, _ x: Float) -> String {
            let e = world.spawn(Transform(position: Vec3(x, 0, 0)), Name(owner), Health(max: 100, team: "players"),
                                Inventory(owner: owner, table: "Data/Items.table", money: 500))
            return world.ensureID(of: e)!.description
        }
        let a = player("a", 0), b = player("b", 1)
        let boss = world.spawn(Transform(position: Vec3(0, 0, 2)), Name("Boss"), Health(max: 10, team: "mobs"), LootDropper(table: "Loot/Boss.loot"))
        let smith = world.spawn(Transform(position: Vec3(2, 0, 0)), Name("Smith"), Vendor(file: "Vendors/Blacksmith.vendor"))
        let bossID = world.ensureID(of: boss)!.description, smithID = world.ensureID(of: smith)!.description
        #expect(!session.commands.isAvailable("loot.group"), "play mode only")
        session.play()
        defer { session.stop() }
        let live = session.world
        try call(session, "loot.group", ["id": "party", "members": ["a", "b"], "mode": "needBeforeGreed", "threshold": "uncommon", "rollTimeout": 5])
        let liveBoss = try #require(live.entity(for: EntityID(bossID)!))
        live.applyDamage(100, to: liveBoss, from: live.entity(for: EntityID(a)!))
        for _ in 0..<3 { session.tick(dt: 1.0 / 60) }
        var state = try call(session, "loot.state", ["entity": bossID])
        let rolls = state["rolls"] as? [[String: Any]] ?? []
        #expect(rolls.count == 1 && rolls.first?["item"] as? String == "greatAxe", "\(state)")
        let roll = try #require(rolls.first?["id"] as? Int)
        try call(session, "loot.state", ["roll": roll, "choice": "greed", "by": a])
        state = try call(session, "loot.state", ["roll": roll, "choice": "pass", "by": b, "entity": bossID])
        #expect((state["rolls"] as? [[String: Any]])?.isEmpty == true)
        #expect((state["events"] as? [String])?.last?.hasPrefix("won greatAxe a greed") == true, "\(state["events"] ?? "")")
        #expect(live.get(Inventory.self, for: live.entity(for: EntityID(a)!)!)?.count(of: "greatAxe") == 1)

        var trade = try call(session, "vendor.trade", ["vendor": smithID, "entity": b, "op": "buy", "index": 0])
        #expect(trade["ok"] as? Bool == true && trade["money"] as? Int == -120 && trade["balance"] as? Int == 380, "\(trade)")
        trade = try call(session, "vendor.trade", ["vendor": smithID, "entity": b, "op": "sell", "at": "0:0"])
        #expect(trade["ok"] as? Bool == true && (trade["buyback"] as? [[String: Any]])?.count == 1, "\(trade)")
        trade = try call(session, "vendor.trade", ["vendor": smithID, "entity": b, "op": "buy", "index": 3])
        #expect(trade["failure"] as? String == "notEnoughMoney", "the ring also costs 10 wolf pelts")
        #expect(trade["repairCost"] as? Int == 0)
    }
}
