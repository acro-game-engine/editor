import Foundation
@testable import Engine

// Where the tests find the packages and fixtures they use. The editor is its own package; the
// engine is a dependency (../engine, or a checkout under .build/checkouts), and SampleGame lives
// in the samples repository, of which Tests/Fixtures/Samples is a copy of the parts the tests need.

/// The editor's package root (this file is Tests/EditorTests/TestPackages.swift).
let editorPackageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// The engine's package this test build uses, from SwiftPM's workspace state in `.build`.
let testEnginePackage: URL = GameExporter.enginePackage(forBuildIn: editorPackageRoot.appendingPathComponent(".build", isDirectory: true))
    ?? editorPackageRoot.deletingLastPathComponent().appendingPathComponent("engine", isDirectory: true)

/// A copy of the samples repository's SampleGame (github.com/acro-game-engine/samples): its game
/// code in Sources/SampleGame (built here as the GameModuleTestSample target) and its project in
/// Projects/SampleGame (`"game": {"package": "../..", "target": "SampleGame"}`). It has no
/// Package.swift: the tests load the game code from this package's build.
let samplesFixture = editorPackageRoot.appendingPathComponent("Tests/Fixtures/Samples", isDirectory: true)
/// The fixture's SampleGame project.
let sampleGameProject = samplesFixture.appendingPathComponent("Projects/SampleGame", isDirectory: true)
/// The editor package's target with SampleGame's code (its module is named "SampleGame").
let sampleGameTarget = "GameModuleTestSample"

/// A checkout of the samples repository, for the slow end-to-end export tests: `ACRO_SAMPLES`,
/// else `../samples` beside the editor's package. Nil without one.
let samplesCheckout: URL? = {
    if let path = ProcessInfo.processInfo.environment["ACRO_SAMPLES"], !path.isEmpty { return URL(fileURLWithPath: path, isDirectory: true) }
    let sibling = editorPackageRoot.deletingLastPathComponent().appendingPathComponent("samples", isDirectory: true)
    return FileManager.default.fileExists(atPath: sibling.appendingPathComponent("Package.swift").path) ? sibling : nil
}()
