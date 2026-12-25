import Engine
import Foundation

/// The Files panel: the project's scenes and scripts as a folder tree (`files.list`). Clicking a
/// scene opens it in the Scene view, clicking a script opens it in the Scripts editor tabbed
/// with it (`files.open`). New Scene (`files.newScene`) and New Script (`script.new`) make files:
/// this panel is where scenes are created and switched. Generated sources (ScriptRegistry.generated.swift,
/// rewritten before every build) aren't listed. Without a project it says so with Open… and New
/// Project…; a project without scenes or scripts gets New Scene and New Script buttons instead
/// of an empty box, and one without scenes a New Scene row under its scripts.
@MainActor
public final class FilesPanel {
    public unowned let session: EditorSession
    public let view: VStack
    public let tree: TreeView
    /// What the tree shows.
    public private(set) var files: [ProjectFile] = []
    /// Opens a file the user clicked (the app asks before replacing a scene with unsaved changes);
    /// nil runs `files.open` directly.
    public var onOpen: ((ProjectFile) -> Void)?
    /// Makes a scene named in the name bar (the app asks first when the open one has unsaved
    /// changes); nil runs `files.newScene` directly.
    public var onNewScene: ((String, SceneMode) -> Void)?

    /// What the name bar makes.
    public enum NewKind: Sendable { case scene, script }
    /// What the name bar is open for; nil when it is hidden.
    public private(set) var naming: NewKind?
    private let nameBar: HStack
    private let nameField: TextField
    /// 2D or 3D, for a new scene (starts as the open scene's).
    let modePicker: Dropdown
    private let createButton: Button
    /// The header's New Scene, New Script and Refresh: they need a project.
    private let headerButtons: [Button]
    /// Instead of the tree when it would be empty: no project, or nothing in it yet.
    let emptyState: EmptyStateView
    private let emptyOpen: Button
    private let emptyNewProject: Button
    private let emptyNewScene: Button
    private let emptyNewScript: Button
    /// Under the scripts when the project has no scenes yet.
    private let noScenesRow: HStack
    /// Folders the user collapsed, by shown path (new folders start expanded).
    private var collapsed = Set<String>()
    private var nodes: [String: TreeNode] = [:]
    private var lastScan: Date = .distantPast
    /// The project folder the tree was last scanned for.
    private var shownBase: String?
    private var shownSelection: String?
    /// Set while the tree's selection follows the open file, so it doesn't open it again.
    private var isSyncingSelection = false

