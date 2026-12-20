import Engine
import Foundation

/// The script editor panel: write, edit, save and reload a game script. It sits with the Scene
/// view; the Files panel (`FilesPanel`) picks which script it shows. With no script open it
/// lists the project's scripts (a click opens one) with a field and New Script (`script.new`)
/// instead of an empty editor, and Save and Reload Game are disabled. Generated sources
/// (ScriptRegistry.generated.swift) open read-only.
@MainActor
public final class ScriptEditorPanel {
    public unowned let session: EditorSession
    public let view: Widget

    public let editor: CodeEditorWidget
    public let scroll: ScrollView
    /// Checks the open script as you type (see `ScriptChecker`).
    public let checker: ScriptChecker
    public private(set) var currentScriptURL: URL?
    public private(set) var isDirty: Bool = false {
        didSet {
            if isDirty != oldValue {
                updateHeader()
            }
        }
    }

    private let titleLabel: Label
    private let dirtyLabel: Label
    private let statusLabel: Label
    /// The as-you-type check's result: "No errors", "2 errors", "Checking…".
    public let checkLabel: Label
    private var checkVersion = -1
    private let saveButton: Button
    private let reloadButton: Button
    private let errorBanner: HStack
    private let errorLabel: Label
    private let goToErrorButton: Button
    /// The errors the banner shows, for Go to Error.
    public private(set) var shownDiagnostics: [GameBuildDiagnostic] = []

    /// Instead of the editor while no script is open: the project's scripts and New Script.
    let emptyState: EmptyStateView
    /// The project's scripts in the empty state, one button each.
    let scriptList: VStack
    /// The new script's name in the empty state.
    let newScriptField: TextField
    private let newScriptButton: Button
    /// The scripts `scriptList` shows (absolute paths).
    private var listedScripts: [String]?
    private var lastListScan: Double = -.infinity

    private var lastKnownReport: GameReloadReport?
    private var lastKnownError: String?

