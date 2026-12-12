import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuilders2D
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// Keybinds over MCP (ACRO_NEEDS 29): input.bindings.get / set / reset on the project's .input
// file, and the keybind and settings screens from uiLayout.new.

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
@Suite struct KeybindToolsTests {
    @Test func agentsReadChangeAndResetTheKeymap() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("KeybindToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        // No .input file yet: the built-in mmo map, with a note.
        let initial = try call(session, "input.bindings.get")
        #expect(initial["path"] as? String == "")
        #expect((initial["actions"] as? [Any])?.count == KeybindMap.mmo.actions.count)
        #expect((initial["warnings"] as? [String])?.first?.contains("no .input file") == true)
        // Bind Jump to B: Bags loses it (the default resolution); the file is written.
        let set = try call(session, "input.bindings.set", ["bindings": [["action": "jump", "binding": "key.b"]]])
        #expect(set["path"] as? String == AssetDatabase.defaultInputMapPath)
        #expect(set["changes"] as? [String] == ["jump.primary: key.space → key.b", "toggleBags.primary: key.b → unbound"])
        let map = try #require(session.assets?.inputMap())
        #expect(map.action("jump")?.primary == .key(.b) && map.action("toggleBags")?.primary == nil)
        // Swap, a new action, click-to-move, and a bad binding.
        let swapped = try call(session, "input.bindings.set", [
            "bindings": [["action": "toggleBags", "binding": "key.b"]], "resolution": "swap",
            "actions": [["id": "emote", "name": "Wave", "category": "chat", "primary": "ctrl+key.e"]],
            "clickToMove": true,
        ])
        #expect((swapped["conflicts"] as? [String])?.isEmpty == true)
        let after = try #require(session.assets?.inputMap())
        #expect(after.action("jump")?.primary == nil && after.action("toggleBags")?.primary == .key(.b))
        #expect(after.action("emote")?.primary == .key(.e, .control) && after.clickToMove)
        #expect(throws: (any Error).self) { try call(session, "input.bindings.set", ["bindings": [["action": "jump", "binding": "key.nope"]]]) }
        // Keep both: the conflict is reported, and the importer warns.
        let both = try call(session, "input.bindings.set", ["bindings": [["action": "jump", "slot": "secondary", "binding": "key.b"]],
                                                            "resolution": "keepBoth"])
        #expect((both["conflicts"] as? [String])?.first?.hasPrefix("key.b:") == true)
        #expect((both["warnings"] as? [String])?.contains { $0.contains("key.b is bound to") } == true)
        // Reset one action, then everything.
        try call(session, "input.bindings.reset", ["action": "jump"])
        #expect(session.assets?.inputMap()?.action("jump") == KeybindMap.mmo.action("jump"))
        let reset = try call(session, "input.bindings.reset", ["preset": "mmo"])
        #expect((reset["conflicts"] as? [String])?.isEmpty == true)
        #expect(session.assets?.inputMap() == .mmo)
        // The screens.
        for preset in ["keybinds", "settings"] {
            let made = try call(session, "uiLayout.new", ["name": preset, "folder": "UI", "preset": preset])
            #expect((made["warnings"] as? [String] ?? []).isEmpty, "\(preset): \(made["warnings"] ?? "")")
        }
        let keybindScreen = try call(session, "uiLayout.get", ["path": "UI/keybinds.ui"])
        #expect((keybindScreen["events"] as? [String])?.contains("keybinds.resetAll") == true)
    }
}