    public init(session: EditorSession) {
        self.session = session
        tree = TreeView(roots: [], name: "filesTree")
        tree.background = .clear
        tree.style.grow = 1
        tree.style.shrink = 1
        // Rows open their file; the triangles only show or hide a folder.
        tree.itemCommands = ["row": FilesOpenCommand.id.rawValue, "toggle": FilesListCommand.id.rawValue]

        let newSceneButton = Button("New Scene", name: "newScene")
        newSceneButton.icon = EditorIcons.named("clapperboard")
        newSceneButton.tooltip = "Create a scene in Assets/Scenes and open it"
        newSceneButton.command = FilesNewSceneCommand.id.rawValue
        let newScriptButton = Button("New Script", name: "newScript")
        newScriptButton.icon = EditorIcons.named("file-plus")
        newScriptButton.tooltip = "Create a new script in the game's sources and open it"
        newScriptButton.command = ScriptNewCommand.id.rawValue
        let refreshButton = Button("Refresh", name: "refreshFiles")
        refreshButton.icon = EditorIcons.named("refresh-cw")
        refreshButton.tooltip = "Look for new or removed scenes and scripts"
        refreshButton.command = FilesListCommand.id.rawValue
        for button in [newSceneButton, newScriptButton, refreshButton] { button.showsTitle = false }

        nameField = TextField(placeholder: "", name: "newFileName")
        nameField.style.grow = 1
        nameField.style.shrink = 1
        nameField.style.minWidth = 60
        createButton = Button("Create", role: .primary, name: "confirmNewFile")
        let cancelButton = Button("Cancel", name: "cancelNewFile")
        cancelButton.command = FilesListCommand.id.rawValue
        modePicker = Dropdown(options: Self.modes.map(\.title), selectedIndex: 0, name: "newSceneMode") { _ in }
        modePicker.tooltip = "3D; 2D: seen straight on without perspective; 2D isometric: flat art on a diamond grid; or 3D isometric: 3D objects seen from a fixed angle without perspective"
        modePicker.command = FilesNewSceneCommand.id.rawValue
        nameBar = HStack(spacing: 4, [nameField, modePicker, createButton, cancelButton])
        nameBar.isHidden = true

        headerButtons = [newSceneButton, newScriptButton, refreshButton]
        let header = HStack(spacing: 4, [Spacer(), newSceneButton, newScriptButton, refreshButton])

        emptyOpen = EmptyStateView.button("Open…", icon: "folder-open", command: ProjectOpenCommand.id, name: "filesOpenProject") {
            [unowned session] in session.uiApp?.openProject()
        }
        emptyNewProject = EmptyStateView.button("New Project…", icon: "folder-plus", role: .primary, command: ProjectNewCommand.id,
                                                name: "filesNewProject") { [unowned session] in session.uiApp?.newProject() }
        emptyNewScene = EmptyStateView.button("New Scene", icon: "clapperboard", role: .primary, command: FilesNewSceneCommand.id,
                                              name: "filesEmptyNewScene") {}
        emptyNewScript = EmptyStateView.button("New Script", icon: "file-plus", command: ScriptNewCommand.id, name: "filesEmptyNewScript") {}
        emptyState = EmptyStateView(icon: "folder-open", message: "", actions: [emptyNewProject, emptyOpen, emptyNewScene, emptyNewScript],
                                    name: "filesEmpty")
        emptyState.style.grow = 1
        emptyState.style.shrink = 1
        emptyState.isHidden = true
        let noScenesText = Label("No scenes saved yet", role: .caption, name: "filesNoScenesText")
        noScenesText.style.shrink = 1
        noScenesText.style.minWidth = 0
        let noScenesNew = EmptyStateView.button("New Scene", icon: "clapperboard", command: FilesNewSceneCommand.id, name: "filesNoScenesNew") {}
        noScenesRow = HStack(spacing: 6, name: "filesNoScenes", [noScenesText, Spacer(), noScenesNew])
        noScenesRow.isHidden = true
        view = VStack(spacing: 6, padding: EdgeInsets(6), name: "filesPanel", [header, nameBar, tree, emptyState, noScenesRow])

        newSceneButton.action = { [unowned self] in startNaming(.scene) }
        newScriptButton.action = { [unowned self] in startNaming(.script) }
        emptyNewScene.action = { [unowned self] in startNaming(.scene) }
        noScenesNew.action = { [unowned self] in startNaming(.scene) }
        emptyNewScript.action = { [unowned self] in startNaming(.script) }
        refreshButton.action = { [unowned self] in refresh(force: true) }
        cancelButton.action = { [unowned self] in stopNaming() }
        createButton.action = { [unowned self] in create() }
        nameField.onSubmit = { [unowned self] _ in create() }
        tree.onSelect = { [unowned self] node in
            guard !isSyncingSelection, let file = node?.userData as? ProjectFile else { return }
            open(file)
        }
        refresh(force: true)
    }

    /// Rescans the files every couple of seconds (or now, with `force`) and rebuilds the tree
    /// when they changed; selects the open scene or script.
    public func sync() {
        refresh(force: false)
        selectOpenFile()
        syncEmptyState()
    }

    /// The header's buttons need a project; the tree gives way to the empty state when it
    /// would show nothing.
    private func syncEmptyState() {
        let hasProject = session.project != nil
        for button in headerButtons where button.isEnabled != hasProject { button.isEnabled = hasProject }
        let empty = !hasProject || files.isEmpty
        if emptyState.isHidden == empty { emptyState.isHidden = !empty }
        if tree.isHidden != empty { tree.isHidden = empty }
        let message = hasProject ? "No scenes or scripts yet" : "Open or create a project to see its scenes and scripts"
        emptyState.message = message
        for (button, shown) in [(emptyOpen, !hasProject), (emptyNewProject, !hasProject), (emptyNewScene, hasProject), (emptyNewScript, hasProject)]
            where button.isHidden == shown { button.isHidden = !shown }
        let noScenes = hasProject && !files.isEmpty && !files.contains { $0.kind == .scene }
        if noScenesRow.isHidden == noScenes { noScenesRow.isHidden = !noScenes }
    }

