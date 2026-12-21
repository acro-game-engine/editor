import Engine
import Foundation

/// The Settings window: a large modal over the editor, its pages in a sidebar with a search
/// field, each page's settings in cards of rows (a title and a line about it on the left, the
/// control on the right).
///
/// - **Editor** pages: the user's settings, kept in the prefs. General (startup, code editor,
///   reset), Appearance (theme tiles and UI zoom, `view.appearance`), Viewport (gizmo snapping and
///   the camera, `tool.snapping`, `settings.setEditor`), Play & Code (hot reload, out-of-process
///   play), AI Clients (`ai.settings`) and Updates (`update.*`: the version, the install's
///   progress, the release notes and the engine modules' state).
/// - **Project** pages: the open project's `Project.json` (`settings.setProject`): General, Game
///   Window, Video, Physics, Build, Style (`Assets/Project.style`, `style.*`: engine Roadmap 9C)
///   and Game Code.
///
/// Every field applies at once by running its command (numbers when the edit ends, text on
/// Enter or when the field loses focus), so there is no Save button; a value the command
/// refuses snaps back and the reason goes to the console. Typing in the search field shows the
/// matching rows of every page. Open it with the View menu's Settings… item or Cmd+, (Ctrl+,
/// elsewhere); Esc or Done closes it.
@MainActor
public final class SettingsDialog: Widget {
    /// The two groups of pages.
    public enum Tab: String, CaseIterable, Sendable {
        case editor, project

        var title: String { self == .editor ? "Editor" : "Project" }
    }

    public enum Page: String, CaseIterable, Sendable {
        case general, appearance, viewport, play, ai, updates
        case overview, window, video, physics, build, style, gameCode

        public var tab: Tab {
            switch self {
            case .general, .appearance, .viewport, .play, .ai, .updates: .editor
            default: .project
            }
        }

        var title: String {
            switch self {
            case .general: "General"
            case .appearance: "Appearance"
            case .viewport: "Viewport"
            case .play: "Play & Code"
            case .ai: "AI Clients"
            case .updates: "Updates"
            case .overview: "Project"
            case .window: "Game Window"
            case .video: "Video"
            case .physics: "Physics"
            case .build: "Build"
            case .style: "Style"
            case .gameCode: "Game Code"
            }
        }

        var subtitle: String {
            switch self {
            case .general: "Startup, the code editor, and putting your editor settings back to their defaults."
            case .appearance: "How the editor looks. Applies to every project."
            case .viewport: "Gizmo snapping and the scene camera."
            case .play: "Hot reload and how play mode runs your game code."
            case .ai: "What AI clients connected over MCP may do."
            case .updates: "Your Acro version, new releases and the engine modules game code compiles against."
            case .overview: "The open project's name and folder (Project.json)."
            case .window: "The window exported games open with (Build Game)."
            case .video: "Resolution, upscaling, anti-aliasing and the graphics API of exported games."
            case .physics: "Used in play mode and by exported games."
            case .build: "What Build Game exports. The first scene is the one the game starts in."
            case .style: "Assets/Project.style: the palette and rules every builder applies when it generates."
            case .gameCode: "The Swift target the editor loads and hot-reloads."
            }
        }

        var icon: String {
            switch self {
            case .general: "sliders-horizontal"
            case .appearance: "palette"
            case .viewport: "move-3d"
            case .play: "gamepad-2"
            case .ai: "bot"
            case .updates: "package-check"
            case .overview: "folder"
            case .window: "layout-dashboard"
            case .video: "aperture"
            case .physics: "orbit"
            case .build: "hammer"
            case .style: "brush"
            case .gameCode: "file-code"
            }
        }
    }

    /// One page's widgets: its heading (shown while searching) and its sections.
    @MainActor private final class PageView {
        let page: Page
        let container: VStack
        let heading: Label
        var sections: [SectionView] = []
        init(page: Page) {
            self.page = page
            heading = Label(page.title, role: .body, name: "settingsSearchPage")
            heading.fontSize = 15
            heading.isHidden = true
            container = VStack(spacing: 18, name: "settingsPage.\(page.rawValue)", [heading])
        }
    }

    /// A titled card of rows.
    @MainActor private final class SectionView {
        let container: VStack
        let card: SettingsCard
        let title: String
        var rows: [(widget: Widget, text: String)] = []
        init(container: VStack, card: SettingsCard, title: String) {
            (self.container, self.card, self.title) = (container, card, title)
        }
    }

    private unowned let app: EditorApp
    private var session: EditorSession { app.session }
    public private(set) var page: Page
    /// The selected page's group.
    public var tab: Tab { page.tab }

    private let card: HStack
    private let sidebar: VStack
    private let search = TextField(placeholder: "Search settings", name: "settingsSearch")
    private let pageTitle = Label("", role: .heading, name: "settingsPageTitle")
    private let pageSubtitle = Label("", role: .secondary, name: "settingsPageSubtitle")
    private let body = VStack(spacing: 18, padding: EdgeInsets(top: 6, left: 28, bottom: 28, right: 28), name: "settingsBody")
    private let scroll: ScrollView
    private let noMatches = Label("", role: .secondary, name: "settingsNoMatches")
    private var navItems: [(Page, SettingsNavItem)] = []
    private var pages: [Page: PageView] = [:]
    private var currentPage: PageView?
    private var currentSection: SectionView?
    private let resetButton = Button("Reset Editor Settings", name: "settingsReset")
    /// The Style section's check summary.
    private let styleStatus = Label("", role: .secondary, name: "settingsStyleStatus")
    /// Pushes the current values into the fields (skipping ones being edited).
    private var refreshers: [() -> Void] = []
    /// The project the pages were built for (rebuilt when another one opens).
    private var builtProjectRoot: URL?
    private var builtForProject = false
    private var isClosed = false

    /// Called after the dialog closed.
    public var onClose: (() -> Void)?

    /// Width of a row's control column, in points.
    static let controlWidth: Float = 270
    static let sidebarWidth: Float = 224

    public convenience init(app: EditorApp, tab: Tab = .editor) {
        self.init(app: app, page: tab == .editor ? .general : .overview)
    }

