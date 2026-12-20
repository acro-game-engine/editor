import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersAnimation
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineGraphics
@testable import EngineBackends
@testable import EngineText
@testable import EnginePhysics
@testable import EngineAudio
@testable import EngineAssets
@testable import EngineNet
@testable import EngineUI
@testable import EngineRendering

// Build Game (`game.build`, EditorBuildGame.swift) and the exporter's pieces: cooking from the
// open project in the background with progress on the console, availability, export options
// from Project.json, the generated player package, and the CLI. The full export (a release
// build of Engine, minutes the first time) runs only with BUILD_GAME_EXPORT_TEST=1; the
// exported player itself is checked by running it (README "Shipping a game").

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

private func temporaryFolder() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("BuildGameTests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Ticks the session until `future` finishes (the export's work runs on another thread).
@MainActor private func wait<T>(for future: CommandFuture<T>, in session: EditorSession, timeout: TimeInterval) throws -> T {
    let deadline = Date(timeIntervalSinceNow: timeout)
    while future.outcome == nil {
        guard Date() < deadline else { throw CommandError.failed("timed out") }
        Thread.sleep(forTimeInterval: 0.01)
        session.tick(dt: 1.0 / 60)
    }
    return try future.outcome!.get()
}

@MainActor @Suite struct BuildGameTests {
    /// A project with a material using a texture and a saved scene that uses the material.
    private func projectWithScene(_ session: EditorSession) throws -> URL {
        let root = temporaryFolder().appendingPathComponent("BuildGameTestsGame")
        try session.commands.run(ProjectNewCommand.self, .init(path: root.path))
        let image = Image(width: 8, height: 8, pixels: [UInt8](repeating: 180, count: 8 * 8 * 4))
        try image.writePNG(to: root.appendingPathComponent("Assets/wall.png"))
        let assets = try #require(session.assets)
        assets.refresh()
        let texture = try #require(assets.id(forPath: "wall.png"))
        let material = try assets.createMaterial(MaterialAsset(texture: AssetReference(texture)), at: "Wall.material")
        let world = session.world
        _ = world.spawn(Transform(), Name("BuildGameTestsWall"), MeshRenderer(mesh: .cube, material: MaterialHandle(AssetReference(material))))
        let scene = root.appendingPathComponent("Assets/Main.scene")
        try session.commands.run(SceneSaveAsCommand.self, .init(path: scene.path))
        return root
    }

    @Test func cookOnlyRunsInTheBackgroundAndLogsToTheConsole() throws {
        let session = makeSession()
        let root = try projectWithScene(session)
        #expect(session.commands.isAvailable(GameBuildCommand.self))
        let future = try session.commands.start(GameBuildCommand.self, .init(textureFamily: .bc, cookOnly: true))
        #expect(session.gameExport.isBusy)
        #expect(session.commands.unavailableReason(GameBuildCommand.id) == "a build is already running")
        let result = try wait(for: future, in: session, timeout: 120)
        // No "build" settings: the open scene was cooked, into Build/<platform>-pack.
        #expect(result.cook.scenes == ["Main.scene"])
        #expect(result.cook.assetCount == 2)
        #expect(result.executablePath == nil)
        let expected = root.appendingPathComponent("Build/\(CookPlatform.current.rawValue)-pack/BuildGameTestsGame.pack")
        #expect(URL(fileURLWithPath: result.packPath).standardizedFileURL.path == expected.standardizedFileURL.path)
        let pack = try AssetPack(url: expected)
        #expect(pack.manifest.textureFamily == .bc && pack.manifest.assets.count == 2)
        let lines = session.log.entries(atLeast: .info).map(\.message)
        #expect(lines.contains { $0.hasPrefix("Build: cooking Main.scene") })
        #expect(lines.contains { $0.hasPrefix("Build: Cooking wall.png") })
        #expect(lines.contains { $0.hasPrefix("Build: done: ") })
        #expect(!session.gameExport.isBusy && session.gameExport.lastResult == result)
    }

    @Test func problemsFailBeforeAnythingRuns() throws {
        let session = makeSession()
        _ = try projectWithScene(session)
        // The plan is made at once: a missing scene fails before anything runs in the background.
        #expect(throws: CookError.sceneNotFound("Missing.scene")) { try session.gameExport.start(.init(scenes: ["Missing.scene"], cookOnly: true)) }
        #expect(!session.gameExport.isBusy)
        #expect(throws: (any Error).self) { try session.commands.start(GameBuildCommand.self, .init(scenes: ["Missing.scene"], cookOnly: true)) }
    }

    @Test func unavailableWithoutAProject() {
        let session = makeSession()
        #expect(!session.commands.isAvailable(GameBuildCommand.self))
        #expect(session.commands.unavailableReason(GameBuildCommand.id) == "no project is open")
    }

    @Test func exportOptionsComeFromProjectJSON() throws {
        var project = try Project.open(at: sampleGameProject)
        // The fixture has no Package.swift to find the engine from: name it as Project.json can.
        project.settings.build?.enginePackage = testEnginePackage.path
        let options = try GameExporter.options(for: project)
        #expect(options.name == "SampleGame" && options.gameTarget == "SampleGame")
        #expect(options.gamePackage.standardizedFileURL.path == samplesFixture.standardizedFileURL.path)
        #expect(options.enginePackage.standardizedFileURL.path == testEnginePackage.standardizedFileURL.path)
        #expect(options.cook.scenes == ["Scenes/Main.scene"])
        #expect(options.cook.target == CookTarget(platform: .current))
        #expect(options.output.path.hasSuffix("Projects/SampleGame/Build/\(CookPlatform.current.rawValue)-\(BuildArchitecture.current.rawValue)"))
        #expect(options.configuration == .release && options.architecture == .current)
        let debug = try GameExporter.options(for: project, configuration: .debug, architecture: .x86_64)
        #expect(debug.configuration == .debug && debug.architecture == .x86_64)
        #expect(debug.output.lastPathComponent == "\(CookPlatform.current.rawValue)-x86_64-debug")
        // A project without game code exports its scenes with a generated module, in its Library.
        let bare = try Project.create(at: temporaryFolder().appendingPathComponent("Build Game Tests Bare"))
        let sceneOnly = try GameExporter.options(for: bare)
        #expect(sceneOnly.sceneOnly && sceneOnly.gameTarget == "BuildGameTestsBareScenes")
        #expect(sceneOnly.gamePackage.path.hasSuffix("Library/GameExport"))
        #expect(sceneOnly.enginePackage.standardizedFileURL.path == testEnginePackage.standardizedFileURL.path)  // the test build's
        #expect(throws: GameExportError.self) {
            try GameExporter.sceneOnlyOptions(for: bare, build: GameBuildSettings(), scenes: nil, output: nil, target: nil,
                                              engineSearchStarts: [URL(fileURLWithPath: "/")])
        }
        #expect(GameExporter.moduleName(for: "9 Lives!") == "Game9LivesScenes")
    }

    @Test func sceneOnlyPlayerPackageHasAGeneratedModule() throws {
        let root = temporaryFolder().appendingPathComponent("BuildGameTestsSceneOnly")
        let project = try Project.create(at: root)
        let options = try GameExporter.options(for: project)
        let placeholder = root.appendingPathComponent("placeholder.json")
        try Data("{}".utf8).write(to: placeholder)
        let exporter = GameExporter(options: options, cookPlan: try AssetCooker.plan(database: AssetDatabase(project: project),
                                                                                     options: CookOptions(scenes: [placeholder.path])))
        try exporter.writePlayerPackage()
        let package = exporter.playerPackage
        #expect(package.path.hasPrefix(project.libraryURL.path))
        let stub = try String(contentsOf: package.appendingPathComponent("Sources/BuildGameTestsSceneOnlyScenes/Game.swift"), encoding: .utf8)
        #expect(stub.contains("@_cdecl(\"\(GameModuleABI.entryPoint)\")") && stub.contains("game.name = \"BuildGameTestsSceneOnly\""))
        let manifest = try String(contentsOf: package.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(manifest.contains(".executableTarget(name: \"BuildGameTestsSceneOnlyScenesPlayer\""))
    }

    @Test func playerPackageLinksTheGameStatically() throws {
        let game = temporaryFolder().appendingPathComponent("BuildGameTestsPackage")
        let sources = game.appendingPathComponent("Sources/BuildGameTestsGame")
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        try Data("import Engine\n".utf8).write(to: sources.appendingPathComponent("Game.swift"))
        let options = GameExportOptions(name: "Build Game Tests", gameTarget: "BuildGameTestsGame", gamePackage: game,
                                        enginePackage: testEnginePackage, output: game.appendingPathComponent("Out"),
                                        cook: CookOptions(scenes: ["Main.scene"]))
        let exporter = GameExporter(options: options, cookPlan: try AssetCooker.plan(
            database: AssetDatabase(project: try Project.create(at: game.appendingPathComponent("Project"))),
            options: CookOptions(scenes: [game.appendingPathComponent("Sources/BuildGameTestsGame/Game.swift").path])))
        try exporter.writePlayerPackage()
        let root = exporter.playerPackage
        let manifest = try String(contentsOf: root.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(manifest.contains(".package(path: \"\(testEnginePackage.standardizedFileURL.path)\")"))
        #expect(manifest.contains(".product(name: \"Engine\", package: \"\(testEnginePackage.standardizedFileURL.lastPathComponent.lowercased())\")"))
        #expect(manifest.contains(".executableTarget(name: \"BuildGameTestsGamePlayer\""))
        let main = try String(contentsOf: root.appendingPathComponent("Sources/Player/main.swift"), encoding: .utf8)
        // The entry point is the C function the module defines (`@_cdecl`), declared as one (WebAssembly traps otherwise).
        #expect(main.contains("@_extern(c, \"\(GameModuleABI.entryPoint)\")") && main.contains("GamePlayer.main(module: { GameModuleABI.callEntryPoints($0, main: { gameModuleEntry($0) }, scripts: nil) })"))
        #expect(manifest.contains(".enableExperimentalFeature(\"Extern\")"))
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: root.appendingPathComponent("Sources/BuildGameTestsGame").path) == sources.path)
        // Unchanged files aren't rewritten (the build stays incremental).
        let date = try FileManager.default.attributesOfItem(atPath: root.appendingPathComponent("Package.swift").path)[.modificationDate] as? Date
        try exporter.writePlayerPackage()
        #expect(try FileManager.default.attributesOfItem(atPath: root.appendingPathComponent("Package.swift").path)[.modificationDate] as? Date == date)
        // Linux: bundled libraries (GLFW) are found in lib/ next to the executable.
        #expect(manifest.contains("\"-rpath\", \"-Xlinker\", \"$ORIGIN/lib\"]"))
        #expect(exporter.buildCommand.prefix(4) == ["swift", "build", "-c", "release"])
        #expect(exporter.buildCommand.suffix(2) == ["--product", "BuildGameTestsGamePlayer"])
        var debugOptions = options
        debugOptions.configuration = .debug
        debugOptions.architecture = .x86_64
        let debugCommand = GameExporter(options: debugOptions, cookPlan: exporter.cookPlan).buildCommand
        #expect(debugCommand.prefix(4) == ["swift", "build", "-c", "debug"])
        #if os(macOS)
        #expect(debugCommand.contains("--arch") && debugCommand.contains("x86_64"))
        // macOS exports are Metal only: no Homebrew Vulkan loader or GLFW for players to be missing.
        #expect(exporter.buildEnvironment == ["ENGINE_DISABLE_VULKAN=1"])
        #endif
        #if os(macOS)
        #expect(exporter.outputURL.lastPathComponent == "Build Game Tests.app")
        #expect(exporter.infoPlist.contains("<string>Build Game Tests</string>") && exporter.infoPlist.contains("local.acro.buildgametests"))
        #else
        #expect(exporter.launcher.contains("--pack \"$here/Build Game Tests.pack\""))
        #endif
    }

    /// `--show-bin-path` output on Windows: drive-letter paths count, warnings before them don't.
    @Test func binPathParsingHandlesWindowsPaths() {
        let windows = #"""
        warning: unable to create symbolic link at C:\Users\me\Game\.build\release: encountered an I/O error (code: 512)
        C:\Users\me\Game\.build\x86_64-unknown-windows-msvc\release
        """#
        #expect(GameExporter.lastAbsolutePath(in: windows) == #"C:\Users\me\Game\.build\x86_64-unknown-windows-msvc\release"#)
        #expect(GameExporter.lastAbsolutePath(in: "warning: x\r\n/tmp/Game/.build/release\r\n") == "/tmp/Game/.build/release")
        #expect(GameExporter.lastAbsolutePath(in: #"\\server\share\.build\release"#) == #"\\server\share\.build\release"#)
        #expect(GameExporter.lastAbsolutePath(in: "warning: no path here") == nil)
    }

    /// What the Export dialog offers: this machine's platform, both architectures on macOS.
    @Test func buildablePlatformsAndArchitectures() {
        #expect(EditorGameExport.unbuildableReason(platform: .current, architecture: .current) == nil)
        let other: CookPlatform = CookPlatform.current == .linux ? .windows : .linux
        #expect(EditorGameExport.unbuildableReason(platform: other, architecture: .current) != nil)
        let otherArch: BuildArchitecture = BuildArchitecture.current == .arm64 ? .x86_64 : .arm64
        #if os(macOS)
        #expect(EditorGameExport.unbuildableReason(platform: .macos, architecture: otherArch) == nil)
        #else
        #expect(EditorGameExport.unbuildableReason(platform: .current, architecture: otherArch) != nil)
        #endif
        #expect(GameExporter.outputFolderName(platform: .linux, architecture: .arm64, configuration: .debug) == "linux-arm64-debug")
        // Docker builds Linux only, for either architecture.
        #expect(GameExporter.unbuildableReason(platform: .macos, architecture: .current, useDocker: true) == "Docker builds Linux games only")
        if GameExporter.dockerExecutable != nil {
            #expect(GameExporter.unbuildableReason(platform: .linux, architecture: otherArch, useDocker: true) == nil)
        }
    }

    /// A Linux export bundles GLFW (from `ldd`'s output) and leaves system libraries alone.
    @Test func lddOutputNamesTheLibrariesToBundle() {
        let output = """
            \tlinux-vdso.so.1 (0x0000ffff9a1b2000)
            \tlibvulkan.so.1 => /lib/aarch64-linux-gnu/libvulkan.so.1 (0x0000ffff99f00000)
            \tlibglfw.so.3 => /lib/aarch64-linux-gnu/libglfw.so.3 (0x0000ffff99e80000)
            \tlibmissing.so.2 => not found
            \t/lib/ld-linux-aarch64.so.1 (0x0000ffff9a170000)
            """
        let libraries = GameExporter.sharedLibraries(inLDDOutput: output)
        #expect(libraries.map(\.name) == ["libvulkan.so.1", "libglfw.so.3"])
        #expect(libraries.last?.path == "/lib/aarch64-linux-gnu/libglfw.so.3")
        let bundled = libraries.filter { library in GameExporter.bundledLibraryPrefixes.contains { library.name.hasPrefix($0) } }
        #expect(bundled.map(\.name) == ["libglfw.so.3"])
    }

    /// A Windows export carries the build's DLLs, the Swift runtime's folder (found through
    /// swiftCore.dll on Path) and zlib's, each name once.
    @Test func windowsExportCollectsTheDLLsTheGameLoads() throws {
        let root = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        func make(_ folder: String, _ files: [String]) throws -> URL {
            let url = root.appendingPathComponent(folder, isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            for file in files { try Data().write(to: url.appendingPathComponent(file)) }
            return url
        }
        let bin = try make("bin", ["Engine.dll", "SampleGamePlayer.exe", "Engine.lib"])
        let swift = try make("swift", ["swiftCore.dll", "Foundation.dll", "Engine.dll", "notes.txt"])
        let zlib = try make("zlib/bin", ["zlib1.dll", "other.dll"])
        let empty = try make("empty", [])
        let path = [empty.path, swift.path].joined(separator: ";")

        let names = { (env: [String: String]) in GameExporter.windowsLibraries(builtIn: bin, environment: env).map(\.lastPathComponent) }
        let withZlibDir = GameExporter.windowsLibraries(builtIn: bin, environment: ["Path": path, "ZLIB_DIR": zlib.deletingLastPathComponent().path])
        // ZLIB_DIR\bin's z*.dll only; the build's Engine.dll wins over a same-named one elsewhere.
        #expect(withZlibDir.map(\.lastPathComponent) == ["Engine.dll", "Foundation.dll", "swiftCore.dll", "zlib1.dll"])
        #expect(withZlibDir.first?.deletingLastPathComponent().lastPathComponent == "bin")
        // Without ZLIB_DIR, zlib1.dll is looked up on Path.
        #expect(names(["PATH": path + ";" + zlib.path]) == ["Engine.dll", "Foundation.dll", "swiftCore.dll", "zlib1.dll"])
        // Nothing on Path: only the build's own DLLs.
        #expect(names([:]) == ["Engine.dll"])
        // vcpkg's zlib 1.4 builds libz.dll.
        let zlib14 = try make("zlib14/bin", ["libz.dll", "other.dll"])
        #expect(names(["Path": path, "ZLIB_DIR": zlib14.deletingLastPathComponent().path])
            == ["Engine.dll", "Foundation.dll", "swiftCore.dll", "libz.dll"])
        // Cross-compiled on a Mac: the runtime folder from the setup, not Path.
        let runtime = try make("runtime", ["swiftCore.dll", "vcruntime140.dll"])
        #expect(GameExporter.windowsLibraries(builtIn: bin, environment: ["Path": path], runtime: runtime).map(\.lastPathComponent)
            == ["Engine.dll", "swiftCore.dll", "vcruntime140.dll"])
    }

    /// Windows from a Mac: x86_64 only, and what's missing names the setup script.
    @Test func windowsCrossCompilingOnAMac() throws {
        #expect(BuildArchitecture.x86_64.canBuild(for: .windows) == (CookPlatform.current == .macos || BuildArchitecture.current == .x86_64 && CookPlatform.current == .windows))
        #expect(EditorPackagingCLI.defaultArchitecture(for: .windows) == (CookPlatform.current == .macos ? .x86_64 : .current))
        let home = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: home) }
        let missing = WindowsCrossToolchain.discover(environment: [:], home: home, host: .macos)
        #expect(missing.problem?.contains(WindowsCrossToolchain.setupScript) == true)
        #expect(missing.root.path == home.appendingPathComponent(".acro-wintools").path)
        let linux = WindowsCrossToolchain.discover(environment: [:], home: home, host: .linux)
        #expect(linux.problem?.contains("Windows games are built on Windows") == true)
        // Set up: the SDK, the installed bundle and the libraries.
        let root = home.appendingPathComponent("tools", isDirectory: true)
        for file in ["Windows.platform/Developer/SDKs/Windows.sdk/usr/lib/swift/windows/Swift.swiftmodule/x", "runtime/swiftCore.dll",
                     "deps/vulkan/Lib/vulkan-1.lib", "deps/glfw/lib/glfw3.lib", "deps/zlib/lib/zlib.lib"] {
            let url = root.appendingPathComponent(file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url)
        }
        try FileManager.default.createDirectory(at: home.appendingPathComponent("Library/org.swift.swiftpm/swift-sdks/acro-windows-x86_64.artifactbundle"),
                                                withIntermediateDirectories: true)
        try Data("6.4.2\n".utf8).write(to: root.appendingPathComponent("swift-version"))
        let swift = home.appendingPathComponent("swift")
        let ready = WindowsCrossToolchain.discover(environment: ["ACRO_WINTOOLS": root.path, "SWIFT": swift.path], home: home, host: .macos,
                                                   swiftVersion: { _ in "6.4.2" })
        #expect(ready.problem == nil)
        #expect(ready.buildEnvironment.first == "ENGINE_WINDOWS=1")
        let mismatch = WindowsCrossToolchain.discover(environment: ["ACRO_WINTOOLS": root.path, "SWIFT": swift.path], home: home, host: .macos,
                                                      swiftVersion: { _ in "6.5.0" })
        #expect(mismatch.problem?.contains("must be the same release") == true)
    }

    @Test func commandLineCooks() throws {
        let session = makeSession()
        let root = try projectWithScene(session)
        let out = root.appendingPathComponent("CLI")
        #expect(EditorPackagingCLI.handles(["--cook", root.path]))
        #expect(!EditorPackagingCLI.handles(["scene.json"]))
        #expect(EditorPackagingCLI.run(["--cook", root.path, "--scenes", "Main.scene", "--platform", "linux", "--out", out.path]) == 0)
        let pack = try AssetPack(url: out.appendingPathComponent("BuildGameTestsGame.pack"))
        #expect(pack.manifest.platform == .linux && pack.manifest.textureFamily == .bc)
        #expect(EditorPackagingCLI.run(["--cook", root.path, "--gpu", "pvrtc"]) == 1)
        #expect(EditorPackagingCLI.run(["--cook"]) == 1)
    }

    /// The shared engine build cache (the engine's EngineBuildCache): on by default, off per export.
    @Test func engineCacheCanBeTurnedOffPerExport() throws {
        let arguments = try JSONDecoder().decode(GameBuildCommand.Arguments.self, from: Data(#"{"engineCache": false}"#.utf8))
        #expect(arguments.engineCache == false)
        #expect(try JSONDecoder().decode(GameBuildCommand.Arguments.self, from: Data("{}".utf8)).engineCache == nil)
        #expect(EditorPackagingCLI.usage.contains("--no-engine-cache") && EditorPackagingCLI.usage.contains("ACRO_ENGINE_CACHE"))
        #expect(GameBuildCommand.doc.contains("engineCache"))
    }

    /// The whole export, as Build Game runs it: BUILD_GAME_EXPORT_TEST=1 (a release build), on the
    /// samples repository's SampleGame (`ACRO_SAMPLES`, else ../samples).
    @Test(.enabled(if: ProcessInfo.processInfo.environment["BUILD_GAME_EXPORT_TEST"] == "1" && samplesCheckout != nil))
    func exportsSampleGame() throws {
        let project = try Project.open(at: try #require(samplesCheckout).appendingPathComponent("Projects/SampleGame"))
        let database = AssetDatabase(project: project)
        database.scan()
        let out = temporaryFolder()
        let options = try GameExporter.options(for: project, output: out)
        let report = try GameExporter.prepare(database: database, options: options).run()
        #expect(FileManager.default.isExecutableFile(atPath: report.executablePath))
        #expect(FileManager.default.fileExists(atPath: report.packPath))
        #expect(report.linking == "static")
    }
}

/// The Export Game dialog (ExportDialog.swift): its choice becomes `game.build`'s arguments, and
/// platforms or architectures this machine can't build disable Export with the reason.
@MainActor @Suite struct ExportDialogTests {
    @Test func choiceDrivesTheBuildArguments() throws {
        let session = makeSession()
        try session.commands.run(ProjectNewCommand.self, .init(path: temporaryFolder().appendingPathComponent("ExportDialogTestsGame").path))
        let dialog = ExportDialog(session: session)
        #expect(dialog.choice == ExportDialog.Choice())
        #expect(dialog.unavailableReason == nil)
        let other: CookPlatform = CookPlatform.current == .linux ? .windows : .linux
        dialog.select(.init(platform: other))
        #expect(dialog.unavailableReason?.contains("are built on") == true)
        dialog.select(.init(configuration: .debug))
        #expect(dialog.unavailableReason == nil)
        let arguments = dialog.choice.arguments
        #expect(arguments.platform == .current && arguments.configuration == .debug && arguments.architecture == .current)
        // Linux from another platform builds in Docker, for either architecture.
        dialog.setPlatform(.linux)
        if CookPlatform.current != .linux {
            #expect(dialog.choice.useDocker)
            dialog.select(.init(platform: .linux, architecture: .x86_64, useDocker: true))
            #expect(dialog.choice.arguments.docker == true && dialog.choice.arguments.architecture == .x86_64)
            #expect(dialog.unavailableReason == nil || dialog.unavailableReason?.contains("Docker") == true)
        }
        dialog.setPlatform(.current)
        #expect(!dialog.choice.useDocker || CookPlatform.current == .linux)
        // The output folder: empty is the default, a relative path is in the project.
        dialog.select(.init(configuration: .debug))
        #expect(dialog.outputFolder?.lastPathComponent == GameExporter.outputFolderName(platform: .current, architecture: .current,
                                                                                         configuration: .debug))
        dialog.setOutput("  Exports/Mine ")
        #expect(dialog.choice.output == "Exports/Mine")
        #expect(dialog.outputFolder?.path.hasSuffix("/Exports/Mine") == true, "\(dialog.outputFolder?.path ?? "nil")")
        dialog.setOutput("")
        #expect(dialog.choice.output == nil)
        // Remembered for next time once exported.
        session.gameExport.lastChoice = dialog.choice
        #expect(ExportDialog(session: session).choice.configuration == .debug)
    }
}