    public func refresh(force: Bool) {
        // Another project (or none): rescan now rather than up to two seconds later.
        let base = session.filesBase.path
        let force = force || base != shownBase
        shownBase = base
        guard force || Date().timeIntervalSince(lastScan) > 2 else { return }
        lastScan = Date()
        let found = session.projectFiles().filter { !$0.isGenerated }
        guard force || found != files else { return }
        files = found
        rebuild()
        shownSelection = nil
        selectOpenFile()
        syncEmptyState()
    }

    /// Opens `file` as a click on its row does.
    public func open(_ file: ProjectFile) {
        if let onOpen { onOpen(file) } else { session.run(FilesOpenCommand.self, .init(path: file.absolutePath)) }
    }

    /// The row showing `path` (a `ProjectFile.path`, or a folder's).
    public func node(for path: String) -> TreeNode? { nodes[path] }

    static let modes: [SceneMode] = [.threeD, .twoD, .isometric2D, .isometric]

    /// Shows the name bar for a new scene or script.
    public func startNaming(_ kind: NewKind) {
        naming = kind
        nameField.placeholder = kind == .scene ? "Level 2" : "CameraController"
        let command = kind == .scene ? FilesNewSceneCommand.id : ScriptNewCommand.id
        nameField.command = command.rawValue
        createButton.command = command.rawValue
        createButton.title = kind == .scene ? "Create Scene" : "Create Script"
        nameField.text = ""
        modePicker.isHidden = kind != .scene
        modePicker.select(Self.modes.firstIndex(of: session.world.sceneMode) ?? 0)
        nameBar.isHidden = false
        nameField.context?.focus(nameField)
    }

    private func stopNaming() {
        naming = nil
        nameBar.isHidden = true
    }

    /// Makes the file the name bar names.
    public func create(named text: String? = nil) {
        let name = (text ?? nameField.text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let kind = naming, !name.isEmpty else { return }
        stopNaming()
        switch kind {
        case .scene:
            let mode = Self.modes[modePicker.selectedIndex ?? 0]
            if let onNewScene {
                onNewScene(name, mode)
            } else {
                session.run(FilesNewSceneCommand.self, .init(name: name, template: mode.newSceneTemplate))
            }
        case .script:
            session.run(ScriptNewCommand.self, .init(name: name))
        }
        refresh(force: true)
    }

    private func rebuild() {
        // Keep what the user collapsed.
        for (path, node) in nodes where node.userData == nil {
            if node.isExpanded { collapsed.remove(path) } else { collapsed.insert(path) }
        }
        nodes = [:]
        var roots: [TreeNode] = []
        func folder(_ path: String) -> TreeNode? {
            guard !path.isEmpty else { return nil }
            if let node = nodes[path] { return node }
            let parentPath = (path as NSString).deletingLastPathComponent
            let node = TreeNode((path as NSString).lastPathComponent, isExpanded: !collapsed.contains(path))
            node.icon = EditorIcons.named("folder")
            nodes[path] = node
            if let parent = folder(parentPath) { parent.addChild(node) } else { roots.append(node) }
            return node
        }
        for file in files {
            let node = TreeNode((file.path as NSString).lastPathComponent, userData: file)
            node.icon = EditorIcons.named(file.kind == .scene ? "clapperboard" : "file-code")
            nodes[file.path] = node
            if let parent = folder((file.path as NSString).deletingLastPathComponent) { parent.addChild(node) } else { roots.append(node) }
        }
        tree.roots = roots
    }

    /// Selects the row of the script being edited when the Scripts editor is in front, else the open scene.
    private func selectOpenFile() {
        let app = session.uiApp
        let scriptsInFront = app.map { EditorLayout.activePanel(in: $0.dock.layout, groupOf: EditorLayout.scripts) == EditorLayout.scripts } ?? false
        let openPath = (scriptsInFront ? app?.scriptEditor.currentScriptURL?.standardizedFileURL.path : nil)
            ?? session.document.url?.standardizedFileURL.path
        guard openPath != shownSelection else { return }
        shownSelection = openPath
        let node = files.first { $0.absolutePath == openPath }.flatMap { nodes[$0.path] }
        guard tree.selectedNode !== node else { return }
        isSyncingSelection = true
        tree.select(node)
        isSyncingSelection = false
    }
}