    public init(app: EditorApp, page: Page) {
        self.app = app
        self.page = page
        scroll = ScrollView(body, name: "settingsScroll")
        scroll.style.grow = 1
        scroll.style.shrink = 1

        let title = Label("Settings", role: .heading, name: "settingsTitle")
        sidebar = VStack(spacing: 2, padding: EdgeInsets(top: 18, left: 12, bottom: 14, right: 12), name: "settingsSidebar",
                         [title, Spacer(grow: 0, minLength: 10), search, Spacer(grow: 0, minLength: 12)])
        sidebar.style.width = Self.sidebarWidth
        sidebar.style.shrink = 0

        let done = Button("Done", role: .primary, name: "settingsDone")
        done.command = SettingsGetCommand.id.rawValue
        pageTitle.fontSize = 20
        pageSubtitle.wraps = true
        let titles = VStack(spacing: 4, name: "settingsPageHeader", [pageTitle, pageSubtitle])
        titles.style.grow = 1
        titles.style.shrink = 1
        titles.style.minWidth = 0
        let header = HStack(spacing: 16, alignment: .start, padding: EdgeInsets(top: 22, left: 28, bottom: 14, right: 20),
                            name: "settingsHeader", [titles, done])
        noMatches.isHidden = true
        noMatches.wraps = true
        let main = VStack(spacing: 0, name: "settingsMain", [header, scroll])
        main.style.grow = 1
        main.style.shrink = 1
        main.style.minWidth = 0
        card = HStack(spacing: 0, alignment: .stretch, name: "settingsCard", [sidebar, main])
        super.init(name: "settingsDialog")
        card.background = .clear  // drawn by `draw`, with its shadow
        addChild(card)

        for (index, tab) in Tab.allCases.enumerated() {
            let group = Label(tab.title.uppercased(), role: .caption, name: "settingsGroup")
            group.fontSize = 10.5
            if index > 0 { sidebar.addChild(Spacer(grow: 0, minLength: 12)) }
            sidebar.addChild(HStack(padding: EdgeInsets(top: 0, left: 10, bottom: 4, right: 0), [group]))
            for each in Page.allCases where each.tab == tab {
                let item = SettingsNavItem(title: each.title, icon: EditorIcons.named(each.icon), name: "settingsPage.\(each.rawValue)") { [unowned self] in
                    select(each)
                }
                item.command = SettingsGetCommand.id.rawValue
                sidebar.addChild(item)
                navItems.append((each, item))
            }
        }
        sidebar.addChild(Spacer())
        let version = Label("Acro \(EngineVersion.current)", role: .caption, name: "settingsVersion")
        sidebar.addChild(HStack(padding: EdgeInsets(top: 0, left: 10, bottom: 0, right: 0), [version]))

        search.command = SettingsGetCommand.id.rawValue  // what AI clients read instead: settings.get
        search.onChange = { [unowned self] _ in applySearch() }
        search.onKey = { [unowned self] key in
            guard key.key == .escape, !search.text.isEmpty else { return false }
            search.text = ""
            applySearch()
            return true
        }
        done.action = { [unowned self] in close() }
        resetButton.command = SettingsSetEditorCommand.id.rawValue
        resetButton.action = { [unowned self] in
            session.run(SettingsSetEditorCommand.self, .init(reset: true))
            refresh()
        }
        rebuild()
    }

    public override var accessibilityRole: UIAccessibilityRole { .dialog }
    public override var accessibilityText: String? { "Settings" }

    /// Shows the dialog over everything in `context`.
    public func present(in context: UIContext) {
        context.presentOverlay(self)
    }

    /// Closes the dialog (like Done or Esc).
    public func close() {
        guard !isClosed else { return }
        context?.dismissOverlay(self)
        finishClosing()
    }

    public override func overlayDismissed() { finishClosing() }

    private func finishClosing() {
        guard !isClosed else { return }
        isClosed = true
        onClose?()
    }

    /// Shows the first page of `tab` (or keeps the page when it is already in that group).
    public func select(_ tab: Tab) {
        guard tab != page.tab else { return }
        select(tab == .editor ? .general : .overview)
    }

    /// Shows `page` (and leaves a search).
    public func select(_ page: Page) {
        let searching = !search.text.isEmpty
        guard page != self.page || searching else { return }
        self.page = page
        if searching {
            search.text = ""
            applySearch()  // shows every row again, and the page
        }
        showPage()
        scroll.scroll(to: 0)
        refresh()
    }

    /// Pushes the current settings into the fields; rebuilds the pages when the project changed.
    public func refresh() {
        if builtProjectRoot != session.project?.root || builtForProject != (session.project != nil) {
            rebuild()
            return
        }
        for refresher in refreshers { refresher() }
        let hasProject = session.project != nil
        let searching = !search.text.isEmpty
        for (each, item) in navItems {
            item.isSelected = !searching && each == page
            let enabled = each.tab == .editor || hasProject
            if item.isEnabled != enabled { item.isEnabled = enabled }
            item.tooltip = enabled ? nil : "Open or create a project to edit its settings"
            if each == .updates { item.badge = updateBadge }
        }
    }

    private var updateBadge: SettingsNavItem.Badge {
        let updater = session.updater
        if let progress = updater.progress { return .progress(progress.fraction.map { Float($0) }) }
        if updater.staged != nil || updater.status.updateAvailable { return .dot }
        return .none
    }

    private func rebuild() {
        body.removeAllChildren()
        refreshers = []
        pages = [:]
        builtProjectRoot = session.project?.root
        builtForProject = session.project != nil
        body.addChild(noMatches)
        for each in Page.allCases {
            let view = PageView(page: each)
            pages[each] = view
            currentPage = view
            currentSection = nil
            body.addChild(view.container)
            if each.tab == .project, session.project == nil {
                section("No project open")
                let note = Label("Open or create a project to edit its settings.", role: .secondary, name: "settingsNoProject")
                note.wraps = true
                addRow(HStack(padding: EdgeInsets(horizontal: 16, vertical: 14), [note]), text: "")
                continue
            }
            switch each {
            case .general: buildGeneral()
            case .appearance: buildAppearance()
            case .viewport: buildViewport()
            case .play: buildPlay()
            case .ai: buildAI()
            case .updates: buildUpdates()
            case .overview: buildProjectGeneral()
            case .window: buildWindow()
            case .video: buildVideo()
            case .physics: buildPhysics()
            case .build: buildBuild()
            case .style: buildStyle()
            case .gameCode: buildGameCode()
            }
        }
        currentPage = nil
        currentSection = nil
        if page.tab == .project, session.project == nil, !pages.isEmpty {
            // Keep the page: it says to open a project.
        }
        showPage()
        applySearch()
        for refresher in refreshers { refresher() }
        refresh()
    }

    /// Shows the selected page only (when not searching).
    private func showPage() {
        pageTitle.text = page.title
        pageSubtitle.text = page.subtitle
        for (each, view) in pages {
            view.container.isHidden = each != page
            view.heading.isHidden = true
        }
    }

    // MARK: Search

    /// Filters every page's rows by the search text: matching rows show under their page's and
    /// section's titles; an empty search shows the selected page again.
    private func applySearch() {
        let query = search.text.trimmingCharacters(in: .whitespaces).lowercased()
        defer { refresh() }
        guard !query.isEmpty else {
            noMatches.isHidden = true
            for view in pages.values {
                for section in view.sections {
                    section.container.isHidden = false
                    for row in section.rows { row.widget.isHidden = false }
                }
            }
            showPage()
            return
        }
        pageTitle.text = "Search"
        pageSubtitle.text = "Settings matching “\(search.text.trimmingCharacters(in: .whitespaces))”, from every page."
        let words = query.split(separator: " ").map(String.init)
        var found = 0
        for each in Page.allCases {
            guard let view = pages[each] else { continue }
            var pageHas = false
            for section in view.sections {
                let sectionText = "\(each.title) \(section.title)".lowercased()
                var sectionHas = false
                for row in section.rows {
                    let text = "\(sectionText) \(row.text)".lowercased()
                    let match = !row.text.isEmpty && words.allSatisfy { text.contains($0) }
                    row.widget.isHidden = !match
                    if match { sectionHas = true; found += 1 }
                }
                section.container.isHidden = !sectionHas
                pageHas = pageHas || sectionHas
            }
            view.container.isHidden = !pageHas
            view.heading.isHidden = !pageHas
        }
        noMatches.text = "No settings match “\(search.text.trimmingCharacters(in: .whitespaces))”."
        noMatches.isHidden = found > 0
        scroll.scroll(to: 0)
    }

    // MARK: Editor pages

