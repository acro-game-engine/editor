import EngineMCP
import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersAnimation
@testable import EditorBuildersMesh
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

// The launcher (card #673): the recent projects list (persistence, dedupe, cap, pin order,
// missing folders, every way of opening a project moving it to the top), the project templates,
// Close Project returning to the launcher, the launcher's keys and forms, and its MCP commands
// (with the sandbox). Everything lives in temporary folders; the prefs file is a temporary one
// and crash recovery is off, so nothing touches the real prefs or home folder.

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("LauncherTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// A headless editor showing the launcher (or as `launcher` says), with prefs in `prefs` if given.
@MainActor private func launcherApp(prefs: URL? = nil, launcher: EditorOptions.LauncherMode = .always,
                                    size: Vec2 = Vec2(1280, 720)) -> EditorApp {
    var options = EditorOptions(deterministic: prefs == nil, prefsURL: prefs)
    options.recovery = false
    options.launcher = launcher
    let app = EditorApp(options: options)
    app.session.log.echoesToStandardOutput = false
    // Projects made from the Game Module template say "game": loading SampleGame's module here
    // would register its components for the whole test process; act as if --game said otherwise.
    app.session.gameModule.commandLineSettings = GameModuleSettings()
    app.setupWithoutWindow(size: size)
    app.session.log.echoesToStandardOutput = false
    return app
}

/// A clock the tests move forward.
@MainActor private final class TestClock {
    var date = Date(timeIntervalSince1970: 1_800_000_000)
    func tick(_ seconds: Double = 60) -> Date {
        date += seconds
        return date
    }
}

/// Drives a session as an MCP client does, sandboxed to `workspace` while no project is open.
@MainActor private struct LauncherClient {
    let mcp: EditorMCP
    let connection: MCPMemoryConnection
    let app: EditorApp

    init(_ app: EditorApp, workspace: URL) {
        self.app = app
        mcp = EditorMCP(session: app.session)
        mcp.workspaceRoot = workspace
        mcp.server.log = { _ in }
        connection = MCPMemoryConnection(inbox: mcp.server.inbox)
        connection.send(["jsonrpc": "2.0", "id": "init", "method": "initialize",
                         "params": ["protocolVersion": "2025-06-18", "capabilities": [:], "clientInfo": ["name": "launcher-test"]]])
        mcp.pump()
        _ = connection.output.take()
    }

    /// The call's result (`isError`, `structuredContent`, `content`).
    func call(_ name: String, _ arguments: JSON = [:]) -> JSON {
        let id = JSON.string(UUID().uuidString)
        connection.send(["jsonrpc": "2.0", "id": id, "method": "tools/call", "params": ["name": .string(name), "arguments": arguments]])
        mcp.pump()
        let reply = connection.output.take().first { $0["id"] == id } ?? nil
        app.syncPanels()
        return reply["result"] ?? nil
    }

    func text(_ result: JSON) -> String { result["content"]?.arrayValue?.first?["text"]?.stringValue ?? "" }
}

@MainActor @Suite struct LauncherTests {
    // MARK: The list

    @Test func recentListDedupesCapsAndPutsPinnedFirst() throws {
        let folder = temporaryDirectory()
        let clock = TestClock()
        let list = RecentProjectList()
        list.now = { clock.tick() }
        var changes = 0
        list.onChange = { changes += 1 }
        let projects = try (1...5).map { try Project.create(at: folder.appendingPathComponent("P\($0)")) }
        for project in projects { list.noteOpened(project) }
        #expect(list.entries.map(\.name) == ["P5", "P4", "P3", "P2", "P1"])
        #expect(changes == 5)

        // The same folder spelled differently (trailing slash, "..", a symbolic link) is one entry.
        let link = folder.appendingPathComponent("Link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: projects[0].root)
        for spelling in [projects[0].root.path + "/", folder.path + "/P2/../P1", link.path] {
            list.noteOpened(try Project.open(at: URL(fileURLWithPath: spelling)))
        }
        #expect(list.entries.count == 5)
        #expect(list.entries.first?.name == "P1")
        #expect(list.entry(link.path)?.name == "P1")
        #expect(list.entry(projects[0].settingsURL.path)?.name == "P1")
        #expect(list.entry("p3")?.name == "P3")  // by name, ignoring case

        // Pinned first; pinning keeps the pinned ones' own order by last opened.
        list.setPinned(true, projects[2].root.path)
        list.setPinned(true, projects[4].root.path)
        #expect(list.entries.map(\.name) == ["P5", "P3", "P1", "P4", "P2"])
        list.setPinned(false, "P5")
        #expect(list.entries.map(\.name) == ["P3", "P1", "P5", "P4", "P2"])

        // The cap drops the oldest unpinned ones, never pinned ones.
        list.capacity = 3
        #expect(list.entries.map(\.name) == ["P3", "P1", "P5"])
        list.setPinned(true, "P5")
        list.setPinned(true, "P1")
        list.capacity = 2
        #expect(Set(list.entries.map(\.name)) == ["P1", "P3", "P5"], "pinned ones beyond the cap stay")
        let allPinned = list.entries.allSatisfy(\.pinned)
        #expect(allPinned)
        #expect(RecentProjectList.defaultCapacity == 20)

        // Stored duplicates (another spelling) load as one, the newest and pinned if either was.
        let stored = [RecentProject(path: projects[1].root.path, name: "Old", lastOpened: clock.date - 1000, pinned: true),
                      RecentProject(path: projects[1].root.path + "/", name: "New", lastOpened: clock.date)]
        let loaded = RecentProjectList(entries: stored)
        #expect(loaded.entries.count == 1)
        #expect(loaded.entries.first?.name == "New" && loaded.entries.first?.pinned == true)

        // Filtering by name or folder, every word.
        #expect(list.filtered("p1").map(\.name) == ["P1"])
        #expect(list.filtered("LauncherTests p5").map(\.name) == ["P5"])
        #expect(list.filtered("nothing").isEmpty)
        #expect(list.filtered("").count == list.entries.count)
    }

    @Test func relativeTimes() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(RecentProjectList.relativeTime(now - 10, now: now) == "just now")
        #expect(RecentProjectList.relativeTime(now - 60, now: now) == "1 minute ago")
        #expect(RecentProjectList.relativeTime(now - 7200, now: now) == "2 hours ago")
        #expect(RecentProjectList.relativeTime(now - 86_400 * 1.5, now: now) == "yesterday")
        #expect(RecentProjectList.relativeTime(now - 86_400 * 3, now: now) == "3 days ago")
        #expect(RecentProjectList.relativeTime(now - 86_400 * 10, now: now) == "last week")
        #expect(RecentProjectList.relativeTime(now - 86_400 * 400, now: now).contains("20"))
    }

    @Test func recentProjectsPersistInThePrefs() throws {
        let folder = temporaryDirectory()
        let prefsURL = folder.appendingPathComponent("prefs/prefs.json")
        let app = launcherApp(prefs: prefsURL)
        let session = app.session
        try session.commands.run(ProjectNewCommand.self, .init(name: "First", location: folder.path, template: .empty))
        try session.commands.run(ProjectNewCommand.self, .init(name: "Second", location: folder.path, template: .starter))
        try session.commands.run(ProjectRecentPinCommand.self, .init(path: "First"))
        try session.commands.run(LauncherSettingsCommand.self, .init(reopenLastProject: true))
        app.savePrefs()

        let prefs = try #require(try EditorPrefsStore(url: prefsURL).load())
        #expect(prefs.recentProjects?.map(\.name) == ["First", "Second"])
        #expect(prefs.recentProjects?.first?.pinned == true)
        #expect(prefs.reopenLastProject == true)
        #expect(prefs.newProjectLocation == folder.path)
        #expect(prefs.recentProjects?.last?.lastScene?.hasSuffix("Second/Assets/Scenes/Main.scene") == true)

        // A new editor reads them back, and with "reopen last project" starts in Second (opened last).
        let again = launcherApp(prefs: prefsURL, launcher: .auto)
        #expect(again.session.recentProjects.entries.map(\.name) == ["First", "Second"])
        #expect(!again.isLauncherShown)
        #expect(again.session.project?.name == "Second")
        #expect(again.session.document.url?.lastPathComponent == "Main.scene")
        // Without it, the launcher.
        try again.session.commands.run(LauncherSettingsCommand.self, .init(reopenLastProject: false))
        again.savePrefs()
        let third = launcherApp(prefs: prefsURL, launcher: .auto)
        #expect(third.isLauncherShown && third.session.project == nil)
        // An old prefs file (before the launcher) starts the list with its last project.
        var old = EditorPrefs()
        old.lastProjectPath = folder.appendingPathComponent("First").path
        try EditorPrefsStore(url: prefsURL).save(old)
        #expect(launcherApp(prefs: prefsURL).session.recentProjects.entries.map(\.name) == ["First"])
    }

    @Test func missingFoldersCanBeLocatedOrRemoved() throws {
        let folder = temporaryDirectory()
        let app = launcherApp()
        let session = app.session
        try session.commands.run(ProjectNewCommand.self, .init(name: "Wanderer", location: folder.path, template: .starter))
        try session.commands.run(ProjectRecentPinCommand.self, .init(path: "Wanderer"))
        try session.commands.run(LauncherShowCommand.self)
        let moved = folder.appendingPathComponent("Elsewhere/Wanderer")
        try FileManager.default.createDirectory(at: moved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: folder.appendingPathComponent("Wanderer"), to: moved)

        let listed = try session.commands.run(ProjectRecentListCommand.self, .init())
        #expect(listed.projects.first?.missing == true)
        #expect(listed.projects.first?.lastOpenedText == "just now")
        // Opening it fails (and the launcher stays); its row offers Locate… and Remove.
        #expect(throws: (any Error).self) { try session.commands.run(ProjectOpenCommand.self, .init(path: "Wanderer", openLastScene: true)) }
        app.syncPanels()
        let items = app.ui.accessibilityElements().filter { $0.isOnScreen }
        #expect(items.contains { $0.label == "Locate Wanderer…" && $0.command == ProjectRecentLocateCommand.id.rawValue })
        #expect(items.contains { $0.label == "Remove Wanderer from the list" && $0.command == ProjectRecentRemoveCommand.id.rawValue })
        #expect(items.contains { $0.label == "Wanderer" && $0.value?.hasPrefix("missing") == true })

        // Locate: it keeps its pin and its last scene moves with it.
        let located = try session.commands.run(ProjectRecentLocateCommand.self, .init(path: "Wanderer", newPath: moved.path))
        #expect(!located.missing && located.pinned && located.path == RecentProjectList.key(moved.path))
        #expect(located.lastScene == RecentProjectList.key(moved.path) + "/Assets/Scenes/Main.scene")
        try session.commands.run(ProjectOpenCommand.self, .init(path: "Wanderer", openLastScene: true))
        #expect(session.project?.root.path == moved.standardizedFileURL.path)
        #expect(session.document.url?.lastPathComponent == "Main.scene")
        // Locating at a folder that isn't a project fails.
        #expect(throws: (any Error).self) {
            try session.commands.run(ProjectRecentLocateCommand.self, .init(path: "Wanderer", newPath: folder.path))
        }
        // Remove takes it off the list, the folder stays.
        try session.commands.run(ProjectRecentRemoveCommand.self, .init(path: "Wanderer"))
        #expect(session.recentProjects.entries.isEmpty)
        #expect(Project.exists(at: moved))
        #expect(throws: (any Error).self) { try session.commands.run(ProjectRecentRemoveCommand.self, .init(path: "Wanderer")) }
    }

    @Test func openingAProjectAnyWayPutsItOnTop() throws {
        let folder = temporaryDirectory()
        let a = try Project.create(at: folder.appendingPathComponent("Alpha"))
        let b = try Project.create(at: folder.appendingPathComponent("Beta"))
        // The command line (--project).
        var options = EditorOptions(projectPath: a.root.path, deterministic: true)
        options.launcher = .auto
        options.recovery = false
        let app = EditorApp(options: options)
        app.session.log.echoesToStandardOutput = false
        app.setupWithoutWindow()
        let session = app.session
        #expect(!app.isLauncherShown, "--project skips the launcher")
        #expect(session.recentProjects.entries.map(\.name) == ["Alpha"])
        // MCP / the toolbar (project.open).
        try session.commands.run(ProjectOpenCommand.self, .init(path: b.root.path))
        #expect(session.recentProjects.entries.map(\.name) == ["Beta", "Alpha"])
        // The toolbar's Open Project button: without a window there's no folder picker, so it goes
        // to the launcher's Open form.
        app.openProject()
        #expect(app.isLauncherShown && app.launcher.page == .open)
        try session.commands.run(ProjectOpenCommand.self, .init(path: a.root.path))
        #expect(session.recentProjects.entries.map(\.name) == ["Alpha", "Beta"])
        // project.new.
        try session.commands.run(ProjectNewCommand.self, .init(path: folder.appendingPathComponent("Gamma").path))
        #expect(session.recentProjects.entries.map(\.name) == ["Gamma", "Alpha", "Beta"])
        // A scene saved in a project becomes its last scene; saving outside the project is refused.
        try session.commands.run(SceneSaveAsCommand.self, .init(path: folder.appendingPathComponent("Gamma/Assets/Level.scene").path))
        #expect(session.recentProjects.entry("Gamma")?.lastScene?.hasSuffix("Gamma/Assets/Level.scene") == true)
        #expect(throws: (any Error).self) {
            try session.commands.run(SceneSaveAsCommand.self, .init(path: folder.appendingPathComponent("Outside.scene").path))
        }
        #expect(session.recentProjects.entry("Gamma")?.lastScene?.hasSuffix("Level.scene") == true)
    }

    @Test func filesPanelScenesAreFromTheProjectFolder() throws {
        let folder = temporaryDirectory()
        let project = try Project.create(at: folder.appendingPathComponent("Alpha"))
        var options = EditorOptions(projectPath: project.root.path, deterministic: true)
        options.recovery = false
        let app = EditorApp(options: options)
        app.session.log.echoesToStandardOutput = false
        app.setupWithoutWindow()
        let session = app.session
        app.toolbar.refresh()
        #expect(app.toolbar.projectLabel.text == "Alpha")
        #expect(app.toolbar.projectLabel.tooltip?.contains(project.root.path) == true)
        // The Files panel's New Scene makes it in the project's Assets/Scenes, and the scene
        // path is kept from the project folder.
        app.files.startNaming(.scene)
        app.files.create(named: "Level")
        #expect(session.document.url?.path.hasSuffix("Alpha/Assets/Scenes/Level.scene") == true)
        #expect(app.scenePath == "Assets/Scenes/Level.scene")
        #expect(app.files.files.contains { $0.path == "Assets/Scenes/Level.scene" && $0.kind == .scene })
        // A click on it in Files opens it again.
        session.run(SceneNewCommand.self)
        let level = try #require(app.files.files.first { $0.path == "Assets/Scenes/Level.scene" })
        app.files.open(level)
        #expect(session.document.url?.path.hasSuffix("Alpha/Assets/Scenes/Level.scene") == true)
        // The name is taken now.
        #expect(throws: CommandError.self) { try session.commands.run(FilesNewSceneCommand.self, .init(name: "Level")) }
        // A path outside the project stays whole.
        #expect(app.toolbarScenePath("/tmp/elsewhere.scene") == "/tmp/elsewhere.scene")
        #expect(app.toolbarScenePath(project.root.appendingPathComponent("Assets/Level.scene").path) == "Assets/Level.scene")
        // Closing the project: the label says so.
        session.run(LauncherShowCommand.self)
        app.toolbar.refresh()
        #expect(app.toolbar.projectLabel.text == "No project")
    }

    @Test func toolbarNewProjectGoesToTheLaunchersForm() throws {
        let folder = temporaryDirectory()
        let project = try Project.create(at: folder.appendingPathComponent("Alpha"))
        var options = EditorOptions(projectPath: project.root.path, deterministic: true)
        options.recovery = false
        let app = EditorApp(options: options)
        app.session.log.echoesToStandardOutput = false
        app.setupWithoutWindow()
        app.newProject()
        #expect(app.isLauncherShown && app.launcher.page == .newProject)
        #expect(app.session.project == nil)
    }

    // MARK: Templates

    @Test func newProjectFromEachTemplateOpensIt() throws {
        let folder = temporaryDirectory()
        let app = launcherApp()
        let session = app.session
        #expect(app.isLauncherShown)

        try session.commands.run(ProjectNewCommand.self, .init(name: "Blank", location: folder.path, template: .empty))
        #expect(!app.isLauncherShown && session.project?.name == "Blank")
        #expect(session.document.url == nil && session.world.entityCount == 0)

        try session.commands.run(LauncherShowCommand.self)
        try session.commands.run(ProjectNewCommand.self, .init(name: "Starter", location: folder.path, template: .starter))
        #expect(session.project?.name == "Starter")
        #expect(session.document.url?.path.hasSuffix("Starter/Assets/Scenes/Main.scene") == true)
        #expect(session.world.entityCount > 5)
        #expect(session.project?.settings.build?.scenes == [ProjectTemplate.mainScene])
        // Every template gets a Swift package for game code.
        let starter = try #require(session.project)
        #expect(starter.settings.game?.target == "Starter" && starter.settings.game?.package == ".")
        for path in ["Package.swift", "Sources/Starter/Spinner.swift", "Sources/Starter/ScriptRegistry.generated.swift", ".gitignore"] {
            #expect(FileManager.default.fileExists(atPath: starter.root.appendingPathComponent(path).path), "\(path)")
        }

        try session.commands.run(LauncherShowCommand.self)
        // The Game Module template copies the samples repository's SampleGame: the fixture's copy here.
        setenv("EDITOR_SAMPLE_PROJECT", sampleGameProject.path, 1)
        #expect(ProjectTemplate.sampleGameURL()?.path == sampleGameProject.standardizedFileURL.path)
        let gameFolder = folder.appendingPathComponent("Shooter Game")
        try session.commands.run(ProjectNewCommand.self, .init(path: gameFolder.path, name: "Shooter", template: .game))
        let project = try #require(session.project)
        #expect(project.name == "Shooter" && project.root.lastPathComponent == "Shooter Game")
        let game = try #require(project.settings.game)
        // The sample's game code becomes the project's own package.
        #expect(game.target == "Shooter" && game.package == ".")
        #expect(FileManager.default.fileExists(atPath: project.root.appendingPathComponent("Package.swift").path))
        #expect(FileManager.default.fileExists(atPath: project.root.appendingPathComponent("Sources/Shooter/SampleGame.swift").path))
        #expect(FileManager.default.fileExists(atPath: project.url(forAssetPath: "Models/BoomBox.glb").path))
        #expect(!FileManager.default.fileExists(atPath: project.libraryURL.appendingPathComponent("index.json").path),
                "the sample's Library isn't copied")
        #expect(session.document.url?.lastPathComponent == "Main.scene")
        #expect(session.recentProjects.entries.first?.hasGame == true)
        #expect(session.recentProjects.entries.map(\.name) == ["Shooter", "Starter", "Blank"])

        // A folder that already holds a project is refused.
        #expect(throws: (any Error).self) {
            try session.commands.run(ProjectNewCommand.self, .init(name: "Starter", location: folder.path, template: .starter))
        }
        // A name with a slash, or no name and no path.
        #expect(throws: (any Error).self) { try session.commands.run(ProjectNewCommand.self, .init(name: "a/b", location: folder.path)) }
        #expect(throws: (any Error).self) { try session.commands.run(ProjectNewCommand.self, .init()) }
        // New Project remembers the location for next time.
        #expect(session.recentProjects.newProjectLocation == folder.path)
    }

    @Test func scaffoldWritesAPackageForGameCode() throws {
        let folder = temporaryDirectory()
        let engine = try #require(ProjectScaffold.findEngine())
        var project = try Project.create(at: folder.appendingPathComponent("my cool-game"))
        #expect(engine.standardizedFileURL.path == testEnginePackage.standardizedFileURL.path, "the engine this build was made with")
        let result = try ProjectScaffold.write(into: &project, engine: engine)
        #expect(result.target == "MyCoolGame" && result.skipped == nil)
        #expect(project.settings.game == GameModuleSettings(target: "MyCoolGame", package: "."))
        #expect(try Project.open(at: project.root).settings.game?.target == "MyCoolGame", "saved")
        let manifest = try String(contentsOf: project.root.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(manifest.contains(engine.path) && manifest.contains("ACRO_ENGINE") && manifest.contains(#"name: "MyCoolGame""#))
        let source = try String(contentsOf: project.root.appendingPathComponent("Sources/MyCoolGame/ScriptRegistry.generated.swift"), encoding: .utf8)
        #expect(source.contains(GameModuleABI.scriptsEntryPoint) && source.contains("discoveredScript(Spinner.self)"))
        let ignore = try String(contentsOf: project.root.appendingPathComponent(".gitignore"), encoding: .utf8)
        #expect(ignore.contains("/Library/") && ignore.contains("/.build/") && ignore.contains("/Build/"))

        // Agent files: .mcp.json starts the editor over stdio (swift run in the editor's package
        // without a known editor executable), CLAUDE.md.
        let editorPackage = try #require(ProjectScaffold.findEditorPackage())
        #expect(ProjectScaffold.isEditorPackage(editorPackage))
        let mcpData = try Data(contentsOf: project.root.appendingPathComponent(".mcp.json"))
        let server = try #require(JSON(data: mcpData)["mcpServers"]?["acro"])
        #expect(server["type"]?.stringValue == "stdio" && server["command"]?.stringValue == "swift")
        let args = server["args"]?.arrayValue?.compactMap(\.stringValue) ?? []
        #expect(args.contains(editorPackage.standardizedFileURL.path) && args.suffix(4) == ["Editor", "--mcp", "--project", "."])
        let claude = try String(contentsOf: project.root.appendingPathComponent("CLAUDE.md"), encoding: .utf8)
        #expect(claude.hasPrefix("# my cool-game") && claude.contains("Sources/MyCoolGame/") && claude.contains("docs/MCPTools.md"))

        // Again: an existing Package.swift is kept, the .gitignore isn't repeated.
        let again = try ProjectScaffold.write(into: &project, engine: engine)
        #expect(again.target == nil && again.skipped != nil)
        #expect(try String(contentsOf: project.root.appendingPathComponent(".gitignore"), encoding: .utf8) == ignore)

        // No engine checkout but the editor's compiled modules (an installed editor): a package
        // depending on the engine's release, which only SwiftPM would fetch.
        var installed = try Project.create(at: folder.appendingPathComponent("Installed"))
        let modules = GameModuleHost(modules: folder.path, enginePackage: nil, compilerArguments: [])
        let release = try ProjectScaffold.write(into: &installed, engine: nil, editor: nil, editorPackage: nil, modules: modules)
        #expect(release.target == "Installed" && installed.settings.game?.target == "Installed")
        let releaseManifest = try String(contentsOf: installed.root.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(releaseManifest.contains("https://github.com/acro-game-engine/engine") && releaseManifest.contains("exact: \"\(EngineVersion.current)\""))
        #expect(releaseManifest.contains("ACRO_ENGINE"))

        // No engine and no modules: no package, and why.
        var bare = try Project.create(at: folder.appendingPathComponent("Bare"))
        let skipped = try ProjectScaffold.write(into: &bare, engine: nil, editor: nil, editorPackage: nil, modules: nil)
        #expect(skipped.target == nil && skipped.skipped?.contains("ACRO_ENGINE") == true && bare.settings.game == nil)
        #expect(!FileManager.default.fileExists(atPath: bare.root.appendingPathComponent("Package.swift").path))
        // …but CLAUDE.md still, and no .mcp.json with nothing to launch.
        #expect(FileManager.default.fileExists(atPath: bare.root.appendingPathComponent("CLAUDE.md").path))
        #expect(!FileManager.default.fileExists(atPath: bare.root.appendingPathComponent(".mcp.json").path))
    }

    @Test func scaffoldMCPConfigPrefersTheEditorExecutable() throws {
        let text = try #require(ProjectScaffold.mcpConfig(editorPackage: URL(fileURLWithPath: "/editor"),
                                                          editor: URL(fileURLWithPath: "/apps/Editor")))
        let server = try #require(JSON(data: Data(text.utf8))["mcpServers"]?["acro"])
        #expect(server["command"]?.stringValue == "/apps/Editor")
        #expect(server["args"]?.arrayValue?.compactMap(\.stringValue) == ["--mcp", "--project", "."])
        #expect(ProjectScaffold.mcpConfig(editorPackage: nil, editor: nil) == nil)
    }

    @Test func scaffoldTargetNames() {
        #expect(ProjectScaffold.targetName(for: "My Game") == "MyGame")
        #expect(ProjectScaffold.targetName(for: "space-shooter 2!") == "SpaceShooter2")
        #expect(ProjectScaffold.targetName(for: "3D Racer") == "Game3DRacer")
        #expect(ProjectScaffold.targetName(for: "日本") == "Game")
        // Names the engine's package uses are taken.
        #expect(ProjectScaffold.targetName(for: "Engine", reserved: ["Engine", "EngineGame"]) == "EngineGameGame")
        #expect(ProjectScaffold.targetName(for: "sample game", reserved: ["SampleGame"]) == "SampleGameGame")
    }

    // MARK: Showing and leaving

    @Test func closeProjectReturnsToTheLauncher() throws {
        let folder = temporaryDirectory()
        let app = launcherApp(launcher: .never)
        let session = app.session
        #expect(!app.isLauncherShown)
        try session.commands.run(ProjectNewCommand.self, .init(name: "Closer", location: folder.path, template: .starter))
        try session.commands.run(EntityCreateCommand.self, .init(template: .cube))
        #expect(session.document.isDirty)

        // The toolbar's Close Project asks first when there are unsaved changes.
        let close = try #require(app.ui.accessibilityElements().first { $0.label == "Close Project" && $0.role == .button })
        #expect(close.command == LauncherShowCommand.id.rawValue)
        app.ui.synthesizeClick(at: close.clickPoint)
        app.syncPanels()
        let dialog = try #require(app.ui.overlays.last as? ConfirmDialog)
        #expect(dialog.name == "closeProjectDialog" && dialog.command == LauncherShowCommand.id.rawValue)
        dialog.resolve(confirmed: false)
        #expect(session.project != nil && !app.isLauncherShown)
        app.ui.synthesizeClick(at: close.clickPoint)
        try #require(app.ui.overlays.last as? ConfirmDialog).resolve(confirmed: true)
        app.syncPanels()
        #expect(app.isLauncherShown && session.project == nil)
        #expect(!session.document.isDirty && session.world.entityCount == 0, "a new, empty scene")
        #expect(app.toolbar.view.isHidden && app.dock.isHidden)
        let shown = app.ui.accessibilityElements().filter(\.isOnScreen)
        #expect(shown.contains { $0.label == "Closer" && $0.role == .listItem })
        #expect(!shown.contains { $0.path.hasPrefix("editorRoot/toolbar") })

        // Not while playing.
        try session.commands.run(LauncherDismissCommand.self)
        #expect(!app.isLauncherShown && session.project == nil)
        try session.commands.run(PlayStartCommand.self, .init())
        #expect(!session.commands.isAvailable(LauncherShowCommand.self))
        try session.commands.run(PlayStopCommand.self)
        // Without a project, Close Project still goes back to the launcher.
        try session.commands.run(LauncherShowCommand.self)
        #expect(app.isLauncherShown)
        #expect(!session.commands.isAvailable(LauncherShowCommand.self) == false)
        // A plain session (no UI) can't show it.
        let plain = EditorSession()
        plain.log.echoesToStandardOutput = false
        #expect(!plain.commands.isAvailable(LauncherShowCommand.self))
    }

    @Test func keyboardNavigation() throws {
        let folder = temporaryDirectory()
        let app = launcherApp()
        let session = app.session
        let clock = TestClock()
        session.recentProjects.now = { clock.tick() }
        for name in ["One", "Two", "Three"] {
            try session.commands.run(ProjectNewCommand.self, .init(name: name, location: folder.path, template: .empty))
        }
        try session.commands.run(LauncherShowCommand.self)
        let launcher = app.launcher!
        #expect(launcher.list.entries.map(\.name) == ["Three", "Two", "One"])
        #expect(app.ui.focusedWidget === launcher.list && launcher.list.selectedRow == 0)

        app.pressKey(KeyEvent(key: .down))
        app.pressKey(KeyEvent(key: .down))
        #expect(launcher.list.selectedEntry?.name == "One")
        app.pressKey(KeyEvent(key: .up))
        #expect(launcher.list.selectedEntry?.name == "Two")
        // Delete removes the selected project from the list; the next one is selected.
        app.pressKey(KeyEvent(key: .delete))
        #expect(launcher.list.entries.map(\.name) == ["Three", "One"])
        #expect(launcher.list.selectedEntry?.name == "One")
        // Enter opens it (with its scene) and leaves the launcher.
        app.pressKey(KeyEvent(key: .enter))
        #expect(!app.isLauncherShown && session.project?.name == "One")

        try session.commands.run(LauncherShowCommand.self)
        // Cmd/Ctrl+N: New Project with the name field focused; Esc goes back.
        app.pressKey(KeyEvent(key: .n, modifiers: .shortcut))
        #expect(launcher.page == .newProject && app.ui.focusedWidget === launcher.nameField)
        app.pressKey(KeyEvent(key: .escape))
        #expect(launcher.page == .recent)
        // Cmd/Ctrl+O: the Open form (the native dialog never opens headless).
        app.pressKey(KeyEvent(key: .o, modifiers: .shortcut))
        #expect(launcher.page == .open && app.ui.focusedWidget === launcher.openField)
        app.pressKey(KeyEvent(key: .escape))
        // Cmd/Ctrl+F: the search field; typing filters, Enter opens the first match.
        app.pressKey(KeyEvent(key: .f, modifiers: .shortcut))
        #expect(app.ui.focusedWidget === launcher.search)
        launcher.search.text = "thr"
        launcher.sync()
        #expect(launcher.list.entries.map(\.name) == ["Three"])
        launcher.search.onSubmit?("thr")
        #expect(!app.isLauncherShown && session.project?.name == "Three")
        // The editor's shortcuts don't run on the launcher (Cmd+S would save the hidden scene).
        try session.commands.run(LauncherShowCommand.self)
        let undo = session.undo.undoDepth
        app.pressKey(KeyEvent(key: .d, modifiers: .shortcut))
        #expect(session.undo.undoDepth == undo)
    }

    @Test func newProjectAndOpenForms() throws {
        let folder = temporaryDirectory()
        let app = launcherApp()
        let session = app.session
        let launcher = app.launcher!
        // The empty state.
        let empty = app.ui.accessibilityElements().filter(\.isOnScreen)
        #expect(empty.contains { $0.label == "Create your first project" })
        #expect(empty.contains { $0.path.hasSuffix("emptyNew") && $0.command == ProjectNewCommand.id.rawValue })

        launcher.showNewProject(location: folder.path)
        #expect(launcher.nameField.text == "My Game")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("My Game"), withIntermediateDirectories: true)
        launcher.showNewProject(location: folder.path)
        #expect(launcher.nameField.text == "My Game 2", "a name whose folder doesn't exist yet")
        launcher.nameField.text = "bad/name"
        launcher.sync()
        #expect(!launcher.createButton.isEnabled && !launcher.newError.isHidden)
        launcher.nameField.text = "Formed"
        launcher.sync()
        #expect(launcher.createButton.isEnabled)
        // The template buttons pick the template; Create makes and opens it.
        let gameButton = try #require(launcher.templateButtons.first { $0.0 == .empty }?.1)
        gameButton.activate()
        launcher.createButton.activate()
        #expect(!app.isLauncherShown && session.project?.name == "Formed")
        #expect(session.project?.root.path == folder.appendingPathComponent("Formed").standardizedFileURL.path)

        // Open: a folder that isn't a project offers Create Project Here; a project enables Open.
        try session.commands.run(LauncherShowCommand.self)
        launcher.showOpen()
        launcher.openField.text = folder.appendingPathComponent("My Game").path
        launcher.sync()
        #expect(!launcher.openConfirm.isEnabled && !launcher.createHereButton.isHidden)
        #expect(launcher.openStatus.text.contains("isn't a project"))
        launcher.createHereButton.activate()
        #expect(launcher.page == .newProject && launcher.nameField.text == "My Game")
        #expect(launcher.locationField.text == folder.path)
        launcher.showOpen()
        launcher.openField.text = folder.appendingPathComponent("Formed/Project.json").path
        launcher.sync()
        #expect(launcher.openConfirm.isEnabled && launcher.createHereButton.isHidden)
        launcher.openConfirm.activate()
        #expect(!app.isLauncherShown && session.project?.name == "Formed")
        // Continue Without Project.
        try session.commands.run(LauncherShowCommand.self)
        launcher.continueButton.activate()
        #expect(!app.isLauncherShown && session.project == nil)
    }

    @Test func rowMenuAndPinButton() throws {
        let folder = temporaryDirectory()
        let app = launcherApp()
        let session = app.session
        try session.commands.run(ProjectNewCommand.self, .init(name: "Menu Test", location: folder.path, template: .empty))
        try session.commands.run(LauncherShowCommand.self)
        func element(_ label: String) throws -> UIAccessibilityElement {
            try #require(app.ui.accessibilityElements().first { $0.label == label && $0.isOnScreen }, "\(label)")
        }
        app.ui.synthesizeClick(at: try element("Pin Menu Test").clickPoint)
        app.syncPanels()
        #expect(session.recentProjects.entries.first?.pinned == true)
        #expect(try element("Unpin Menu Test").command == ProjectRecentPinCommand.id.rawValue)
        app.ui.synthesizeClick(at: try element("More actions for Menu Test").clickPoint)
        let menu = try #require(app.ui.overlays.last as? PopupMenu)
        #expect(menu.items.contains("Open") && menu.items.contains("Unpin") && menu.items.contains("Remove from List"))
        #expect(menu.items.contains("Copy Path"))
        let memory = MemoryClipboard()
        app.ui.clipboard = memory
        menu.onSelect?(try #require(menu.items.firstIndex(of: "Copy Path")))
        #expect(memory.string == session.recentProjects.entries.first?.path)
        app.ui.dismissOverlay(menu)
        // Right click opens the same menu.
        app.ui.synthesizeClick(at: try element("Menu Test").clickPoint, button: .right)
        let again = try #require(app.ui.overlays.last as? PopupMenu)
        again.onSelect?(try #require(again.items.firstIndex(of: "Remove from List")))
        app.syncPanels()
        #expect(session.recentProjects.entries.isEmpty)
        #expect(app.ui.accessibilityElements().contains { $0.label == "Create your first project" && $0.isOnScreen })
    }

    // MARK: MCP

    @Test func mcpCommandsAndTheSandbox() throws {
        let workspace = temporaryDirectory()
        let outside = temporaryDirectory()
        let app = launcherApp()
        let client = LauncherClient(app, workspace: workspace)

        var result = client.call("project.recent.list")
        #expect(result["isError"] == false && result["structuredContent"]?["launcherShown"] == true)
        #expect(result["structuredContent"]?["projects"]?.arrayValue?.isEmpty == true)

        // New projects inside the sandbox; outside it (or climbing out) is refused like any other path.
        result = client.call("project.new", ["name": "Inside", "location": .string(workspace.path), "template": "starter"])
        #expect(result["isError"] == false, "\(client.text(result))")
        #expect(app.session.project?.name == "Inside" && !app.isLauncherShown)
        // The sandbox is now the project: launcher.show closes it (the scene is unchanged, no confirm needed).
        result = client.call("launcher.show")
        #expect(result["isError"] == false, "\(client.text(result))")
        #expect(app.isLauncherShown)
        result = client.call("project.new", ["name": "Escapee", "location": .string(outside.path), "template": "empty"])
        #expect(result["isError"] == true)
        #expect(!FileManager.default.fileExists(atPath: outside.appendingPathComponent("Escapee").path))
        result = client.call("project.new", ["path": "../Climber"])
        #expect(result["isError"] == true)

        // A dirty scene: launcher.show and template / last-scene opens need confirm: true.
        try app.session.commands.run(LauncherDismissCommand.self)
        try app.session.commands.run(EntityCreateCommand.self, .init(template: .cube))
        result = client.call("launcher.show")
        #expect(result["isError"] == true && client.text(result).contains("confirm"))
        result = client.call("project.new", ["name": "Second", "location": .string(workspace.path), "template": "empty"])
        #expect(result["isError"] == true && client.text(result).contains("confirm"))
        result = client.call("launcher.show", ["confirm": true])
        #expect(result["isError"] == false && app.isLauncherShown)

        // Pin, list, open by name, remove.
        #expect(client.call("project.recent.pin", ["path": "Inside"])["structuredContent"]?["pinned"] == true)
        let listed = client.call("project.recent.list", ["query": "insi"])["structuredContent"]?["projects"]?.arrayValue ?? []
        #expect(listed.count == 1 && listed.first?["name"] == "Inside" && listed.first?["missing"] == false)
        #expect(listed.first?["lastScene"]?.stringValue?.hasSuffix("Main.scene") == true)
        result = client.call("project.open", ["path": "Inside", "openLastScene": true])
        #expect(result["isError"] == false, "\(client.text(result))")
        #expect(app.session.document.url?.lastPathComponent == "Main.scene" && !app.isLauncherShown)
        #expect(client.call("launcher.settings", ["reopenLastProject": true])["structuredContent"]?["reopenLastProject"] == true)
        #expect(client.call("project.recent.reveal", ["path": "Inside"])["isError"] == false)
        #expect(client.call("project.recent.remove", ["path": "Inside"])["isError"] == false)
        #expect(client.call("project.recent.remove", ["path": "Inside"])["isError"] == true)
        // launcher.dismiss only while it is shown.
        #expect(client.call("launcher.dismiss")["isError"] == true)

        // The tools are listed with their hints.
        let tools = Dictionary(uniqueKeysWithValues: client.mcp.tools.map { ($0.name, $0) })
        for name in ["launcher.show", "launcher.dismiss", "launcher.settings", "project.recent.list", "project.recent.remove",
                     "project.recent.pin", "project.recent.locate", "project.recent.reveal", "project.new", "project.open", "project.close"] {
            #expect(tools[name] != nil, "\(name)")
        }
        #expect(tools["project.recent.list"]?.annotations?.readOnlyHint == true)
        #expect(tools["launcher.show"]?.annotations?.destructiveHint == true)
    }
}

/// A clipboard that isn't the system's.
private final class MemoryClipboard: UIClipboard {
    var string: String?
}
