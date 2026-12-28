import Engine
import Foundation

// What the UI tools (EditorUICommands.swift) and the MCP server need from the app: bringing the
// panels up to date, key presses routed like real ones, synthetic pointer input for the 3D
// viewport, asking the user about an AI call, and the status bar that shows AI activity.

extension EditorApp {
    /// Brings the panels up to date with the session, as every frame does after input.
    public func syncPanels() {
        syncSceneMode()
        if isLauncherShown { launcher.sync() }
        hierarchy.sync()
        assetBrowser.sync()
        scriptEditor?.sync()
        files?.sync()
        for tab in builderTabs { tab.emptyState?.sync() }
        syncBuilderSidebars()
        inspector.refresh()
        console.refresh()
        activity.refresh()
        statusBar.refresh()
        toolbar.refresh()
        settingsDialog?.refresh()
        exportDialog?.refresh()
        syncViewTabs()
        ui.layoutIfNeeded()
        updateViewportCaption()
    }

    /// A key press as if typed: the focused widget or the topmost popup gets it first, then the
    /// editor's shortcuts, with the same rules as real keys (`update`).
    public func pressKey(_ event: KeyEvent) {
        let textBefore = ui.focusedWidget?.wantsTextInput == true
        let focusedBefore = ui.focusedWidget != nil, overlayBefore = !ui.overlays.isEmpty
        ui.synthesizeKey(event)
        let focus = EditorShortcuts.Focus(textEditing: textBefore || ui.focusedWidget?.wantsTextInput == true,
                                          overlayOpen: overlayBefore, widgetFocused: focusedBefore)
        let suppressed = FilePicker.isSuppressed
        FilePicker.isSuppressed = true
        defer { FilePicker.isSuppressed = suppressed }
        if isLauncherShown {
            if !overlayBefore { _ = launcher.handleShortcut(event) }
            launcher.sync()
            ui.layoutIfNeeded()
            return
        }
        if (ui.focusedWidget as? EditorShortcutClaiming)?.claimsShortcut(event) == true { return ui.layoutIfNeeded() }
        for command in shortcuts.actions(for: [event], focus: focus) { invoke(command) }
        // The builder tabs' own keys (Esc cancels a Mesh Builder handle drag), with the pointer
        // where the UI tools last put it on a 3D view, as a frame passes them.
        if !focus.textEditing, !focus.overlayOpen {
            for (module, tab) in zip(EditorBuilderRegistry.modules, builderTabs) where !isPoppedOut(module.panelID) {
                tab.handleKeys?([event], lastSyntheticPointer ?? Vec2(-1, -1))
            }
        }
        // Esc cancelled a held drag (`ui.drag {release: false}`): let go of the button too, so
        // the next drag starts afresh.
        if event.key == .escape { try? releaseHeldViewportPointer() }
        ui.layoutIfNeeded()
    }

    /// Whether `point` is on the 3D viewport, which lets the pointer through to the scene.
    public func isViewportPoint(_ point: Vec2) -> Bool {
        viewportWidget.isEffectivelyVisible && viewportWidget.frame.contains(point) && ui.hitTest(point) == nil
    }

    /// One frame of synthetic pointer input for the viewport.
    public struct ViewportFrame {
        public var position: Vec2
        public var pressed: Set<MouseButton> = []
        public var released: Set<MouseButton> = []
        public var down: Set<MouseButton> = []
        public var scroll: Vec2 = .zero

        public init(position: Vec2, pressed: Set<MouseButton> = [], released: Set<MouseButton> = [],
                    down: Set<MouseButton> = [], scroll: Vec2 = .zero) {
            self.position = position
            self.pressed = pressed
            self.released = released
            self.down = down
            self.scroll = scroll
        }
    }

