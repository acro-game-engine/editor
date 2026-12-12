import Foundation
import Testing
@testable import EditorBuildersAnimation
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The cloth tools as an agent uses them (cloth.* tools, JSON in and out): files with undo,
// presets, putting cloth on a scene entity and on a character in one undo step, and the Cloth
// tab and Character Builder hook (Roadmap 6A).

@MainActor private func clothCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    let value = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
    if let object = value as? [String: Any] { return object }
    return ["value": value]
}

@MainActor private func clothProject(_ name: String) throws -> (EditorSession, URL) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ClothToolsTests-\(name)-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    _ = try clothCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return (session, folder)
}

@MainActor
@Suite struct ClothToolsTests {
    @Test func cloth6ANewEditSetExamplesAndUndo() throws {
        let (session, folder) = try clothProject("edit")
        defer { try? FileManager.default.removeItem(at: folder) }

        let created = try clothCall(session, "cloth.new", ["name": "Pennant", "folder": "Cloth", "preset": "flag",
                                                           "settings": ["size": [2, 1.2], "color": [0.1, 0.3, 0.8]]])
        #expect(created["path"] as? String == "Cloth/Pennant.cloth")
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(session.isClothFile(id))
        let profile = try #require(session.assets?.cloth(of: id))
        #expect(profile.size == Vec2(2, 1.2) && profile.pin == .left, "the preset's other keys")
        #expect((created["particles"] as? Int ?? 0) > 100 && (created["pinned"] as? Int ?? 0) > 5)
        // The import made a mesh, a material and a preview prefab.
        #expect(session.assets?.mesh(AssetReference(id, subAsset: ClothResolver.meshSubAsset)) != nil)
        #expect(session.assets?.prefab(AssetReference(id)) != nil)

        // Edits merge; unknown keys are refused; warnings come back; undo restores.
        _ = try clothCall(session, "cloth.edit", ["path": "Cloth/Pennant.cloth", "changes": ["stretch": 0.9, "segments": [30, 18]]])
        #expect(session.assets?.cloth(of: id)?.stretch == 0.9 && session.assets?.cloth(of: id)?.segments == SIMD2(30, 18))
        #expect(throws: (any Error).self) { try clothCall(session, "cloth.edit", ["path": "Cloth/Pennant.cloth", "changes": ["nope": 1]]) }
        let warned = try clothCall(session, "cloth.edit", ["path": "Cloth/Pennant.cloth", "changes": ["substeps": 0]])
        #expect((warned["warnings"] as? [String])?.contains { $0.contains("substeps") } == true)
        #expect(session.performUndo())
        #expect(session.assets?.cloth(of: id)?.substeps == profile.substeps)

        // set with a preset replaces everything; undo brings the edits back.
        _ = try clothCall(session, "cloth.set", ["path": "Cloth/Pennant.cloth", "preset": "banner"])
        #expect(session.assets?.cloth(of: id) == ClothProfile.preset("banner"))
        #expect(session.performUndo())
        #expect(session.assets?.cloth(of: id)?.stretch == 0.9)

        // get, examples and an unknown preset.
        let got = try clothCall(session, "cloth.get", ["asset": AssetReference(id).description])
        #expect((got["profile"] as? [String: Any])?["stretch"] as? Double == 0.9)
        let examples = try #require(try clothCall(session, "cloth.examples")["value"] as? [[String: Any]])
        #expect(examples.compactMap { $0["name"] as? String } == ["cape", "flag", "skirt", "banner"])
        let cape = try #require(try clothCall(session, "cloth.examples", ["preset": "cape"])["value"] as? [[String: Any]])
        #expect((cape.first?["profile"] as? [String: Any])?["shape"] as? String == "cape")
        let presets = try #require(try clothCall(session, "cloth.presets")["value"] as? [[String: Any]])
        #expect(presets.count == 4 && presets.allSatisfy { $0["profile"] is [String: Any] })
        #expect(throws: (any Error).self) { try clothCall(session, "cloth.new", ["preset": "tablecloth"]) }
    }

    @Test func cloth6AApplyToAnEntityAndACharacterInOneUndoStep() throws {
        let (session, folder) = try clothProject("apply")
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)
        _ = try clothCall(session, "cloth.new", ["name": "Flag", "preset": "flag"])
        _ = try clothCall(session, "cloth.new", ["name": "Cape", "preset": "cape"])

