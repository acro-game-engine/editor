import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineMeshBuild

// `include` parts outside the meshBuild.* tools: the live Mesh Builder view draws and picks
// included parts and rebuilds when an included file is saved; every command (not only
// meshBuild.*) and editor code reading builds use the project's files.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildIncludeViewTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor @Suite struct MeshBuildIncludeViewTests {
    @Test func liveViewDrawsIncludesAndRebuildsWhenTheIncludedFileIsSaved() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        _ = try session.commands.run("project.new", json: JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path]))
        let gem = try #require(session.createMeshBuildAsset(in: "", name: "Gem",
                                                            build: MeshBuild(parts: [MeshBuildPart(name: "Stone", shape: .sphere)])))
        let gemPath = try #require(session.assets?.path(of: gem))
        var include = MeshBuildPart(name: "Gem", shape: .include, position: Vec3(0, 1, 0))
        include.build = gemPath
        let crown = try #require(session.createMeshBuildAsset(in: "", name: "Crown", build: MeshBuild(parts: [MeshBuildPart(name: "Band"), include])))

        let workspace = MeshBuilderWorkspace(session: session)
        #expect(workspace.open(crown))
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(workspace.partEntities["Gem/Stone"] != nil, "\(workspace.partEntities.keys.sorted())")
        #expect(workspace.copySources["Gem/Stone"] == "Gem", "clicking an included part selects its include part")

        // Saving the included build (here or in another tab) reimports the crown; the view follows.
        let assets = try #require(session.assets)
        try assets.writeMeshBuild(MeshBuild(parts: [MeshBuildPart(name: "Stone", shape: .sphere), MeshBuildPart(name: "Setting", shape: .cylinder)]),
                                  to: gem)
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(workspace.partEntities["Gem/Setting"] != nil, "\(workspace.partEntities.keys.sorted())")
        #expect(workspace.copySources["Gem/Setting"] == "Gem")
    }

    @Test func everyCommandAndEditorCodeReadIncludesFromTheProject() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        _ = try session.commands.run("project.new", json: JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path]))
        let gem = try #require(session.createMeshBuildAsset(in: "", name: "Gem", build: MeshBuild(parts: [MeshBuildPart(name: "Stone")])))
        var include = MeshBuildPart(name: "Gem", shape: .include)
        include.build = "asset:\(gem)"
        let build = MeshBuild(parts: [include])
        let expansion = session.withMeshBuildIncludes { build.expansion() }
        #expect(expansion.build.parts.map(\.name) == ["Gem", "Gem/Stone"] && expansion.warnings.isEmpty, "\(expansion.warnings)")
        #expect(MeshBuild.includeLoader == nil, "set only around the call")

        // A command outside meshBuild.* runs with the loader set too.
        try session.commands.run(IncludeLoaderProbeCommand.self)
        #expect(IncludeLoaderProbeCommand.sawLoader == true)
    }
}

/// Records whether a command ran with `MeshBuild.includeLoader` set.
struct IncludeLoaderProbeCommand: EditorCommand {
    static let id: CommandID = "test.includeLoaderProbe"
    static let title = "Include Loader Probe"
    static let doc = "Test only."
    static var sawLoader: Bool?
    static func run(_ arguments: NoArguments, in session: EditorSession) throws -> NoResult {
        sawLoader = MeshBuild.includeLoader != nil
        return NoResult()
    }
}
