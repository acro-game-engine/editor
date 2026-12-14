import Engine
import Foundation

extension EditorSession {
    /// Reads the `.meshbuild` files `include` parts name from the open project (nil: no project),
    /// for `MeshBuild.includeLoader` (EngineMeshBuild/MeshBuildInclude.swift). Commands run with it set.
    public var meshBuildIncludeLoader: MeshBuildIncludeLoader? {
        guard let assets else { return nil }
        let root = assets.project.assetsURL
        var byID: [AssetID: String] = [:]
        for record in assets.allRecords where record.path.lowercased().hasSuffix(".meshbuild") { byID[record.id] = record.path }
        let paths = byID
        return .files(root: nil, assetsRoot: root, paths: { paths[$0] })
    }
}
