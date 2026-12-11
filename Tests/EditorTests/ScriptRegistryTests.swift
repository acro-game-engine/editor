import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// Scripts without registration (ScriptRegistry.swift): the textual scan for `Script` types,
// the generated file (written only when it changes), the generated entry point skipping what the
// hand-written one registered, loading a module that has only the generated entry point
// (GameModuleTestScriptsOnly), exported games calling both, the scaffold and script.new.

private let packageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

private func temporaryFolder(_ name: String) -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("ScriptRegistryTests-\(name)-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

struct ScriptRegistryTestsSpin: Script, Equatable, Sendable {
    static let componentName = "ScriptRegistryTestsSpin"
    var turns: Float = 0
    init() {}
    mutating func update(_ context: ScriptContext) { turns += context.dt }
}

struct ScriptRegistryTestsBlink: Script, Equatable, Sendable {
    static let componentName = "ScriptRegistryTestsBlink"
    init() {}
    mutating func update(_ context: ScriptContext) {}
}

@MainActor
@Suite struct ScriptRegistryTests {
    // MARK: Scanning

    @Test func scanFindsScriptConformances() {
        let source = """
            import Engine

            struct Plain: Script { mutating func update(_ c: ScriptContext) {} }
            public struct Second: Equatable, Script, Sendable {}
            final class Third: Engine.Script {}
            public final class Fourth : @MainActor Script {}
            struct Health: Component {}
            struct Later {}
            extension Later: Script {}
            enum Mode: String, Codable { case a, b }
            actor Fifth: Script {}
            @MainActor
            public struct Sixth:
                Equatable,
                Script {}
            struct Composed: Equatable & Script {}
            """
        let scan = ScriptRegistry.scan(source)
        #expect(scan.scripts == ["Composed", "Fifth", "Fourth", "Later", "Plain", "Second", "Sixth", "Third"])
        #expect(scan.skipped.isEmpty)
    }

    @Test func scanIgnoresCommentsStringsAndMembers() {
        let source = #"""
            // struct InComment: Script {}
            /* struct InBlock: Script {} /* nested */ struct StillInBlock: Script {} */
            let text = "struct InString: Script {}"
            let raw = #"struct InRaw: Script { "quoted" }"#
            let multi = """
                struct InMultiline: Script {}
                """
            class Holder {
                class func make() -> Holder { Holder() }
                class var shared: Holder { Holder() }
            }
            let actor = 1
            func use() { _ = actor.description }
            struct Real: Script {}
            """#
        #expect(ScriptRegistry.scan(source).scripts == ["Real"])
    }

    /// Scripts with only lifecycle, physics or event hooks (no `update`) are found like any other:
    /// the scan looks at conformances, not methods. Hook bodies with braces, generic contexts and
    /// contact parameters don't confuse it.
    @Test func scanFindsScriptsThatUseOnlyEventHooks() {
        let source = """
            import Engine

            public struct Bomb: Script, Equatable, Sendable {
                public var fuse: Double = 3
                public init() {}
                public mutating func start(_ context: ScriptContext) { context.after(fuse, send: "explode") }
                public mutating func onEvent(_ event: ScriptEvent, _ context: ScriptContext) {
                    guard event.name == "explode" else { return }
                    context.after(0.5) { (bomb: inout Bomb, context) in bomb.fuse = 0 }
                    context.destroy()
                }
            }
            struct Pad: Script {
                mutating func onTriggerEnter2D(_ contact: ScriptContact, _ context: ScriptContext) {}
                mutating func fixedUpdate(_ context: ScriptContext) {}
                mutating func onDestroy(_ context: ScriptContext) { let s: Set<Int> = []; _ = s }
            }
            """
        let scan = ScriptRegistry.scan(source)
        #expect(scan.scripts == ["Bomb", "Pad"])
        #expect(scan.skipped.isEmpty)
    }

    @Test func scanSkipsWhatItCantNameWithANote() {
        let source = """
            struct Outer {
                struct Inner: Script {}
            }
            func build() {
                struct Local: Script {}
            }
            struct Box<T>: Script {}
            struct Later2<T> {}
            extension Later2: Script {}
            extension Array: Script where Element: Script {}
            private struct Hidden: Script {}
            fileprivate struct AlsoHidden: Script {}
            extension Outer.Deep: Script {}
            public struct Fine: Script {}
            """
        let scan = ScriptRegistry.scan(source)
        #expect(scan.scripts == ["Fine"])
        let skipped = Dictionary(scan.skipped.map { ($0.name, $0.reason) }, uniquingKeysWith: { first, _ in first })
        #expect(Set(skipped.keys) == ["Inner", "Local", "Box", "Later2", "Array", "Hidden", "AlsoHidden", "Outer.Deep"])
        #expect(skipped["Inner"]?.contains("nested") == true)
        #expect(skipped["Box"]?.contains("generic") == true)
        #expect(skipped["Hidden"]?.contains("private") == true)
    }

    @Test func scanFollowsProtocolsThatRefineScriptAcrossFiles() {
        let scan = ScriptRegistry.scan([
            (name: "A.swift", text: "protocol Enemy: Script { var damage: Float { get } }\nprotocol Boss: Enemy {}"),
            (name: "B.swift", text: "struct Slime: Enemy {}\nstruct Dragon: Boss, Equatable {}\nstruct Slime: Enemy {}"),
        ])
        #expect(scan.scripts == ["Dragon", "Slime"])
    }

    // MARK: Generating

    @Test func generationWritesOnlyWhenTheContentsChange() throws {
        let folder = temporaryFolder("Generate")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent(ScriptRegistry.fileName)
        // No scripts and no earlier file: nothing written.
        try Data("struct Health: Component {}\n".utf8).write(to: folder.appendingPathComponent("Health.swift"))
        let none = try ScriptRegistry.update(folder: folder, target: "MyGame")
        #expect(none.file == nil && !none.changed && !FileManager.default.fileExists(atPath: file.path))

        try Data("struct Spinner: Script {}\n".utf8).write(to: folder.appendingPathComponent("Spinner.swift"))
        let first = try ScriptRegistry.update(folder: folder, target: "MyGame")
        #expect(first.changed && first.file?.lastPathComponent == ScriptRegistry.fileName)
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.hasPrefix("// Generated by Acro"))
        #expect(text.contains("@_cdecl(\"\(GameModuleABI.scriptsEntryPoint)\")"))
        #expect(text.contains("if game.name.isEmpty { game.name = \"MyGame\" }"))
        #expect(text.contains("game.discoveredScript(Spinner.self)"))
        #expect(!text.contains("componentName"), "only X.self is referenced")

        // Same sources: untouched, modification date kept.
        let old = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: file.path)
        let again = try ScriptRegistry.update(folder: folder, target: "MyGame")
        #expect(!again.changed)
        #expect((try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date) == old)

        // A skipped script is listed in the file; all scripts gone: an empty registration, still valid.
        try Data("struct Spinner: Script {}\nprivate struct Secret: Script {}\n".utf8).write(to: folder.appendingPathComponent("Spinner.swift"))
        try ScriptRegistry.update(folder: folder, target: "MyGame")
        #expect(try String(contentsOf: file, encoding: .utf8).contains("// - Secret (Spinner.swift): private"))
        try FileManager.default.removeItem(at: folder.appendingPathComponent("Spinner.swift"))
        let emptied = try ScriptRegistry.update(folder: folder, target: "MyGame")
        #expect(emptied.changed && emptied.scan.scripts.isEmpty)
        #expect(!(try String(contentsOf: file, encoding: .utf8)).contains("discoveredScript"))
        #expect(ScriptRegistry.isGenerated("Sources/MyGame/\(ScriptRegistry.fileName)") && !ScriptRegistry.isGenerated("Spinner.swift"))
    }

    // MARK: Registering

    @MainActor
    @Test func discoveredScriptsSkipWhatTheEntryPointRegistered() {
        let module = GameModule()
        module.script(ScriptRegistryTestsSpin.self)
        module.discoveredScript(ScriptRegistryTestsSpin.self)
        module.discoveredScript(ScriptRegistryTestsBlink.self)
        #expect(module.componentNames == ["ScriptRegistryTestsSpin", "ScriptRegistryTestsBlink"])
        #expect(module.systems.map(\.name).filter { $0.split(separator: ".").count == 2 } == ["script.ScriptRegistryTestsSpin", "script.ScriptRegistryTestsBlink"])
    }

    @MainActor
    @Test func entryPointsAreCalledInOrder() {
        let module = GameModule()
        let raw = Unmanaged.passUnretained(module).toOpaque()
        var calls: [String] = []
        let main: GameModuleABI.EntryPoint = { calls.append("main"); return GameModule.register($0) { $0.name = "Named" } }
        let scripts: GameModuleABI.EntryPoint = { calls.append("scripts"); return GameModule.register($0) { _ in } }
        #expect(GameModuleABI.callEntryPoints(raw, main: main, scripts: scripts) == GameModuleABI.version)
        #expect(calls == ["main", "scripts"] && module.name == "Named")
        #expect(GameModuleABI.callEntryPoints(raw, main: nil, scripts: scripts) == GameModuleABI.version)
        #expect(GameModuleABI.callEntryPoints(raw, main: nil, scripts: nil) == 0)
        // A main entry point from another ABI: reported, the scripts one isn't called.
        calls = []
        #expect(GameModuleABI.callEntryPoints(raw, main: { _ in 7 }, scripts: scripts) == 7)
        #expect(calls.isEmpty)
        #expect(GameModuleLoader.defaultName(for: URL(fileURLWithPath: "/t/MyGame-12.dylib")) == "MyGame")
        #expect(GameModuleLoader.defaultName(for: URL(fileURLWithPath: "/t/My-Game.dylib")) == "My-Game")
    }

    /// GameModuleTestScriptsOnly has no entry point of its own: the generated one registers its
    /// script and names the module after the target.
    @MainActor
    @Test func moduleOfOnlyScriptsLoads() throws {
        let folder = packageRoot.appendingPathComponent("Tests/GameModuleTestScriptsOnly", isDirectory: true)
        let update = try ScriptRegistry.update(folder: folder, target: "GameModuleTestScriptsOnly")
        #expect(!update.changed, "the fixture's committed registry is what the generator writes")
        #expect(update.scan.scripts == ["ScriptRegistryTestsDrifter"])

        let builder = GameModuleBuilder(packageURL: packageRoot, target: "GameModuleTestScriptsOnly")
        let library = try GameModuleLoader.uniqueCopyURL(for: URL(fileURLWithPath: "GameModuleTestScriptsOnly.\(GameModuleLoader.libraryExtension)"))
        try builder.link(to: library)
        let loaded = try GameModuleLoader.load(library, copy: false)
        #expect(loaded.module.name == "GameModuleTestScriptsOnly")
        #expect(loaded.module.componentNames == ["ScriptRegistryTestsDrifter"])
        #expect(loaded.module.systems.map(\.name).filter { $0.split(separator: ".").count == 2 } == ["script.ScriptRegistryTestsDrifter"])
        #expect(loaded.module.abiMinorVersion == GameModuleABI.minorVersion)
        // The script runs: updates move the entity along +X.
        let world = World()
        let entity = world.spawn(Transform())
        world.add(loaded.module.components[0].makeDefault(), to: entity)
        _ = loaded.module.addSystems(to: world, context: GameContext(input: Input(), log: { _ in }))
        world.update(dt: 0.5)
        world.update(dt: 0.5)
        #expect((world.get(Transform.self, for: entity)?.position.x ?? 0) > 0.1)
    }

    // MARK: Hosts

    @Test func exportedGameCallsTheScriptsEntryPoint() throws {
        let game = temporaryFolder("Export").appendingPathComponent("Package")
        defer { try? FileManager.default.removeItem(at: game.deletingLastPathComponent()) }
        let sources = game.appendingPathComponent("Sources/ScriptRegistryTestsGame")
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        try Data("import Engine\npublic struct Hop: Script { public init() {}\n public mutating func update(_ c: ScriptContext) {} }\n".utf8)
            .write(to: sources.appendingPathComponent("Hop.swift"))
        let options = GameExportOptions(name: "Registry Tests", gameTarget: "ScriptRegistryTestsGame", gamePackage: game,
                                        enginePackage: testEnginePackage, output: game.appendingPathComponent("Out"),
                                        cook: CookOptions(scenes: ["Main.scene"]))
        let exporter = GameExporter(options: options, cookPlan: try AssetCooker.plan(
            database: AssetDatabase(project: try Project.create(at: game.appendingPathComponent("Project"))),
            options: CookOptions(scenes: [sources.appendingPathComponent("Hop.swift").path])))
        try exporter.writePlayerPackage()
        #expect(try String(contentsOf: sources.appendingPathComponent(ScriptRegistry.fileName), encoding: .utf8).contains("discoveredScript(Hop.self)"))
        let main = try String(contentsOf: exporter.playerPackage.appendingPathComponent("Sources/Player/main.swift"), encoding: .utf8)
        #expect(main.contains("@_extern(c, \"\(GameModuleABI.scriptsEntryPoint)\")\nfunc gameScriptsEntry(_ module: UnsafeMutableRawPointer) -> Int32"))
        #expect(!main.contains("gameModuleEntry"))
        #expect(main.contains("GameModuleABI.callEntryPoints($0, main: nil, scripts: { gameScriptsEntry($0) })"))

        // With a hand-written entry point too: both.
        try Data("import Engine\n@_cdecl(\"\(GameModuleABI.entryPoint)\")\npublic func registerIt(_ m: UnsafeMutableRawPointer) -> Int32 { GameModule.register(m) { _ in } }\n".utf8)
            .write(to: sources.appendingPathComponent("Entry.swift"))
        try exporter.writePlayerPackage()
        let both = try String(contentsOf: exporter.playerPackage.appendingPathComponent("Sources/Player/main.swift"), encoding: .utf8)
        #expect(both.contains("main: { gameModuleEntry($0) }, scripts: { gameScriptsEntry($0) }"))
    }

    @Test func scaffoldStartsWithOnlyAScript() throws {
        let folder = temporaryFolder("Scaffold")
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = try #require(ProjectScaffold.findEngine())
        var project = try Project.create(at: folder.appendingPathComponent("Registry Game"))
        let result = try ProjectScaffold.write(into: &project, engine: engine)
        let target = try #require(result.target)
        let sources = project.root.appendingPathComponent("Sources/\(target)")
        let script = try String(contentsOf: sources.appendingPathComponent(ProjectScaffold.starterScriptFile), encoding: .utf8)
        #expect(script.contains("struct Spinner: Script") && !script.contains("@_cdecl"))
        let registry = try String(contentsOf: sources.appendingPathComponent(ScriptRegistry.fileName), encoding: .utf8)
        #expect(registry.contains("game.discoveredScript(Spinner.self)"))
        #expect(ProjectChoices.gameTargets(in: project.root) == [target])
        let claude = try String(contentsOf: project.root.appendingPathComponent("CLAUDE.md"), encoding: .utf8)
        #expect(claude.contains(ScriptRegistry.fileName) && claude.contains("script.new"))
    }

    // MARK: script.new

    @MainActor
    @Test func scriptNewRegeneratesTheRegistryInsteadOfEditingTheEntryPoint() throws {
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        let package = temporaryFolder("ScriptNew")
        defer { try? FileManager.default.removeItem(at: package) }
        session.startFolder = package
        let sources = package.appendingPathComponent("Sources/RegistryGame", isDirectory: true)
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        let entryText = """
            import Engine
            @_cdecl("acro_module_v1")
            public func registerRegistryGame(_ module: UnsafeMutableRawPointer) -> Int32 {
                GameModule.register(module) { game in
                    game.name = "RegistryGame"
                }
            }

            """
        let entry = sources.appendingPathComponent("RegistryGame.swift")
        try entryText.write(to: entry, atomically: true, encoding: .utf8)
        session.gameModule.configure(GameModuleSettings(target: "RegistryGame", package: package.path), base: package)
        defer { session.gameModule.configure(nil, base: package) }

        let result = try session.commands.run(ScriptNewCommand.self, .init(name: "camera rig"))
        #expect(result.created && result.typeName == "CameraRig" && result.note == nil)
        #expect(result.registeredIn.map { URL(fileURLWithPath: $0).lastPathComponent } == ScriptRegistry.fileName)
        #expect(URL(fileURLWithPath: result.path).deletingLastPathComponent().standardizedFileURL.path == sources.standardizedFileURL.path)
        #expect(try String(contentsOf: entry, encoding: .utf8) == entryText, "the entry point isn't edited")
        let registry = try String(contentsOf: sources.appendingPathComponent(ScriptRegistry.fileName), encoding: .utf8)
        #expect(registry.contains("game.discoveredScript(CameraRig.self)"))

        // A custom template that isn't a Script: created, not registered, and said so.
        let custom = try session.commands.run(ScriptNewCommand.self, .init(name: "Stats", template: "struct Stats: Component {}\n"))
        #expect(custom.registeredIn == nil && custom.note?.contains("isn't a Script") == true)
    }
}
