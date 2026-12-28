import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore

// Rebuilding the engine modules an installed editor ships for another Swift toolchain
// (GameModuleRebuild.swift, GameModuleHost.swift in the engine; EngineModulesPreparation.swift):
// the cache key, the manifest and its recipes, capturing a recipe from SwiftPM's command line,
// reading swift-build's task store, choosing between the shipped modules and the cache, the lock
// and the atomic finish, and play never running without game code silently.

private func temporaryFolder(_ name: String) -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("EngineModulesRebuildTests-\(name)-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url.resolvingSymlinksInPath()
}

private let runnerToolchain = GameModuleToolchain(compiler: "swift-driver version: 1.168.6 Apple Swift version 6.4.4", sdk: "macosx27.0",
                                                  sdkVersion: "27.0")
private let localToolchain = GameModuleToolchain(compiler: "swift-driver version: 1.168.6 Apple Swift version 6.4.4", sdk: "macosx27.3",
                                                 sdkVersion: "27.3", sdkPath: "/SDKs/MacOSX27.3.sdk")

private func sampleBundle(recipes: [GameModuleRecipe]? = [GameModuleRecipe(module: "EngineCore", arguments: ["-module-name", "EngineCore"],
                                                                            sources: ["engine/Sources/EngineCore/A.swift"]),
                                                          GameModuleRecipe(module: "Engine", arguments: ["-module-name", "Engine"],
                                                                            sources: ["engine/Sources/Engine/B.swift"],
                                                                            dependencies: ["EngineCore"])]) -> GameModuleBundle {
    GameModuleBundle(engineVersion: "1.33.2", compiler: runnerToolchain.compiler, sdk: runnerToolchain.sdk, sdkVersion: runnerToolchain.sdkVersion,
                     configuration: "release", swiftModules: ["Engine", "EngineCore"], moduleMaps: ["C/CZlib/module.modulemap"],
                     includes: ["C/CZlib"], recipes: recipes, sourceFolder: "../EngineSource")
}

/// An installed editor's layout: <root>/EngineModules (manifest, Engine.swiftmodule, C/) and
/// <root>/EngineSource.
private func makeInstall(_ bundle: GameModuleBundle, in root: URL, source: Bool = true) throws -> URL {
    let fm = FileManager.default
    let folder = root.appendingPathComponent("EngineModules", isDirectory: true)
    try fm.createDirectory(at: folder.appendingPathComponent("Engine.swiftmodule"), withIntermediateDirectories: true)
    try fm.createDirectory(at: folder.appendingPathComponent("C/CZlib"), withIntermediateDirectories: true)
    try "module CZlib [system] {\n header \"shim.h\"\n}\n".write(to: folder.appendingPathComponent("C/CZlib/module.modulemap"), atomically: true, encoding: .utf8)
    try "#include <zlib.h>\n".write(to: folder.appendingPathComponent("C/CZlib/shim.h"), atomically: true, encoding: .utf8)
    try JSONEncoder().encode(bundle).write(to: folder.appendingPathComponent(GameModuleBundle.manifestName))
    if source {
        for recipe in bundle.recipes ?? [] {
            for file in recipe.sources {
                let url = root.appendingPathComponent("EngineSource").appendingPathComponent(file)
                try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try "public let x = 1\n".write(to: url, atomically: true, encoding: .utf8)
            }
        }
    }
    return folder
}

/// A compile that writes the module file the command names (what `swiftc -emit-module` would).
private let fakeCompile: @Sendable ([String], URL) -> GameModuleBuilder.StepResult = { command, _ in
    guard let index = command.firstIndex(of: "-emit-module-path") else { return .init(succeeded: false, output: "no output", seconds: 0) }
    FileManager.default.createFile(atPath: command[index + 1], contents: Data("module".utf8))
    return .init(succeeded: true, output: "", seconds: 0.01)
}

@Suite struct EngineModulesRebuildTests {
    // MARK: Key