    private func buildGeneral() {
        section("Startup")
        toggle("Reopen the last project at launch", name: "settingsReopen", command: LauncherSettingsCommand.id,
               description: "Skip the launcher when the editor starts without a project or scene.",
               get: { [unowned self] in session.recentProjects.reopensLastProject },
               set: { [unowned self] on in session.run(LauncherSettingsCommand.self, .init(reopenLastProject: on)) })

        section("Code editor", note: "What Open in Code Editor uses: the Assets panel's menu and the Project pages.")
        let editors = CodeEditorChoice.allCases
        dropdown("Open files with", name: "settingsCodeEditor", command: SettingsSetEditorCommand.id, options: editors.map(\.title),
                 get: { [unowned self] in editors.firstIndex(of: session.editorSettings.codeEditor) ?? 0 },
                 set: { [unowned self] index in session.run(SettingsSetEditorCommand.self, .init(codeEditor: editors[index])) })
        let custom = text("Custom command", name: "settingsCodeEditorCommand", command: SettingsSetEditorCommand.id,
                          placeholder: "nvim-qt {path}", description: "With Custom Command: {path} is the file or folder (else it goes last).",
                          get: { [unowned self] in session.editorSettings.codeEditorCommand ?? "" },
                          set: { [unowned self] value in session.run(SettingsSetEditorCommand.self, .init(codeEditorCommand: value)) })
        refreshers.append { [unowned self, unowned custom] in
            let enabled = session.editorSettings.codeEditor == .custom
            if custom.isEnabled != enabled { custom.isEnabled = enabled }
        }

        section("Reset")
        resetButton.tooltip = "Snap steps, the viewport camera, the code editor, play and update options go back to their defaults"
        row("Editor settings", resetButton,
            description: "Put snapping, the camera, the code editor, play and update options back to their defaults. Themes, AI and project settings stay.")
    }

    private func buildAppearance() {
        section("Theme")
        let themes = EditorApp.themes
        let tiles = HStack(spacing: 14, alignment: .start, name: "settingsThemeTiles")
        tiles.wraps = true
        var made: [ThemeTile] = []
        for name in themes {
            let tile = ThemeTile(themeName: name, name: "settingsThemeTile") { [unowned self] in
                session.run(ViewAppearanceCommand.self, .init(theme: name))
                refresh()
            }
            tile.command = ViewAppearanceCommand.id.rawValue
            tile.style.width = 124
            tiles.addChild(tile)
            made.append(tile)
        }
        refreshers.append { [unowned self] in
            let current = context?.theme.name ?? ""
            for tile in made { tile.isSelected = tile.themeName == current }
        }
        addRow(HStack(padding: EdgeInsets(horizontal: 16, vertical: 16), [tiles]), text: "theme dark light high contrast colors \(themes.joined(separator: " "))")

        section("Size")
        let zooms = EditorApp.menuZooms
        dropdown("UI zoom", name: "settingsZoom", command: ViewAppearanceCommand.id, options: zooms.map { "\(Int(($0 * 100).rounded()))%" },
                 description: "Scales every panel, font and control.",
                 get: { [unowned self] in zooms.firstIndex(of: app.preferredUIScale) ?? zooms.firstIndex(of: 1) ?? 0 },
                 set: { [unowned self] index in session.run(ViewAppearanceCommand.self, .init(uiScale: zooms[index])) })
    }

    private func buildViewport() {
        section("Gizmo snapping")
        toggle("Snap gizmo drags", name: "settingsSnapping", command: ToolSnappingCommand.id,
               description: "Hold \(KeyModifiers.shortcut == .command ? "⌘" : "Ctrl") during a drag to do the opposite.",
               get: { [unowned self] in session.snapping },
               set: { [unowned self] on in session.run(ToolSnappingCommand.self, .init(enabled: on)) })
        editorNumber("Move step", name: "settingsSnapTranslate", range: EditorSettings.snapTranslateRange, step: 0.05,
                     description: "In units.", \.snapTranslate) { .init(snapTranslate: $0) }
        editorNumber("Rotate step", name: "settingsSnapRotate", range: EditorSettings.snapRotateRange, step: 1,
                     description: "In degrees.", \.snapRotateDegrees) { .init(snapRotateDegrees: $0) }
        editorNumber("Scale step", name: "settingsSnapScale", range: EditorSettings.snapScaleRange, step: 0.01,
                     \.snapScale) { .init(snapScale: $0) }

        section("Camera")
        editorNumber("Fly speed", name: "settingsFlySpeed", range: EditorSettings.cameraFlySpeedRange, step: 0.5,
                     description: "Units per second. Right mouse button + WASD to fly; Shift is 4x faster.", \.cameraFlySpeed) { .init(cameraFlySpeed: $0) }
        editorNumber("Field of view", name: "settingsFieldOfView", range: EditorSettings.cameraFieldOfViewRange, step: 1,
                     description: "Vertical, in degrees.", \.cameraFieldOfView) { .init(cameraFieldOfView: $0) }
    }

    private func buildPlay() {
        section("Game code")
        toggle("Reload when its sources are saved", name: "settingsReloadGameOnSave", command: SettingsSetEditorCommand.id,
               description: "Saving the game's Swift files in any editor rebuilds and reloads it. A project's own setting wins.",
               get: { [unowned self] in session.editorSettings.reloadGameOnSave },
               set: { [unowned self] on in session.run(SettingsSetEditorCommand.self, .init(reloadGameOnSave: on)) })
        section("Play mode")
        toggle("Run play mode in a separate process", name: "settingsPlayInSeparateProcess", command: SettingsSetEditorCommand.id,
               description: "A crash or hang in game code ends play and shows a report instead of closing the editor. From the next Play.",
               get: { [unowned self] in session.editorSettings.playInSeparateProcess },
               set: { [unowned self] on in session.run(SettingsSetEditorCommand.self, .init(playInSeparateProcess: on)) })
    }

    private func buildAI() {
        section("Permissions")
        toggle("Read-only", name: "settingsAIReadOnly", command: AISettingsCommand.id,
               description: "AI clients only get perception and query tools: they can look but not change anything.",
               get: { [unowned self] in session.aiSettings.readOnly },
               set: { [unowned self] on in session.run(AISettingsCommand.self, .init(readOnly: on)) })
        toggle("Ask before destructive changes", name: "settingsAIAsk", command: AISettingsCommand.id,
               description: "Ask here before an AI client deletes files or discards changes.",
               get: { [unowned self] in session.aiSettings.askBeforeDestructive },
               set: { [unowned self] on in session.run(AISettingsCommand.self, .init(askBeforeDestructive: on)) })
        section("Connection")
        toggle("HTTP server", name: "settingsAIHTTP", command: AISettingsCommand.id,
               description: "Serve MCP on localhost while the editor runs, for clients that connect over HTTP.",
               get: { [unowned self] in session.aiSettings.httpEnabled },
               set: { [unowned self] on in session.run(AISettingsCommand.self, .init(httpEnabled: on)) })
    }

    // MARK: Updates