    /// Feeds `frames` to the viewport (`ViewportController.update`, its tools and camera) as
    /// real input would arrive, one frame each. Refused while the Scene tab is hidden.
    public func viewportPointer(_ frames: [ViewportFrame], modifiers: KeyModifiers) throws {
        if !viewportWidget.isEffectivelyVisible {
            throw CommandError.failed("The Scene view is hidden (the Game tab is in front): panel.focus {panel: \"viewport\"}, or input.inject to drive the game")
        }
        viewport.rect = viewportWidget.frame
        var last = frames.first?.position ?? .zero
        for frame in frames {
            var input = ViewportInput(mousePosition: frame.position)
            input.mouseDelta = frame.position - last
            input.pressed = frame.pressed
            input.released = frame.released
            input.down = frame.down
            input.scroll = frame.scroll
            input.modifiers = modifiers
            viewport.update(input) { [unowned self] view in toolContext(view: view) }
            last = frame.position
        }
        session.tick(dt: 0)
    }

    // MARK: Builder views

    /// The panel ids of the builder tabs with a 3D view ("meshBuilder", "vfxBuilder"…).
    package var builderViewportIDs: [String] {
        zip(EditorBuilderRegistry.modules, builderTabs).filter { $0.1.viewportWidget != nil }.map(\.0.panelID)
    }

    /// The builder tab whose 3D view is under `point` with nothing of the UI over it (its panel id).
    package func builderViewport(at point: Vec2) -> String? {
        guard ui.hitTest(point) == nil else { return nil }
        for (module, tab) in zip(EditorBuilderRegistry.modules, builderTabs) where !isPoppedOut(module.panelID) {
            if let widget = tab.viewportWidget, widget.isEffectivelyVisible, widget.frame.contains(point) { return module.panelID }
        }
        return nil
    }

    /// The 3D view named `name` ("scene", or a builder tab's panel id such as "meshBuilder") in
    /// window points, its tab brought to the front first.
    package func revealViewport(_ name: String) throws -> UIRect {
        if name == "scene" || name == EditorLayout.viewport {
            if !viewportWidget.isEffectivelyVisible {
                dock.focusPanel(EditorLayout.viewport)
                ui.layoutIfNeeded()
            }
            guard viewportWidget.isEffectivelyVisible else { throw CommandError.failed("The Scene view isn't showing (panel.focus {panel: \"viewport\"})") }
            return viewportWidget.frame
        }
        let tabs = zip(EditorBuilderRegistry.modules, builderTabs)
        guard let (module, tab) = tabs.first(where: { $0.0.panelID == name }), let widget = tab.viewportWidget else {
            throw CommandError.failed("No 3D view named '\(name)': scene, \(builderViewportIDs.joined(separator: ", "))")
        }
        if isPoppedOut(module.panelID) {
            throw CommandError.failed("The \(module.title) is in a window of its own (popped out); the UI tools drive the main window: dock it again")
        }
        if !widget.isEffectivelyVisible || widget.frame.width <= 0 {
            showBuilderPanel(module.panelID)  // opens the tab when it isn't in the dock, else brings it to the front
            syncPanels()  // lays the tab out (its side panel may move to the Inspector)
            tab.prepareFrame?(ui.scale)
        }
        guard widget.isEffectivelyVisible, widget.frame.width > 0 else {
            throw CommandError.failed("The \(module.title) tab isn't showing (open a file in it first, e.g. meshBuild.open; visible: \(widget.isEffectivelyVisible), \(Int(widget.frame.width)) x \(Int(widget.frame.height)) points)")
        }
        return widget.frame
    }

    /// Feeds `frames` to a 3D view ("scene" or a builder panel id) as real input would arrive,
    /// one frame each.
    package func viewportInput(_ name: String, _ frames: [ViewportFrame], modifiers: KeyModifiers) throws {
        lastSyntheticPointer = frames.last?.position ?? lastSyntheticPointer
        if name == "scene" { return try viewportPointer(frames, modifiers: modifiers) }
        guard let index = EditorBuilderRegistry.modules.firstIndex(where: { $0.panelID == name }), builderTabs.indices.contains(index),
              let widget = builderTabs[index].viewportWidget else {
            throw CommandError.failed("No 3D view named '\(name)'")
        }
        guard widget.isEffectivelyVisible else { throw CommandError.failed("The \(name) tab is hidden (panel.focus {panel: \"\(name)\"})") }
        let tab = builderTabs[index]
        let dt: Float = 1.0 / 60
        tab.prepareFrame?(ui.scale)  // the view's camera and tools see this frame's size
        var last = frames.first?.position ?? .zero
        for frame in frames {
            var input = ViewportInput(mousePosition: frame.position)
            input.mouseDelta = frame.position - last
            input.pressed = frame.pressed
            input.released = frame.released
            input.down = frame.down
            input.scroll = frame.scroll
            input.modifiers = modifiers
            input.dt = dt
            tab.update?(input, dt)
            last = frame.position
        }
        tab.prepareFrame?(ui.scale)
        session.tick(dt: 0)
    }

