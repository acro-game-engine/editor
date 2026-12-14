import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineMeshBuild
@testable import EngineUI

// Hard-surface detail (cuts, text, decals) through the tools, the spatial checks and the example.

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
@Suite struct MeshBuildHardSurfaceToolsTests {
    @Test func theCrateBuildsWithoutWarningsAndReportsItsTriangles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildHardSurfaceToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let build = MeshBuildExamples.sciFiCrate.build
        #expect(build.parts.contains { $0.shape == .text && $0.blend == .subtract } && build.parts.filter { $0.shape == .decal }.count == 3)
        #expect(build.sculptWarnings().isEmpty, "\(build.sculptWarnings())")
        #expect(MeshBuildCheck.spatial(build).warnings.isEmpty, "\(MeshBuildCheck.spatial(build).warnings)")
        let compact = try MeshBuildExamplesCommand.compact(build)
        let created = try call(session, "meshBuild.new", ["name": "Crate", "build": try JSONSerialization.jsonObject(with: JSONEncoder().encode(compact))])
        #expect((created["warnings"] as? [String]) == [], "\(created["warnings"] ?? "")")
        let triangles = try #require(created["triangles"] as? Int)
        #expect(triangles > 2000 && triangles < 60_000, "\(triangles)")
        let bounds = try #require(created["bounds"] as? [String: Any])
        #expect(bounds["base"] as? Double == 0, "stands on y=0")
        print("MeshBuildHardSurfaceToolsTests crate: \(bounds["size"] ?? ""), \(triangles) triangles")
        let doc = MeshBuildDocs.topic("hardSurface")?.text ?? ""
        #expect(MeshBuildNewCommand.doc.contains("|text|decal") && doc.contains("shape \"text\"") && doc.contains("shape \"decal\""))
        #expect(MeshBuilderView.shapeButtons.contains { $0.0 == .text })
    }

    @Test func decalsAreSurfaceDetailForTheSpatialChecks() {
        // A decal floating far from its target would be a floating part; decals are never checked.
        let box = MeshBuildPart(name: "Box", shape: .box, position: Vec3(0, 0.5, 0))
        var mark = MeshBuildPart(name: "Mark", shape: .decal, position: Vec3(0, 0.5, -0.8))
        mark.parent = "Box"
        mark.decal = MeshBuildDecal(size: Vec2(0.3, 0.3))
        let build = MeshBuild(parts: [box, mark])
        #expect(MeshBuildCheck.spatial(build).warnings.isEmpty, "\(MeshBuildCheck.spatial(build).warnings)")
    }
}