        // A generated sheet goes under the entity as a child "Cloth" entity.
        let pole = try #require((try clothCall(session, "entity.create", ["template": "cube", "name": "Pole"])["entity"] as? String).flatMap(EntityID.init))
        let applied = try clothCall(session, "cloth.apply", ["cloth": "Flag.cloth", "target": ["entity": pole.description, "position": [0, 2, 0]]])
        #expect(applied["applied"] as? [String] == ["Cloth"])
        #expect((applied["particles"] as? Int ?? 0) > 100)
        let poleEntity = try #require(session.world.entity(for: pole))
        let child = try #require(session.world.children(of: poleEntity).first)
        #expect(session.world.get(Cloth.self, for: child)?.cloth.hasPrefix("asset:") == true)
        #expect(session.world.get(MeshRenderer.self, for: child)?.mesh.key.hasSuffix("#mesh/cloth") == true)
        try clothCall(session, "edit.undo")
        #expect(session.world.children(of: poleEntity).isEmpty, "one undo step")

        // A sheet needs its file (a preset has no imported mesh); a mesh-shaped cloth simulates the
        // entity's own mesh; remove takes it off.
        #expect(throws: (any Error).self) { try clothCall(session, "cloth.apply", ["cloth": "preset:flag", "target": ["entity": pole.description]]) }
        _ = try clothCall(session, "cloth.new", ["name": "Drape", "preset": "flag", "settings": ["shape": "mesh"]])
        let sheet = try #require((try clothCall(session, "entity.create", ["template": "plane", "name": "Sheet"])["entity"] as? String).flatMap(EntityID.init))
        let draped = try clothCall(session, "cloth.apply", ["cloth": "Drape.cloth", "target": ["entity": sheet.description]])
        #expect(draped["applied"] as? [String] == ["Sheet"])
        let sheetEntity = try #require(session.world.entity(for: sheet))
        #expect(session.world.get(Cloth.self, for: sheetEntity) != nil)
        let removed = try clothCall(session, "cloth.apply", ["cloth": "", "remove": true, "target": ["entity": sheet.description]])
        #expect(removed["applied"] as? [String] == ["Sheet"])
        #expect(session.world.get(Cloth.self, for: sheetEntity) == nil)
        #expect(throws: (any Error).self) {
            try clothCall(session, "cloth.apply", ["cloth": "preset:flag", "target": ["entity": sheet.description, "character": "X.character"]])
        }

        // A character: the cape is written to its `cloth` hook, fitted and imported, in one undo step.
        let character = try assets.createCharacter(CharacterBuild(), at: "Hero.character")
        let worn = try clothCall(session, "cloth.apply", ["cloth": "Cape.cloth", "target": ["character": "Hero.character"]])
        #expect(worn["applied"] as? [String] == ["garment cape"])
        #expect(assets.character(of: character)?.cloth == ["cape": "Cape.cloth"])
        #expect((worn["particles"] as? Int ?? 0) > 100)
        let prefab = try #require(assets.prefab(AssetReference(character)))
        let json = String(decoding: try JSONEncoder().encode(prefab), as: UTF8.self)
        #expect(json.contains("Cloth Cape"), "the imported character wears it")
        #expect(session.performUndo())
        #expect(assets.character(of: character)?.cloth.isEmpty == true)
        #expect(throws: (any Error).self) {
            try clothCall(session, "cloth.apply", ["cloth": "Cape.cloth", "remove": true, "target": ["character": "Hero.character", "name": "cape"]])
        }
    }

    @Test func cloth6AClothTabSimulatesThePreviewAndTheCharacterBuilderShowsGarments() throws {
        let (session, folder) = try clothProject("tab")
        defer { try? FileManager.default.removeItem(at: folder) }
        let created = try clothCall(session, "cloth.new", ["name": "Banner", "preset": "banner"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })

        let workspace = ClothWorkspace(session: session)
        var opened: AssetID?
        session.onOpenCloth = { opened = $0; workspace.open($0) }
        _ = try clothCall(session, "cloth.open", ["path": "Banner.cloth"])
        #expect(opened == id && workspace.asset == id)
        for _ in 0..<30 { workspace.update(input: nil, dt: 1.0 / 60) }
        let system = try #require(workspace.system)
        #expect(system.simulatedCount == 1 && system.stepCount >= 25)

        // The Character Builder lists the garment and wears another.
        let assets = try #require(session.assets)
        let character = try assets.createCharacter(CharacterBuild(), at: "Knight.character")
        _ = try clothCall(session, "cloth.new", ["name": "Cape", "preset": "cape"])
        _ = try clothCall(session, "cloth.apply", ["cloth": "Cape.cloth", "target": ["character": "Knight.character"]])
        let builder = try #require(CharacterBuilderView(session: session, asset: character))
        #expect(builder.view.descendant(named: "characterClothRemove.cape") != nil)
        #expect(builder.view.descendant(named: "characterClothAdd") != nil)
        #expect(builder.clothPaths() == ["Banner.cloth", "Cape.cloth"])
    }
}
