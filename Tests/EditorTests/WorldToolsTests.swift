import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The world tools as an agent uses them (world.* tools, JSON in and out): a generated world,
// edits and undo, opening a region in the Scene view and saving it back cell by cell, the map
// preview (ACRO_NEEDS 19).

@MainActor private func makeWorldSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func worldCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> Any {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
}

@MainActor
@Suite(.serialized) struct WorldToolsTests {
    @Test func generateEditOpenSaveAndPreview() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WorldToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeWorldSession()
        try worldCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        // A generated 8 x 4 world: two regions.
        let created = try #require(try worldCall(session, "world.new", ["name": "Vale", "folder": "Worlds",
                                                                        "generate": ["seed": 2, "cells": [8, 4], "density": 0.3]]) as? [String: Any])
        #expect(created["path"] as? String == "Worlds/Vale.world")
        #expect(created["cellCount"] as? Int == 32)
        #expect((created["regions"] as? [[Int]]) == [[0, 0], [1, 0]])
        #expect((created["warnings"] as? [String]) == [])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(session.assets?.id(forPath: "Worlds/Vale Cells/5_2.main.scene") != nil)

        // Edits: streaming keys merge, unknown keys are refused, undo restores.
        try worldCall(session, "world.edit", ["path": "Worlds/Vale.world", "changes": ["streaming": ["hysteresis": 32]]])
        #expect(session.assets?.worldAsset(of: id)?.streaming.hysteresis == 32)
        #expect(session.assets?.worldAsset(of: id)?.streaming.levels.count == 2)
        #expect(throws: (any Error).self) { try worldCall(session, "world.edit", ["path": "Worlds/Vale.world", "changes": ["nope": 1]]) }
        #expect(session.performUndo())
        #expect(session.assets?.worldAsset(of: id)?.streaming.hysteresis == 64)

        // Open region 1,0 in the Scene view: one root per cell.
        let opened = try #require(try worldCall(session, "world.open", ["path": "Worlds/Vale.world", "region": [1, 0], "confirm": true])
            as? [String: Any])
        #expect((opened["cells"] as? [Any])?.count == 16)
        let world = session.world
        let roots = world.roots.compactMap { world.get(Name.self, for: $0)?.value }
        #expect(roots.count == 16)
        #expect(roots.contains("Cell 5_2"))
        #expect(session.document.displayName.contains("region 1_0"))

        // Move a tree from cell 5,2 to cell 6,2, add a marker in 4,0, and save.
        let cell52 = try #require(world.roots.first { world.get(Name.self, for: $0)?.value == "Cell 5_2" })
        let moved = try #require(world.children(of: cell52).last)
        var transform = try #require(world.get(Transform.self, for: moved))
        let before52 = world.children(of: cell52).count
        transform.position.x += 256
        world.add(transform, to: moved)
        _ = world.spawn(Transform(position: Vec3(1030, 0, 10)), Name("WorldToolsTests marker"))
        world.propagateTransforms()
        let saved = try #require(try worldCall(session, "world.save", ["confirm": true]) as? [String: Any])
        #expect((saved["moved"] as? Int) == 1)
        #expect((saved["files"] as? [String])?.contains("Worlds/Vale Cells/6_2.main.scene") == true)

        // The cells' files now hold them.
        func names(_ path: String) throws -> [String] {
            let scratch = World()
            try scratch.load(Data(contentsOf: session.assets!.project.url(forAssetPath: path)))
            return scratch.roots.compactMap { scratch.get(Name.self, for: $0)?.value }
        }
        let scratch52 = World()
        let roots52 = try scratch52.load(Data(contentsOf: session.assets!.project.url(forAssetPath: "Worlds/Vale Cells/5_2.main.scene")))
        #expect(roots52.count == before52 - 1)
        #expect(try names("Worlds/Vale Cells/4_0.main.scene").contains("WorldToolsTests marker"))

        // Reopening shows the same.
        try worldCall(session, "world.open", ["path": "Worlds/Vale.world", "cell": [4, 0], "confirm": true])
        let reopened = session.world.roots.first { session.world.get(Name.self, for: $0)?.value == "Cell 4_0" }!
        #expect(session.world.children(of: reopened).contains { session.world.get(Name.self, for: $0)?.value == "WorldToolsTests marker" })

        // The map.
        let preview = try #require(try worldCall(session, "world.preview", ["path": "Worlds/Vale.world", "cellPixels": 8]) as? [String: Any])
        let image = try #require(preview["image"] as? [String: Any])
        #expect(image["width"] as? Int == 64)
        #expect(image["height"] as? Int == 32)
        #expect((preview["summary"] as? String)?.contains("8 x 4 cells") == true)

        let state = try #require(try worldCall(session, "world.state") as? [String: Any])
        #expect((state["openRegion"] as? [Int]) == [1, 0])
        #expect((try worldCall(session, "world.examples") as? [Any])?.count == 4)
    }
}