    /// Lets go of a drag held by `ui.drag {release: false}` (a release where the pointer is).
    package func releaseHeldViewportPointer(modifiers: KeyModifiers = []) throws {
        guard let held = heldViewportPointer else { return }
        heldViewportPointer = nil
        try viewportInput(held.viewport, [ViewportFrame(position: held.position, released: [held.button])], modifiers: modifiers)
    }

    /// Uses `mcp` as the app's MCP server (tests: the status bar without a transport).
    func attachMCPForTesting(_ mcp: EditorMCP) {
        self.mcp = mcp
    }

    /// Asks the user whether an AI client may run a destructive call; nil when there is no UI
    /// to ask in. The future is true for Allow.
    public func askToAllowAICall(title: String, message: String) -> CommandFuture<Bool>? {
        guard ui != nil else { return nil }
        let future = CommandFuture<Bool>()
        let dialog = ConfirmDialog(title: title, message: message, confirmTitle: "Allow", name: "aiConfirmDialog")
        dialog.onConfirm = { future.resolve(true) }
        dialog.onCancel = { future.resolve(false) }
        dialog.present(in: ui)
        return future
    }
}

/// The strip under the dock: whether an AI client is connected or acting (shown while the MCP
/// server runs).
@MainActor
final class StatusBar {
    let view: HStack
    let aiStatus = Label("", role: .caption, name: "aiStatus")
    private unowned let app: EditorApp

    init(app: EditorApp) {
        self.app = app
        let theme = app.ui?.theme ?? UITheme()
        aiStatus.tooltip = "AI clients (MCP): what they are doing; the Activity panel lists every call"
        view = HStack(spacing: 12, padding: EdgeInsets(horizontal: 10, vertical: 3), name: "statusBar", [buildStatus, buildBar, buildNumbers, Spacer(), aiStatus])
        view.background = theme.panelBackground
        refresh()
    }

    /// "Building game code: Compiling Game", "Exporting the game: Writing MyGame.app" while a slow job runs (JobProgress.swift).
    let buildStatus: Label = {
        let label = Label("", role: .caption, name: "buildStatus")
        label.tooltip = "What the editor is working on in the background; the console has the details"
        label.icon = EditorIcons.named("hammer")
        return label
    }()
    let buildBar = JobProgressBar(name: "buildProgress")
    /// "38% · 1:12 · about 2 min left".
    let buildNumbers: Label = {
        let label = Label("", role: .caption, name: "buildNumbers")
        label.tooltip = "How far it is, how long it has run, and about how long is left (from its speed and from earlier builds)"
        return label
    }()

    func refresh() {
        let status = Self.status(app: app)
        let building = Self.buildingStatus(app: app)
        let hidden = status == nil && building == nil
        if view.isHidden != hidden { view.isHidden = hidden }
        for widget in [buildStatus, buildBar, buildNumbers] as [Widget] where widget.isHidden != (building == nil) { widget.isHidden = building == nil }
        if let building {
            if buildStatus.text != building.text { buildStatus.text = building.text }
            let numbers = building.job.numbers
            if buildNumbers.text != numbers { buildNumbers.text = numbers }
            let color = building.job.note != nil ? app.ui.theme.warningColor : nil
            if buildNumbers.color != color { buildNumbers.color = color }
            buildBar.fraction = building.job.fraction.map { Float($0) }
            buildBar.animate()
        }
        if aiStatus.isHidden != (status == nil) { aiStatus.isHidden = status == nil }
        guard let status else { return }
        if aiStatus.text != status.text { aiStatus.text = status.text }
        // The icon says the state at a glance: waiting, connected, or an agent acting.
        let icon = EditorIcons.named(status.acting ? "bot" : status.connected ? "plug-zap" : "plug")
        if aiStatus.icon != icon { aiStatus.icon = icon }
        // The accent is a fill color; as small text it needs lifting toward the text color to read.
        let theme = app.ui.theme
        let color: UIColor? = status.acting ? theme.accent.mixed(with: theme.textColor, 0.4) : nil
        if aiStatus.color != color { aiStatus.color = color }
    }

