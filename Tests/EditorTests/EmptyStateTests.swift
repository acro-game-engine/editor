import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineUI
@testable import EngineRendering

// Empty states and first run (2026-12 UI audit, Scripts/ui-audit/ui-audit.py shots 01-launcher,
// 02-noproject-*, 03-empty-*): what the panels and builders show when there is nothing in them,
// and controls disabled while there is nothing for them to act on.

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("EmptyStateTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor private func makeApp(launcher: EditorOptions.LauncherMode? = nil) -> EditorApp {
    var options = EditorOptions(deterministic: true)
    options.recovery = false
    if let launcher { options.launcher = launcher }
    let app = EditorApp(options: options)
    app.session.log.echoesToStandardOutput = false
    // A project's game code isn't built or loaded here.
    app.session.gameModule.commandLineSettings = GameModuleSettings()
    app.setupWithoutWindow(size: Vec2(1600, 1000), scale: 1)
    app.syncPanels()
    return app
}

@MainActor private func findToolbar(in root: Widget) -> BuilderToolbar? {
    if let bar = root as? BuilderToolbar { return bar }
    for child in root.children { if let bar = findToolbar(in: child) { return bar } }
    return nil
}

@MainActor private func onScreenButtons(_ app: EditorApp) -> [UIAccessibilityElement] {
    app.ui.accessibilityElements().filter { $0.isOnScreen && $0.role == .button }
}

@MainActor @Suite struct EmptyStateTests {
    /// An empty scene's Hierarchy says so with Add Camera / Add Cube, which create them; with
    /// nothing selected Duplicate and Delete are disabled.
    @Test func emptyHierarchyOffersStarters() throws {
        let app = makeApp()
        let session = app.session
        session.newDocument(empty: true)
        app.syncPanels()
        let hierarchy = app.hierarchy!
        #expect(hierarchy.emptyState.isEffectivelyVisible)
        #expect(hierarchy.emptyState.message == "This scene is empty")
        let duplicate = try #require(hierarchy.view.descendant(named: "duplicate") as? Button)
        let delete = try #require(hierarchy.view.descendant(named: "delete") as? Button)
        #expect(!duplicate.isEnabled && !delete.isEnabled)
        // The Scene view's bar and the Game view's Add Camera say the same.
        #expect(app.emptySceneHints.sceneHint.isEffectivelyVisible)
        #expect(!app.emptySceneHints.gameState.isHidden)

        let addCamera = try #require(hierarchy.view.descendant(named: "hierarchyAddCamera") as? Button)
        addCamera.activate()
        app.syncPanels()
        #expect(session.world.roots.count == 1)
        #expect(RenderPrep.findCamera(in: session.world) != nil)
        #expect(!hierarchy.emptyState.isEffectivelyVisible && app.emptySceneHints.sceneHint.isHidden)
        #expect(app.emptySceneHints.gameState.isHidden, "the Game view has a camera now")
        #expect(duplicate.isEnabled && delete.isEnabled, "the new camera is selected")
    }

    /// The Scene view's bar goes away with ×, until the scene has had entities again.
    @Test func sceneHintDismissesUntilTheSceneChanges() throws {
        let app = makeApp()
        app.session.newDocument(empty: true)
        app.syncPanels()
        let hints = app.emptySceneHints!
        let dismiss = try #require(hints.sceneHint.descendant(named: "sceneEmptyDismiss") as? Button)
        dismiss.activate()
        app.syncPanels()
        #expect(hints.sceneHint.isHidden)
        let cube = try #require(hints.sceneHint.descendant(named: "sceneAddCube") as? Button)
        cube.activate()
        app.syncPanels()
        app.session.run(EntityDeleteCommand.self, .init())
        app.syncPanels()
        #expect(app.session.world.roots.isEmpty && !hints.sceneHint.isHidden)
    }

    /// Every builder with no file open shows "No <thing> open" with a blue New button instead of
    /// placeholder content, and its toolbar's controls are disabled; opening a file enables them.
    @Test func buildersWithoutADocumentDisableTheirControls() throws {
        let app = makeApp()
        let session = app.session
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        // Without a project: New is disabled and the message says why.
        for (module, tab) in zip(EditorBuilderRegistry.modules, app.builderTabs) {
            let empty = try #require(tab.emptyState, "\(module.panelID) has no empty state")
            #expect(!empty.isHidden && !empty.newButton.isEnabled, "\(module.panelID)")
            #expect(empty.content.message.hasPrefix("Open or create a project to make "), "\(module.panelID): \(empty.content.message)")
        }
        #expect(session.newProject(path: folder.path))
        session.assets?.waitForAll()
        app.syncPanels()
        for (module, tab) in zip(EditorBuilderRegistry.modules, app.builderTabs) {
            let empty = try #require(tab.emptyState)
            #expect(empty.content.message == "No \(empty.thing) open", "\(module.panelID): \(empty.content.message)")
            #expect(empty.newButton.isEnabled && empty.newButton.role == .primary, "\(module.panelID)")
            #expect(!empty.content.message.contains("."), "\(module.panelID): a command id in \(empty.content.message)")
            let toolbar = try #require(findToolbar(in: tab.view), "\(module.panelID)")
            #expect(!toolbar.hasDocument)
            let enabled = toolbar.controls.children.filter { !$0.isHidden && $0.isEnabled }
            #expect(enabled.isEmpty, "\(module.panelID): \(enabled.map(\.name)) enabled with nothing open")
            #expect(toolbar.closeButton?.isEnabled == false, "\(module.panelID)")
        }
        // New makes a file and opens it: the builder's view and controls come back.
        let index = try #require(EditorBuilderRegistry.modules.firstIndex { $0.panelID == EditorLayout.timeline })
        let tab = app.builderTabs[index]
        let empty = try #require(tab.emptyState)
        empty.newButton.activate()
        app.syncPanels()
        #expect(empty.isHidden)
        let toolbar = try #require(findToolbar(in: tab.view))
        #expect(toolbar.hasDocument && toolbar.controls.children.contains { $0.isEnabled })
    }

