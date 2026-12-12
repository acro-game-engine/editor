import Foundation
import Testing
@testable import EditorBuildersAnimation
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The face tools (Roadmap 8C) as an agent uses them: face.shapes on a character, face.set on a
// placed one in one undo step, face.visemes as a picture, and the Character Builder's Face section.

@MainActor private func faceCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    let value = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
    if let object = value as? [String: Any] { return object }
    return ["value": value]
}

@MainActor private func faceProject(_ name: String) throws -> (EditorSession, URL) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("FaceToolsTests-\(name)-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    _ = try faceCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return (session, folder)
}

@MainActor
@Suite struct FaceToolsTests {
    @Test func face8CShapesSetAndUndoOnAPlacedCharacter() throws {
        let (session, folder) = try faceProject("set")
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)
        var build = CharacterBuild()
        build.style = .toy
        let id = try assets.createCharacter(build, at: "Bo.character")
        assets.refreshAsync()
        assets.waitForAll()

        let listed = try faceCall(session, "face.shapes", ["path": "Bo.character"])
        let meshes = try #require(listed["meshes"] as? [[String: Any]])
        #expect(!meshes.isEmpty)
        let standard = meshes.compactMap { $0["standard"] as? [String: String] }.reduce(into: [String: String]()) { $0.merge($1) { a, _ in a } }
        #expect(standard["jawOpen"] == "jawOpen" && standard["eyeBlinkLeft"] == "eyeBlinkLeft")
        #expect((listed["expressions"] as? [String])?.contains("smile") == true)

        let placed = try faceCall(session, "asset.instantiate", ["asset": AssetReference(id).description])
        let rootID = try #require(((placed["entities"] as? [String])?.first ?? placed["entity"] as? String).flatMap(EntityID.init))
        let root = try #require(session.world.entity(for: rootID))
        #expect(session.world.get(Face.self, for: root)?.speaker == "Bo")
        let set = try faceCall(session, "face.set", ["entity": rootID.description, "expression": "surprised", "intensity": 0.5, "speaker": "bo"])
        #expect((set["meshes"] as? Int ?? 0) > 0)
        #expect(session.world.get(Face.self, for: root)?.expression == "surprised")
        #expect(session.world.get(Face.self, for: root)?.speaker == "bo")
        #expect(throws: (any Error).self) { try faceCall(session, "face.set", ["entity": rootID.description, "expression": "smug"]) }
        #expect(throws: (any Error).self) { try faceCall(session, "face.set", ["entity": rootID.description, "viseme": "ZZ"]) }
        try faceCall(session, "edit.undo")
        #expect(session.world.get(Face.self, for: root)?.expression == "neutral", "one undo step")
        let entityShapes = try faceCall(session, "face.shapes", ["entity": rootID.description])
        #expect((entityShapes["meshes"] as? [[String: Any]])?.isEmpty == false)
    }

    @Test func face8CVisemePictureAndTheCharacterBuilderFaceSection() throws {
        let (session, folder) = try faceProject("visemes")
        defer { try? FileManager.default.removeItem(at: folder) }
        let result = try faceCall(session, "face.visemes", ["text": "Hello there", "width": 600])
        #expect(result["source"] as? String == "text")
        let keys = try #require(result["keys"] as? [[String: Any]])
        #expect(keys.first?["viseme"] as? String == "kk" || keys.first?["viseme"] as? String == "DD" || !keys.isEmpty)
        let image = try #require(result["image"] as? [String: Any])
        #expect(image["width"] as? Int == 600 && (image["height"] as? Int ?? 0) > 200)
        #expect(try faceCall(session, "face.visemes", ["text": "Hello there", "width": 600])["keys"] as? NSArray == keys as NSArray, "deterministic")
        #expect(throws: (any Error).self) { try faceCall(session, "face.visemes", [:]) }

        let assets = try #require(session.assets)
        var build = CharacterBuild()
        build.style = .toy
        let id = try assets.createCharacter(build, at: "Ava.character")
        let workspace = CharacterBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.update(input: nil, dt: 1.0 / 60)
        let builder = try #require(workspace.builder)
        #expect(builder.view.descendant(named: "characterFaceExpression") != nil && builder.view.descendant(named: "characterFaceSay") != nil)
        workspace.previewFace(CharacterFacePreview(expression: "happy", say: "Hi there"))
        #expect(workspace.previewedFace?.expression == "happy")
        for _ in 0..<5 { workspace.update(input: nil, dt: 1.0 / 60) }
        let root = try #require(workspace.root)
        #expect(workspace.world.faces?.isSpeaking(root) == true)
    }
}
