// swift-tools-version: 6.0
import PackageDescription
import Foundation

// The Acro editor: EditorCore (its logic), the builder tabs' modules, and the Editor executable
// (`swift run Editor`). It depends on the engine (github.com/acro-game-engine/engine).
//
// The engine comes from, in order: the folder named by the ACRO_ENGINE environment variable;
// ../engine beside this package (local development, the usual layout); else the engine's
// GitHub repository (branch main). On Windows only a path works: the engine's per-module DLL
// packages there are local path dependencies (see the engine's Package.swift).
let environment = ProcessInfo.processInfo.environment
let packageDirectory = URL(fileURLWithPath: Context.packageDirectory, isDirectory: true)
let localEngine: String? = {
    if let path = environment["ACRO_ENGINE"], !path.isEmpty { return path }
    let sibling = packageDirectory.deletingLastPathComponent().appendingPathComponent("engine", isDirectory: true)
    return FileManager.default.fileExists(atPath: sibling.appendingPathComponent("Package.swift").path) ? sibling.path : nil
}()
let enginePackage: Package.Dependency = localEngine.map { .package(path: $0) }
    ?? .package(url: "https://github.com/acro-game-engine/engine", branch: "main")
// SwiftPM's identity for the engine package: its folder's name (or the repository's, "engine").
let engineIdentity = localEngine.map { URL(fileURLWithPath: $0).standardizedFileURL.lastPathComponent.lowercased() } ?? "engine"
let engine: Target.Dependency = .product(name: "Engine", package: engineIdentity)
let engineMCP: Target.Dependency = .product(name: "EngineMCP", package: engineIdentity)

// The engine's per-module DLLs (Windows, or ACRO_ENGINE_DLLS=1 elsewhere; the engine's Package.swift,
// "Engine DLLs on Windows"): there the Engine product is Engine.dll alone, and an executable links
// only the import libraries of the products its targets name. The editor's code calls into every
// engine module directly (EngineUI's widgets, EngineScene's undo stack...), so EditorCore also
// names each module's own package (the engine's Sources/Engine*/Package.swift, whatever modules
// it has), or Editor.exe and the test runner don't link.
#if os(Windows)
let engineDLLs = true
#else
let engineDLLs = environment["ACRO_ENGINE_DLLS"].map { $0 != "0" && !$0.isEmpty } ?? false
#endif
let engineModulePackages: [String] = {
    guard engineDLLs, let localEngine else { return [] }
    let sources = URL(fileURLWithPath: localEngine).appendingPathComponent("Sources")
    let folders = (try? FileManager.default.contentsOfDirectory(atPath: sources.path)) ?? []
    return folders.filter { $0.hasPrefix("Engine") && $0 != "Engine" && $0 != "EngineMCP"
        && FileManager.default.fileExists(atPath: sources.appendingPathComponent($0).appendingPathComponent("Package.swift").path) }.sorted()
}()
let engineModuleDependencies: [Package.Dependency] = engineModulePackages.map { .package(path: "\(localEngine!)/Sources/\($0)") }
let engineModules: [Target.Dependency] = engineModulePackages.map { .product(name: $0, package: $0.lowercased()) }

// Game modules resolve Engine's symbols against the host process when loaded, so the hosts (the
// editor, and the test runner that loads modules) export them: executables do on macOS; on Linux
// they need --export-dynamic. On Windows the engine is Engine.dll and modules link Engine.lib
// (see GameModuleBuilder.defaultHostImportLibrary).
let exportsSymbols: [LinkerSetting] = [.unsafeFlags(["-Xlinker", "--export-dynamic"], .when(platforms: [.linux]))]

// Windows: the Vulkan SDK's, GLFW's and zlib's libraries ($VULKAN_SDK\Lib, $GLFW_DIR\lib,
// $ZLIB_DIR\lib), as the engine's manifest finds them.
var windowsLinkerSettings: [LinkerSetting] = []
#if os(Windows)
do {
    var libFlags: [String] = []
    if let sdk = environment["VULKAN_SDK"] { libFlags += ["-L\(sdk)\\Lib"] }
    for dir in [environment["GLFW_DIR"], environment["ZLIB_DIR"]].compactMap({ $0 }) { libFlags += ["-L\(dir)\\lib"] }
    if !libFlags.isEmpty { windowsLinkerSettings = [.unsafeFlags(libFlags)] }
}
#endif

