import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The project style tools as an agent uses them (style.* tools, JSON in and out; engine Roadmap
// 9C): presets, writing the style with undo, the check finding assets that don't match, and
// style.apply fixing one asset or all of them in one undo step.

@MainActor private func makeStyleSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func styleCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> Any {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
}

@MainActor private func styleProject(_ name: String) throws -> (EditorSession, URL) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Style9CToolsTests-\(name)-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let session = makeStyleSession()
    try styleCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return (session, folder)
}

/// A mesh build with an off-palette color, glossy roughness and half metal, and a stone part without wear.
private let prop9C = """
    {"parts": [
      {"name": "Body", "shape": "box", "color": [0.8, 0.2, 0.15], "roughness": 0.1, "metallic": 0.6},
      {"name": "Wall", "shape": "box", "position": [2, 0, 0], "look": "stone"}
    ]}
    """

@MainActor
@Suite struct Style9CToolsTests {
    @Test func style9CPresetsSetGetAndUndo() throws {
        let (session, folder) = try styleProject("set")
        defer { try? FileManager.default.removeItem(at: folder) }
        let presets = try #require(try styleCall(session, "style.presets") as? [[String: Any]])
        #expect(presets.compactMap { $0["name"] as? String } == ["realistic", "stylized", "lowPoly", "pixelArt"])

        let none = try #require(try styleCall(session, "style.get") as? [String: Any])
        #expect(none["exists"] as? Bool == false)
        #expect(throws: (any Error).self) { try styleCall(session, "style.check") }

        let set = try #require(try styleCall(session, "style.set", ["preset": "stylized", "changes": [
            "texelDensity": 512, "palette": ["accent": "#ff00aa", "ink": NSNull()], "edgeWear": NSNull(),
        ], "optOut": ["Legacy/*"]]) as? [String: Any])
        #expect(set["exists"] as? Bool == true && set["colorMode"] as? String == "palette")
        let style = try #require(session.assets?.projectStyle())
        #expect(style.preset == "stylized" && style.texelDensity == 512 && style.edgeWear == nil)
        #expect(style.palette["accent"] == StyleColor(hex: "#ff00aa") && style.palette["ink"] == nil && style.palette["wood"] != nil)
        #expect(style.exclude == ["Legacy/*"])
        #expect(throws: (any Error).self) { try styleCall(session, "style.set", ["changes": ["colour": "red"]]) }
        #expect(throws: (any Error).self) { try styleCall(session, "style.set", ["preset": "glossy"]) }

        try styleCall(session, "style.set", ["optIn": ["Legacy/*"], "changes": ["preset": "nope"]])
        let warned = try #require(try styleCall(session, "style.get") as? [String: Any])
        #expect((warned["warnings"] as? [String])?.contains { $0.contains("unknown preset 'nope'") } == true)
        #expect(session.assets?.projectStyle()?.exclude.isEmpty == true)

        #expect(session.performUndo())
        #expect(session.assets?.projectStyle()?.exclude == ["Legacy/*"])
        #expect(session.performUndo())
        #expect(session.assets?.projectStyle() == nil, "undo takes the new file away")
        #expect(session.performRedo())
        #expect(session.assets?.projectStyle()?.texelDensity == 512)
        try styleCall(session, "style.set", ["remove": true])
        #expect(session.assets?.projectStyle() == nil)
    }

    @Test func style9CCheckAndApplyInOneUndoStep() throws {
        let (session, folder) = try styleProject("apply")
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)
        for path in ["Models/Prop.meshbuild", "Models/Crate.meshbuild", "Legacy/Prop.meshbuild"] {
            let url = assets.project.url(forAssetPath: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(prop9C.utf8).write(to: url)
        }
        _ = assets.refresh()
        try styleCall(session, "style.set", ["preset": "stylized", "optOut": ["Legacy/*"]])

        let check = try #require(try styleCall(session, "style.check") as? [String: Any])
        let issues = check["issues"] as? [[String: Any]] ?? []
        #expect(check["checked"] as? Int == 2 && check["excluded"] as? [String] == ["Legacy/Prop.meshbuild"])
        let color = try #require(issues.first { $0["asset"] as? String == "Models/Prop.meshbuild" && $0["field"] as? String == "parts[0].color" })
        #expect(color["rule"] as? String == "palette" && (color["message"] as? String)?.contains("'red'") == true)
        #expect(issues.contains { $0["field"] as? String == "parts[0].roughness" && $0["fix"] as? Double == 0.3 })
        #expect(issues.contains { $0["field"] as? String == "parts[0].metallic" && $0["fix"] as? Double == 1 })
        #expect(issues.contains { $0["field"] as? String == "parts[1].wear" && $0["severity"] as? String == "info" })
        let warnings = try #require(try styleCall(session, "style.check", ["severity": "warning", "limit": 1]) as? [String: Any])
        #expect((warnings["issues"] as? [Any])?.count == 1 && (warnings["more"] as? Int ?? 0) > 0)
        let realistic = try #require(try styleCall(session, "style.check", ["preset": "lowPoly", "path": "Models/Prop.meshbuild"]) as? [String: Any])
        #expect(realistic["checked"] as? Int == 1)

        // One asset, then the rest; each is one undo step.
        let one = try #require(try styleCall(session, "style.apply", ["path": "Models/Crate.meshbuild", "rules": ["roughness"]]) as? [String: Any])
        #expect(one["changed"] as? [String] == ["Models/Crate.meshbuild"] && one["fixed"] as? Int == 1)
        let all = try #require(try styleCall(session, "style.apply") as? [String: Any])
        #expect(all["changed"] as? [String] == ["Models/Crate.meshbuild", "Models/Prop.meshbuild"])
        #expect(all["remaining"] as? Int == 0, "\(all)")
        #expect(((all["fixes"] as? [String: [String]])?["Models/Prop.meshbuild"])?.contains { $0.hasPrefix("parts[0].color") } == true)
        let propID = try #require(assets.id(forPath: "Models/Prop.meshbuild"))
        let legacyID = try #require(assets.id(forPath: "Legacy/Prop.meshbuild"))
        let crateID = try #require(assets.id(forPath: "Models/Crate.meshbuild"))
        let fixed = try #require(assets.meshBuild(of: propID))
        #expect(fixed.parts[0].roughness == 0.3 && fixed.parts[0].metallic == 1 && fixed.parts[1].wear == 0.4)
        #expect(assets.meshBuild(of: legacyID)?.parts[0].roughness == 0.1)
        #expect(throws: (any Error).self) { try styleCall(session, "style.apply", ["rules": ["shininess"]]) }

        #expect(session.performUndo())
        let undone = try #require(try styleCall(session, "style.check") as? [String: Any])
        #expect((undone["issues"] as? [Any])?.isEmpty == false)
        #expect(assets.meshBuild(of: crateID)?.parts[0].roughness == 0.3,
                "the first apply stays")
    }

    @Test func style9CSessionWritesTheStyle() throws {
        let (session, folder) = try styleProject("settings")
        defer { try? FileManager.default.removeItem(at: folder) }
        let style = try StyleSetCommand.edited(nil, with: .init(preset: "pixelArt", changes: .object(["roughness": .null])))
        #expect(style.pixelArt?.pixelsPerUnit == 16 && style.roughness == nil)
        #expect(session.applyProjectStyle(style) == [])
        #expect(session.assets?.projectStyle()?.preset == "pixelArt")
    }
}
