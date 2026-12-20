import EditorCore
import Engine
import Foundation

// The Behavior Tree tab: one `.behavior` file, tabbed with the Scene view, with a sidebar form.
//
// - The left side is a node-graph canvas (`BehaviorTreeCanvas`): the tree drawn top-down from
//   the root, children left to right in run order. Click a node to select it; drag it onto a
//   composite or decorator to reparent it (with its subtree), or onto the left / right part
//   of a node to put it before / after that node. Nodes not connected to the root are laid
//   out to the right. While playing, boxes are tinted with what each node returned on the
//   last tick of the debugged entity (running yellow, success green, failure red), so the
//   running path shows live; the debugged entity is the selected one if it runs this tree,
//   else the first that does (the toolbar's picker changes it).
// - The sidebar edits the selected node (id, label, type, the type's parameters), adds a child
//   of any type, moves it among its siblings, makes it the root or deletes it; below are the
//   blackboard (starting values), the tree's speed / turn speed / tick rate, the presets and
//   the problems `BehaviorTree.validate` finds.
//
// The file is the truth: every change is written as one undo step of the editor (Ctrl+Z), the
// tree reimports (NPCs running it while playing switch to it) and the view is rebuilt. Edits
// made by widget callbacks are applied on the next `update` so no widget is torn down while
// it handles an event.

@MainActor
public final class BehaviorTreeWorkspace {
    public let session: EditorSession
    /// The panel's content.
    public let view: VStack
    /// The tree being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    /// What the tab shows while no behavior tree is open.
    private lazy var emptyState = BuilderEmptyState(
        session: session, panelID: EditorLayout.behaviorTree, thing: "behavior tree", fileExtension: "behavior", newTitle: "New Behavior Tree",
        newCommand: BehaviorNewCommand.id, name: "behavior", hasDocument: { [unowned self] in asset != nil })
    public private(set) var tree = BehaviorTree()
    /// The selected node's id.
    public private(set) var selectedNode: String?
    /// The entity whose live state is shown while playing.
    public private(set) var debugEntity: Entity?
    /// What the debugged entity's nodes returned on its last tick, as shown.
    public private(set) var shownStatuses: [String: BehaviorStatus] = [:]