    /// No recent projects: the launcher's empty state has the only New Project and Open, and
    /// Reopen Last Project is hidden; with a recent project the sidebar has them.
    @Test func launcherShowsOneNewProjectButton() throws {
        let app = makeApp(launcher: .always)
        let launcher = app.launcher!
        launcher.sync()
        app.ui.layoutIfNeeded()
        let buttons = onScreenButtons(app)
        #expect(buttons.filter { $0.command == ProjectNewCommand.id.rawValue && ($0.label ?? "").hasPrefix("New Project") }.count == 1)
        #expect(buttons.filter { $0.command == ProjectOpenCommand.id.rawValue && ($0.label ?? "").hasPrefix("Open") }.count == 1)
        #expect(launcher.reopenCheckbox.isHidden)
        #expect(launcher.newButton.isHidden && launcher.openButton.isHidden)

        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = try Project.create(at: folder.appendingPathComponent("Alpha"))
        app.session.recentProjects.noteOpened(project)
        launcher.sync()
        app.ui.layoutIfNeeded()
        #expect(!launcher.newButton.isHidden && !launcher.openButton.isHidden && !launcher.reopenCheckbox.isHidden)
        #expect(onScreenButtons(app).filter { $0.command == ProjectNewCommand.id.rawValue && ($0.label ?? "").hasPrefix("New Project") }.count == 1)
    }

    /// Files and Assets without a project offer New Project / Open; in a project the Files panel
    /// leaves generated sources out, and the Scripts tab lists the scripts with New Script and
    /// disables Save and Reload Game while no script is open.
    @Test func filesAssetsAndScriptsEmptyStates() throws {
        let app = makeApp()
        let session = app.session
        app.syncPanels()
        #expect(!app.files.emptyState.isHidden && app.files.tree.isHidden)
        #expect(app.files.emptyState.message.hasPrefix("Open or create a project"))
        #expect(!app.assetBrowser.noProject.isHidden)
        let scripts = app.scriptEditor!
        let save = try #require(scripts.view.descendant(named: "scriptSaveButton") as? Button)
        let reload = try #require(scripts.view.descendant(named: "scriptReloadButton") as? Button)
        #expect(!save.isEnabled && !reload.isEnabled)
        #expect(!scripts.emptyState.isHidden && scripts.scroll.isHidden, "no empty editor with a line-1 bar")

        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let sources = folder.appendingPathComponent("Sources/Game")
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        #expect(session.newProject(path: folder.path))
        try "import Engine\npublic struct Hopper: Script { public init() {} }\n".write(to: sources.appendingPathComponent("Hopper.swift"),
                                                                                     atomically: true, encoding: .utf8)
        try "// generated\n".write(to: sources.appendingPathComponent("ScriptRegistry.generated.swift"), atomically: true, encoding: .utf8)
        session.assets?.waitForAll()
        app.files.refresh(force: true)
        app.syncPanels()
        let paths = app.files.files.map(\.path)
        if paths.contains(where: { $0.hasSuffix("Hopper.swift") }) {
            #expect(!paths.contains { $0.hasSuffix(".generated.swift") }, "\(paths)")
            #expect(app.files.emptyState.isHidden && !app.files.tree.isHidden)
            #expect(scripts.scriptList.children.contains { ($0 as? Button)?.title == "Hopper.swift" })
            #expect(!scripts.scriptList.children.contains { ($0 as? Button)?.title.hasSuffix(".generated.swift") == true })
        }
        // The Assets panel's empty folder offers Import… and New…, not the word "Empty"; with
        // nothing selected Rename and Delete are disabled.
        #expect(!app.assetBrowser.emptyFolder.isHidden)
        #expect(app.assetBrowser.emptyFolder.buttons.children.compactMap { ($0 as? Button)?.title } == ["Import…", "New…"])
        let rename = try #require(app.assetBrowser.view.descendant(named: "renameAsset") as? Button)
        let delete = try #require(app.assetBrowser.view.descendant(named: "deleteAsset") as? Button)
        #expect(!rename.isEnabled && !delete.isEnabled)
    }

    /// The toolbar shows "Project › Scene" together, with a dot while the scene has unsaved changes.
    @Test func toolbarShowsProjectAndSceneTogether() throws {
        let app = makeApp()
        let toolbar = app.toolbar.view
        let project = try #require(toolbar.descendant(named: "projectName"))
        let title = try #require(toolbar.descendant(named: "documentTitle") as? Label)
        let dot = try #require(toolbar.descendant(named: "documentDirty"))
        let index = { (widget: Widget) in toolbar.children.firstIndex { $0 === widget } ?? -1 }
        #expect(index(title) == index(project) + 2, "the scene name follows the project's")
        #expect(dot.isHidden && !title.text.contains("*"))
        app.session.run(EntityCreateCommand.self, .init(template: .cube))
        app.syncPanels()
        #expect(!dot.isHidden)
    }

    /// Creating a project from the empty template keeps the launcher's empty scene: "New scene"
    /// is logged once, not twice.
    @Test func emptyProjectLogsNewSceneOnce() throws {
        let app = makeApp()
        let session = app.session
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        session.newDocument(empty: true)
        let before = session.log.entries.filter { $0.message == "New scene" }.count
        #expect(session.newProject(path: folder.appendingPathComponent("Fresh").path, template: .empty))
        #expect(session.log.entries.filter { $0.message == "New scene" }.count == before)
        #expect(session.world.roots.isEmpty && session.document.url == nil)
    }
}