    /// The Updates page: the version and what the last check found, with Check Now, Install and
    /// Restart Now; the install's steps and download while it runs; what's new in the release; the
    /// daily check; and the engine modules game code compiles against.
    private func buildUpdates() {
        section("Acro")
        let mark = UpdateMark()
        let version = Label("Acro \(EngineVersion.current)", role: .heading, name: "settingsUpdateVersion")
        version.fontSize = 22
        let status = Label("", role: .secondary, name: "settingsUpdateStatus")
        status.wraps = true
        let checked = Label("", role: .caption, name: "settingsUpdateChecked")
        let check = Button("Check Now", name: "settingsUpdateCheck") { [unowned self] in
            _ = try? session.commands.start(UpdateCheckCommand.self, NoArguments())
            refresh()
        }
        check.icon = EditorIcons.named("refresh-cw")
        check.command = UpdateCheckCommand.id.rawValue
        check.tooltip = "Look for a newer Acro release now (works with the daily check off, and in editors built from source)"
        let install = Button("Install", role: .primary, name: "settingsUpdateInstall") { [unowned self] in
            _ = try? session.commands.start(UpdateInstallCommand.self, .init(confirm: true))
            refresh()
        }
        install.command = UpdateInstallCommand.id.rawValue
        install.tooltip = "Download the new version, check it, and put it in place when the editor quits; projects aren't changed"
        let restart = Button("Restart Now", role: .primary, name: "settingsUpdateRestart") { [unowned self] in
            session.run(UpdateRestartCommand.self, .init(confirm: true))
        }
        restart.command = UpdateRestartCommand.id.rawValue
        restart.tooltip = "Quit and start the downloaded version (unsaved changes are kept for recovery)"
        let releasePage = Button("Release Page", name: "settingsUpdateReleasePage") { [unowned self] in
            guard let url = session.updater.status.releaseURL else { return }
            ExternalLaunch.openInBrowser(url) { [unowned self] message in session.log.error("Couldn't open \(url): \(message)") }
        }
        releasePage.tooltip = "Open the release's page in your browser"
        releasePage.command = UpdateCheckCommand.id.rawValue  // its address is in update.check's releaseURL
        let buttons = HStack(spacing: 8, name: "settingsUpdateButtons", [install, restart, check, releasePage, Spacer()])
        let text = VStack(spacing: 4, name: "settingsUpdateText", [version, status, checked, Spacer(grow: 0, minLength: 6), buttons])
        text.style.grow = 1
        text.style.shrink = 1
        text.style.minWidth = 0
        addRow(HStack(spacing: 18, alignment: .start, padding: EdgeInsets(18), name: "settingsUpdateHero", [mark, text]),
               text: "version update check install restart release acro")

        // The install, while it runs and once it's ready.
        section("Installing")
        let installing = currentSection
        let progress = UpdateProgressView { [unowned self] in
            let updater = session.updater
            let current = updater.status
            return UpdateProgressView.Snapshot(progress: updater.progress, version: updater.staged?.version ?? current.latest,
                                               isStaged: updater.staged != nil,
                                               error: current.state == "failed" && lastInstallFailed ? current.error : nil)
        }
        addRow(VStack(padding: EdgeInsets(top: 18, left: 20, bottom: 16, right: 20), [progress]), text: "download progress install")

        // What's new.
        section("What's new")
        let notesSection = currentSection
        let notesTitle = Label("", role: .body, name: "settingsUpdateNotesTitle")
        notesTitle.fontSize = 14
        let notes = VStack(spacing: 6, name: "settingsUpdateNotes")
        addRow(VStack(spacing: 8, padding: EdgeInsets(horizontal: 20, vertical: 16), [notesTitle, notes]), text: "release notes what's new changelog")
        var shownNotes: String?

        section("Options")
        toggle("Check for updates automatically", name: "settingsCheckForUpdates", command: SettingsSetEditorCommand.id,
               description: "Once a day at startup, look for a newer Acro release and offer it (installed copies only).",
               get: { [unowned self] in session.editorSettings.checkForUpdates },
               set: { [unowned self] on in session.run(SettingsSetEditorCommand.self, .init(checkForUpdates: on)) })

        // The engine modules (prepared once per toolchain, after an update too).
        section("Engine modules", note: "Compiled engine modules ship with the editor; game code builds against them. "
                + "When your Swift toolchain differs from the one they were built with, the editor rebuilds them once.")
        let modulesBar = ProgressBar(name: "settingsModulesProgress")
        modulesBar.style.height = 6
        let modulesStatus = row("Status", modulesBar, description: "", controlWidth: 160)
        modulesStatus.isHidden = false
        modulesStatus.name = "settingsModulesStatus"

        refreshers.append { [unowned self] in
            let updater = session.updater
            let current = updater.status
            var message = current.message.replacingOccurrences(of: "Not checked yet (update.check)", with: "Not checked for updates yet.")
            if let staged = updater.staged { message = "Acro \(staged.version) is ready: restart to start using it, or it installs when you quit." }
            if status.text != message { status.text = message }
            let checkedText = updater.lastChecked.map { "Last checked " + Self.relative($0) } ?? (updater.install == nil
                ? "Built from source: update with git pull, or check for a release." : "Not checked yet this session.")
            if checked.text != checkedText { checked.text = checkedText }
            let busy = updater.isBusy
            if check.isEnabled == busy { check.isEnabled = !busy }
            let canInstall = current.installable && !busy
            if install.isHidden == canInstall { install.isHidden = !canInstall }
            let installTitle = current.latest.map { "Install Acro \($0)" } ?? "Install"
            if install.title != installTitle { install.title = installTitle }
            let canRestart = updater.staged != nil && UpdateRestartCommand.isAvailable(in: session)
            if restart.isHidden == canRestart { restart.isHidden = !canRestart }
            let hasPage = current.releaseURL != nil
            if releasePage.isHidden == hasPage { releasePage.isHidden = !hasPage }
            mark.state = updater.progress != nil || current.state == "checking" ? .busy
                : updater.staged != nil ? .ready
                : current.state == "failed" ? .failed
                : current.updateAvailable ? .available
                : current.latest != nil ? .upToDate : .unknown
            // The install's card: while installing, once ready, or after an install failed.
            let showInstall = updater.progress != nil || updater.staged != nil || (current.state == "failed" && lastInstallFailed)
            installing?.container.isHidden = !showInstall || !search.text.isEmpty
            if updater.progress != nil { lastInstallFailed = true } else if current.state != "failed" { lastInstallFailed = false }
            if updater.progress != nil { progress.setNeedsDisplay() }
            // The notes of the release found (newer or not).
            let notesText = current.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            notesSection?.container.isHidden = notesText.isEmpty || !search.text.isEmpty
            if notesText != shownNotes {
                shownNotes = notesText
                notesTitle.text = current.latest.map { current.updateAvailable ? "What's new in Acro \($0)" : "Acro \($0)" } ?? ""
                notes.removeAllChildren()
                for widget in ReleaseNotesView.widgets(notesText) { notes.addChild(widget) }
            }
            // Engine modules.
            let prep = session.engineModules.status
            let line: String
            switch prep.state {
            case .ready: line = "Ready" + ((prep.localToolchain ?? prep.bundleToolchain).map { " for \($0)" } ?? "") + "."
            case .preparing: line = prep.statusText ?? "Preparing…"
            case .checking: line = "Checking the engine modules…"
            case .failed, .unavailable: line = prep.problemText
            case .none: line = "This editor has no engine modules: game code builds the engine from source."
            case .idle: line = "Prepared the first time game code is built."
            }
            if modulesStatus.text != line { modulesStatus.text = line }
            modulesStatus.color = prep.isProblem ? context?.theme.errorTextColor : nil
            let preparing = prep.state == .preparing
            if modulesBar.isHidden == preparing { modulesBar.isHidden = !preparing }
            if preparing, let total = prep.total, total > 0 { modulesBar.value = Float(prep.done ?? 0) / Float(total) }
        }
    }

    /// Whether the updater's failure came from an install (shown in the install's card) rather than a check.
    private var lastInstallFailed = false