    private let title = Label("Behavior Tree", role: .heading, name: "behaviorTitle")
    private let debugLabel = Label("", role: .caption, name: "behaviorDebugLabel")
    private let debugPicker = Dropdown(options: ["(none)"], name: "behaviorDebugEntity")
    /// The node graph.
    public let canvas = BehaviorTreeCanvas()
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "behaviorSidebar")
    private let liveHost = VStack(spacing: 2, name: "behaviorLive")
    private var framedAsset: AssetID?
    private var shownRevision = -1
    private var dirty = true
    private var pending: (tree: BehaviorTree, label: String, select: String?)?
    private var addKind = BehaviorNodeKind.sequence
    private var presetChoice = BehaviorPreset.guardian
    private var newKey = ""
    private var debugCandidates: [Entity] = []
    private var pinnedDebug: Entity?
    private var shownLive: [String] = []

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 0, name: "behaviorWorkspace")
        layOutChrome()
        showEmpty()
    }

    // MARK: Opening

    /// Shows `id` (a `.behavior` file); false if it isn't one.
    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isBehaviorFile(id), let tree = session.assets?.behaviorTreeContents(of: id) else { return false }
        if asset != id {
            asset = id
            selectedNode = tree.rootID
            pinnedDebug = nil
            shownStatuses = [:]
        }
        self.tree = tree
        shownRevision = session.assets?.revision(of: id) ?? 0
        title.text = session.assets?.record(id)?.fileName ?? "Behavior Tree"
        dirty = true
        emptyState.sync()
        return true
    }

    /// Closes the file (the panel shows how to open one).
    public func close() {
        asset = nil
        pending = nil
        debugEntity = nil
        showEmpty()
    }

    // MARK: Chrome

    private func layOutChrome() {
        debugLabel.style.grow = 1
        debugLabel.style.shrink = 1
        debugPicker.tooltip = "The playing entity whose running path is highlighted"
        debugPicker.onChange = { [unowned self] k in
            pinnedDebug = debugCandidates.indices.contains(k - 1) ? debugCandidates[k - 1] : nil
        }
        let closeButton = Button("Close", name: "behaviorClose") { [unowned self] in self.close() }
        let zoomOut = Button("−", name: "behaviorZoomOut") { [unowned self] in canvas.zoom /= 1.25 }
        zoomOut.tooltip = "Zoom out"
        let zoomIn = Button("+", name: "behaviorZoomIn") { [unowned self] in canvas.zoom *= 1.25 }
        zoomIn.tooltip = "Zoom in"
        let fit = Button("Fit", name: "behaviorFit") { [unowned self] in canvas.frameAll() }
        fit.tooltip = "Show the whole tree"
        let bar = BuilderToolbar(panelID: EditorLayout.behaviorTree, title: title, name: "behaviorToolbar")
        bar.controls.addChildren([debugLabel, debugPicker, zoomOut, zoomIn, fit])
        bar.closeButton = closeButton
        canvas.style.grow = 1
        canvas.style.shrink = 1
        canvas.onSelect = { [unowned self] id in select(id) }
        canvas.onDrop = { [unowned self] id, target in moveNode(id, to: target) }
        let side = ScrollView(sidebar, name: "behaviorSidebarScroll")
        side.style.width = 330
        let body = HStack(spacing: 0, alignment: .stretch, name: "behaviorBody", [canvas, Separator(.vertical), side])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
        emptyState.install(in: body, toolbar: bar)
    }

    private func showEmpty() {
        title.text = "Behavior Tree"
        canvas.tree = BehaviorTree()
        canvas.statuses = [:]
        framedAsset = nil
        sidebar.removeAllChildren()
        debugLabel.text = ""
        sidebar.addChild(BuilderEmptyState.sidebarNote("behavior tree"))
        emptyState.sync()
    }

    // MARK: Per frame

    /// Call every frame: applies the pending edit, follows the file (undo, MCP, other panels),
    /// rebuilds what changed and, while playing, tints the nodes with the debugged entity's state.
    public func update() {
        guard let asset, let assets = session.assets else { return }
        if let pending {
            self.pending = nil
            commit(pending.tree, label: pending.label, select: pending.select)
        }
        let revision = assets.revision(of: asset)
        if revision != shownRevision, let fresh = assets.behaviorTreeContents(of: asset) {
            shownRevision = revision
            if fresh != tree { tree = fresh }
            dirty = true
        }
        if dirty {
            dirty = false
            rebuild()
        }
        updateDebug()
    }

    /// Whether an edit is waiting for `update`.
    public var hasPendingEdit: Bool { pending != nil }

    // MARK: Live debugging

    /// The playing entities whose runner uses this tree.
    func runningEntities() -> [Entity] {
        guard let asset, let assets = session.assets, session.isPlaying else { return [] }
        var found: [Entity] = []
        session.world.query(BehaviorTreeRunner.self) { entity, runner in
            if assets.behaviorTreeID(for: runner.tree) == asset { found.append(entity) }
        }
        return found
    }

    private func updateDebug() {
        let world = session.world
        let candidates = runningEntities()
        if candidates != debugCandidates {
            debugCandidates = candidates
            debugPicker.options = ["(auto)"] + candidates.map { world.get(Name.self, for: $0)?.value ?? "Entity \($0.index)" }
            debugPicker.select(pinnedDebug.flatMap { candidates.firstIndex(of: $0) }.map { $0 + 1 } ?? 0)
        }
        debugPicker.isHidden = candidates.isEmpty
        var entity: Entity?
        if let pinnedDebug, candidates.contains(pinnedDebug) { entity = pinnedDebug }
        else if let selected = session.selection.primaryEntity(in: world), candidates.contains(selected) { entity = selected }
        else { entity = candidates.first }
        debugEntity = entity
        let state = entity.flatMap { world.get(BehaviorTreeState.self, for: $0) }
        let statuses = state?.statusByID ?? [:]
        if !session.isPlaying {
            debugLabel.text = "Press Play to see the running path"
        } else if let entity {
            let name = world.get(Name.self, for: entity)?.value ?? "entity \(entity.index)"
            debugLabel.text = "Debugging \(name): \(state?.rootStatus?.rawValue ?? "not ticked yet")"
        } else {
            debugLabel.text = "Playing: no entity runs this tree (behavior.assign)"
        }
        if statuses != shownStatuses {
            shownStatuses = statuses
            canvas.statuses = statuses
        }
        let live = state.map { s in s.blackboard.keys.sorted().map { "\($0) = \(s.blackboard[$0]!)" } + s.problems.map { "Problem: \($0)" } } ?? []
        if live != shownLive {
            shownLive = live
            liveHost.removeAllChildren()
            for line in live { liveHost.addChild(note(line)) }
        }
    }

    // MARK: Edits

    private func apply(_ edited: BehaviorTree, label: String, select: String? = nil) {
        pending = (edited, label, select)
    }

    private func commit(_ edited: BehaviorTree, label: String, select: String?) {
        guard let asset, session.applyBehavior(edited, to: asset, label: label) != nil else { return }
        tree = session.assets?.behaviorTreeContents(of: asset) ?? edited
        shownRevision = session.assets?.revision(of: asset) ?? shownRevision
        if let select { selectedNode = select }
        if let selectedNode, tree.node(selectedNode) == nil { self.selectedNode = tree.rootID }
        dirty = true
    }

    /// Selects a node (nil: none).
    public func select(_ id: String?) {
        guard id != selectedNode else { return }
        selectedNode = id
        dirty = true
    }

    /// Adds a node of `kind` under the selected node (or its parent when the selection is a
    /// leaf; as the root when the tree is empty) and selects it.
    public func addNode(_ kind: BehaviorNodeKind) {
        var edited = tree
        var parent = selectedNode
        if let p = parent, edited.node(p)?.kind?.isLeaf != false { parent = edited.parent(of: p) }
        if parent == nil, let root = edited.rootID, edited.node(root)?.kind?.isLeaf == false { parent = root }
        let id = edited.addNode(kind, under: parent)
        apply(edited, label: "Add \(kind.rawValue)", select: id)
    }

    /// Deletes the selected node and the nodes under it.
    public func deleteSelected() {
        guard let id = selectedNode else { return }
        var edited = tree
        let parent = edited.parent(of: id)
        edited.removeSubtree(id)
        apply(edited, label: "Delete Node", select: parent ?? edited.rootID)
    }

    public func moveSelected(by offset: Int) {
        guard let id = selectedNode else { return }
        var edited = tree
        edited.moveNode(id, by: offset)
        apply(edited, label: offset < 0 ? "Move Node Up" : "Move Node Down")
    }

    /// Moves `id` (with the nodes under it) to `target`: under a composite or decorator, or
    /// beside a node among its siblings. What dragging a node on the canvas does.
    public func moveNode(_ id: String, to target: BehaviorDropTarget) {
        var edited = tree
        let parent: String
        var index: Int?
        switch target {
        case .child(let p): parent = p
        case .before(let sibling), .after(let sibling):
            guard let p = edited.parent(of: sibling), let k = edited.node(p)?.children.firstIndex(of: sibling) else { return }
            parent = p
            if case .after = target { index = k + 1 } else { index = k }
        }
        do { try edited.connect(id, to: parent, at: index) } catch {
            session.log.warning("Behavior tree: \(error)")
            return
        }
        guard edited != tree else { return }
        apply(edited, label: tree.parent(of: id) == parent ? "Reorder Node" : "Move Node", select: id)
    }

    public func makeSelectedRoot() {
        guard let id = selectedNode else { return }
        var edited = tree
        for i in edited.nodes.indices { edited.nodes[i].children.removeAll { $0 == id } }
        edited.root = id
        apply(edited, label: "Make Root")
    }

    /// Sets a parameter of the selected node from text (empty resets it to the default).
    public func setParam(_ name: String, text: String) {
        guard let id = selectedNode, let i = tree.index(of: id) else { return }
        var edited = tree
        edited.nodes[i].params[name] = Self.paramValue(text, spec: edited.nodes[i].kind?.param(name))
        apply(edited, label: "Set \(name)")
    }

    /// What typing `text` into a parameter's field stores (nil: back to the default).
    static func paramValue(_ text: String, spec: BehaviorParamSpec?) -> JSONValue? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        switch spec?.type {
        case .key?, .choice?: return .string(trimmed)
        case .text? where spec?.name != "value": return .string(text)
        default: return BehaviorJSON.parse(trimmed)
        }
    }

    func setParamValue(_ name: String, _ value: JSONValue?) {
        guard let id = selectedNode, let i = tree.index(of: id) else { return }
        var edited = tree
        edited.nodes[i].params[name] = value
        apply(edited, label: "Set \(name)")
    }

    public func renameSelected(to new: String) {
        let new = new.trimmingCharacters(in: .whitespaces)
        guard let id = selectedNode, new != id else { return }
        var edited = tree
        do { try edited.renameNode(id, to: new) } catch {
            session.log.warning("Behavior tree: \(error)")
            dirty = true
            return
        }
        apply(edited, label: "Rename Node", select: new)
    }

    func setLabel(_ text: String) {
        guard let id = selectedNode, let i = tree.index(of: id), tree.nodes[i].name != text else { return }
        var edited = tree
        edited.nodes[i].name = text
        apply(edited, label: "Set Label")
    }

    public func setType(_ kind: BehaviorNodeKind) {
        guard let id = selectedNode, let i = tree.index(of: id) else { return }
        var edited = tree
        edited.nodes[i].type = kind.rawValue
        let known = Set(kind.params.map(\.name))
        if kind != .custom { edited.nodes[i].params = edited.nodes[i].params.filter { known.contains($0.key) } }
        if kind.isLeaf { edited.nodes[i].children = [] }
        apply(edited, label: "Change Node Type")
    }

    public func applyPreset(_ preset: BehaviorPreset) {
        let edited = BehaviorTree.preset(preset)
        apply(edited, label: "Apply \(preset.rawValue) Preset", select: edited.rootID)
    }

    /// Sets (empty text removes) a blackboard value.
    public func setBlackboard(_ key: String, text: String) {
        let key = key.trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return }
        var edited = tree
        let value = BehaviorJSON.parse(text)
        edited.blackboard[key] = value == .null ? nil : value
        apply(edited, label: "Set Blackboard \(key)")
    }

    func removeBlackboard(_ key: String) {
        var edited = tree
        edited.blackboard[key] = nil
        apply(edited, label: "Remove Blackboard \(key)")
    }

    func setSetting(_ path: WritableKeyPath<BehaviorTree, Double>, _ text: String, label: String) {
        guard let value = Double(text.trimmingCharacters(in: .whitespaces)), tree[keyPath: path] != value else { dirty = true; return }
        var edited = tree
        edited[keyPath: path] = value
        apply(edited, label: label)
    }

    // MARK: Layout

    private func rebuild() {
        sidebar.removeAllChildren()
        canvas.tree = tree
        canvas.selected = selectedNode
        canvas.statuses = shownStatuses
        canvas.problemNodes = Set(tree.validate().compactMap(\.node))
        if framedAsset != asset {
            framedAsset = asset
            canvas.pan = Vec2(-30, -30)
            canvas.zoom = 1
            if let b = canvas.layout.bounds { canvas.pan = Vec2(b.x - 30, b.y - 30) }
            if canvas.frame.width > 0 { canvas.frameStart() } else { canvas.framesAtNextLayout = true }
        }
        layOutSidebar()
    }

    private func layOutSidebar() {
        let issues = tree.validate(customLeaves: BehaviorTreeLeaves.names.isEmpty ? nil : Set(BehaviorTreeLeaves.names))
        if let id = selectedNode, let node = tree.node(id) { addNodeForm(node) } else {
            sidebar.addChild(Label("Node", role: .secondary))
            sidebar.addChild(note("Select a node in the tree. Drag a node onto a composite to reparent it, or onto the left / right of a node to reorder."))
        }
        sidebar.addChild(Separator())
        addAddSection()
        sidebar.addChild(Separator())
        addBlackboardSection()
        sidebar.addChild(Separator())
        addSettingsSection()
        sidebar.addChild(Separator())
        sidebar.addChild(Label("Live (while playing)", role: .secondary))
        sidebar.addChild(note("Nodes are tinted with the last tick: running yellow, success green, failure red."))
        shownLive = []
        liveHost.removeAllChildren()
        sidebar.addChild(liveHost)
        sidebar.addChild(Separator())
        sidebar.addChild(Label(issues.isEmpty ? "No problems" : "Problems (\(issues.count))", role: .secondary))
        for issue in issues.prefix(30) { sidebar.addChild(note(issue.description)) }
    }

    private func field(_ label: String, _ text: String, placeholder: String = "", name: String, tooltip: String? = nil,
                       _ set: @escaping (String) -> Void) {
        let editor = TextField(text: text, placeholder: placeholder, name: "behaviorField.\(name)")
        editor.style.grow = 1
        editor.tooltip = tooltip
        let commitText: (String) -> Void = { new in if new != text { set(new) } }
        editor.onEndEditing = commitText
        editor.onSubmit = commitText
        let caption = Label(label, role: .caption)
        caption.style.width = 96
        caption.tooltip = tooltip
        sidebar.addChild(HStack(spacing: 6, [caption, editor]))
    }

    private func addNodeForm(_ node: BehaviorNode) {
        let kind = node.kind
        sidebar.addChild(Label("Node \(node.id)", role: .secondary))
        if let kind { sidebar.addChild(note(kind.doc)) }
        field("Id", node.id, name: "id") { [unowned self] text in renameSelected(to: text) }
        field("Label", node.name, placeholder: "(none)", name: "label") { [unowned self] text in setLabel(text) }
        let kinds = BehaviorNodeKind.allCases
        let type = Dropdown(options: kinds.map { "\($0.rawValue) (\($0.category.rawValue))" }, selectedIndex: kind.flatMap { kinds.firstIndex(of: $0) } ?? 0,
                            name: "behaviorField.type")
        type.onChange = { [unowned self] k in setType(kinds[k]) }
        let typeCaption = Label("Type", role: .caption)
        typeCaption.style.width = 96
        sidebar.addChild(HStack(spacing: 6, [typeCaption, type, Spacer()]))
        for spec in kind?.params ?? [] { addParamField(spec, node) }
        if kind == .custom {
            let extra = node.params.keys.filter { $0 != "leaf" }.sorted()
            for key in extra {
                field(key, BehaviorJSON.text(node.params[key] ?? .null), name: "param.\(key)") { [unowned self] text in setParam(key, text: text) }
            }
            if !BehaviorTreeLeaves.names.isEmpty { sidebar.addChild(note("Registered leaves: " + BehaviorTreeLeaves.names.joined(separator: ", "))) }
        }
        let up = Button("Up", name: "behaviorMoveUp") { [unowned self] in moveSelected(by: -1) }
        let down = Button("Down", name: "behaviorMoveDown") { [unowned self] in moveSelected(by: 1) }
        let root = Button("Make Root", name: "behaviorMakeRoot") { [unowned self] in makeSelectedRoot() }
        root.isEnabled = tree.rootID != node.id
        root.tooltip = "Run the tree from this node (it leaves its parent)"
        let delete = Button("Delete", name: "behaviorDelete") { [unowned self] in deleteSelected() }
        delete.tooltip = "Delete this node and the nodes under it"
        for button in [up, down, root, delete] { button.command = BehaviorEditCommand.id.rawValue }
        sidebar.addChild(HStack(spacing: 6, [up, down, root, delete, Spacer()]))
    }

    private func addParamField(_ spec: BehaviorParamSpec, _ node: BehaviorNode) {
        let name = spec.name
        switch spec.type {
        case .bool:
            let box = Checkbox(name, isOn: node.bool(name), name: "behaviorField.param.\(name)")
            box.tooltip = spec.doc
            box.onChange = { [unowned self] on in setParamValue(name, .bool(on)) }
            sidebar.addChild(box)
        case .choice:
            let current = node.string(name)
            let picker = Dropdown(options: spec.options, selectedIndex: spec.options.firstIndex(of: current) ?? 0, name: "behaviorField.param.\(name)")
            picker.tooltip = spec.doc
            let options = spec.options
            picker.onChange = { [unowned self] k in setParamValue(name, .string(options[k])) }
            let caption = Label(name, role: .caption)
            caption.style.width = 96
            sidebar.addChild(HStack(spacing: 6, [caption, picker, Spacer()]))
        default:
            let stored = node.params[name].map(BehaviorJSON.text) ?? ""
            field(name, stored, placeholder: BehaviorJSON.text(spec.defaultValue), name: "param.\(name)", tooltip: spec.doc) { [unowned self] text in
                setParam(name, text: text)
            }
        }
    }

    private func addAddSection() {
        sidebar.addChild(Label("Add node", role: .secondary))
        let kinds = BehaviorNodeKind.allCases
        let picker = Dropdown(options: kinds.map { "\($0.rawValue) (\($0.category.rawValue))" }, selectedIndex: kinds.firstIndex(of: addKind) ?? 0,
                              name: "behaviorAddKind")
        picker.onChange = { [unowned self] k in addKind = kinds[k] }
        let add = Button("Add", role: .primary, name: "behaviorAddNode") { [unowned self] in addNode(addKind) }
        add.command = BehaviorEditCommand.id.rawValue
        add.tooltip = "Add under the selected node (beside it when it is a leaf)"
        sidebar.addChild(HStack(spacing: 6, [picker, add, Spacer()]))
        let presets = BehaviorPreset.allCases
        let presetPicker = Dropdown(options: presets.map(\.rawValue), selectedIndex: presets.firstIndex(of: presetChoice) ?? 0, name: "behaviorPreset")
        presetPicker.onChange = { [unowned self] k in presetChoice = presets[k] }
        let applyPreset = Button("Use Preset", name: "behaviorApplyPreset") { [unowned self] in self.applyPreset(presetChoice) }
        applyPreset.command = BehaviorEditCommand.id.rawValue
        applyPreset.tooltip = "Replace the whole tree with the preset (undoable)"
        sidebar.addChild(HStack(spacing: 6, [presetPicker, applyPreset, Spacer()]))
    }

    private func addBlackboardSection() {
        sidebar.addChild(Label("Blackboard", role: .secondary))
        if tree.blackboard.isEmpty { sidebar.addChild(note("No starting values. Leaves read and write keys like health, target or home.")) }
        for key in tree.blackboard.keys.sorted() {
            let value = TextField(text: BehaviorJSON.text(tree.blackboard[key]!), name: "behaviorBlackboard.\(key)")
            value.style.grow = 1
            let shown = value.text
            let commitText: (String) -> Void = { [unowned self] text in if text != shown { setBlackboard(key, text: text) } }
            value.onEndEditing = commitText
            value.onSubmit = commitText
            let caption = Label(key, role: .caption)
            caption.style.width = 96
            let remove = Button("×", name: "behaviorBlackboardRemove.\(key)") { [unowned self] in removeBlackboard(key) }
            remove.tooltip = "Remove \(key)"
            sidebar.addChild(HStack(spacing: 6, [caption, value, remove]))
        }
        let key = TextField(text: newKey, placeholder: "new key", name: "behaviorBlackboardNewKey")
        key.style.grow = 1
        key.onChange = { [unowned self] text in newKey = text }
        let add = Button("Add Key", name: "behaviorBlackboardAdd") { [unowned self] in
            guard !newKey.isEmpty else { return }
            setBlackboard(newKey, text: "0")
            newKey = ""
        }
        add.command = BehaviorEditCommand.id.rawValue
        sidebar.addChild(HStack(spacing: 6, [key, add]))
    }

    private func addSettingsSection() {
        sidebar.addChild(Label("Movement and timing", role: .secondary))
        field("Speed", BehaviorJSON.text(.double(tree.speed)), name: "speed", tooltip: "Default walking speed, m/s") { [unowned self] text in
            setSetting(\.speed, text, label: "Set Speed")
        }
        field("Turn speed", BehaviorJSON.text(.double(tree.turnSpeed)), name: "turnSpeed", tooltip: "Radians per second (0: doesn't turn)") { [unowned self] text in
            setSetting(\.turnSpeed, text, label: "Set Turn Speed")
        }
        field("Tick rate", BehaviorJSON.text(.double(tree.tickRate)), name: "tickRate", tooltip: "Ticks per second (0: every frame)") { [unowned self] text in
            setSetting(\.tickRate, text, label: "Set Tick Rate")
        }
    }

    private func note(_ text: String) -> Label {
        let label = Label(text, role: .caption, name: "behaviorNote")
        label.wraps = true
        return label
    }
}