// Roadmap 5C over MCP: hold-or-toggle, timing and one-handed layouts through input.bindings.set,
// the menu kit presets in the project's UI style, and the player's settings and menus in play mode.
@MainActor
@Suite struct GameUI5CToolsTests {
    @Test func ui5cPressModesTimingAndLayoutsThroughTheTools() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("GameUI5CToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let initial = try call(session, "input.bindings.get")
        let actions = try #require(initial["actions"] as? [[String: Any]])
        #expect(actions.first { $0["id"] as? String == "moveForward" }?["pressMode"] as? String == "hold")
        #expect((initial["timing"] as? [String: Any])?["holdTime"] as? Double == 0.5)
        #expect(initial["layout"] as? String == "standard")
        // Project scope: a default press mode (any action can offer the choice) and timing, clamped.
        let set = try call(session, "input.bindings.set", ["pressModes": ["moveForward": "toggle", "jump": "hold"],
                                                           "timing": ["holdTime": 0.8, "doubleTapTime": 9]])
        #expect((set["timing"] as? [String: Any])?["holdTime"] as? Double == 0.8)
        let map = try #require(session.assets?.inputMap())
        #expect(map.action("moveForward")?.pressMode == .toggle && map.action("jump")?.pressMode == .hold)
        #expect(map.timing.holdTime == 0.8 && map.timing.doubleTapTime <= 2)
        // The layout is the player's.
        #expect(throws: (any Error).self) { try call(session, "input.bindings.set", ["layout": "oneHandedLeft"]) }
        #expect(throws: (any Error).self) { try call(session, "input.bindings.set", ["pressModes": ["nope": "toggle"]]) }

        // The menu kit presets, in the project's UI style.
        try call(session, "settings.setProject", ["runtime": ["ui": ["theme": "light", "colors": ["accent": "#FF8800"]]]])
        for preset in UIBuild.menuPresetNames {
            let made = try call(session, "uiLayout.new", ["name": preset, "folder": "UI", "preset": preset])
            #expect((made["warnings"] as? [String] ?? []).isEmpty, "\(preset): \(made["warnings"] ?? "")")
        }
        let pause = try #require(session.assets?.uiBuild(path: "Assets/UI/pauseMenu.ui"))
        #expect(pause.theme == "light" && pause.colors["accent"] == "#FF8800")
        let saves = try call(session, "uiLayout.get", ["path": "UI/saveSlots.ui"])
        #expect((saves["events"] as? [String])?.contains("saves.load") == true)
    }

    @Test func ui5cPlayerSettingsAndMenusWhilePlaying() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("GameUI5CToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        #expect(throws: (any Error).self) { try call(session, "gameSettings.get") }
        try call(session, "play.start")
        defer { _ = try? call(session, "play.stop") }
        let initial = try call(session, "gameSettings.get")
        #expect((initial["settings"] as? [String: Any])?["colorblind"] as? String == "none")
        let set = try call(session, "gameSettings.set", ["settings": ["colorblind": "deuteranopia", "subtitleSize": 9,
                                                                      "highContrast": true, "captions": true], "save": false])
        let settings = try #require(set["settings"] as? [String: Any])
        #expect(settings["colorblind"] as? String == "deuteranopia" && settings["subtitleSize"] as? Double == 2)
        let layer = try #require(session.world.gameUI)
        #expect(layer.value("uiHighContrast") == .bool(true) && layer.subtitles.showsCaptions)
        #expect(PlayerDisplaySettings.current.colorVision.mode == .deuteranopia)
        #expect(throws: (any Error).self) { try call(session, "gameSettings.set", ["settings": ["loudness": 1]]) }
        // Menus.
        let paused = try call(session, "gameMenu.show", ["menu": "pauseMenu"])
        #expect(paused["open"] as? [String] == ["pauseMenu"] && session.world.timeScale == 0)
        let page = try call(session, "gameMenu.show", ["menu": "accessibility"])
        #expect((page["open"] as? [String])?.contains("accessibility") == true)
        let closed = try call(session, "gameMenu.show", ["menu": "close"])
        #expect((closed["open"] as? [String])?.isEmpty == true && session.world.timeScale == 1)
        #expect(throws: (any Error).self) { try call(session, "gameMenu.show", ["menu": "options"]) }
        // Input layout for the player.
        let left = try call(session, "input.bindings.set", ["scope": "player", "layout": "oneHandedLeft"])
        #expect(left["layout"] as? String == "oneHandedLeft")
        try call(session, "gameSettings.set", ["reset": true, "save": false])
        PlayerDisplaySettings.current = PlayerDisplaySettings()
    }
}
