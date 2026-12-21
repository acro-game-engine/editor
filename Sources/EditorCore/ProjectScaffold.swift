import Engine
import EngineMCP
import Foundation

// What every new project gets besides Project.json / Assets / Library (ProjectTemplate.create):
// its own Swift package, so game code can be written, built and hot-reloaded right away.
//
//   Package.swift                one library target, depending on the engine's package
//   Sources/<Target>/Spinner.swift    a starter Script; Script types are registered without an
//                                entry point (ScriptRegistry.generated.swift, regenerated per build)
//   .gitignore                   .build/, .swiftpm/, Build/ added
//   Project.json                 "game": {"target": "<Target>", "package": "."}
//   .mcp.json                    an MCP client config (Claude Code reads it) that starts the
//                                editor on this project over stdio: the running editor's
//                                executable, else `swift run Editor` in the editor's package
//   CLAUDE.md                    how the project is laid out and how an agent should work in it
//
// The two agent files are written even when the package is skipped.
//
// The engine's package is the one the editor was built against (`ACRO_ENGINE` overrides it):
// the editor's package depends on the engine (by path, ../engine, or as a checkout under
// .build/checkouts), and SwiftPM's workspace state beside the editor's build says where it is.
// A game module has to be compiled against that same engine, since the editor loads it into
// its own process. The manifest names its absolute path, which the `ACRO_ENGINE` environment
// variable overrides at build time too (another checkout, a CI machine). An installed editor has
// no engine checkout, but it ships the engine's compiled modules (GameModuleBundle, its
// EngineModules folder), which the game code is compiled against without SwiftPM: there the
// manifest depends on the engine's release tag on GitHub (`ACRO_ENGINE` still overrides it),
// which only a `swift build` (a game the direct compile can't handle) or an IDE fetches. Without
// either there is no package (a warning says why). Files that already exist are left alone, and
// a folder that already has a Package.swift keeps it.

public enum ProjectScaffold {
    /// The environment variable naming the engine's package folder.
    public static let engineEnvironmentKey = "ACRO_ENGINE"
    /// The variable's name from before the engine was called Acro; still read.
    public static let legacyEngineEnvironmentKey = "SWIFT_GAME_ENGINE"

    /// What `write` made.
    public struct Result: Sendable, Equatable {
        /// The game target, or nil when no package was written.
        public var target: String?
        /// Why there is no package, when there isn't.
        public var skipped: String?
    }

    /// The engine's package: `ACRO_ENGINE`, else the one the running editor was built against
    /// (read from the SwiftPM build its executable is in, or the working directory's package
    /// build: `swift run` / `swift test` in the editor's package), else one at or above the
    /// working directory or the executable's folder (working in the engine's own package). Nil
    /// for an installed editor without the sources.
    public static func findEngine(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        if let path = environment[engineEnvironmentKey] ?? environment[legacyEngineEnvironmentKey], !path.isEmpty {
            let url = URL(fileURLWithPath: path).standardizedFileURL
            return GameExporter.isEnginePackage(url) ? url : nil
        }
        let starts = processStarts()
        if let built = starts.lazy.compactMap({ GameExporter.enginePackage(forBuildIn: $0) }).first { return built }
        let cwdBuild = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build", isDirectory: true)
        if let built = GameExporter.enginePackage(forBuildIn: cwdBuild) { return built }
        return starts.lazy.compactMap(GameExporter.enginePackage(above:)).first
    }

    /// The editor's package (the one with `Sources/Editor/main.swift`), at or above the running
    /// executable's folder or the working directory: `swift run Editor` runs there when the
    /// editor's executable isn't known. Nil for an installed editor.
    public static func findEditorPackage() -> URL? {
        for start in processStarts() {
            var folder = start.standardizedFileURL
            for _ in 0..<8 {
                if isEditorPackage(folder) { return folder }
                guard folder.pathComponents.count > 1 else { break }
                folder.deleteLastPathComponent()
            }
        }
        return nil
    }