    /// "just now", "5 minutes ago", "at 14:32".
    static func relative(_ date: Date, now: Date = Date()) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "just now" }
        if seconds < 3600 { let m = Int(seconds / 60); return "\(m) minute\(m == 1 ? "" : "s") ago" }
        let formatter = DateFormatter()
        formatter.dateStyle = Calendar.current.isDate(date, inSameDayAs: now) ? .none : .medium
        formatter.timeStyle = .short
        return "at " + formatter.string(from: date)
    }

    private func editorNumber(_ label: String, name: String, range: ClosedRange<Float>, step: Double, description: String? = nil,
                              tooltip: String? = nil, _ keyPath: KeyPath<EditorSettings, Float>,
                              arguments: @escaping (Float) -> SettingsSetEditorCommand.Arguments) {
        number(label, name: name, command: SettingsSetEditorCommand.id, range: Double(range.lowerBound)...Double(range.upperBound),
               step: step, description: description, tooltip: tooltip, get: { [unowned self] in Double(session.editorSettings[keyPath: keyPath]) },
               set: { [unowned self] value in session.run(SettingsSetEditorCommand.self, arguments(Float(value))) })
    }

    // MARK: Project pages

    private var project: ProjectSettings { session.project?.settings ?? ProjectSettings(name: "") }

    private func buildProjectGeneral() {
        guard let root = session.project?.root else { return }
        let setProject = SettingsSetProjectCommand.id
        section("Project")
        text("Name", name: "settingsProjectName", command: setProject, placeholder: root.lastPathComponent,
             get: { [unowned self] in project.name }, set: { [unowned self] value in updateProject { $0.name = value } })
        let folder = Label(root.path, role: .secondary, name: "settingsProjectFolder")
        folder.style.shrink = 1
        folder.style.minWidth = 0
        folder.tooltip = root.path
        row("Folder", folder)
        buttons([
            (ExternalLaunch.revealTitle, "settingsRevealProject", FileRevealCommand.id, { [unowned self] in
                session.run(FileRevealCommand.self, .init(path: root.path))
            }),
            (nil, "settingsOpenProject", FileOpenInCodeEditorCommand.id, { [unowned self] in
                session.run(FileOpenInCodeEditorCommand.self, .init(path: root.path))
            }),
        ])
    }

    private func buildWindow() {
        let setProject = SettingsSetProjectCommand.id
        section("Window")
        text("Title", name: "settingsWindowTitle", command: setProject, placeholder: "The game's name",
             get: { [unowned self] in project.runtime?.window?.title ?? "" },
             set: { [unowned self] value in updateWindow { $0.title = value.isEmpty ? nil : value } })
        let sizes = ProjectRuntimeSettings.windowSizeRange
        number("Width", name: "settingsWindowWidth", command: setProject, range: Double(sizes.lowerBound)...Double(sizes.upperBound),
               step: 16, isInteger: true, get: { [unowned self] in Double(project.runtime?.window?.width ?? 1280) },
               set: { [unowned self] value in updateWindow { $0.width = Int(value) } })
        number("Height", name: "settingsWindowHeight", command: setProject, range: Double(sizes.lowerBound)...Double(sizes.upperBound),
               step: 16, isInteger: true, get: { [unowned self] in Double(project.runtime?.window?.height ?? 720) },
               set: { [unowned self] value in updateWindow { $0.height = Int(value) } })
        let qualities: [RenderQuality?] = [nil] + RenderQuality.allCases
        dropdown("Render quality", name: "settingsQuality", command: setProject,
                 options: qualities.map { $0.map { $0.rawValue.capitalized } ?? "Default (High)" },
                 get: { [unowned self] in qualities.firstIndex(of: project.runtime?.window?.quality) ?? 0 },
                 set: { [unowned self] index in updateWindow { $0.quality = qualities[index] } })
        toggle("VSync", name: "settingsVSync", command: setProject, description: "Cap the frame rate at the display's refresh rate.",
               get: { [unowned self] in project.runtime?.window?.vsync ?? true },
               set: { [unowned self] on in updateWindow { $0.vsync = on } })
        toggle("Show the performance overlay", name: "settingsOverlay", command: setProject,
               get: { [unowned self] in project.runtime?.window?.showDebugOverlay ?? false },
               set: { [unowned self] on in updateWindow { $0.showDebugOverlay = on } })

        section("Resizing")
        number("Minimum width", name: "settingsWindowMinWidth", command: setProject,
               range: Double(sizes.lowerBound)...Double(sizes.upperBound), step: 16, isInteger: true,
               description: "The smallest width the player can resize the window to.",
               get: { [unowned self] in Double(project.runtime?.window?.minWidth ?? sizes.lowerBound) },
               set: { [unowned self] value in updateWindow { $0.minWidth = Int(value) == sizes.lowerBound ? nil : Int(value) } })
        number("Minimum height", name: "settingsWindowMinHeight", command: setProject,
               range: Double(sizes.lowerBound)...Double(sizes.upperBound), step: 16, isInteger: true,
               description: "The smallest height the player can resize the window to.",
               get: { [unowned self] in Double(project.runtime?.window?.minHeight ?? sizes.lowerBound) },
               set: { [unowned self] value in updateWindow { $0.minHeight = Int(value) == sizes.lowerBound ? nil : Int(value) } })
        toggle("Allow larger than the screen", name: "settingsWindowLarger", command: setProject,
               description: "Open at the full width x height even when the screen is smaller (macOS).",
               get: { [unowned self] in project.runtime?.window?.allowLargerThanScreen ?? false },
               set: { [unowned self] on in updateWindow { $0.allowLargerThanScreen = on ? true : nil } })
    }

    private func buildVideo() {
        let setProject = SettingsSetProjectCommand.id
        section("Resolution")
        let resolutions = Self.resolutionChoices(current: project.runtime?.window?.renderResolution)
        dropdown("Render resolution", name: "settingsRenderResolution", command: setProject, options: resolutions.map(\.label),
                 description: "The size the scene renders at; anything but Native is scaled into the window by the upscaler.",
                 get: { [unowned self] in resolutions.firstIndex { $0.value == project.runtime?.window?.renderResolution } ?? 0 },
                 set: { [unowned self] index in updateWindow { $0.renderResolution = resolutions[index].value } })
        let upscalers = Self.upscalerChoices
        dropdown("Upscaler", name: "settingsUpscaler", command: setProject, options: upscalers.map(\.label),
                 description: "How a lower render resolution is scaled up to the window. Temporal upscalers turn MSAA off.",
                 get: { [unowned self] in upscalers.firstIndex { $0.value == project.runtime?.window?.upscaler } ?? 0 },
                 set: { [unowned self] index in updateWindow { $0.upscaler = upscalers[index].value } })
        number("Upscaler sharpness", name: "settingsUpscalerSharpness", command: setProject, range: 0...4, step: 0.1,
               description: "For FSR 1, TAAU and FSR 3, in stops: 0 is the sharpest, each +1 halves it.",
               get: { [unowned self] in Double(project.runtime?.window?.upscalerSharpness ?? 0.4) },
               set: { [unowned self] value in updateWindow { $0.upscalerSharpness = Float(value) } })
        section("Rendering")
        let samples: [Int?] = [nil] + ProjectRuntimeSettings.msaaCounts
        dropdown("Anti-aliasing (MSAA)", name: "settingsMSAA", command: setProject,
                 options: samples.map { $0.map { $0 == 1 ? "Off" : "\($0)x" } ?? "Default (from render quality)" },
                 get: { [unowned self] in samples.firstIndex(of: project.runtime?.window?.msaa) ?? 0 },
                 set: { [unowned self] index in updateWindow { $0.msaa = samples[index] } })
        let backends: [GraphicsBackend?] = [nil] + GraphicsBackend.allCases.filter { $0 != .webgpu && $0 != .webgl2 && $0 != .null }
        dropdown("Graphics API", name: "settingsBackend", command: setProject,
                 options: backends.map { $0.map { $0 == .metal ? "Metal" : "Vulkan" } ?? "Default (Metal on macOS, Vulkan elsewhere)" },
                 get: { [unowned self] in backends.firstIndex(of: project.runtime?.window?.backend) ?? 0 },
                 set: { [unowned self] index in updateWindow { $0.backend = backends[index] } })
    }

    private func buildPhysics() {
        let setProject = SettingsSetProjectCommand.id
        section("Gravity")
        vector("Gravity", name: "settingsGravity", command: setProject, count: 3, description: "3D, in m/s².",
               get: { [unowned self] in
                   let g = project.runtime?.physics?.gravity ?? Vec3(0, -9.81, 0)
                   return [Double(g.x), Double(g.y), Double(g.z)]
               },
               set: { [unowned self] v in updatePhysics { $0.gravity = Vec3(Float(v[0]), Float(v[1]), Float(v[2])) } })
        vector("Gravity 2D", name: "settingsGravity2D", command: setProject, count: 2, description: "2D, in m/s².",
               get: { [unowned self] in
                   let g = project.runtime?.physics?.gravity2D ?? Vec2(0, -9.81)
                   return [Double(g.x), Double(g.y)]
               },
               set: { [unowned self] v in updatePhysics { $0.gravity2D = Vec2(Float(v[0]), Float(v[1])) } })
        section("Simulation")
        let steps = ProjectRuntimeSettings.fixedTimestepRange
        number("Fixed updates per second", name: "settingsFixedRate", command: setProject,
               range: (1 / steps.upperBound).rounded()...(1 / steps.lowerBound).rounded(), step: 1, isInteger: true,
               description: "How often physics and fixed-update systems run (the fixed timestep is 1 / this).",
               get: { [unowned self] in (1 / (project.runtime?.physics?.fixedTimestep ?? 1.0 / 60)).rounded() },
               set: { [unowned self] hz in updatePhysics { $0.fixedTimestep = 1 / max(hz, 1) } })
    }

    private func buildBuild() {
        let setProject = SettingsSetProjectCommand.id
        section("Scenes")
        buildScenes()
        section("Output")
        text("App name", name: "settingsBuildName", command: setProject, placeholder: "The project's name",
             get: { [unowned self] in project.build?.name ?? "" },
             set: { [unowned self] value in updateBuild { $0.name = value.isEmpty ? nil : value } })
        text("Output folder", name: "settingsBuildOutput", command: setProject, placeholder: "Build",
             get: { [unowned self] in project.build?.output ?? "" },
             set: { [unowned self] value in updateBuild { $0.output = value.isEmpty ? nil : value } })
        section("Textures")
        let families: [TextureFamily?] = [nil] + TextureFamily.allCases
        dropdown("Texture format", name: "settingsTextureFamily", command: setProject,
                 options: families.map { $0.map { $0.rawValue.uppercased() } ?? "Default (ASTC on macOS, BC elsewhere; both for Web)" },
                 get: { [unowned self] in families.firstIndex(of: project.build?.textureFamily) ?? 0 },
                 set: { [unowned self] index in updateBuild { $0.textureFamily = families[index] } })
        let modes = TextureCookMode.allCases
        dropdown("Textures", name: "settingsTextureMode", command: setProject,
                 options: modes.map { $0 == .compress ? "Compress all" : "As imported" },
                 get: { [unowned self] in modes.firstIndex(of: project.build?.textures ?? .compress) ?? 0 },
                 set: { [unowned self] index in updateBuild { $0.textures = modes[index] == .compress ? nil : modes[index] } })
    }

    /// The Style page (Roadmap 9C): the project style's preset, the check's summary, and Check
    /// and Apply buttons (the issues go to the console).
    private func buildStyle() {
        section("Project style")
        let presets: [ProjectStylePreset?] = [nil] + ProjectStylePreset.allCases
        let titles = ["No style", "Realistic", "Stylized (hand-painted)", "Low-poly flat", "Pixel art"]
        func current() -> Int {
            guard let style = session.assets?.projectStyle() else { return 0 }
            return presets.firstIndex { $0 != nil && $0?.rawValue == style.preset } ?? presets.count
        }
        dropdown("Preset", name: "settingsStylePreset", command: StyleSetCommand.id, options: titles + ["Custom"],
                 description: "Start the project's style from a preset (replaces its palette and rules).",
                 get: current, set: { [unowned self] index in
                     guard index != current(), index < presets.count else { return }
                     session.run(StyleSetCommand.self, presets[index].map { .init(preset: $0.rawValue) } ?? .init(remove: true))
                     styleStatus.text = session.assets?.styleCheck().summary ?? ""
                 })
        styleStatus.text = session.assets?.projectStyle() == nil ? "No style" : session.assets?.styleCheck().summary ?? ""
        styleStatus.wraps = true
        row("Assets", styleStatus)
        buttons([
            ("Check Style", "settingsStyleCheck", StyleCheckCommand.id, { [unowned self] in
                guard let result = session.run(StyleCheckCommand.self, .init(limit: 20)) else { return }
                styleStatus.text = result.summary
                session.log.info("Style check: \(result.summary)")
                for issue in result.issues { session.log.info("  \(issue.severity.rawValue): \(issue.asset) \(issue.message)") }
            }),
            ("Apply to All Assets", "settingsStyleApply", StyleApplyCommand.id, { [unowned self] in
                guard let result = session.run(StyleApplyCommand.self, .init()) else { return }
                styleStatus.text = result.summary
                session.log.info("Applied the project style: \(result.fixed) values in \(result.changed.count) files; \(result.summary)")
            }),
        ])
    }

    private func buildGameCode() {
        let setProject = SettingsSetProjectCommand.id
        section("Target")
        gameTarget()
        text("Package folder", name: "settingsGamePackage", command: setProject, placeholder: "Found by searching up from the project",
             get: { [unowned self] in project.game?.package ?? "" },
             set: { [unowned self] value in updateGame { $0.package = value.isEmpty ? nil : value } })
        buttons([
            (nil, "settingsOpenGameCode", FileOpenInCodeEditorCommand.id, { [unowned self] in
                session.run(FileOpenInCodeEditorCommand.self, .init())
            }),
        ], openSuffix: " (Package)")
        section("Reloading")
        // Unset follows the editor setting (on by default); set only where it differs.
        toggle("Reload when its sources change", name: "settingsGameWatch", command: setProject,
               description: "Overrides the editor's setting (Play & Code) for this project.",
               get: { [unowned self] in project.game?.watch ?? session.editorSettings.reloadGameOnSave },
               set: { [unowned self] on in updateGame { $0.watch = on == session.editorSettings.reloadGameOnSave ? nil : on } })
    }

    /// The Build page's scene list: a row per scene (start scene first) with Make Start and
    /// Remove, then a menu of the project's other scenes and Add Open Scene.
    private func buildScenes() {
        let setProject = SettingsSetProjectCommand.id.rawValue
        let list = VStack(spacing: 6, name: "settingsSceneList")
        var shown: [String]?
        let rebuildRows = { [unowned self, unowned list] in
            let scenes = project.build?.scenes ?? []
            guard scenes != shown else { return }
            shown = scenes
            list.removeAllChildren()
            if scenes.isEmpty {
                let none = Label("None yet: Build Game uses the open scene.", role: .caption, name: "settingsNoScenes")
                none.wraps = true
                list.addChild(none)
            }
            for (index, scene) in scenes.enumerated() {
                let icon = IconView(EditorIcons.named(index == 0 ? "play" : "film"), size: 14,
                                    color: index == 0 ? context?.theme.accent : nil, name: "settingsSceneIcon")
                let title = Label(scene, role: index == 0 ? .body : .secondary, name: "settingsScene")
                title.style.shrink = 1
                title.style.minWidth = 0
                var children: [Widget] = [icon, title]
                if index == 0 {
                    let badge = Label("Start scene", role: .caption, name: "settingsSceneStart")
                    children.append(badge)
                }
                children.append(Spacer())
                if index > 0 {
                    let start = Button("Make Start", name: "settingsSceneMakeStart") { [unowned self] in
                        updateBuild { build in
                            var list = build.scenes ?? []
                            list.insert(list.remove(at: index), at: 0)
                            build.scenes = list
                        }
                    }
                    start.tooltip = "Start the game in \(scene)"
                    start.command = setProject
                    children.append(start)
                }
                let remove = Button("Remove", name: "settingsSceneRemove") { [unowned self] in
                    updateBuild { build in
                        var list = build.scenes ?? []
                        list.remove(at: index)
                        build.scenes = list.isEmpty ? nil : list
                    }
                }
                remove.icon = EditorIcons.named("trash-2")
                remove.showsTitle = false
                remove.tooltip = "Don't export \(scene)"
                remove.command = setProject
                children.append(remove)
                list.addChild(HStack(spacing: 8, name: "settingsSceneRow", children))
            }
        }
        rebuildRows()
        refreshers.append(rebuildRows)

        let placeholder = "Add a scene…"
        let add = Dropdown(options: [placeholder], name: "settingsSceneAdd")
        add.command = setProject
        add.tooltip = "Add one of the project's scene files"
        var candidates: [String] = []
        add.onChange = { [unowned self, unowned add] index in
            guard index > 0, candidates.indices.contains(index - 1) else { return }
            let scene = candidates[index - 1]
            add.select(0)
            updateBuild { $0.scenes = ($0.scenes ?? []) + [scene] }
        }
        let addOpen = Button("Add Open Scene", name: "settingsSceneAddOpen")
        addOpen.command = setProject
        addOpen.action = { [unowned self] in
            guard let path = openSceneBuildPath() else { return }
            updateBuild { $0.scenes = ($0.scenes ?? []) + [path] }
        }
        refreshers.append { [unowned self, unowned add, unowned addOpen] in
            let included = Set(project.build?.scenes ?? [])
            let available = session.project.map(ProjectChoices.scenes(in:)) ?? []
            candidates = available.filter { !included.contains($0) }
            let options = [candidates.isEmpty ? "No other scenes in the project" : placeholder] + candidates
            if add.options != options { add.options = options }
            if add.selectedIndex != 0 { add.select(0) }
            add.isEnabled = !candidates.isEmpty
            let open = openSceneBuildPath()
            addOpen.isEnabled = open.map { !included.contains($0) } ?? false
            addOpen.tooltip = open.map { "Add \($0), the scene open in the editor" }
                ?? "Save the open scene inside the project first"
        }
        add.style.grow = 1
        add.style.shrink = 1
        add.style.minWidth = 0
        let controls = HStack(spacing: 8, name: "settingsSceneAddRow", [add, addOpen])
        addRow(VStack(spacing: 12, padding: EdgeInsets(horizontal: 16, vertical: 14), name: "settingsScenes", [list, controls]),
               text: "scenes start scene build export add open scene")
    }

    /// The open scene's path as Build Game takes it, when it is saved inside the project.
    private func openSceneBuildPath() -> String? {
        guard let url = session.document.url, let project = session.project else { return nil }
        return ProjectChoices.buildPath(for: url, in: project)
    }

    /// Game code's Target: the package's game module targets (`ProjectChoices.gameTargets`),
    /// None, and the current target even when it isn't found.
    private func gameTarget() {
        var choices: [String?] = []
        let menu = Dropdown(options: ["None"], name: "settingsGameTarget")
        menu.command = SettingsSetProjectCommand.id.rawValue
        menu.onChange = { [unowned self] index in
            guard choices.indices.contains(index) else { return }
            let target = choices[index]
            updateGame { $0.target = target }
        }
        refreshers.append { [unowned self, unowned menu] in
            let current = project.game?.target
            let found = session.project.map(ProjectChoices.gameTargets(for:)) ?? []
            choices = [nil] + found.map(Optional.some)
            if let current, !found.contains(current) { choices.append(current) }
            let options = choices.map { choice -> String in
                guard let choice else { return "None" }
                return found.contains(choice) ? choice : "\(choice) (not found in the package)"
            }
            if menu.options != options { menu.options = options }
            let index = choices.firstIndex(of: current) ?? 0
            if menu.selectedIndex != index { menu.select(index) }
            menu.tooltip = found.isEmpty
                ? "No game module targets found in \(session.project.flatMap(ProjectChoices.package(for:))?.path ?? "a package above the project")"
                : "The Swift target the editor loads and Build Game links (targets with a game module entry point)"
        }
        row("Target", menu, description: "A target in the package with a game module entry point.")
    }

    /// Runs `settings.setProject` with the sections after `change`.
    private func updateProject(_ change: (inout ProjectSettings) -> Void) {
        guard session.project != nil else { return }
        var settings = project
        change(&settings)
        guard settings != project else { return }
        var clear: [String] = []
        if settings.game == nil { clear.append("game") }
        if settings.build == nil { clear.append("build") }
        if settings.runtime == nil { clear.append("runtime") }
        session.run(SettingsSetProjectCommand.self, .init(name: settings.name, game: settings.game, build: settings.build,
                                                          runtime: settings.runtime, clear: clear.isEmpty ? nil : clear))
        refresh()
    }

    private func updateWindow(_ change: (inout ProjectRuntimeSettings.Window) -> Void) {
        updateProject { settings in
            var runtime = settings.runtime ?? ProjectRuntimeSettings()
            var window = runtime.window ?? .init()
            change(&window)
            runtime.window = window.isEmpty ? nil : window
            settings.runtime = runtime.isEmpty ? nil : runtime
        }
    }

    /// The Render resolution menu: Default, Native, the scale modes, then the fixed presets up to
    /// 8K, plus `current` when it is a custom value (so it shows and survives).
    static func resolutionChoices(current: String?) -> [(label: String, value: String?)] {
        var choices: [(label: String, value: String?)] = [("Default (Native)", nil), ("Native", "native")]
        choices += RenderResolution.scaleModes.map { mode in
            let name = mode.name == "ultraperformance" ? "Ultra performance" : mode.name.capitalized
            return ("\(name) (window / \(mode.factor))", mode.name)
        }
        let presets = ["480p", "540p", "720p", "1080p", "1440p", "4k", "5k", "8k"]
        choices += RenderResolution.presets.filter { presets.contains($0.name) }.map { preset in
            let size = preset.resolution.size!
            return ("\(preset.name.uppercased().replacingOccurrences(of: "P", with: "p")) (\(size.width)x\(size.height))", preset.name)
        }
        if let current, !choices.contains(where: { $0.value == current }) { choices.append(("Custom (\(current))", current)) }
        return choices
    }

    /// The Upscaler menu.
    static let upscalerChoices: [(label: String, value: String?)] = [
        ("Default (Bilinear)", nil), ("Bilinear", "bilinear"), ("FSR 1", "fsr1"), ("MetalFX spatial (Metal)", "metalfx"),
        ("MetalFX temporal (Metal)", "metalfx-temporal"), ("TAAU", "taau"), ("FSR 3", "fsr3"),
    ]

    private func updatePhysics(_ change: (inout ProjectRuntimeSettings.Physics) -> Void) {
        updateProject { settings in
            var runtime = settings.runtime ?? ProjectRuntimeSettings()
            var physics = runtime.physics ?? .init()
            change(&physics)
            runtime.physics = physics.isEmpty ? nil : physics
            settings.runtime = runtime.isEmpty ? nil : runtime
        }
    }

    private func updateBuild(_ change: (inout GameBuildSettings) -> Void) {
        updateProject { settings in
            var build = settings.build ?? GameBuildSettings()
            change(&build)
            settings.build = build == GameBuildSettings() ? nil : build
        }
    }

    private func updateGame(_ change: (inout GameModuleSettings) -> Void) {
        updateProject { settings in
            var game = settings.game ?? GameModuleSettings()
            change(&game)
            settings.game = game == GameModuleSettings() ? nil : game
        }
    }

    // MARK: Sections and rows

    /// Starts a titled card on the page being built.
    private func section(_ title: String, note: String? = nil) {
        guard let currentPage else { return }
        let heading = Label(title, role: .body, name: "settingsSection")
        heading.fontSize = 13
        let container = VStack(spacing: 6, name: "settingsSectionGroup", [heading])
        if let note {
            let caption = Label(note, role: .caption, name: "settingsSectionNote")
            caption.wraps = true
            container.addChild(caption)
        }
        let card = SettingsCard()
        container.addChild(Spacer(grow: 0, minLength: 2))
        container.addChild(card)
        currentPage.container.addChild(container)
        let section = SectionView(container: container, card: card, title: title + " " + (note ?? ""))
        currentPage.sections.append(section)
        currentSection = section
    }

    /// Adds a row to the current card; `text` is what search matches (empty: never matches).
    private func addRow(_ widget: Widget, text: String) {
        if currentSection == nil { section("") }
        currentSection?.card.addChild(widget)
        currentSection?.rows.append((widget, text))
    }

    /// A row: the title (and a line about it) on the left, `editor` on the right. Returns the
    /// line's label (hidden without a description), for rows that update it.
    @discardableResult
    private func row(_ label: String, _ editor: Widget?, description: String? = nil, tooltip: String? = nil,
                     controlWidth: Float? = SettingsDialog.controlWidth) -> Label {
        let title = Label(label, role: .body, name: "settingsLabel")
        title.tooltip = tooltip
        let caption = Label(description ?? "", role: .caption, name: "settingsRowDescription")
        caption.wraps = true
        caption.isHidden = description == nil
        let text = VStack(spacing: 3, name: "settingsRowText", [title, caption])
        if let editor {
            if let controlWidth { editor.style.width = controlWidth }
            if editor.tooltip == nil { editor.tooltip = tooltip }
        }
        addRow(SettingsRowLayout(text: text, control: editor), text: "\(label) \(description ?? "") \(tooltip ?? "")")
        return caption
    }

    /// A row of buttons under the label column. A nil title is "Open in <code editor>" (+ `openSuffix`), kept current.
    private func buttons(_ specs: [(title: String?, name: String, command: CommandID, action: () -> Void)], openSuffix: String = "") {
        var widgets: [Widget] = []
        var titles: [String] = []
        for spec in specs {
            let button = Button(spec.title ?? "", name: spec.name, action: spec.action)
            button.command = spec.command.rawValue
            if spec.title == nil {
                refreshers.append { [unowned self, unowned button] in
                    let title = ExternalLaunch.openTitle(session.editorSettings.codeEditor) + openSuffix
                    if button.title != title { button.title = title }
                }
            }
            titles.append(spec.title ?? "open in code editor")
            widgets.append(button)
        }
        addRow(HStack(spacing: 8, padding: EdgeInsets(horizontal: 16, vertical: 11), name: "settingsButtons", widgets + [Spacer()]),
               text: titles.joined(separator: " "))
    }

    private func number(_ label: String, name: String, command: CommandID, range: ClosedRange<Double>, step: Double,
                        isInteger: Bool = false, description: String? = nil, tooltip: String? = nil,
                        get: @escaping () -> Double, set: @escaping (Double) -> Void) {
        let field = NumberField(value: get(), isInteger: isInteger, range: range, step: step, name: name)
        field.command = command.rawValue
        field.onEditEnded = { [unowned self] start, end in
            if end != start { set(end) }
            refresh()
        }
        refreshers.append { if !field.isInteracting, field.value != get() { field.setValue(get()) } }
        row(label, field, description: description, tooltip: tooltip)
    }

    private func vector(_ label: String, name: String, command: CommandID, count: Int, description: String? = nil, tooltip: String? = nil,
                        get: @escaping () -> [Double], set: @escaping ([Double]) -> Void) {
        let field = VectorField(count: count, values: get(), name: name)
        field.command = command.rawValue
        field.onEditEnded = { [unowned self] start, end in
            if end != start { set(end) }
            refresh()
        }
        refreshers.append { if !field.isInteracting, field.values != get() { field.setValues(get()) } }
        row(label, field, description: description, tooltip: tooltip)
    }

    @discardableResult
    private func text(_ label: String, name: String, command: CommandID, placeholder: String = "", description: String? = nil,
                      tooltip: String? = nil, get: @escaping () -> String, set: @escaping (String) -> Void) -> TextField {
        let field = TextField(text: get(), placeholder: placeholder, name: name)
        field.command = command.rawValue
        let commit: (String) -> Void = { [unowned self] value in
            let value = value.trimmingCharacters(in: .whitespaces)
            if value != get() { set(value) }
            refresh()
        }
        field.onSubmit = commit
        field.onEndEditing = commit
        refreshers.append { if !field.isFocused, field.text != get() { field.text = get() } }
        row(label, field, description: description, tooltip: tooltip)
        return field
    }

    /// A row with a switch on the right.
    private func toggle(_ label: String, name: String, command: CommandID, description: String? = nil, tooltip: String? = nil,
                        get: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
        let box = Checkbox("", isOn: get(), kind: .toggleSwitch, name: name)
        box.accessibilityLabel = label
        box.command = command.rawValue
        box.onChange = { [unowned self] on in
            set(on)
            refresh()
        }
        refreshers.append { if box.isOn != get() { box.isOn = get() } }
        row(label, box, description: description, tooltip: tooltip, controlWidth: nil)
    }

    private func dropdown(_ label: String, name: String, command: CommandID, options: [String], description: String? = nil,
                          tooltip: String? = nil, get: @escaping () -> Int, set: @escaping (Int) -> Void) {
        let menu = Dropdown(options: options, selectedIndex: get(), name: name)
        menu.command = command.rawValue
        menu.onChange = { [unowned self] index in
            set(index)
            refresh()
        }
        refreshers.append { if menu.selectedIndex != get() { menu.select(get()) } }
        row(label, menu, description: description, tooltip: tooltip)
    }

    // MARK: Widget

    public override func overlayFrame(in viewport: UIRect) -> UIRect { viewport }

    public override func layoutChildren() {
        let width = min(1000, max(frame.width - 48, 320))
        let height = min(720, max(frame.height - 48, 240))
        card.layout(in: UIRect(x: (frame.x + (frame.width - width) / 2).rounded(), y: (frame.y + (frame.height - height) / 2).rounded(),
                               width: width, height: height))
    }

    public override func handleEvent(_ event: UIEvent) -> Bool {
        switch event {
        case .pointerDown, .pointerUp, .pointerMove, .scroll:
            return true  // modal: nothing behind it reacts
        case .key(let e) where e.key == .escape:
            close()
            return true
        case .key(let e) where e.key == .f && e.modifiers == .shortcut:
            context?.focus(search)
            return true
        default:
            return false
        }
    }

    public override func draw(_ list: UIDrawList, theme: UITheme) {
        list.fillRect(frame, color: theme.modalDim)
        let r = theme.dialogCornerRadius + 4
        let radii = UICornerRadii(r)
        list.fillRect(card.frame.inset(by: -8), color: theme.shadow.withAlpha(theme.shadow.a / 2), radii: UICornerRadii(r + 8))
        list.fillRect(card.frame, color: theme.panelBackground, radii: radii)
        let side = sidebar.frame
        list.fillRect(UIRect(x: card.frame.x, y: card.frame.y, width: side.maxX - card.frame.x, height: card.frame.height),
                      color: theme.panelBackground.mixed(with: theme.fieldBackground, 0.55),
                      radii: UICornerRadii(topLeft: r, topRight: 0, bottomRight: 0, bottomLeft: r))
        list.fillRect(UIRect(x: side.maxX, y: card.frame.y, width: 1 / scale, height: card.frame.height), color: theme.panelBorder)
        list.strokeRect(card.frame, color: theme.popupBorder, width: theme.borderWidth, radii: radii)
    }
}
