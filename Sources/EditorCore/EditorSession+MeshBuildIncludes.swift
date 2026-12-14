import Engine
import Foundation

extension EditorSession {
    /// Reads the `.meshbuild` files `include` parts name from the open project (nil: no project),
    /// for `MeshBuild.includeLoader` (EngineMeshBuild/MeshBuildInclude.swift). Every command runs
    /// with it set (`CommandRegistry.run`); views that expand builds themselves use
    /// `withMeshBuildIncludes`.
    public var meshBuildIncludeLoader: MeshBuildIncludeLoader? { assets?.meshBuildIncludeLoader() }

    /// Runs `body` with `MeshBuild.includeLoader` reading the open project's files (unless one is
    /// already set). `root` is the path of the build being expanded, so one including itself is
    /// caught at once. Without a project `body` runs as is (include parts warn).
    public func withMeshBuildIncludes<T>(root: String? = nil, _ body: () throws -> T) rethrows -> T {
        guard let assets else { return try body() }
        return try assets.withMeshBuildIncludes(root: root, body)
    }
}
