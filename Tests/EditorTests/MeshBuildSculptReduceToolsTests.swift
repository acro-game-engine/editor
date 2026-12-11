import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineMeshBuild

// Game-ready sculpts in the examples: triangles and import times with and without `simplify` /
// `bake` (printed; the numbers in Tools.md come from here), and the examples still import cleanly.

private func strippingReduction(_ build: MeshBuild) -> MeshBuild {
    var build = build
    for i in build.parts.indices {
        build.parts[i].simplify = nil
        build.parts[i].bake = nil
    }
    return build
}

private func withBake(_ build: MeshBuild) -> MeshBuild {
    var build = build
    for i in build.parts.indices where build.parts[i].shape == .sculpt {
        build.parts[i].simplify = nil
        build.parts[i].bake = MeshBuildBake()
    }
    return build
}

private func withSimplify(_ build: MeshBuild) -> MeshBuild {
    var build = build
    for i in build.parts.indices where build.parts[i].shape == .sculpt && build.parts[i].simplify == nil {
        build.parts[i].simplify = MeshBuildSimplify()
    }
    return build
}

/// Imports `build` and returns (triangles drawn at full detail, seconds).
@MainActor private func importStats(_ build: MeshBuild, name: String) throws -> (Int, Double, [String]) {
    MeshBuildSculptCache.shared.removeAll()
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildSculptReduceToolsTests-\(UUID().uuidString)",
                                                                              isDirectory: true)
    let project = try Project.create(at: url, name: "Reduce")
    defer { try? FileManager.default.removeItem(at: project.root) }
    let database = AssetDatabase(project: project)
    let id = try database.createMeshBuild(build, at: "Models/\(name).meshbuild")
    database.refreshAsync()
    database.waitForAll()
    MeshBuildSculptCache.shared.removeAll()
    let start = Date()
    let result = database.reimport(id)
    let seconds = Date().timeIntervalSince(start)
    let asset = try #require(database.asset(id))
    var triangles = 0
    for object in asset.objects {
        guard case .mesh(let g) = object.value, !object.id.description.contains(" lod"), !object.id.description.contains("impostor") else { continue }
        triangles += g.indices.count / 3
    }
    return (triangles, seconds, result.warnings)
}

@MainActor
@Suite(.serialized) struct MeshBuildSculptReduceToolsTests {
    static let sculptExamples = ["Armchair", "Stone Arch", "Teapot", "Mossy Stone"]

    @Test func sculptExamplesBeforeAndAfter() throws {
        for name in Self.sculptExamples {
            let example = try #require(MeshBuildExamples.all.first { $0.name == name })
            let before = try importStats(strippingReduction(example.build), name: name)
            let after = try importStats(example.build, name: name)
            let simplified = try importStats(withSimplify(example.build), name: name)
            let baked = try importStats(withBake(example.build), name: name)
            print("MeshBuildSculptReduceToolsTests \(name): full \(before.0) tris \(String(format: "%.2f", before.1)) s | example "
                  + "\(after.0) tris \(String(format: "%.2f", after.1)) s | simplify \(simplified.0) tris \(String(format: "%.2f", simplified.1)) s | bake \(baked.0) tris \(String(format: "%.2f", baked.1)) s")
            #expect(after.2.isEmpty && baked.2.isEmpty, "\(name): \(after.2) \(baked.2)")
            #expect(baked.0 * 4 < before.0, "\(name): the bake decimates hard")
            if example.build.parts.contains(where: { $0.simplify != nil }) {
                #expect(after.0 * 2 < before.0, "\(name): simplify is a clear win")
            }
        }
    }
}