    /// Whether `url` is the editor's package folder.
    public static func isEditorPackage(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent("Sources/Editor/main.swift").path)
    }

    /// Where to look for the packages the running process came from: its executable's folder
    /// (symbolic links resolved), then the working directory.
    static func processStarts() -> [URL] {
        let executable = (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments.first ?? ""))
        return [executable.resolvingSymlinksInPath().deletingLastPathComponent(),
                URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)]
    }

    /// A Swift target name from a project name ("My Game!" → "MyGame"), not one of `reserved`
    /// (the engine package's targets: SwiftPM wants names unique across the package graph).
    public static func targetName(for name: String, reserved: Set<String> = []) -> String {
        var word = ""
        var upperNext = true
        for scalar in name.unicodeScalars {
            guard scalar.isASCII, CharacterSet.alphanumerics.contains(scalar) else { upperNext = true; continue }
            let character = String(scalar)
            word += upperNext ? character.uppercased() : character
            upperNext = false
        }
        if word.isEmpty || word.first!.isNumber { word = "Game" + word }
        while reserved.contains(word) { word += "Game" }
        return word
    }

    /// The modules in a folder of compiled modules (`<Name>.swiftmodule`, and the C modules of a
    /// bundled copy, `C/<Name>`): names a game target can't take.
    static func moduleNames(in folder: URL) -> Set<String> {
        let fm = FileManager.default
        let swift = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasSuffix(".swiftmodule") }
            .map { String($0.dropLast(".swiftmodule".count)) }
        let c = (try? fm.contentsOfDirectory(atPath: folder.appendingPathComponent("C").path)) ?? []
        return Set(swift + c + GameModuleBuilder.engineModules)
    }

    /// The engine package's target names (folders under Sources/ and Tests/).
    static func engineTargets(_ engine: URL) -> Set<String> {
        let fm = FileManager.default
        return Set(["Sources", "Tests"].flatMap {
            (try? fm.contentsOfDirectory(atPath: engine.appendingPathComponent($0).path)) ?? []
        })
    }

    /// Writes the package into `project` and points its `game` setting at it (saved). `sources`
    /// replaces the generated Swift file: the files of that folder are copied instead.
    /// Without `engine`, `modules` (the editor's own compiled engine modules, an installed
    /// editor's bundled copy) is enough: the manifest then depends on the engine's release.
    @discardableResult
    public static func write(into project: inout Project, engine: URL? = findEngine(), sources: URL? = nil,
                             editor: URL? = runningEditor(), editorPackage: URL? = findEditorPackage(),
                             modules: GameModuleHost? = GameModuleHost.currentIgnoringToolchain) throws -> Result {
        let fm = FileManager.default
        let root = project.root
        try addIgnores(in: root)
        let hasPackage = fm.fileExists(atPath: root.appendingPathComponent("Package.swift").path)
        let reserved: Set<String>? = engine.map(engineTargets) ?? modules.map { moduleNames(in: URL(fileURLWithPath: $0.modules)) }
        let target = reserved.map { targetName(for: project.name, reserved: $0) }
        try writeAgentFiles(in: root, name: project.name, target: hasPackage ? project.settings.game?.target : target,
                            editorPackage: editorPackage, editor: editor)
        if hasPackage {
            return Result(target: nil, skipped: "the folder already has a Package.swift")
        }
        guard let target else {
            return Result(target: nil, skipped: "the engine's package wasn't found (set \(engineEnvironmentKey) to its folder)")
        }
        try writeIfMissing(engine.map { manifest(target: target, engine: $0) } ?? releaseManifest(target: target),
                           to: root.appendingPathComponent("Package.swift"))
        let folder = root.appendingPathComponent("Sources/\(target)", isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        if let sources {
            for name in try fm.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
                let destination = folder.appendingPathComponent(name)
                if !fm.fileExists(atPath: destination.path) { try fm.copyItem(at: sources.appendingPathComponent(name), to: destination) }
            }
        } else {
            try writeIfMissing(gameSource(target: target, name: project.name), to: folder.appendingPathComponent(starterScriptFile))
        }
        // Registered before the first build too, so the folder counts as a game module right away.
        try ScriptRegistry.update(folder: folder, target: target)
        project.settings.game = GameModuleSettings(target: target, package: ".")
        try project.saveSettings()
        return Result(target: target, skipped: nil)
    }

    /// Adds `.build/`, `.swiftpm/` and `Build/` to the project's .gitignore (created if missing).
    static func addIgnores(in root: URL) throws {
        let url = root.appendingPathComponent(".gitignore")
        var text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let lines = Set(text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) })
        let missing = ["/.build/", "/.swiftpm/", "/Build/"].filter { !lines.contains($0) }
        guard !missing.isEmpty else { return }
        if !text.isEmpty && !text.hasSuffix("\n") { text += "\n" }
        text += "# SwiftPM build products, and Build Game's output.\n" + missing.joined(separator: "\n") + "\n"
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    // MARK: Agent files

    /// The running process's executable when it is the editor (named "…Editor"), for `.mcp.json`.
    public static func runningEditor() -> URL? {
        guard let url = Bundle.main.executableURL ?? CommandLine.arguments.first.map({ URL(fileURLWithPath: $0) })
        else { return nil }
        let name = url.deletingPathExtension().lastPathComponent.lowercased()
        return name.hasSuffix("editor") && FileManager.default.isExecutableFile(atPath: url.path) ? url.standardizedFileURL : nil
    }

    /// Writes `.mcp.json` and `CLAUDE.md` into `root` where they're missing.
    static func writeAgentFiles(in root: URL, name: String, target: String?, editorPackage: URL?, editor: URL?) throws {
        if let config = mcpConfig(editorPackage: editorPackage, editor: editor) {
            try writeIfMissing(config, to: root.appendingPathComponent(".mcp.json"))
        }
        try writeIfMissing(claudeMarkdown(name: name, target: target, editorPackage: editorPackage), to: root.appendingPathComponent("CLAUDE.md"))
    }

    /// The project's `.mcp.json`: one stdio server that opens the editor on the project (the
    /// client starts it in the project folder). The editor executable when known, else
    /// `swift run` in the editor's package; nil without either.
    public static func mcpConfig(editorPackage: URL?, editor: URL?) -> String? {
        let editorArguments: [JSON] = ["--mcp", "--project", "."]
        let server: JSON
        if let editor {
            server = ["type": "stdio", "command": .string(editor.path), "args": .array(editorArguments)]
        } else if let editorPackage {
            let run: [JSON] = ["run", "--package-path", .string(editorPackage.standardizedFileURL.path), "-c", "release", "Editor"]
            server = ["type": "stdio", "command": "swift", "args": .array(run + editorArguments)]
        } else {
            return nil
        }
        let config: JSON = ["mcpServers": .object([EditorMCP.serverName: server])]
        return config.prettyText + "\n"
    }

    /// The project's `CLAUDE.md`: what an agent needs to work in an Acro project.
    public static func claudeMarkdown(name: String, target: String?, editorPackage: URL?) -> String {
        let docs = editorPackage.map { $0.standardizedFileURL.appendingPathComponent("docs").path }
        let code = target.map { "`Sources/\($0)/`" } ?? "the game module's sources (see `\"game\"` in `Project.json`)"
        var text = """
            # \(name)

            An Acro game project. Acro is a Swift game engine with an editor; this folder is
            opened by the editor and its game code is a Swift package the editor builds and
            hot-reloads.

            ## Layout

            - `Project.json`: project settings (name, build scenes, the `"game"` module).
            - `Assets/`: the source of truth for scenes, models, textures, sounds and builder files.
              Each file has a `.meta` sidecar holding its asset id and import settings; keep the
              two together when moving or renaming (prefer the editor's `asset.*` tools).
            - `Library/`: the import cache, rebuilt from `Assets/`. Never edit it; it is gitignored.
            - \(code): game code (`Script` components, other components and systems).
            - `Package.swift`: the game's package, depending on the engine.
            - `Build/`: output of Build Game; gitignored.

            ## Driving the editor (MCP)

            `.mcp.json` registers the `acro` MCP server, which starts the editor on this project
            over stdio. Its tools are the editor's commands: scenes and entities (`scene.*`,
            `entity.*`, `component.*`, `prefab.*`), assets (`asset.*`), play mode (`play.*`),
            screenshots (`view.screenshot`), game code (`game.reload`) and the builders below.

            - Prefer the MCP tools over hand-editing files under `Assets/`: they validate, keep
              sidecars and references intact, and record undo steps labeled "AI:".
            - Destructive tools need `confirm: true`.
            - After a change, check the result: read the tool's warnings, and take a
              `view.screenshot` for anything visual.

            ## Builders

            Content is authored as JSON files under `Assets/`, each with `<name>.new / .get / .set /
            .edit / .open` tools and an editor tab: `.meshbuild` (models from shapes, `meshBuild.*`),
            `.vfx` (particle effects), `.sfx` (synth sound effects), `.music` (songs from chords and
            patterns, `music.*`), `.postfx` (camera looks),
            `.table` (typed data tables, read from game code by row id) and `.terrain` (heightmap
            terrain). Every key in these files is optional.

            ## Game code

            - Behavior goes in `Script` structs (a component with `init()` and an
              `update(_ context:)` run every frame per entity): one file each, made with `script.new`.
              Scripts need no registration: before every build the editor regenerates
              `ScriptRegistry.generated.swift`, which registers every `Script` type in the target.
              Never edit that file.
            - Plain components, systems over several component types, the game's name and reload
              hooks need an entry point: a `@_cdecl("\(GameModuleABI.entryPoint)")` function calling
              `GameModule.register(module) { game in … }` (see SampleGame in github.com/acro-game-engine/samples). It's
              optional, and a script it registers by hand isn't registered twice. Keep its `@_cdecl` name.
            - Run `game.reload` (Reload Game Code) after editing Swift code: it rebuilds the module
              and reloads it with the scene kept. Build errors come back in the result and the log.

            """
        if let docs {
            text += """

                ## Reference

                - Builders: `\(docs)/Builders.md`
                - Every MCP tool and its arguments: `\(docs)/MCPTools.md`

                """
        }
        return text
    }

    static func writeIfMissing(_ text: String, to url: URL) throws {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    static func literal(_ string: String) -> String {
        "\"" + string.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// The project's Package.swift.
    public static func manifest(target: String, engine: URL) -> String {
        """
        // swift-tools-version: 6.0
        // The game's code: a game module the editor builds and hot-reloads (Reload Game Code),
        // and Build Game links into the shipped app. Set \(engineEnvironmentKey) to build against
        // another checkout of the engine.
        import PackageDescription
        import Foundation

        let enginePath = ProcessInfo.processInfo.environment[\(literal(engineEnvironmentKey))] ?? \(literal(engine.standardizedFileURL.path))
        let engine = URL(fileURLWithPath: enginePath).lastPathComponent.lowercased()

        let package = Package(
            name: \(literal(target)),
            platforms: [.macOS(.v14)],
            dependencies: [.package(path: enginePath)],
            targets: [
                // A plain target, not a product: the editor links only its objects into the game
                // module, and the module uses the editor's own copy of Engine.
                .target(name: \(literal(target)), dependencies: [.product(name: "Engine", package: engine)]),
            ]
        )

        """
    }

    /// The project's Package.swift for an editor without an engine checkout (an installed one):
    /// the engine is its release on GitHub, the one this editor is (`EngineVersion.current`), or
    /// `ACRO_ENGINE`'s checkout. The editor compiles the game against its own modules and never
    /// fetches it; `swift build` and IDEs do.
    public static func releaseManifest(target: String, version: String = EngineVersion.current) -> String {
        """
        // swift-tools-version: 6.0
        // The game's code: a game module the editor builds and hot-reloads (Reload Game Code),
        // and Build Game links into the shipped app. The editor compiles it against its own copy
        // of the engine; SwiftPM (and IDEs) use the engine's \(version) release, or the checkout
        // \(engineEnvironmentKey) names.
        import PackageDescription
        import Foundation

        let enginePath = ProcessInfo.processInfo.environment[\(literal(engineEnvironmentKey))].flatMap { $0.isEmpty ? nil : $0 }
        let engineDependency: Package.Dependency = enginePath.map { .package(path: $0) }
            ?? .package(url: "https://github.com/acro-game-engine/engine", exact: \(literal(version)))
        let engine = enginePath.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() } ?? "engine"

        let package = Package(
            name: \(literal(target)),
            platforms: [.macOS(.v14)],
            dependencies: [engineDependency],
            targets: [
                // A plain target, not a product: the editor links only its objects into the game
                // module, and the module uses the editor's own copy of Engine.
                .target(name: \(literal(target)), dependencies: [.product(name: "Engine", package: engine)]),
            ]
        )

        """
    }

    /// The starter script's file name in the game target's folder.
    public static let starterScriptFile = "Spinner.swift"

    /// The starting game code: one `Script`. No entry point: the editor registers the target's
    /// scripts itself (ScriptRegistry), and names the module after the target.
    public static func gameSource(target: String, name: String) -> String {
        """
        import Engine

        // \(name)'s game code. Every `Script` in this folder is registered automatically (the editor
        // regenerates ScriptRegistry.generated.swift before each build): it shows up in Add Component,
        // and its `update` runs every frame in play mode. Reload Game Code rebuilds it with the scene
        // kept; Build Game links it into the app. Add more with New Script (script.new).

        /// Spins its entity around an axis while the game plays.
        public struct Spinner: Script, Equatable, Sendable {
            public static var fieldHints: [String: FieldHints] {
                ["speed": FieldHints(range: -20...20, step: 0.1, tooltip: "Radians per second")]
            }

            public var speed: Float = 1
            public var axis = Vec3(0, 1, 0)

            public init() {}

            public mutating func update(_ context: ScriptContext) {
                context.transform.rotation = Quat(angle: speed * context.dt, axis: axis) * context.transform.rotation
            }
        }

        """
    }
}
