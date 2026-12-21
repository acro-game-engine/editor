import EditorBuilders
import EditorCore
import Engine
import Foundation
#if os(Windows)
import ucrt
#endif

// The in-engine editor: `swift run -c release Editor [path/to/scene.json] [--project <folder>] [--backend metal|vulkan]`.
// Everything lives in EditorCore; this only reads the command line and runs it.

let usage = """
    Usage: Editor [scene.json] [--project <folder>] [--launcher] [--game <target | module.dylib> [--game-package <folder>]] [--game-watch | --no-game-watch]
                  [--backend metal|vulkan] [--mcp [--mcp-new-editor]] [--headless] [--mcp-port <port>] [--mcp-http | --no-mcp-http] [--mcp-read-only]
           Editor --mcp-tool-docs
           Editor --cook <project> [...] | --build-game <project> [...] | --build-server <project> [...]   (see Editor --cook --help)
           Editor --update [--check]   (installs the latest release over this editor; see Editor --update --help)
           Editor --memory-check <project> [--platform macos|linux|windows|web] [--json]   (memory budgets for CI; exit 3 when over)

    Opens the scene file, or starts with a new scene; --project opens a project (Project.json,
    Assets/, Library/) and imports its assets. Without either the editor starts on the launcher
    (recent projects, New Project, Open…), or in the last project when the launcher's "Reopen last
    project" is on; --launcher always starts on it. Environment: EDITOR_PREFS=<file> moves the
    prefs file (dock layout, last scene, theme, uiScale, recent projects); EDITOR_THEME=<Dark|Light|High Contrast>
    and EDITOR_UI_SCALE=<0.85…2> override the prefs; EDITOR_WINDOW_SIZE=<w>x<h> sizes the window;
    ENGINE_SCREENSHOT=<png> renders a deterministic frame and quits.

    Game code: a project's "game" setting (Project.json) names its game module, which the editor
    builds and loads when the project opens: its components in Add Component, its systems in play
    mode, Reload Game Code to rebuild and reload it with the scene kept. Saving its sources reloads it
    too (the editor setting "Reload when its sources are saved", on by default; --game-watch /
    --no-game-watch turn it on or off for this run). --game <target> overrides it with that SwiftPM
    target, in the package --game-package names, else the one at or above the --project folder or
    the working directory; --game <path>.dylib loads a prebuilt module. For example, with the
    samples repository beside the editor's:
        swift run Editor --project ../samples/Projects/SampleGame
        swift run Editor --game SampleGame --game-package ../samples

    MCP (AI clients drive the editor; see README): the editor serves Streamable HTTP on
    127.0.0.1:7333 (--mcp-port, EDITOR_MCP_PORT; the next free port if taken) with a bearer token
    written to <project>/Library/mcp.json; --no-mcp-http or EDITOR_MCP_HTTP=0 turns it off.
    --mcp serves a client on stdin/stdout instead (`claude mcp add acro -- swift run Editor --mcp`);
    add --mcp-http to serve HTTP too. With --project, --mcp attaches to an editor that already has
    that project open (relaying to its HTTP server) instead of opening another; --mcp-new-editor
    opens one anyway. --headless runs without a window (needs --mcp or --mcp-http).
    --mcp-read-only exposes only read-only tools. --mcp-tool-docs prints the tool reference
    (docs/MCPTools.md) generated from the command registry.
    """

// Double-clicked on Windows, the console closes on exit: show errors and crashes in a message box.
StartupErrors.install(title: "Editor")
#if os(Windows)
// The editor links the engine as Engine.dll (the engine is another package, where Engine is a
// `.dynamic` product on Windows), so game modules import the engine's symbols from Engine.dll:
// they link Engine.lib, which the build writes beside Editor.exe, not an Editor.lib
// (GameModuleBuilder.defaultHostImportLibrary). ACRO_HOST_IMPORT_LIBRARY still overrides it.
if (ProcessInfo.processInfo.environment["ACRO_HOST_IMPORT_LIBRARY"] ?? "").isEmpty,
   let executable = Bundle.main.executableURL?.resolvingSymlinksInPath() {
    let engineLibrary = executable.deletingLastPathComponent().appendingPathComponent("Engine.lib")
    if FileManager.default.fileExists(atPath: engineLibrary.path) { _ = _putenv_s("ACRO_HOST_IMPORT_LIBRARY", engineLibrary.path) }
}
#endif
// The builder tabs (Mesh Builder, Terrain Builder…) live in modules of their own; hand them to EditorCore.
MainActor.assumeIsolated { EditorBuilders.registerAll() }

// Out-of-process play mode's game process (EditorPlayHost.swift), started by the editor itself.
if CommandLine.arguments.dropFirst().first == "--play-host" {
    MainActor.assumeIsolated { PlayHostChild.run() }
}