    @Test func keyNamesEverythingTheBinaryModulesDependOn() {
        let bundle = sampleBundle()
        let key = GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain)
        #expect(key.contains("engine 1.33.2"))
        #expect(key.contains(localToolchain.compiler))
        #expect(key.contains("sdk macosx27.3 27.3"))
        #expect(key.contains("release"))
        // The same inputs give the same folder; each input changes it.
        let name = GameModuleRebuild.folderName(forKey: key)
        #expect(name.count == 16 && name.allSatisfy(\.isHexDigit))
        #expect(GameModuleRebuild.folderName(forKey: GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain)) == name)
        var otherSDK = localToolchain
        otherSDK.sdk = "macosx27.4"
        otherSDK.sdkVersion = "27.4"
        var otherCompiler = localToolchain
        otherCompiler.compiler += "-dev"
        var debug = bundle
        debug.configuration = "debug"
        var newer = bundle
        newer.engineVersion = "1.34.0"
        let keys = [GameModuleRebuild.key(bundle: bundle, toolchain: otherSDK), GameModuleRebuild.key(bundle: bundle, toolchain: otherCompiler),
                    GameModuleRebuild.key(bundle: debug, toolchain: localToolchain), GameModuleRebuild.key(bundle: newer, toolchain: localToolchain)]
        #expect(Set(keys.map(GameModuleRebuild.folderName(forKey:)) + [name]).count == 5)
        // Another build of the same version (the shipped modules differ): another folder.
        #expect(GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain, fingerprint: "a") != key)
        // Linux: no SDK.
        #expect(GameModuleRebuild.key(bundle: bundle, toolchain: GameModuleToolchain(compiler: "Swift version 6.4")).contains("no sdk"))
    }

    @Test func fingerprintFollowsTheShippedModules() throws {
        let root = temporaryFolder("Fingerprint")
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = try makeInstall(sampleBundle(), in: root)
        let module = folder.appendingPathComponent("Engine.swiftmodule/arm64-apple-macos.swiftmodule")
        try Data(count: 10).write(to: module)
        let first = GameModuleBundle.fingerprint(at: folder)
        #expect(GameModuleBundle.fingerprint(at: folder) == first)
        try Data(count: 11).write(to: module)
        #expect(GameModuleBundle.fingerprint(at: folder) != first)
    }

    @Test func sdkNameAndVersionComeFromSDKSettings() throws {
        let folder = temporaryFolder("SDK")
        defer { try? FileManager.default.removeItem(at: folder) }
        let sdk = folder.appendingPathComponent("MacOSX.sdk", isDirectory: true)
        try FileManager.default.createDirectory(at: sdk, withIntermediateDirectories: true)
        try #"{"CanonicalName": "macosx27.3", "Version": "27.3"}"#.write(to: sdk.appendingPathComponent("SDKSettings.json"), atomically: true, encoding: .utf8)
        #expect(GameModuleToolchain.sdkInfo(at: sdk)! == ("macosx27.3", "27.3"))
        // Without settings: from the folder's name.
        let named = folder.appendingPathComponent("MacOSX27.2.sdk", isDirectory: true)
        try FileManager.default.createDirectory(at: named, withIntermediateDirectories: true)
        #expect(GameModuleToolchain.sdkInfo(at: named)! == ("macosx27.2", "27.2"))
        #expect(localToolchain.summary == "Swift 6.4.4, SDK macosx27.3")
    }

    // MARK: Manifest and recipes

    @Test func manifestRoundTripsAndOlderManifestsStillRead() throws {
        let bundle = sampleBundle()
        let decoded = try JSONDecoder().decode(GameModuleBundle.self, from: JSONEncoder().encode(bundle))
        #expect(decoded == bundle)
        #expect(decoded.recipes?.last?.dependencies == ["EngineCore"])
        // 1.32 / 1.33.1: no SDK, no recipes. Readable when the compiler matches (the SDK is unknown).
        let old = #"{"format": 1, "engineVersion": "1.32.0", "compiler": "swift 6.4", "configuration": "release", "swiftModules": ["Engine"], "moduleMaps": [], "includes": []}"#
        let legacy = try JSONDecoder().decode(GameModuleBundle.self, from: Data(old.utf8))
        #expect(legacy.sdk == nil && legacy.recipes == nil)
        #expect(legacy.isReadable(by: GameModuleToolchain(compiler: "swift 6.4", sdk: "macosx27.3")))
        #expect(!legacy.isReadable(by: GameModuleToolchain(compiler: "swift 6.5", sdk: "macosx27.3")))
        // The SDK counts once recorded.
        #expect(!bundle.isReadable(by: localToolchain))
        #expect(bundle.isReadable(by: runnerToolchain))
        #expect(bundle.mismatch(with: localToolchain) == "built with SDK macosx27.0; this machine's is macosx27.3")
        #expect(bundle.sourceURL(bundleFolder: URL(fileURLWithPath: "/A/Resources/EngineModules", isDirectory: true)).path == "/A/Resources/EngineSource")
        #expect(GameModuleBundle.relativePath(from: URL(fileURLWithPath: "/A/Resources/EngineModules"),
                                              to: URL(fileURLWithPath: "/A/Resources/EngineSource")) == "../EngineSource")
    }

    /// SwiftPM's command line for a module (as swift-build ran it) becomes a recipe: the flags
    /// that shape the module kept as they were, outputs, caches and the build's module maps and
    /// header folders left out, paths made relative; replayed it emits the module only.
    @Test func recipeIsCapturedFromSwiftPMsCommandLineAndReplayed() throws {
        let words = [
            "builtin-SwiftDriver", "--", "/Xcode/usr/bin/swiftc", "-parse-as-library", "-module-name", "EngineCore", "-O",
            "@/b/.build/out/Intermediates.noindex/Acro.build/Release/EngineCore-t.build/Objects-normal/arm64/EngineCore.SwiftFileList",
            "-DSWIFT_PACKAGE", "-DENGINE_VULKAN", "-Xcc", "-fmodule-map-file=/b/.build/out/Intermediates.noindex/GeneratedModuleMaps/CQuic.modulemap",
            "-Xcc", "-fmodule-map-file=/e/Sources/CZlib/module.modulemap", "-enable-experimental-feature", "DebugDescriptionMacro",
            "-sdk", "/Xcode/SDKs/MacOSX27.0.sdk", "-target", "arm64-apple-macos14.0", "-g", "-module-cache-path", "/b/.build/out/ModuleCache.noindex",
            "-Xfrontend", "-serialize-debugging-options", "-swift-version", "6", "-I", "/b/.build/out/Products/Release", "-Isystem", "/Xcode/usr/lib",
            "-F", "/b/.build/out/Products/Release/PackageFrameworks", "-c", "-j10", "-enable-batch-mode", "-incremental", "-Xcc", "-ivfsstatcache",
            "-Xcc", "/b/.build/out/SDKStatCaches.noindex/x.sdkstatcache", "-output-file-map", "/b/x.json", "-whole-module-optimization",
            "-explicit-module-build", "-emit-module", "-emit-module-path", "/b/.build/out/Intermediates.noindex/Acro.build/Release/EngineCore-t.build/EngineCore.swiftmodule",
            "-package-name", "engine", "-Xcc", "-I/e/Sources/CQuic/include", "-Xcc", "-I/b/.build/out/Products/Release/include", "-Xcc", "-DSWIFT_PACKAGE",
            "-Xcc", "-fmodules-prune-interval=86400", "-working-directory", "/b", "-experimental-emit-module-separately", "-disable-cmo",
        ]
        let list = "/e/Sources/EngineCore/Core/A.swift\n/e/Sources/EngineCore/B\\ C.swift\n/b/.build/out/Intermediates.noindex/Acro.build/Release/EngineCore-t.build/DerivedSources/resource_bundle_accessor.swift\n"
        let captured = try GameModuleRecipe.capture(words: words, module: "EngineCore", products: "/b/.build/out/Products/Release",
                                                    buildRoot: "/b/.build", roots: [.init(path: "/e", label: "engine")],
                                                    readFile: { $0.hasSuffix("EngineCore.SwiftFileList") ? list : nil }, packageRoot: { _ in nil })
        let recipe = captured.recipe
        #expect(recipe.module == "EngineCore")
        #expect(recipe.arguments == [
            "-parse-as-library", "-module-name", "EngineCore", "-O", "-DSWIFT_PACKAGE", "-DENGINE_VULKAN",
            "-enable-experimental-feature", "DebugDescriptionMacro", "-target", "arm64-apple-macos14.0", "-g",
            "-Xfrontend", "-serialize-debugging-options", "-swift-version", "6", "-I", GameModuleRecipe.modulesPlaceholder,
            "-Isystem", "/Xcode/usr/lib", "-whole-module-optimization", "-package-name", "engine", "-Xcc", "-DSWIFT_PACKAGE", "-disable-cmo",
        ])
        #expect(recipe.sources == ["engine/Sources/EngineCore/Core/A.swift", "engine/Sources/EngineCore/B C.swift",
                                   "derived/EngineCore/resource_bundle_accessor.swift"])
        #expect(captured.files["/e/Sources/EngineCore/B C.swift"] == "engine/Sources/EngineCore/B C.swift")
        // A source outside every package and the build can't be placed.
        #expect(throws: GameModuleError.self) {
            try GameModuleRecipe.capture(words: ["/x/swiftc", "-module-name", "M", "/elsewhere/M.swift"], module: "M", products: "/b/p",
                                         buildRoot: "/b", roots: [], packageRoot: { _ in nil })
        }
        // Another package's files go under packages/<name>.
        let crypto = try GameModuleRecipe.capture(words: ["/x/swiftc", "-module-name", "Crypto", "/b/.build/checkouts/swift-crypto/Sources/Crypto/K.swift",
                                                          "-I/b/.build/checkouts/swift-crypto/Sources/CCrypto/include"],
                                                  module: "Crypto", products: "/b/.build/out/Products/Release", buildRoot: "/b/.build", roots: [],
                                                  packageRoot: { $0.contains("swift-crypto") ? "/b/.build/checkouts/swift-crypto" : nil })
        #expect(crypto.recipe.sources == ["packages/swift-crypto/Sources/Crypto/K.swift"])
        // Header folders inside the build (checkouts too) are left out: the bundle has the C modules' headers.
        #expect(crypto.recipe.arguments == ["-module-name", "Crypto"])

        // Replayed: placeholders filled, the module emitted (no object), paths that don't exist here left out.
        let command = recipe.emitModuleCommand(source: URL(fileURLWithPath: "/src"), modules: URL(fileURLWithPath: "/cache/k"),
                                               extra: ["-Xcc", "-fmodule-map-file=/cache/k/C/CZlib/module.modulemap"],
                                               moduleCache: URL(fileURLWithPath: "/cache/k/ModuleCache"), exists: { _ in false })
        #expect(command.first == "swiftc")
        #expect(!command.contains("-c") && !command.contains("-Isystem"))
        #expect(command.contains("/cache/k") && command.contains("/src/engine/Sources/EngineCore/B C.swift"))
        #expect(Array(command.suffix(5)) == ["-emit-module", "-emit-module-path", "/cache/k/EngineCore.swiftmodule", "-module-cache-path", "/cache/k/ModuleCache"])
        #expect(command.contains("-fmodule-map-file=/cache/k/C/CZlib/module.modulemap"))
    }

    /// swift-build keeps each task's command line as an array of strings in a MessagePack task
    /// store; the newest build description with the configuration's command wins.
    @Test func commandLinesAreReadFromSwiftBuildsTaskStore() throws {
        func string(_ text: String) -> [UInt8] {
            let bytes = Array(text.utf8)
            return bytes.count < 32 ? [0xa0 | UInt8(bytes.count)] + bytes : [0xd9, UInt8(bytes.count)] + bytes
        }
        func array(_ items: [[UInt8]]) -> [UInt8] { [0xdc, 0, UInt8(items.count)] + items.flatMap { $0 } }
        func command(_ module: String, configuration: String) -> [UInt8] {
            array(["builtin-SwiftDriver", "--", "/x/swiftc", "-module-name", module, "-emit-module-path",
                   "/b/.build/out/Intermediates.noindex/Acro.build/\(configuration)/\(module)-t.build/\(module).swiftmodule"].map(string))
        }
        // A map with integers, binary data and a nested array around the commands.
        let store = [0x82] + string("tasks") + array([command("EngineCore", configuration: "Debug"), command("EngineCore", configuration: "Release"),
                                                      array([[0x05], [0xc4, 2, 1, 2]]), command("Engine", configuration: "Release")])
            + string("n") + [0xcd, 1, 0]
        let found = MessagePackStrings.stringArrays(in: Data(store))
        #expect(found.count == 3)

        let build = temporaryFolder("TaskStore").appendingPathComponent(".build", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: build.deletingLastPathComponent()) }
        let description = build.appendingPathComponent("out/Intermediates.noindex/XCBuildData/abc.xcbuilddata", isDirectory: true)
        try FileManager.default.createDirectory(at: description, withIntermediateDirectories: true)
        try Data(store).write(to: description.appendingPathComponent("task-store.msgpack"))
        let products = build.appendingPathComponent("out/Products/Release", isDirectory: true)
        try FileManager.default.createDirectory(at: products, withIntermediateDirectories: true)
        let lines = GameModuleRecipe.swiftBuildCommandLines(products: products, modules: ["EngineCore", "Engine", "Crypto"])
        #expect(Set(lines.keys) == ["EngineCore", "Engine"])
        #expect(lines["EngineCore"]?.last?.contains("/Release/") == true)
        #expect(GameModuleBundle.buildRoot(ofProducts: products).path == build.path)
    }

    @Test func modulesAreOrderedDependenciesFirst() {
        let order = GameModuleBundle.dependencyOrder(["Engine", "EngineKit", "EngineCore", "EngineScene", "Crypto"],
                                                     dependencies: ["Engine": ["EngineKit", "EngineCore", "Darwin"], "EngineKit": ["EngineScene", "Crypto"],
                                                                    "EngineScene": ["EngineCore"]])
        #expect(order == ["Crypto", "EngineCore", "EngineScene", "EngineKit", "Engine"])
    }

    // MARK: Choosing the modules

    @Test func shippedModulesCacheOrRebuildAreChosenForTheLocalToolchain() throws {
        let root = temporaryFolder("Resolve")
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = root.appendingPathComponent("cache", isDirectory: true)
        let bundle = sampleBundle()
        let folder = try makeInstall(bundle, in: root)
        let host = try #require(GameModuleHost.bundled(at: folder))
        func resolve(_ bundle: GameModuleBundle, _ toolchain: GameModuleToolchain?) -> GameModuleHost.Resolution {
            GameModuleHost.resolve(bundle: bundle, host: host, folder: folder, toolchain: toolchain, cacheRoot: cache)
        }
        func resolve(_ toolchain: GameModuleToolchain?) -> GameModuleHost.Resolution { resolve(bundle, toolchain) }
        // The toolchain that built them: the shipped ones.
        #expect(resolve(runnerToolchain) == .ready(host, .bundle))
        // Another SDK, nothing cached: a rebuild into the key's folder.
        guard case .needsRebuild(let plan) = resolve(localToolchain) else { Issue.record("expected a rebuild"); return }
        #expect(plan.key == GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain, fingerprint: GameModuleBundle.fingerprint(at: folder)))
        #expect(plan.cacheFolder == GameModuleRebuild.folder(forKey: plan.key, root: cache))
        #expect(plan.sourceFolder.path == root.appendingPathComponent("EngineSource").path)
        #expect(plan.reason.contains("macosx27.0") && plan.reason.contains("macosx27.3"))
        // A half-written folder (no ready marker, or another key's) doesn't count.
        let partial = plan.cacheFolder
        try FileManager.default.createDirectory(at: partial.appendingPathComponent("Engine.swiftmodule"), withIntermediateDirectories: true)
        try JSONEncoder().encode(bundle).write(to: partial.appendingPathComponent(GameModuleBundle.manifestName))
        if case .needsRebuild = resolve(localToolchain) {} else { Issue.record("a folder without its ready marker was used") }
        try "another key\n".write(to: partial.appendingPathComponent(GameModuleRebuild.readyName), atomically: true, encoding: .utf8)
        if case .needsRebuild = resolve(localToolchain) {} else { Issue.record("a folder for another key was used") }
        // Finished: the cache.
        try (plan.key + "\n").write(to: partial.appendingPathComponent(GameModuleRebuild.readyName), atomically: true, encoding: .utf8)
        guard case .ready(let cached, .cache) = resolve(localToolchain) else { Issue.record("expected the cache"); return }
        #expect(cached.modules == partial.resolvingSymlinksInPath().standardizedFileURL.path)
        // Can't be used: no toolchain, no recipe, no source; each says what to do.
        for resolution in [resolve(nil), resolve(sampleBundle(recipes: nil), GameModuleToolchain(compiler: "other")),
                           resolve(sampleBundle(), GameModuleToolchain(compiler: "other", sdk: "macosx28.0"))] {
            guard case .unusable(let reason) = resolution else { if case .needsRebuild = resolution {} else { Issue.record("\(resolution)") }; continue }
            #expect(reason.contains("ACRO_ENGINE"))
        }
        try FileManager.default.removeItem(at: root.appendingPathComponent("EngineSource"))
        guard case .unusable(let missing) = resolve(GameModuleToolchain(compiler: "other", sdk: "macosx28.0")) else {
            Issue.record("expected unusable without the source"); return
        }
        #expect(missing.contains("EngineSource") && missing.contains("is missing"))
        // A development build (no bundle beside the executable): its own products, no toolchain detected.
        let resolution = GameModuleHost.resolve(executableFolder: root.appendingPathComponent("nowhere"), environment: [:],
                                                toolchain: { Issue.record("detected a toolchain for a development build"); return nil }, cacheRoot: cache)
        #expect(resolution == .none)
    }

    // MARK: Building the cache

    @Test func rebuildFinishesAtomicallyUnderALockAndIsReusedByKey() throws {
        let root = temporaryFolder("Build")
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = root.appendingPathComponent("cache", isDirectory: true)
        let bundle = sampleBundle()
        let folder = try makeInstall(bundle, in: root)
        let source = root.appendingPathComponent("EngineSource", isDirectory: true)
        let order = LockedList()
        let outcome = try GameModuleRebuild.build(bundle: bundle, bundleFolder: folder, sourceFolder: source, toolchain: localToolchain,
                                                  root: cache, parallel: 4, compile: { command, folder in
            order.append(command[command.firstIndex(of: "-emit-module-path")! + 1])
            return fakeCompile(command, folder)
        })
        #expect(outcome.built)
        let key = GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain, fingerprint: GameModuleBundle.fingerprint(at: folder))
        #expect(outcome.folder == GameModuleRebuild.folder(forKey: key, root: cache))
        // Dependencies first.
        #expect(order.items.map { URL(fileURLWithPath: $0).lastPathComponent } == ["EngineCore.swiftmodule", "Engine.swiftmodule"])
        // A complete bundle for the local toolchain: manifest, modules, the shipped C maps, the key.
        let written = try #require(GameModuleBundle.read(at: outcome.folder))
        #expect(written.compiler == localToolchain.compiler && written.sdk == "macosx27.3" && written.recipes == nil)
        #expect(GameModuleHost.bundled(at: outcome.folder) != nil)
        #expect(FileManager.default.fileExists(atPath: outcome.folder.appendingPathComponent("C/CZlib/module.modulemap").path))
        #expect(GameModuleRebuild.ready(forKey: key, root: cache) == outcome.folder)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: cache.path).filter { $0.contains(".partial") }
        #expect(leftovers.isEmpty)
        // Again: found, nothing compiled.
        let again = try GameModuleRebuild.build(bundle: bundle, bundleFolder: folder, sourceFolder: source, toolchain: localToolchain, root: cache, compile: { _, _ in
            Issue.record("compiled again")
            return .init(succeeded: false, output: "", seconds: 0)
        })
        #expect(!again.built && again.folder == outcome.folder)
    }

    @Test func failedRebuildLeavesNothingBehind() throws {
        let root = temporaryFolder("Fail")
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = root.appendingPathComponent("cache", isDirectory: true)
        let bundle = sampleBundle()
        let folder = try makeInstall(bundle, in: root)
        #expect(throws: GameModuleError.self) {
            try GameModuleRebuild.build(bundle: bundle, bundleFolder: folder, sourceFolder: root.appendingPathComponent("EngineSource"),
                                        toolchain: localToolchain, root: cache, compile: { command, folder in
                command[command.firstIndex(of: "-emit-module-path")! + 1].hasSuffix("/Engine.swiftmodule")
                    ? .init(succeeded: false, output: "B.swift:1:1: error: no such module 'CZlib'", seconds: 0) : fakeCompile(command, folder)
            })
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: cache.path)
        #expect(names.allSatisfy { $0.hasSuffix(".lock") })
        #expect(GameModuleRebuild.ready(forKey: GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain,
                                                                       fingerprint: GameModuleBundle.fingerprint(at: folder)), root: cache) == nil)
    }

    /// Two editors starting at once: the second waits for the first's lock, then finds the
    /// modules ready instead of building them again.
    @Test func secondEditorWaitsForTheFirstsBuild() throws {
        let root = temporaryFolder("Lock")
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = root.appendingPathComponent("cache", isDirectory: true)
        let bundle = sampleBundle()
        let folder = try makeInstall(bundle, in: root)
        let source = root.appendingPathComponent("EngineSource", isDirectory: true)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        let key = GameModuleRebuild.key(bundle: bundle, toolchain: localToolchain, fingerprint: GameModuleBundle.fingerprint(at: folder))
        let lockFile = cache.appendingPathComponent(GameModuleRebuild.folderName(forKey: key) + ".lock")
        // "The first editor": holds the lock while building.
        let first = try GameModuleRebuild.FileLock(lockFile)
        let finished = DispatchSemaphore(value: 0)
        let result = LockedList()
        DispatchQueue.global().async {
            let outcome = try? GameModuleRebuild.build(bundle: bundle, bundleFolder: folder, sourceFolder: source, toolchain: localToolchain,
                                                       root: cache, compile: { command, folder in
                result.append("compiled")
                return fakeCompile(command, folder)
            })
            result.append(outcome.map { $0.built ? "built" : "found" } ?? "failed")
            finished.signal()
        }
        #expect(finished.wait(timeout: .now() + 0.5) == .timedOut)  // waiting for the lock
        // The first finishes: its folder appears whole (rename), then it unlocks.
        let done = root.appendingPathComponent("done", isDirectory: true)
        try FileManager.default.copyItem(at: folder, to: done)
        try (key + "\n").write(to: done.appendingPathComponent(GameModuleRebuild.readyName), atomically: true, encoding: .utf8)
        try FileManager.default.moveItem(at: done, to: GameModuleRebuild.folder(forKey: key, root: cache))
        first.unlock()
        #expect(finished.wait(timeout: .now() + 10) == .success)
        #expect(result.items == ["found"])
    }

    // MARK: The editor

    /// Play with game code configured but not loaded (the modules can't be used here): it plays,
    /// but the console says so and play.state reports it; game builds fail saying why.
    @MainActor
    @Test func playNeverRunsWithoutGameCodeSilently() throws {
        let folder = temporaryFolder("Play")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = EditorSession()
        session.log.echoesToStandardOutput = false
        let preparation = EngineModulesPreparation(resolve: {
            .unusable("the editor's engine modules were built with SDK macosx27.0; this machine's is macosx27.3, and no Swift toolchain was found. Install Xcode, or set ACRO_ENGINE.")
        })
        session.engineModules = preparation
        #expect(preparation.waitUntilFinished(timeout: 10).state == .unavailable)
        session.gameModule.configure(GameModuleSettings(target: "Game", package: folder.path), base: folder)
        session.tick(dt: 0)
        #expect(session.log.entries.contains { $0.level == .error && $0.message.contains("Engine modules: Game code can't be compiled") })
        session.play()
        #expect(session.isPlaying)
        let state = session.playStateResult
        #expect(state.withoutGameCode?.contains("macosx27.0") == true)
        #expect(session.log.entries.contains { $0.level == .error && $0.message.hasPrefix("Play: without the game code") })
        session.stop()
        #expect(session.playStateResult.withoutGameCode == nil)
        // A project without game code plays without any of that.
        session.gameModule.configure(nil, base: folder)
        let errors = session.log.entries.filter { $0.level == .error }.count
        session.play()
        #expect(session.playStateResult.withoutGameCode == nil)
        #expect(session.log.entries.filter { $0.level == .error }.count == errors)
        session.stop()
    }

    /// While the modules are prepared, a game build waits for them (instead of failing) and Play
    /// waits for the game code; once they turn out unusable the build fails saying why and
    /// Play doesn't start without the code.
    @MainActor
    @Test func buildsAndPlayWaitForThePreparation() async throws {
        let folder = temporaryFolder("Wait")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = EditorSession()
        session.log.echoesToStandardOutput = false
        let release = DispatchSemaphore(value: 0)
        let preparation = EngineModulesPreparation(resolve: {
            release.wait()
            return .unusable("rebuilding them failed: error: no such module. Install Xcode, or set ACRO_ENGINE.")
        })
        session.engineModules = preparation
        preparation.start()
        #expect(preparation.isPending)
        session.gameModule.configure(GameModuleSettings(target: "Game", package: folder.path), base: folder)
        let future = try session.gameModule.reload(build: true, allowFullBuild: false)
        #expect(session.gameModule.isWaitingForEngineModules && session.gameModule.isBusy)
        #expect(session.commands.unavailableReason(GameReloadCommand.id) != nil)
        session.play()
        #expect(!session.isPlaying && session.pendingPlay != nil)
        #expect(session.playStateResult.waitingForGameCode?.contains("engine modules") == true)
        session.tick(dt: 0)
        #expect(!future.isFinished)
        release.signal()
        // (Limited by turns, not by the clock: in a full run the main actor is other tests' for minutes.)
        var turns = 0
        while (session.gameModule.isBusy || session.pendingPlay != nil) && turns < 15_000 {
            turns += 1
            session.tick(dt: 0)
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        #expect(future.isFinished)
        if case .failure(let error)? = future.outcome { #expect("\(error)".contains("Game code can't be compiled")) } else { Issue.record("the build didn't fail") }
        #expect(!session.isPlaying && session.pendingPlay == nil)
        #expect(session.log.entries.contains { $0.level == .error && $0.message.hasPrefix("Play: not started") })
        // Play again: now it runs, saying it's without the game code.
        session.play()
        #expect(session.playStateResult.withoutGameCode?.contains("Game code can't be compiled") == true)
        session.stop()
    }
}

private final class LockedList: @unchecked Sendable {
    private let lock = NSLock()
    private var list: [String] = []
    func append(_ item: String) { lock.lock(); list.append(item); lock.unlock() }
    var items: [String] { lock.lock(); defer { lock.unlock() }; return list }
}
