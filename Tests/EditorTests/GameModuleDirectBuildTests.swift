import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineAssets

// The reload loop (GameModuleFastBuild.swift, GameSourceWatch.swift): a new project's first
// build compiled directly against the host's engine modules instead of SwiftPM building the
// engine again; fast builds following files added to and removed from the game target; which
// saves start a reload and when; the manifest and package facts that decide whether a direct
// first build is possible; and reloading on save being the editor's default.

private let packageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

private func temporaryFolder(_ name: String) -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("GameModuleDirectBuildTests-\(name)-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
@Suite struct GameModuleDirectBuildTests {
    // MARK: First build against the host's modules

    /// A freshly scaffolded project builds with one swiftc call against this package's own
    /// `.build/debug` modules (what the editor run from there has), never `swift build`; the
    /// module loads with the generated script registry's scripts; files added and removed
    /// later are compiled without SwiftPM too.
    @Test func scaffoldedProjectBuildsAgainstTheHostsModules() throws {
        let host = try #require(GameModuleHost.at(packageRoot.appendingPathComponent(".build/debug", isDirectory: true)),
                                "the test build's modules (swift build builds Engine)")
        #expect(host.compilerArguments.contains("-I"))
        let folder = temporaryFolder("Scaffold")
        defer { try? FileManager.default.removeItem(at: folder) }
        var project = try Project.create(at: folder.appendingPathComponent("Direct Game"))
        let target = try #require(try ProjectScaffold.write(into: &project, engine: testEnginePackage).target)
        let sources = project.root.appendingPathComponent("Sources/\(target)", isDirectory: true)
        let builder = GameModuleBuilder(packageURL: project.root, target: target, configuration: "debug")
        let describeStart = Date()
        #expect(builder.canBuildDirectly(host: host))
        print("GameModuleDirectBuildTests: describe + dump-package \(String(format: "%.2f", Date().timeIntervalSince(describeStart))) s")

        func build(_ name: String) throws -> LoadedGameModule {
            _ = try builder.updateScriptRegistry()
            let library = try GameModuleLoader.uniqueCopyURL(for: URL(fileURLWithPath: "\(target)-\(name).\(GameModuleLoader.libraryExtension)"))
            let outcome = builder.buildModule(to: library, allowFull: false, host: host)
            #expect(outcome.error == nil, "\(outcome.build.output)")
            #expect(outcome.mode == .swiftc)
            print("GameModuleDirectBuildTests: \(name) build \(String(format: "%.2f", outcome.build.seconds)) s")
            return try GameModuleLoader.load(library, copy: false)
        }

        let first = try build("first")
        #expect(first.module.name == target)
        #expect(first.module.componentNames == ["Spinner"])
        #expect(builder.cachedPlan?.arguments.contains("-I") == true)
        #expect(!FileManager.default.fileExists(atPath: project.root.appendingPathComponent(".build/debug").path),
                "SwiftPM didn't build the game package")

        // A new script file: in the next build, without SwiftPM.
        let hopper = sources.appendingPathComponent("Hopper.swift")
        try "import Engine\n\nstruct Hopper: Script {\n    var height: Float = 1\n    mutating func update(_ context: ScriptContext) {}\n}\n"
            .write(to: hopper, atomically: true, encoding: .utf8)
        let second = try build("added")
        #expect(Set(second.module.componentNames) == ["Spinner", "Hopper"])

        // And removed again.
        try FileManager.default.removeItem(at: hopper)
        let third = try build("removed")
        #expect(third.module.componentNames == ["Spinner"])
        #expect(!FileManager.default.fileExists(atPath: project.root.appendingPathComponent(".build/debug").path))
    }

    /// Without the host's modules a direct-only build says why instead of running SwiftPM.
    @Test func directOnlyBuildWithoutHostModulesExplains() throws {
        let folder = temporaryFolder("NoHost")
        defer { try? FileManager.default.removeItem(at: folder) }
        var project = try Project.create(at: folder.appendingPathComponent("No Host Game"))
        let target = try #require(try ProjectScaffold.write(into: &project, engine: testEnginePackage).target)
        let builder = GameModuleBuilder(packageURL: project.root, target: target, configuration: "debug")
        #expect(GameModuleHost.at(folder) == nil)
        #expect(!builder.canBuildDirectly(host: nil))
        let outcome = builder.buildModule(to: folder.appendingPathComponent("x.dylib"), allowFull: false, host: nil)
        #expect(outcome.error == .unsupported)
        #expect(outcome.fallbackReason?.contains("engine modules weren't found") == true)
    }

    /// The copy of the modules an installed editor ships (GameModuleBundle), made from this
    /// build's: relocatable (moved after it was written), and enough to compile and load a new
    /// project's game code with no engine package anywhere in the arguments.
    @Test func bundledModulesBuildAScaffoldedProject() throws {
        let products = packageRoot.appendingPathComponent(".build/debug", isDirectory: true)
        let source = try #require(GameModuleHost.at(products), "the test build's modules")
        let folder = temporaryFolder("Bundle")
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = folder.appendingPathComponent("first/EngineModules", isDirectory: true)
        let bundle = try GameModuleBundle.write(from: source, to: written, configuration: "debug")
        #expect(bundle.swiftModules.contains("Engine") && bundle.swiftModules.contains("EngineCore"))
        #expect(!bundle.swiftModules.contains("EditorCore"), "only what `import Engine` loads")
        #expect(bundle.moduleMaps.contains("C/CZlib/module.modulemap"))
        // Moved: everything in it is relative.
        let app = folder.appendingPathComponent("Editor.app/Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: app.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Resources"), withIntermediateDirectories: true)
        let moved = app.appendingPathComponent("Resources/EngineModules", isDirectory: true)
        try FileManager.default.moveItem(at: written, to: moved)
        for map in bundle.moduleMaps {
            let text = try String(contentsOf: moved.appendingPathComponent(map), encoding: .utf8)
            #expect(!text.contains("\"/"), "\(map) has no absolute paths: \(text)")
        }
        let found = GameModuleHost.bundleCandidates(executableFolder: app.appendingPathComponent("MacOS", isDirectory: true))
            .lazy.compactMap(GameModuleHost.bundled(at:)).first
        let host = try #require(found)
        #expect(host.modules == moved.resolvingSymlinksInPath().standardizedFileURL.path && host.enginePackage == nil)
        #expect(!host.compilerArguments.contains { $0.contains(testEnginePackage.path) || $0.contains(products.path) })

        var project = try Project.create(at: folder.appendingPathComponent("Bundled Game"))
        let target = try #require(try ProjectScaffold.write(into: &project, engine: nil, editor: nil, editorPackage: nil, modules: host).target)
        let manifest = try String(contentsOf: project.root.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(manifest.contains("exact: \"\(EngineVersion.current)\""), "no checkout: the engine's release")
        let builder = GameModuleBuilder(packageURL: project.root, target: target, configuration: "debug")
        _ = try builder.updateScriptRegistry()
        let library = try GameModuleLoader.uniqueCopyURL(for: URL(fileURLWithPath: "\(target)-bundled.\(GameModuleLoader.libraryExtension)"))
        let outcome = builder.buildModule(to: library, allowFull: false, host: host)
        #expect(outcome.error == nil && outcome.mode == .swiftc, "\(outcome.fallbackReason ?? "") \(outcome.build.output)")
        print("GameModuleDirectBuildTests: bundled first build \(String(format: "%.2f", outcome.build.seconds)) s")
        let loaded = try GameModuleLoader.load(library, copy: false)
        #expect(loaded.module.componentNames == ["Spinner"])
        #expect(!FileManager.default.fileExists(atPath: project.root.appendingPathComponent(".build/debug").path))
    }

    /// A game with library targets in its own package (one with Swift settings) builds without
    /// SwiftPM: each library with one swiftc call, dependencies first, then the game against
    /// them; a change in a library recompiles it (and what follows), not SwiftPM.
    @Test func libraryTargetsBuildDirectly() throws {
        let host = try #require(GameModuleHost.at(packageRoot.appendingPathComponent(".build/debug", isDirectory: true)))
        let folder = temporaryFolder("Libraries")
        defer { try? FileManager.default.removeItem(at: folder) }
        let root = folder.appendingPathComponent("libgame", isDirectory: true)
        let fm = FileManager.default
        for name in ["Game", "Kit", "Base"] {
            try fm.createDirectory(at: root.appendingPathComponent("Sources/\(name)"), withIntermediateDirectories: true)
        }
        try """
            // swift-tools-version: 6.0
            import PackageDescription
            let package = Package(
                name: "libgame", platforms: [.macOS(.v14)],
                dependencies: [.package(path: \(ProjectScaffold.literal(testEnginePackage.path)))],
                targets: [
                    .target(name: "Base", dependencies: [.product(name: "Engine", package: "engine")],
                            swiftSettings: [.define("BASE_FLAG"), .define("DEBUG_ONLY", .when(configuration: .debug))]),
                    .target(name: "Kit", dependencies: ["Base"], swiftSettings: [.unsafeFlags(["-DKIT_FLAG"])]),
                    .target(name: "Game", dependencies: ["Kit", .product(name: "Engine", package: "engine")]),
                ]
            )
            """.write(to: root.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        try """
            import Engine
            #if BASE_FLAG && DEBUG_ONLY
            public let baseSpeed: Float = 2
            #endif
            """.write(to: root.appendingPathComponent("Sources/Base/Base.swift"), atomically: true, encoding: .utf8)
        try """
            import Base
            #if KIT_FLAG
            public func kitSpeed() -> Float { baseSpeed * 2 }
            #endif
            """.write(to: root.appendingPathComponent("Sources/Kit/Kit.swift"), atomically: true, encoding: .utf8)
        try """
            import Engine
            import Kit
            public struct Mover: Script {
                public var speed: Float = kitSpeed()
                public init() {}
                public mutating func update(_ context: ScriptContext) {}
            }
            """.write(to: root.appendingPathComponent("Sources/Game/Mover.swift"), atomically: true, encoding: .utf8)
        let builder = GameModuleBuilder(packageURL: root, target: "Game", configuration: "debug")
        let targets = try builder.describeTargets()
        #expect(targets.libraryTargets == ["Base", "Kit"] && targets.directBlocker == nil)
        #expect(builder.canBuildDirectly(host: host))

        func build(_ name: String) throws -> (GameModuleBuildOutcome, LoadedGameModule) {
            _ = try builder.updateScriptRegistry()
            let library = try GameModuleLoader.uniqueCopyURL(for: URL(fileURLWithPath: "Game-\(name).\(GameModuleLoader.libraryExtension)"))
            let outcome = builder.buildModule(to: library, allowFull: false, host: host)
            #expect(outcome.error == nil && outcome.mode == .swiftc, "\(outcome.fallbackReason ?? "") \(outcome.build.output)")
            print("GameModuleDirectBuildTests: libraries \(name) build \(String(format: "%.2f", outcome.build.seconds)) s")
            return (outcome, try GameModuleLoader.load(library, copy: false))
        }
        let (_, first) = try build("first")
        #expect(first.module.componentNames == ["Mover"])
        let objects = builder.directLibrariesFolder
        #expect(fm.fileExists(atPath: objects.appendingPathComponent("Base.o").path) && fm.fileExists(atPath: objects.appendingPathComponent("Kit.swiftmodule").path))
        #expect(!fm.fileExists(atPath: root.appendingPathComponent(".build/debug").path), "SwiftPM built nothing")

        // Unchanged libraries aren't compiled again; a changed one is (and Kit after it). When
        // each was compiled is in the cache (the compiler leaves an unchanged object alone).
        func compiled() throws -> [String: Double] {
            let data = try Data(contentsOf: builder.cacheFolder.appendingPathComponent("debug-Game.json"))
            let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            return try #require(json["librariesBuilt"] as? [String: Double])
        }
        let firstCompiles = try compiled()
        #expect(Set(firstCompiles.keys) == ["Base", "Kit"])
        try "import Engine\nimport Kit\npublic struct Mover: Script {\n    public var speed: Float = kitSpeed()\n    public var extra = 1\n    public init() {}\n    public mutating func update(_ context: ScriptContext) {}\n}\n"
            .write(to: root.appendingPathComponent("Sources/Game/Mover.swift"), atomically: true, encoding: .utf8)
        _ = try build("game-only")
        #expect(try compiled() == firstCompiles)
        Thread.sleep(forTimeInterval: 1.1)
        try "import Engine\n#if BASE_FLAG && DEBUG_ONLY\npublic let baseSpeed: Float = 3\n#endif\n"
            .write(to: root.appendingPathComponent("Sources/Base/Base.swift"), atomically: true, encoding: .utf8)
        _ = try build("library-changed")
        let again = try compiled()
        #expect(again["Base"]! > firstCompiles["Base"]! && again["Kit"]! > firstCompiles["Kit"]!)

        // An error in a library is the answer, not a reason to run SwiftPM.
        try "import Engine\npublic let baseSpeed: Float = nope\n"
            .write(to: root.appendingPathComponent("Sources/Base/Base.swift"), atomically: true, encoding: .utf8)
        let broken = builder.buildModule(to: folder.appendingPathComponent("broken.dylib"), allowFull: false, host: host)
        #expect(broken.mode == .swiftc && broken.fallbackReason == nil)
        #expect(broken.build.output.contains("Base.swift") && broken.error != nil)
        #expect(!fm.fileExists(atPath: root.appendingPathComponent(".build/debug").path))
    }

    // MARK: Pure parts

    @Test func bundleIsFoundBesideTheExecutableOrInTheAppsResources() throws {
        let folder = temporaryFolder("Discovery")
        defer { try? FileManager.default.removeItem(at: folder) }
        let fm = FileManager.default
        func makeBundle(at url: URL) throws {
            try fm.createDirectory(at: url.appendingPathComponent("Engine.swiftmodule"), withIntermediateDirectories: true)
            try fm.createDirectory(at: url.appendingPathComponent("C/CZlib"), withIntermediateDirectories: true)
            let bundle = GameModuleBundle(engineVersion: "1.0.0", compiler: "swift", configuration: "release", swiftModules: ["Engine"],
                                          moduleMaps: ["C/CZlib/module.modulemap"], includes: ["C/CZlib"])
            try JSONEncoder().encode(bundle).write(to: url.appendingPathComponent(GameModuleBundle.manifestName))
        }
        // macOS: Editor.app/Contents/MacOS/Editor, modules in Contents/Resources/EngineModules.
        let macOS = folder.appendingPathComponent("Editor.app/Contents", isDirectory: true)
        try makeBundle(at: macOS.appendingPathComponent("Resources/EngineModules"))
        let fromApp = GameModuleHost.bundleCandidates(executableFolder: macOS.appendingPathComponent("MacOS")).lazy.compactMap(GameModuleHost.bundled(at:)).first
        let resources = macOS.appendingPathComponent("Resources/EngineModules").resolvingSymlinksInPath().standardizedFileURL.path
        #expect(fromApp?.modules == resources)
        #expect(fromApp?.compilerArguments.prefix(2) == ["-I", resources])
        #expect(fromApp?.compilerArguments.contains("-fmodule-map-file=\(resources)/C/CZlib/module.modulemap") == true)
        #expect(fromApp?.compilerArguments.contains("-I\(resources)/C/CZlib") == true)
        // Linux / Windows: EngineModules beside the executable; `at` takes a bundle too.
        let flat = folder.appendingPathComponent("Acro-1.0.0-linux-x86_64", isDirectory: true)
        try makeBundle(at: flat.appendingPathComponent("EngineModules"))
        let besides = GameModuleHost.bundleCandidates(executableFolder: flat).lazy.compactMap(GameModuleHost.bundled(at:)).first
        #expect(besides?.modules.hasSuffix("Acro-1.0.0-linux-x86_64/EngineModules") == true)
        #expect(GameModuleHost.at(flat.appendingPathComponent("EngineModules")) == besides)
        // No manifest, or no Engine module: not a bundle.
        try fm.removeItem(at: flat.appendingPathComponent("EngineModules/Engine.swiftmodule"))
        #expect(GameModuleHost.bundled(at: flat.appendingPathComponent("EngineModules")) == nil)
        #expect(GameModuleHost.bundled(at: folder) == nil)
    }

    @Test func moduleMapsAreRelocated() {
        let folders: Set<String> = ["/e/Sources/CQuic/include"]
        // SwiftPM's generated map: an absolute umbrella header, which includes ../vendor/x.h (the
        // dependency scan lists it): both come along, at the same places relative to each other.
        let audio = GameModuleBundle.relocate(moduleMap: "module CAudio {\numbrella header \"/e/Sources/CAudio/include/CAudio.h\"\nexport *\n}",
                                              at: "/b/GeneratedModuleMaps",
                                              files: ["/b/GeneratedModuleMaps/CAudio.modulemap", "/e/Sources/CAudio/include/CAudio.h",
                                                      "/e/Sources/CAudio/include/../vendor/stb_vorbis.h"],
                                              isFolder: folders.contains)
        #expect(audio.text == "module CAudio {\numbrella header \"include/CAudio.h\"\nexport *\n}")
        #expect(audio.copies == [.init(source: "/e/Sources/CAudio/include/CAudio.h", destination: "include/CAudio.h", isFolder: false),
                                 .init(source: "/e/Sources/CAudio/vendor/stb_vorbis.h", destination: "vendor/stb_vorbis.h", isFolder: false)])
        #expect(audio.includes == ["include"])
        // An absolute umbrella folder.
        let quic = GameModuleBundle.relocate(moduleMap: "module CQuic {\numbrella \"/e/Sources/CQuic/include\"\nexport *\n}",
                                             at: "/b/GeneratedModuleMaps", files: ["/e/Sources/CQuic/include/acro_quic.h"], isFolder: folders.contains)
        #expect(quic.text == "module CQuic {\numbrella \".\"\nexport *\n}")
        #expect(quic.copies.first == .init(source: "/e/Sources/CQuic/include", destination: ".", isFolder: true))
        #expect(quic.includes == ["."])
        // A system library's map: a relative header stays as it is; `link` isn't a path.
        let zlib = GameModuleBundle.relocate(moduleMap: "module CZlib [system] {\n    header \"shim.h\"\n    link \"z\"\n    export *\n}\n",
                                             at: "/e/Sources/CZlib", files: ["/e/Sources/CZlib/module.modulemap", "/e/Sources/CZlib/shim.h"],
                                             isFolder: folders.contains)
        #expect(zlib.text == "module CZlib [system] {\n    header \"shim.h\"\n    link \"z\"\n    export *\n}\n")
        #expect(zlib.copies == [.init(source: "/e/Sources/CZlib/shim.h", destination: "shim.h", isFolder: false)])
        // Paths in several places, and out of the map's folder: all under their common folder.
        let mixed = GameModuleBundle.relocate(moduleMap: """
            module M {
              header "/x/include/a.h"
              private header "../shared/c.h"
              textual header "/x/other/d.h"
            }
            """, at: "/x/map", isFolder: { _ in false })
        #expect(mixed.text.contains("header \"include/a.h\"") && mixed.text.contains("private header \"shared/c.h\"")
                && mixed.text.contains("textual header \"other/d.h\""))
        #expect(mixed.copies.map(\.destination) == ["include/a.h", "shared/c.h", "other/d.h"])
    }

    @Test func dependencyScanOutputNamesModules() throws {
        let json = """
            {"mainModuleName": "Scan", "modules": [
              {"swift": "Scan"}, {"modulePath": "Scan.swiftmodule", "details": {"swift": {}}},
              {"swiftPrebuiltExternal": "Engine"}, {"modulePath": "/b/Engine.swiftmodule", "details": {"swiftPrebuiltExternal": {"compiledModulePath": "/b/Engine.swiftmodule/arm64-apple-macos.swiftmodule"}}},
              {"clang": "CZlib"}, {"modulePath": "CZlib.pcm", "sourceFiles": ["/e/Sources/CZlib/shim.h"], "details": {"clang": {"moduleMapPath": "/e/Sources/CZlib/module.modulemap"}}}
            ]}
            """
        let found = try GameModuleBundle.scannedDependencies(json: Data(json.utf8))
        #expect(found.swift.map(\.name) == ["Engine"] && found.swift.first?.path == "/b/Engine.swiftmodule/arm64-apple-macos.swiftmodule")
        #expect(found.clang.map(\.name) == ["CZlib"] && found.clang.first?.map == "/e/Sources/CZlib/module.modulemap")
        #expect(found.clang.first?.files == ["/e/Sources/CZlib/shim.h"])
    }

    @Test func currentSourcesFollowTheFolder() {
        let plan = GameModuleBuildPlan(target: "Game", arguments: ["swiftc"],
                                       sources: ["/p/.build/gen/resource_bundle_accessor.swift", "/p/Sources/Game/A.swift", "/p/Sources/Game/Old.swift"])
        let now = plan.currentSources(folder: "/p/Sources/Game", folderFiles: ["/p/Sources/Game/A.swift", "/p/Sources/Game/New.swift", "/p/Sources/Game/Skip.swift"],
                                      excluded: ["/p/Sources/Game/Skip.swift"], exists: { _ in true })
        #expect(now == ["/p/.build/gen/resource_bundle_accessor.swift", "/p/Sources/Game/A.swift", "/p/Sources/Game/New.swift"])
        let gone = plan.currentSources(folder: "/p/Sources/Game", folderFiles: ["/p/Sources/Game/A.swift"], excluded: [], exists: { _ in false })
        #expect(gone == ["/p/Sources/Game/A.swift"])
    }

    @Test func directPlanFlags() throws {
        let host = GameModuleHost(modules: "/e/.build/debug", enginePackage: "/e", compilerArguments: ["-I", "/e/.build/debug"])
        let library = GameModuleBuildPlan.direct(target: "My_Game", sources: ["/p/Sources/My_Game/B.swift", "/p/Sources/My_Game/A.swift"], host: host,
                                                 configuration: "debug", packageName: "My Game", swiftVersion: 6)
        #expect(library.sources == ["/p/Sources/My_Game/A.swift", "/p/Sources/My_Game/B.swift"])
        #expect(library.arguments.contains("-parse-as-library"))
        #expect(library.arguments.split(separator: "-package-name").last?.first == "My_Game")
        #expect(library.arguments.contains("-Onone") && library.arguments.contains("-DDEBUG"))
        #expect(Array(library.arguments.suffix(2)) == ["-I", "/e/.build/debug"])
        let release = GameModuleBuildPlan.direct(target: "G", sources: ["/p/main.swift"], host: host, configuration: "release",
                                                 packageName: "G", swiftVersion: 5)
        #expect(!release.arguments.contains("-parse-as-library") && release.arguments.contains("-O"))
        #expect(release.arguments.split(separator: "-swift-version").last?.first == "5")
        // Target settings and library modules' folder; a library's command emits its module and one object.
        let settings = GameTargetSettings(swiftFlags: ["-DKIT"], linkFlags: ["-lz"], languageMode: "5")
        let kit = GameModuleBuildPlan.direct(target: "Kit", sources: ["/p/Sources/Kit/K.swift"], host: host, configuration: "debug",
                                             packageName: "p", swiftVersion: 6, settings: settings, searchPaths: ["/p/.build/game-modules/debug-libraries"])
        #expect(kit.arguments.split(separator: "-swift-version").last?.first == "5")
        #expect(Array(kit.arguments.suffix(6)) == ["-I", "/e/.build/debug", "-I", "/p/.build/game-modules/debug-libraries", "-DKIT", "-lz"])
        let command = kit.libraryCommand(sources: ["/p/Sources/Kit/K.swift"], folder: URL(fileURLWithPath: "/out"))
        #expect(Array(command.suffix(4)) == ["-emit-module-path", "/out/Kit.swiftmodule", "-o", "/out/Kit.o"])
        #expect(command.contains("-whole-module-optimization") && command.contains("-c") && command.contains("/p/Sources/Kit/K.swift"))
    }

    @Test func packageDescriptionDecidesWhetherADirectBuildIsPossible() throws {
        func targets(_ game: String, extra: String = "") throws -> GamePackageTargets {
            let json = """
                {"targets": [\(game)\(extra),
                  {"name": "Engine", "path": "/e/Sources/Engine", "target_dependencies": ["CZlib"]},
                  {"name": "CZlib", "path": "/e/Sources/CZlib"}]}
                """
            return try GamePackageTargets.from(description: Data(json.utf8), target: "Game", packageURL: URL(fileURLWithPath: "/p"))
        }
        let plain = try targets(#"{"name": "Game", "path": "Sources/Game", "product_dependencies": ["Engine"], "module_type": "SwiftTarget", "sources": ["B.swift", "A.swift", "notes.txt"]}"#)
        #expect(plain.directBlocker == nil)
        #expect(plain.sources == ["/p/Sources/Game/A.swift", "/p/Sources/Game/B.swift"])
        let library = try targets(#"{"name": "Game", "path": "Sources/Game", "target_dependencies": ["Kit"], "sources": ["G.swift"]}"#,
                                  extra: #", {"name": "Kit", "path": "Sources/Kit", "product_dependencies": ["Engine"], "sources": ["K.swift"]}"#)
        #expect(library.directBlocker == nil && library.libraryTargets == ["Kit"])
        #expect(library.librarySources == ["Kit": ["/p/Sources/Kit/K.swift"]])
        let clangLibrary = try targets(#"{"name": "Game", "path": "Sources/Game", "target_dependencies": ["CKit"], "sources": []}"#,
                                       extra: #", {"name": "CKit", "path": "Sources/CKit", "module_type": "ClangTarget", "sources": ["k.c"]}"#)
        #expect(clangLibrary.directBlocker == "its library target CKit isn't a Swift target (ClangTarget)")
        let libraryUsesPackage = try targets(#"{"name": "Game", "path": "Sources/Game", "target_dependencies": ["Kit"], "sources": []}"#,
                                             extra: #", {"name": "Kit", "path": "Sources/Kit", "product_dependencies": ["Collections"], "sources": []}"#)
        #expect(libraryUsesPackage.directBlocker?.contains("library target Kit uses another package's product (Collections)") == true)
        let other = try targets(#"{"name": "Game", "path": "Sources/Game", "product_dependencies": ["Engine", "Collections"]}"#)
        #expect(other.directBlocker?.contains("Collections") == true)
        let resources = try targets(#"{"name": "Game", "path": "Sources/Game", "resources": [{"path": "a.png"}]}"#)
        #expect(resources.directBlocker == "it has resources")
    }

    @Test func manifestFactsFromDumpPackage() throws {
        func facts(_ target: String, root: String = "") throws -> GameModuleBuilder.ManifestFacts {
            let json = """
                {"toolsVersion": {"_version": "6.0.0"}, "platforms": [{"platformName": "macos", "version": "14.0"}]\(root),
                 "targets": [\(target)]}
                """
            return try GameModuleBuilder.ManifestFacts.from(dump: Data(json.utf8), target: "Game")
        }
        let plain = try facts(#"{"name": "Game", "type": "regular", "settings": [], "resources": [], "pluginUsages": null}"#)
        #expect(plain == .init(swiftVersion: 6, macOSVersion: "14.0", blocker: nil))
        #expect(try facts(#"{"name": "Game", "type": "regular", "settings": [{"tool": "swift"}]}"#).blocker?.hasPrefix("the target has build settings") == true)
        // Swift and linker settings are passed on, for this configuration and platform.
        let settings = #"""
            {"name": "Game", "type": "regular", "settings": [
              {"tool": "swift", "kind": {"define": {"_0": "A"}}},
              {"tool": "swift", "kind": {"define": {"_0": "ONLY_RELEASE"}}, "condition": {"config": "release", "platformNames": []}},
              {"tool": "swift", "kind": {"define": {"_0": "ONLY_ELSEWHERE"}}, "condition": {"platformNames": ["nowhere"]}},
              {"tool": "swift", "kind": {"unsafeFlags": {"_0": ["-Xfrontend", "-warn-long-function-bodies=200"]}}},
              {"tool": "swift", "kind": {"enableUpcomingFeature": {"_0": "ExistentialAny"}}},
              {"tool": "swift", "kind": {"swiftLanguageMode": {"_0": "5"}}},
              {"tool": "linker", "kind": {"linkedLibrary": {"_0": "z"}}}]}
            """#
        let passed = try facts(settings)
        #expect(passed.blocker == nil)
        #expect(passed.settings?["Game"] == GameTargetSettings(swiftFlags: ["-DA", "-Xfrontend", "-warn-long-function-bodies=200",
                                                                            "-enable-upcoming-feature", "ExistentialAny"],
                                                               linkFlags: ["-lz"], languageMode: "5"))
        #expect(try facts(#"{"name": "Game", "type": "regular", "settings": [{"tool": "c", "kind": {"headerSearchPath": {"_0": "x"}}}]}"#)
            .blocker == "the target has build settings: it has C/C++ settings (headerSearchPath)")
        // Library targets' too.
        let json = #"""
            {"toolsVersion": {"_version": "6.0.0"}, "targets": [
              {"name": "Game", "type": "regular"},
              {"name": "Kit", "type": "regular", "resources": [{"rule": "process"}]}]}
            """#
        #expect(try GameModuleBuilder.ManifestFacts.from(dump: Data(json.utf8), target: "Game", libraries: ["Kit"]).blocker
                == "library target Kit has resources")
        #expect(try facts(#"{"name": "Game", "type": "regular"}"#, root: #", "swiftLanguageVersions": ["5"]"#).blocker != nil)
        #expect(try facts(#"{"name": "Game", "type": "executable"}"#).blocker == "the target is a executable target")
        #expect(throws: GameModuleError.self) { try facts(#"{"name": "Other"}"#) }
    }

    // MARK: Saves

    @Test func savesStartOneReloadOnceQuiet() {
        var saves = GameSourceSaves()
        let folder = URL(fileURLWithPath: "/p/Sources/Game", isDirectory: true)
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        // Generated files, temp files and other extensions don't count.
        let ignored = saves.note([FileChange(.modified, ScriptRegistry.fileName), FileChange(.modified, ".A.swift.swp"),
                                  FileChange(.modified, "notes.md")], in: folder, at: t0)
        #expect(!ignored)
        #expect(!saves.isPending)
        let saved = saves.note([FileChange(.modified, "A.swift")], in: folder, at: t0)
        let renamed = saves.note([FileChange(.renamed(from: "Old.swift"), "New.swift")], in: folder, at: t0 + 0.05)
        #expect(saved && renamed)
        #expect(saves.pending == ["/p/Sources/Game/A.swift", "/p/Sources/Game/Old.swift", "/p/Sources/Game/New.swift"])
        // Not until quiet, not while a build runs.
        let r1 = saves.shouldReload(at: t0 + 0.1, busy: false, lastBuildStart: nil)
        #expect(!r1)
        let r2 = saves.shouldReload(at: t0 + 1, busy: true, lastBuildStart: nil)
        #expect(!r2)
        let r3 = saves.shouldReload(at: t0 + 1, busy: false, lastBuildStart: nil, modificationDate: { _ in t0 })
        #expect(r3)
        #expect(!saves.isPending)
        let r4 = saves.shouldReload(at: t0 + 2, busy: false, lastBuildStart: nil)
        #expect(!r4)
    }

    @Test func savesABuildAlreadyCompiledDontReloadAgain() {
        var saves = GameSourceSaves()
        let folder = URL(fileURLWithPath: "/p/Sources/Game", isDirectory: true)
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        saves.note([FileChange(.modified, "A.swift")], in: folder, at: t0)
        let r5 = saves.shouldReload(at: t0 + 1, busy: false, lastBuildStart: t0 + 0.5, modificationDate: { _ in t0 })
        #expect(!r5)
        saves.note([FileChange(.modified, "A.swift")], in: folder, at: t0 + 2)
        let r6 = saves.shouldReload(at: t0 + 3, busy: false, lastBuildStart: t0 + 0.5, modificationDate: { _ in t0 + 2 })
        #expect(r6)
        saves.note([FileChange(.created, "B.swift")], in: folder, at: t0 + 4)
        saves.reset()
        let r7 = saves.shouldReload(at: t0 + 5, busy: false, lastBuildStart: nil)
        #expect(!r7)
    }

    // MARK: Settings

    @Test func reloadOnSaveIsTheDefault() throws {
        #expect(EditorSettings().reloadGameOnSave)
        let old = try JSONDecoder().decode(EditorSettings.self, from: Data(#"{"snapTranslate": 1}"#.utf8))
        #expect(old.reloadGameOnSave, "prefs from before the setting reload on save")
        let off = try JSONDecoder().decode(EditorSettings.self, from: JSONEncoder().encode(EditorSettings(reloadGameOnSave: false)))
        #expect(!off.reloadGameOnSave)
    }

    @MainActor
    @Test func watchingFollowsTheSettings() throws {
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        let package = temporaryFolder("Watch")
        defer { try? FileManager.default.removeItem(at: package) }
        session.gameModule.configure(GameModuleSettings(target: "Game", package: package.path), base: package)
        defer { session.gameModule.configure(nil, base: package) }
        #expect(session.gameModule.isWatching, "on by default")
        session.editorSettings.reloadGameOnSave = false
        #expect(!session.gameModule.isWatching)
        session.gameModule.configure(GameModuleSettings(target: "Game", package: package.path, watch: true), base: package)
        #expect(session.gameModule.isWatching, "the project's setting wins over the editor's")
        session.gameModule.watchOverride = false
        #expect(!session.gameModule.isWatching, "--no-game-watch wins over both")
        session.gameModule.watchOverride = nil
        session.gameModule.configure(GameModuleSettings(library: "/x/Game.dylib"), base: package)
        #expect(!session.gameModule.isWatching, "a prebuilt library has no sources to watch")
    }
}