var config = EngineConfig(title: "Editor", width: 1440, height: 900, showDebugOverlay: false)
config.icon = EditorAppIcon.image()
// Below this the panels' minimum sizes no longer fit (docs/EditorUIReview.md #23).
config.minimumWindowSize = (Int(EditorApp.minimumWindowSize.x), Int(EditorApp.minimumWindowSize.y))
// EDITOR_WINDOW_SIZE=<w>x<h> (points) opens the window at that size, even past the screen (UI reviews).
if let size = ProcessInfo.processInfo.environment["EDITOR_WINDOW_SIZE"]?.split(separator: "x").compactMap({ Int($0) }), size.count == 2 {
    config.width = size[0]
    config.height = size[1]
    config.allowsWindowLargerThanScreen = true
}
var scenePath: String?
var projectPath: String?
var mcpStdio = false
var headless = false
var mcpNewEditor = false
var mcpHTTP: Bool?
var mcpPort: UInt16?
var mcpReadOnly = false
var game: GameModuleSettings?
var gamePackage: String?
var gameWatch: Bool?
var launcher = false
var arguments = Array(CommandLine.arguments.dropFirst())

// Updating the editor itself (EditorUpdater.swift, docs/Updating.md).
if EditorUpdateCLI.handles(arguments) {
    exit(EditorUpdateCLI.run(arguments))
}

// The memory budget check for CI (MemoryCheckCLI.swift).
if MemoryCheckCLI.handles(arguments) {
    exit(MainActor.assumeIsolated { MemoryCheckCLI.run(arguments) })
}

// The release archives' copy of the engine's compiled modules, which game code is compiled
// against without an engine checkout (GameModuleHost.swift in the engine):
// `Editor --export-engine-modules <folder> [--from <build products folder>] [--source <folder>]`,
// by default from the build this executable is in. Also writes the engine's source the modules
// were compiled from, with the compile settings in modules.json, to `--source` (default
// EngineSource beside <folder>): an editor whose SDK or compiler differs rebuilds the modules
// from it (GameModuleRebuild.swift in the engine). Scripts/make-editor-app.sh and
// package-release.* run it.
// The macOS app icon as an .iconset folder (every size iconutil wants), drawn by EditorAppIcon:
// `Editor --export-app-iconset <folder>`. Scripts/make-editor-app.sh turns it into AppIcon.icns,
// what Finder, Spotlight and the Dock show while the editor isn't running.
if arguments.first == "--export-app-iconset" {
    guard arguments.count >= 2 else {
        print("Usage: Editor --export-app-iconset <folder>")
        exit(2)
    }
    do {
        let folder = URL(fileURLWithPath: arguments[1], isDirectory: true)
        for (name, size) in EditorAppIcon.iconsetFiles {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try EditorAppIcon.image(size: size).pngData().write(to: folder.appendingPathComponent(name))
        }
        exit(0)
    } catch {
        print("error: \(error)")
        exit(1)
    }
}

if arguments.first == "--export-engine-modules" {
    guard arguments.count >= 2 else {
        print("Usage: Editor --export-engine-modules <folder> [--from <build products folder>] [--source <folder>]")
        exit(2)
    }
    let destination = URL(fileURLWithPath: arguments[1], isDirectory: true).standardizedFileURL
    var products = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()
    if let index = arguments.firstIndex(of: "--from"), index + 1 < arguments.count {
        products = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
    }
    guard let products, let host = GameModuleHost.at(products), host.enginePackage != nil || GameModuleHost.bundled(at: products) != nil else {
        print("error: no engine modules (Engine.swiftmodule) and engine package for the build in \(products?.path ?? "?")")
        exit(1)
    }
    var source = destination.deletingLastPathComponent().appendingPathComponent(GameModuleBundle.sourceFolderName, isDirectory: true)
    if let index = arguments.firstIndex(of: "--source"), index + 1 < arguments.count {
        source = URL(fileURLWithPath: arguments[index + 1], isDirectory: true).standardizedFileURL
    }
    do {
        var warning: String?
        let bundle = try GameModuleBundle.write(from: host, to: destination, sourceDestination: source, products: products, warning: &warning)
        let sdk = bundle.sdk.map { $0.isEmpty ? "" : ", SDK \($0)" } ?? ""
        print("\(destination.path): \(bundle.swiftModules.count) Swift modules, \(bundle.moduleMaps.count) C modules (\(bundle.compiler)\(sdk))")
        if let recipes = bundle.recipes {
            print("\(source.path): the source of \(recipes.count) Swift modules (\(recipes.reduce(0) { $0 + $1.sources.count }) files), recorded to rebuild them for another SDK or compiler")
        }
        if let warning { print("warning: \(warning)") }
        exit(0)
    } catch {
        print("error: \(error)")
        exit(1)
    }
}