    public init(session: EditorSession) {
        self.session = session
        checker = ScriptChecker(session: session)

        editor = CodeEditorWidget(name: "scriptCodeEditor")
        scroll = ScrollView(editor, name: "scriptEditorScroll")
        scroll.scrollsHorizontally = true
        scroll.style.grow = 1
        scroll.style.shrink = 1

        titleLabel = Label("No script open", role: .heading, name: "scriptTitleLabel")
        dirtyLabel = Label("", role: .body, name: "scriptDirtyLabel")
        dirtyLabel.color = UIColor(hex: 0xffa657)

        statusLabel = Label("Ready", role: .caption, name: "scriptStatusLabel")
        statusLabel.color = UIColor(hex: 0x8b949e)

        checkLabel = Label("", role: .caption, name: "scriptCheckLabel")
        checkLabel.color = UIColor(hex: 0x8b949e)

        saveButton = Button("Save", name: "scriptSaveButton")
        saveButton.icon = EditorIcons.named("save")
        saveButton.tooltip = "Save script (Cmd+S)"
        saveButton.command = "script.save"

        reloadButton = Button("Reload Game", name: "scriptReloadButton")
        reloadButton.icon = EditorIcons.named("rotate-cw")
        reloadButton.tooltip = "Rebuild and hot reload game code"
        reloadButton.command = "game.reload"

        errorLabel = Label("", role: .caption, name: "scriptErrorLabel")
        errorLabel.color = UIColor(hex: 0xff7b72)
        errorLabel.wraps = true

        goToErrorButton = Button("Go to Error", name: "scriptGoToErrorButton")
        goToErrorButton.tooltip = "Open the first error's file at its line"
        goToErrorButton.isHidden = true

        let dismissErrorButton = Button("Dismiss", name: "dismissScriptError")
        dismissErrorButton.style.width = 60

        errorBanner = HStack(spacing: 6, padding: EdgeInsets(horizontal: 8, vertical: 4), [
            errorLabel, Spacer(), goToErrorButton, dismissErrorButton
        ])
        errorBanner.background = UIColor(hex: 0x3d1418)
        errorBanner.isHidden = true

        // The open script's name and actions above the code
        let editorToolbar = HStack(spacing: 6, padding: EdgeInsets(horizontal: 8, vertical: 4), [
            titleLabel, dirtyLabel, Spacer(), checkLabel, statusLabel, saveButton, reloadButton
        ])
        scriptList = VStack(spacing: 4, alignment: .center, name: "scriptList")
        newScriptField = TextField(placeholder: "CameraController", name: "newScriptName")
        newScriptField.style.width = 180
        newScriptField.style.shrink = 1
        newScriptField.style.minWidth = 80
        newScriptField.tooltip = "The new script's type name"
        newScriptButton = EmptyStateView.button("New Script", icon: "file-plus", role: .primary, command: ScriptNewCommand.id,
                                                name: "scriptEmptyNew") {}
        newScriptButton.tooltip = "Create a Script with this name in the game's sources and open it"
        emptyState = EmptyStateView(icon: "file-code", message: "No script open", actions: [newScriptField, newScriptButton],
                                    name: "scriptEmpty")
        emptyState.stack.insertChild(scriptList, at: 2)
        emptyState.style.grow = 1
        emptyState.style.shrink = 1
        emptyState.isHidden = true
        let pane = VStack(spacing: 2, padding: EdgeInsets(0), name: "scriptEditorPanel", [
            editorToolbar, errorBanner, scroll, emptyState
        ])
        pane.style.grow = 1
        view = pane

        // Wiring callbacks
        editor.onChange = { [weak self] text in
            guard let self else { return }
            self.isDirty = true
            if let url = self.currentScriptURL { self.checker.textChanged(text, in: url) }
        }

        editor.onSave = { [weak self] in
            self?.save()
        }

        saveButton.action = { [weak self] in
            self?.save()
        }

        reloadButton.action = { [weak self] in
            self?.reloadGame()
        }

        goToErrorButton.action = { [weak self] in
            self?.goToFirstError()
        }

        dismissErrorButton.action = { [weak self] in
            self?.hideError()
        }

        newScriptButton.action = { [weak self] in self?.createScript() }
        newScriptField.onSubmit = { [weak self] _ in self?.createScript() }
        newScriptField.onChange = { [weak self] _ in self?.updateEnabled() }

        updateHeader()
    }

    public func openScript(at url: URL) {
        guard session.isProjectScript(url.standardizedFileURL) else {
            let message = "Can't open \(url.lastPathComponent): only .swift files in the project's script folders can be edited here"
            session.log.warning(message)
            showError(message)
            return
        }
        if isDirty {
            save()
        }
        let content: String
        do {
            content = try String(contentsOf: url, encoding: .utf8)
        } catch {
            let message = "Couldn't read \(url.lastPathComponent): \(error.localizedDescription)"
            session.log.warning(message)
            showError(message)
            return
        }

        currentScriptURL = url
        editor.text = content
        // Rewritten before every build: edits there would be lost.
        editor.isEditable = !ProjectFile.isGenerated(url.path)
        isDirty = false
        updateHeader()
        checker.textChanged(content, in: url, now: true)
    }

    public func save() {
        guard let url = currentScriptURL else { return }
        do {
            try editor.text.write(to: url, atomically: true, encoding: .utf8)
            isDirty = false
            statusLabel.text = "Saved"
            statusLabel.color = UIColor(hex: 0x7ee787)
            session.log.info("Saved script \(url.lastPathComponent)")
        } catch {
            let message = "Couldn't save \(url.lastPathComponent): \(error.localizedDescription)"
            session.log.error(message)
            statusLabel.text = "Save failed"
            statusLabel.color = UIColor(hex: 0xff7b72)
            showError(message)
        }
    }

