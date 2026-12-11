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