    /// The job to show, as "Building game code: Compiling Game", and its progress; nil when nothing runs.
    static func buildingStatus(app: EditorApp) -> (text: String, job: JobProgress)? {
        let session = app.session, jobs = session.jobs
        guard let job = jobs.first else { return nil }
        var text = job.text
        if session.pendingPlay != nil, session.gameModule.isBusy { text += " (Play starts after it)" }
        if jobs.count > 1 { text += " (+\(jobs.count - 1) more)" }
        return (text, job)
    }

    /// The status text and whether an agent is acting right now; nil without an MCP server.
    static func status(app: EditorApp) -> (text: String, acting: Bool, connected: Bool)? {
        guard let mcp = app.mcp else { return nil }
        let session = app.session
        let running = session.activity.running
        let acting = running != nil || session.activity.wasActive(within: 1.5)
        var text: String
        if mcp.server.clientCount == 0 && running == nil {
            if let http = mcp.http {
                text = "AI: waiting for a client on \(http.url)"
            } else {
                text = mcp.stdio != nil ? "AI: waiting for the client" : "AI: off"
            }
        } else if acting {
            text = "AI acting: " + (running ?? session.activity.entries.last?.tool ?? "")
        } else {
            let names = mcp.server.clientNames
            text = "AI connected" + (names.isEmpty ? "" : " (\(names.joined(separator: ", ")))")
        }
        if session.aiSettings.readOnly { text += " · read-only" }
        return (text, acting, mcp.server.clientCount > 0 || running != nil)
    }
}

/// The status bar's progress bar: filled to `fraction` with a glint moving over it, or, while
/// that isn't known, a segment sweeping across. Either way it moves only while the editor runs.
@MainActor
final class JobProgressBar: Widget {
    var fraction: Float?
    private var drawnStep = -1

    override init(name: String) {
        super.init(name: name)
        isHitTestable = false
    }

    override var accessibilityRole: UIAccessibilityRole { .progressBar }
    override var accessibilityValue: String? { fraction.map { String(format: "%.3f", $0) } }
    override func measureContent(width: Float?) -> Vec2 { Vec2(140, 6) }

    /// Called every frame while shown: redraws about 20 times a second, not more.
    func animate() {
        let step = Int((context?.time ?? 0) * 20)
        guard step != drawnStep else { return }
        drawnStep = step
        setNeedsDisplay()
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let bar = UIRect(x: frame.x, y: frame.y + (frame.height - 6) / 2, width: frame.width, height: 6)
        let radii = UICornerRadii(3), phase = Float((context?.time ?? 0).truncatingRemainder(dividingBy: 1.6) / 1.6)
        list.fillRect(bar, color: theme.trackBackground, radii: radii)
        /// `width` of the bar moving through `area`, cut to it.
        func moving(_ width: Float, in area: UIRect) -> UIRect {
            let x = area.x - width + (area.width + width) * phase
            let start = max(x, area.x), end = min(x + width, area.maxX)
            return UIRect(x: start, y: area.y, width: max(end - start, 0), height: area.height)
        }
        guard let fraction else {
            let segment = moving(bar.width * 0.3, in: bar)
            if segment.width > 0 { list.fillRect(segment, color: theme.accent, radii: radii) }
            return
        }
        let filled = UIRect(x: bar.x, y: bar.y, width: max(bar.width * min(max(fraction, 0), 1), 6), height: bar.height)
        list.fillRect(filled, color: theme.accent, radii: radii)
        let glint = moving(24, in: filled)
        if glint.width > 0 { list.fillRect(glint, color: UIColor(1, 1, 1, 0.3), radii: radii) }
    }
}