    public func reloadGame() {
        if isDirty {
            save()
        }
        statusLabel.text = "Rebuilding..."
        statusLabel.color = UIColor(hex: 0xffa657)

        do {
            let future = try session.commands.start(GameReloadCommand.self, .init(build: true))
            future.onFinish { [weak self] outcome in
                guard let self else { return }
                switch outcome {
                case .success(let report):
                    self.statusLabel.text = "Reloaded (\(String(format: "%.2f", report.totalSeconds))s)"
                    self.statusLabel.color = UIColor(hex: 0x7ee787)
                    self.hideError()
                case .failure(let error):
                    let diagnostics = self.session.gameModule.lastDiagnostics
                    self.statusLabel.text = diagnostics.isEmpty ? "Build error" : "\(diagnostics.count) error\(diagnostics.count == 1 ? "" : "s")"
                    self.statusLabel.color = UIColor(hex: 0xff7b72)
                    self.showError("\(error)", diagnostics: diagnostics)
                }
            }
        } catch {
            statusLabel.text = "Can't rebuild"
            statusLabel.color = UIColor(hex: 0xff7b72)
            showError("\(error)")
        }
    }

    /// Shows `message` in the error banner; with `diagnostics`, Go to Error jumps to the first.
    public func showError(_ message: String, diagnostics: [GameBuildDiagnostic] = []) {
        errorLabel.text = message
        shownDiagnostics = diagnostics
        goToErrorButton.isHidden = diagnostics.isEmpty
        errorBanner.isHidden = false
    }

    private func hideError() {
        errorBanner.isHidden = true
        shownDiagnostics = []
        goToErrorButton.isHidden = true
    }

    /// Opens the first shown error's file (preferring one in the open script) at its line.
    public func goToFirstError() {
        let current = currentScriptURL?.standardizedFileURL.path
        guard let diagnostic = shownDiagnostics.first(where: { URL(fileURLWithPath: $0.file).standardizedFileURL.path == current })
                ?? shownDiagnostics.first else { return }
        let url = URL(fileURLWithPath: diagnostic.file).standardizedFileURL
        guard session.isProjectScript(url) else {
            session.log.warning("\(diagnostic.summary) (\(url.path) isn't a project script, so it can't be opened here)")
            return
        }
        let diagnostics = shownDiagnostics
        if currentScriptURL?.standardizedFileURL != url { openScript(at: url) }
        guard currentScriptURL?.standardizedFileURL == url else { return }
        editor.goTo(line: diagnostic.line, column: diagnostic.column)
        showError(errorLabel.text, diagnostics: diagnostics)
    }

    private func updateHeader() {
        if let url = currentScriptURL {
            titleLabel.text = url.lastPathComponent + (editor.isEditable ? "" : " (generated, read-only)")
            dirtyLabel.text = isDirty ? "●" : ""
        } else {
            titleLabel.text = "No script open"
            dirtyLabel.text = ""
        }
        let open = currentScriptURL != nil
        if scroll.isHidden == open { scroll.isHidden = !open }
        if emptyState.isHidden != open { emptyState.isHidden = open }
        updateEnabled()
    }

    /// Save and Reload Game act on the open script; New Script needs a name and a project.
    private func updateEnabled() {
        let canSave = currentScriptURL != nil && editor.isEditable
        if saveButton.isEnabled != canSave { saveButton.isEnabled = canSave }
        let canReload = currentScriptURL != nil && session.commands.isAvailable(GameReloadCommand.self)
        if reloadButton.isEnabled != canReload { reloadButton.isEnabled = canReload }
        let hasProject = session.project != nil
        let canCreate = hasProject && !newScriptField.text.trimmingCharacters(in: .whitespaces).isEmpty
        if newScriptButton.isEnabled != canCreate { newScriptButton.isEnabled = canCreate }
        if newScriptField.isEnabled != hasProject { newScriptField.isEnabled = hasProject }
    }

    /// New Script in the empty state: `script.new` with the field's name (it opens the script).
    private func createScript() {
        let name = newScriptField.text.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, session.project != nil else { return }
        if session.run(ScriptNewCommand.self, .init(name: name)) != nil { newScriptField.text = "" }
        listedScripts = nil
    }

