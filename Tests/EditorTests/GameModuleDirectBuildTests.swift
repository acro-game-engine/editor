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

    // MARK: Pure parts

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
        let library = try targets(#"{"name": "Game", "path": "Sources/Game", "target_dependencies": ["Kit"]}"#,
                                  extra: #", {"name": "Kit", "path": "Sources/Kit"}"#)
        #expect(library.directBlocker?.contains("library targets (Kit)") == true)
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
        #expect(try facts(#"{"name": "Game", "type": "regular", "settings": [{"tool": "swift"}]}"#).blocker == "the target has build settings")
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
