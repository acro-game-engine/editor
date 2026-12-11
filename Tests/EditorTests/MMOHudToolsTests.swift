import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuilders2D
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineText
@testable import EngineUI
@testable import EngineViewport
@testable import EngineKit
@testable import EngineGameUI

// The MMO HUD kit in the UI Builder (ACRO_NEEDS 27): its palette, icons and forms, and agents
// making and binding the HUD over MCP (uiLayout.*).

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
@Suite struct MMOHudToolsTests {
    @Test func everyWidgetTypeHasItsOwnIcon() {
        var names: [String] = []
        for type in UIBuildWidgetType.allCases {
            let icon = UIBuilderWorkspace.icon(for: type)
            #expect(icon.name != EditorIcons.fallbackComponent, "\(type)")
            #expect(VectorIcon.named(icon.name) != nil || EditorIcons.editorIcon(icon.name) != nil, "\(type): \(icon.name)")
            if type.isHUD { names.append(icon.name) }
            #expect(!UIBuilderWorkspace.title(of: type).isEmpty)
        }
        #expect(Set(names).count == names.count, "the HUD widgets' icons differ")
        for type in UIBuildWidgetType.hudTypes {
            let widget = UIBuilderWorkspace.newWidget(type)
            #expect(widget.bind == UIBuildHUD.suggestedBind(for: type), "\(type) starts bound")
            #expect(UIBuild(widgets: [{ var w = widget; w.id = "w"; return w }()]).validate().isEmpty, "\(type) starts without warnings")
            #expect(!UIBuilderWorkspace.hudKeys(for: UIBuildHUD.shape(of: type)).isEmpty)
        }
        #expect(UIBuilderWorkspace.parseColumns("icon::34, name:Item, priceText:Price:90>")
                == [UIBuildColumn(key: "icon", width: 34), UIBuildColumn(key: "name", title: "Item"),
                    UIBuildColumn(key: "priceText", title: "Price", width: 90, align: .right)])
        #expect(UIBuilderWorkspace.parseColumns(UIBuilderWorkspace.columnsText(UIBuild.mmoVendor.widget("vendorOffers")!.tableColumns))
                == UIBuild.mmoVendor.widget("vendorOffers")!.tableColumns)
    }

    @Test func agentsMakeBindAndPlaceTheHUD() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MMOHudToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let created = try call(session, "uiLayout.new", ["name": "MMO HUD", "folder": "UI", "preset": "mmoHud"])
        #expect((created["warnings"] as? [String] ?? []).isEmpty, "\(created["warnings"] ?? "")")
        let keys = try #require(created["valueKeys"] as? [String])
        #expect(keys.contains("actionBar1") && keys.contains("target.cast") && keys.contains("nameplates"))
        let events = try #require(created["events"] as? [String])
        #expect(events.contains("action") && events.contains("toggleBags") && events.contains("unit"))
        for window in ["mmoBags", "mmoCharacter", "mmoQuestLog", "mmoVendor", "mmoLoot", "mmoCombatLog", "mmoSpellbook"] {
            let made = try call(session, "uiLayout.new", ["name": window, "folder": "UI", "preset": window])
            #expect((made["warnings"] as? [String] ?? []).isEmpty, "\(window): \(made["warnings"] ?? "")")
        }
        // Add a third action bar and a focus cast bar; a typo in a binding warns.
        let edited = try call(session, "uiLayout.edit", [
            "path": "UI/MMO HUD.ui",
            "addWidgets": [["id": "actionBar3", "type": "actionBar", "anchor": "right", "bind": "actionBar3", "slots": 12, "columns": 1, "cellSize": 36],
                           ["id": "focusCast", "type": "castBar", "bind": "focus.cast", "width": 150],
                           ["id": "oops", "type": "unitFrame", "bind": "targt"]],
        ])
        let warnings = try #require(edited["warnings"] as? [String])
        #expect(warnings == ["oops: binds 'targt', which the gameplay HUD doesn't set and the file has no sample value for"], "\(warnings)")
        let fixed = try call(session, "uiLayout.edit", ["path": "UI/MMO HUD.ui", "bindings": ["oops": "focus"]])
        #expect((fixed["warnings"] as? [String] ?? []).isEmpty)
        // Place it in the scene: the game UI layer makes the gameplay HUD for it.
        let placed = try call(session, "uiLayout.place", ["path": "UI/MMO HUD.ui"])
        #expect((placed["entities"] as? [Any])?.count == 1)
    }

    @Test func theUIBuilderAddsAndEditsHUDWidgets() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MMOHudToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let created = try call(session, "uiLayout.new", ["name": "hud", "preset": "mmoHud"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        let workspace = UIBuilderWorkspace(session: session)
        workspace.open(id)
        workspace.update()
        // The preview draws the HUD widgets from the file's sample values.
        let frame = try #require(workspace.canvas.preview.widget("targetFrame") as? HUDUnitFrame)
        #expect(frame.data?.text("name") == "Ogre Brute")
        workspace.select(nil)
        workspace.update()
        workspace.addWidget(.auraRow)
        workspace.update()
        #expect(workspace.build.widget("auraRow")?.bind == "player.auras")
        workspace.setField("auraRow", "filter", .string("debuffs"))
        workspace.update()
        #expect(workspace.build.widget("auraRow")?.filter == "debuffs")
        #expect(session.assets?.uiBuildIssues(workspace.build).isEmpty == true)
    }
}