    /// The project's scripts as buttons in the empty state (rescanned every couple of seconds).
    private func syncScriptList(now: Double) {
        guard currentScriptURL == nil, listedScripts == nil || now - lastListScan > 2 else { return }
        lastListScan = now
        let hasProject = session.project != nil
        let scripts = hasProject ? session.projectScripts().map(\.path).filter { !ProjectFile.isGenerated($0) } : []
        guard scripts != listedScripts else { return }
        listedScripts = scripts
        scriptList.removeAllChildren()
        let base = session.filesBase.path
        for path in scripts.prefix(12) {
            let name = (path as NSString).lastPathComponent
            let button = Button(name, name: "openScript-" + name) { [unowned self] in
                session.run(ScriptOpenCommand.self, .init(path: path))
            }
            button.icon = EditorIcons.named("file-code")
            button.command = ScriptOpenCommand.id.rawValue
            button.tooltip = path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : path
            scriptList.addChild(button)
        }
        if scripts.count > 12 {
            scriptList.addChild(Label("and \(scripts.count - 12) more in the Files panel", role: .caption, name: "moreScripts"))
        }
        scriptList.isHidden = scripts.isEmpty
        emptyState.message = !hasProject ? "Open or create a project to write scripts"
            : scripts.isEmpty ? "No scripts yet: name one to create it" : "No script open"
    }

    public func sync() {
        syncScriptList(now: Date().timeIntervalSinceReferenceDate)
        updateEnabled()
        checker.poll()
        if checker.version != checkVersion {
            checkVersion = checker.version
            showCheck()
        }

        // Check if game module reload error status changed
        if let err = session.gameModule.lastError, err != lastKnownError {
            lastKnownError = err
            showError(err, diagnostics: session.gameModule.lastDiagnostics)
        } else if session.gameModule.lastError == nil && lastKnownError != nil {
            lastKnownError = nil
            hideError()
        }

        if let rep = session.gameModule.lastReport, rep != lastKnownReport {
            lastKnownReport = rep
            statusLabel.text = "Reloaded (\(String(format: "%.2f", rep.totalSeconds))s)"
            statusLabel.color = UIColor(hex: 0x7ee787)
        }
    }

    /// The checker's result in the toolbar and as markers in the code.
    private func showCheck() {
        let current = currentScriptURL?.standardizedFileURL
        editor.diagnostics = checker.checkedURL == current ? checker.diagnostics : []
        checkLabel.tooltip = nil
        switch checker.status {
        case .idle:
            checkLabel.text = ""
        case .checking:
            checkLabel.text = "Checking..."
            checkLabel.color = UIColor(hex: 0x8b949e)
        case .unavailable(let reason):
            checkLabel.text = "Not checked"
            checkLabel.tooltip = "Checking as you type is off: \(reason)"
            checkLabel.color = UIColor(hex: 0x8b949e)
        case .checked(let errors, let warnings, let other, let seconds):
            var parts: [String] = []
            if errors > 0 { parts.append("\(errors) error\(errors == 1 ? "" : "s")") }
            if warnings > 0 { parts.append("\(warnings) warning\(warnings == 1 ? "" : "s")") }
            if other > 0 { parts.append("\(other) in other files") }
            checkLabel.text = parts.isEmpty ? "No errors" : parts.joined(separator: ", ")
            checkLabel.color = errors + other > 0 ? UIColor(hex: 0xff7b72) : warnings > 0 ? UIColor(hex: 0xd29922) : UIColor(hex: 0x7ee787)
            let elsewhere = checker.allDiagnostics.filter { $0.severity == .error && !editor.diagnostics.contains($0) }
            checkLabel.tooltip = (["Checked in \(String(format: "%.2f", seconds))s"] + elsewhere.prefix(5).map(\.summary)).joined(separator: "\n")
        }
    }

    public func recolor() {
        view.setNeedsDisplay()
        editor.setNeedsDisplay()
    }
}