// `Editor --prepare-engine-modules [--modules <EngineModules folder>] [--force]`: what the editor
// does in the background at launch (EngineModulesPreparation.swift), in the terminal: when the
// shipped engine modules were built with another compiler or SDK, rebuilds them for this one
// into the cache (GameModuleRebuild.swift in the engine) and prints where and how long it took.
// `--force` rebuilds even when the shipped ones can be read.
if arguments.first == "--prepare-engine-modules" {
    exit(EngineModulesPreparation.runCommandLine(Array(arguments.dropFirst())))
}

// Cooking and exporting run without a window (EditorPackagingCLI).
if EditorPackagingCLI.handles(arguments) {
    exit(MainActor.assumeIsolated { EditorPackagingCLI.run(arguments) })
}

func fail(_ message: String) -> Never {
    StartupErrors.fatal(message)
}

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--backend":
        guard let name = arguments.first, let backend = GraphicsBackend(rawValue: name) else {
            fail("--backend needs one of: \(GraphicsBackend.available.map(\.rawValue).joined(separator: ", "))")
        }
        arguments.removeFirst()
        config.backend = backend
    case "--project":
        guard let path = arguments.first else { fail("--project needs a folder") }
        arguments.removeFirst()
        projectPath = path
    case "--game":
        guard let value = arguments.first else { fail("--game needs a target name or a module path") }
        arguments.removeFirst()
        game = GameModuleSettings(argument: value)
    case "--game-package":
        guard let value = arguments.first else { fail("--game-package needs a package folder") }
        arguments.removeFirst()
        gamePackage = value
    case "--game-watch":
        gameWatch = true
    case "--no-game-watch":
        gameWatch = false
    case "--launcher":
        launcher = true
    case "--mcp":
        mcpStdio = true
    case "--headless":
        headless = true
    case "--mcp-new-editor":
        mcpNewEditor = true
    case "--mcp-http":
        mcpHTTP = true
    case "--no-mcp-http":
        mcpHTTP = false
    case "--mcp-read-only":
        mcpReadOnly = true
    case "--mcp-tool-docs":
        print(EditorToolReference.markdown(), terminator: "")
        exit(0)
    case "--mcp-port":
        guard let port = arguments.first.flatMap({ UInt16($0) }) else { fail("--mcp-port needs a port number") }
        arguments.removeFirst()
        mcpPort = port
    case "--help", "-h":
        print(usage)
        exit(0)
    default:
        if argument.hasPrefix("-") { fail("Unknown option '\(argument)'\n\n\(usage)") }
        scenePath = argument
    }
}

var options = EditorOptions.fromEnvironment(scenePath: scenePath, projectPath: projectPath)
options.mcp.stdio = mcpStdio
// With stdio the client launched the editor; HTTP only when asked (another editor may hold the port).
options.mcp.http = mcpHTTP ?? (mcpStdio ? false : options.mcp.http)
if let mcpPort { options.mcp.port = mcpPort }
options.mcp.readOnly = mcpReadOnly
options.gameWatch = gameWatch
if let gamePackage {
    guard game?.target != nil else { fail("--game-package goes with --game <target>") }
    let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    game?.package = URL(fileURLWithPath: gamePackage, relativeTo: cwd).standardizedFileURL.path
}
options.game = game
// The launcher: with --launcher; on a plain windowed launch (not for screenshots, nor when an MCP
// client started the editor over stdio, nor headless).
if launcher {
    options.launcher = .always
} else if scenePath == nil, projectPath == nil, !headless, !mcpStdio, !options.deterministic {
    options.launcher = .auto
}

// --mcp on a project an editor already has open: attach to that editor (over its HTTP server)
// rather than opening a second window. --mcp-new-editor always starts one.
if mcpStdio, !headless, !mcpNewEditor, let projectPath, let code = EditorMCP.attachToRunningEditor(projectPath: projectPath) {
    exit(code)
}

if headless {
    exit(EditorHeadless.run(options: options))
}

do {
    // The app first: with --mcp it claims stdout before the engine prints anything.
    let app = EditorApp(options: options)
    let engine = try Engine(config: config)
    try engine.run(app)
    app.shutdown(quitReason: engine.quitReason)
    // Releases before 1.34 were Editor.app; quitting renames one to Acro Editor.app (not while an
    // update waits to swap it, which needs the old path).
    if MainActor.assumeIsolated({ app.session.updater.staged == nil }) {
        EditorBundleName.renameLegacyBundle()
    }
} catch {
    fail("Fatal: \(error)")
}