// The builder tabs' modules and EditorGameplay (see the EditorBuilders target).
let editorBuilderModules = ["EditorBuildersMesh", "EditorBuildersWorld", "EditorBuilders2D", "EditorBuildersAnimation", "EditorBuildersLogic",
                            "EditorBuildersAudio", "EditorGameplay"]

let package = Package(
    name: "AcroEditor",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Editor", targets: ["Editor"]),
    ],
    dependencies: [enginePackage] + engineModuleDependencies,
    targets: [
        // The editor's logic and the builder tabs' modules (unit-tested by EditorTests), and a thin
        // executable that runs it (`swift run Editor [scene.json]`).
        .target(name: "EditorCore", dependencies: [engine, engineMCP] + engineModules, linkerSettings: windowsLinkerSettings),
        // The builder tabs, in modules that depend only on EditorCore so release builds compile
        // them in parallel (EditorCore/EditorBuilders.swift). EditorBuilders registers them all.
        .target(name: "EditorBuildersMesh", dependencies: ["EditorCore", engine, engineMCP], linkerSettings: windowsLinkerSettings),
        .target(name: "EditorBuildersWorld", dependencies: ["EditorCore", engine], linkerSettings: windowsLinkerSettings),
        .target(name: "EditorBuilders2D", dependencies: ["EditorCore", engine, engineMCP], linkerSettings: windowsLinkerSettings),
        .target(name: "EditorBuildersAnimation", dependencies: ["EditorCore", engine], linkerSettings: windowsLinkerSettings),
        .target(name: "EditorBuildersLogic", dependencies: ["EditorCore", engine], linkerSettings: windowsLinkerSettings),
        // Instruments: the built-in CC0 sampled instruments (VCSL, VSCO 2 CE), see Instruments/LICENSE.md.
        .target(name: "EditorBuildersAudio", dependencies: ["EditorCore", engine], resources: [.copy("Instruments")],
                linkerSettings: windowsLinkerSettings),
        // The gameplay systems' commands (no tab), registered by EditorBuilders like the tabs.
        .target(name: "EditorGameplay", dependencies: ["EditorCore", engine, engineMCP], linkerSettings: windowsLinkerSettings),
        .target(name: "EditorBuilders", dependencies: editorBuilderModules.map { .target(name: $0) } + ["EditorCore"],
                linkerSettings: windowsLinkerSettings),
        .executableTarget(name: "Editor", dependencies: ["EditorCore", "EditorBuilders", engine], linkerSettings: windowsLinkerSettings + exportsSymbols),
        // Game modules for EditorTests, built as targets (not products: a `.dynamic` product would
        // link its own copy of Engine) and linked into shared libraries by GameModuleBuilder.
        // A copy of the samples repository's SampleGame (with its project, Tests/Fixtures/Samples).
        .target(name: "GameModuleTestSample", dependencies: [engine], path: "Tests/Fixtures/Samples/Sources/SampleGame"),
        // A changed version of that SampleGame for GameModuleTests' reload test (linked like it).
        .target(name: "GameModuleTestFixture", dependencies: [engine], path: "Tests/GameModuleTestFixture"),
        // A game made of two targets for GameModuleReloadTests: the game target and a library target it uses.
        .target(name: "GameModuleTestLibrary", dependencies: [engine], path: "Tests/GameModuleTestLibrary"),
        .target(name: "GameModuleTestMultiTarget", dependencies: [engine, "GameModuleTestLibrary"], path: "Tests/GameModuleTestMultiTarget"),
        // A game that crashes on purpose (fatalError, a bad pointer, an endless loop) for PlayHostTests.
        .target(name: "GameModuleTestCrash", dependencies: [engine], path: "Tests/GameModuleTestCrash"),
        // A game of only scripts, no entry point of its own, for ScriptRegistryTests.
        .target(name: "GameModuleTestScriptsOnly", dependencies: [engine], path: "Tests/GameModuleTestScriptsOnly"),
        .testTarget(name: "EditorTests", dependencies: ["EditorCore", "EditorBuilders", engine, engineMCP] + editorBuilderModules.map { .target(name: $0) },
                    linkerSettings: exportsSymbols),
    ]
)
