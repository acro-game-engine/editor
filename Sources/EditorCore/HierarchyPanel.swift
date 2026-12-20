import Engine

/// The hierarchy panel: a `TreeView` mirroring the world's entity tree (roots in `world.roots`
/// order, children in sibling order, titled by `Name` or "Entity <id>"), bound to the
/// `EditorSelection` in both directions (`selection.set`). Double-clicking a row frames that
/// entity in the Scene view (`view.frameSelection`); rename in place (F2) runs `entity.rename`; drag and drop runs `entity.reparent`, which keeps world transforms; the
/// buttons run `entity.create`, `entity.duplicate` and `entity.delete`, enabled by their availability.
/// With a project open and an entity selected, the Create menu also has the prefab actions for
/// the primary selection: Create Prefab (`prefab.create`), and for an entity of a prefab instance
/// Select Prefab Asset (`asset.select`), Apply All, Revert All and Unpack (`prefab.apply`,
/// `prefab.revert`, `prefab.unpack`). A right-click opens the editor's object menu on a row
/// (selecting it) or the Create items below the rows (EditorContextMenus.swift). An empty scene
/// shows "This scene is empty" over the tree with Add Camera, Add Cube and More… (the Create menu).
///
/// Sync: `sync()` (every frame) compares the world's structure (ids, parents, order, names)
/// with what the tree shows and rebuilds the nodes only when it differs, e.g. after undo, redo,
/// load or play mode. Nodes are kept per `EntityID`, so expansion state survives rebuilds and
/// even delete + undo. It waits while a row is being dragged or renamed.
@MainActor
public final class HierarchyPanel {
    public let session: EditorSession
    public let tree: TreeView
    public let view: VStack
    /// Where Create puts new entities (the host points it at the viewport camera's pivot).
    public var spawnPosition: () -> Vec3 = { .zero }
    /// What the Delete button does; the editor asks for confirmation first. Defaults to deleting.
    public var onDelete: (() -> Void)?

    private var nodes: [EntityID: TreeNode] = [:]
    private var shownStructure: [Row] = []
    /// Set while the panel pushes the model's selection into the tree (or rebuilds it), so the
    /// tree's callbacks don't echo it back.
    private var applyingSelection = false
    private var createButton: Button!
    private var duplicateButton: Button!
    private var deleteButton: Button!
    /// Over the tree while the scene has no entities: "This scene is empty" with Add Camera, Add
    /// Cube and the rest of the Create menu.
    let emptyState: EmptyStateView

    struct Row: Equatable {
        var id: EntityID
        var depth: Int
        var title: String
        /// The icon of the entity's main component (`EditorIcons.entityIcon`).
        var icon: VectorIcon? = nil
        /// A prefab instance's root: its icon takes the accent color.
        var isPrefab = false
    }

    public init(session: EditorSession) {
        self.session = session
        tree = TreeView(roots: [], name: "hierarchyTree")
        view = VStack(spacing: 6, padding: EdgeInsets(6), name: "hierarchyPanel")
        tree.allowsMultipleSelection = true
        tree.allowsRename = true
        tree.allowsDragAndDrop = true
        tree.background = .clear
        tree.style.grow = 1
        tree.style.shrink = 1
        emptyState = EmptyStateView(icon: "list-tree", message: "This scene is empty", name: "hierarchyEmpty")

        createButton = Button("Create", name: "create") { [unowned self] in showCreateMenu() }
        duplicateButton = Button("Duplicate", name: "duplicate") { [unowned session] in session.run(EntityDuplicateCommand.self, .init()) }
        deleteButton = Button("Delete", name: "delete")
        let shortcuts = EditorShortcuts()
        createButton.tooltip = "Create a new entity at the viewport camera's pivot, or a prefab from the selection"
        duplicateButton.tooltip = shortcuts.tooltip("Duplicate the selection", for: .duplicate)
        deleteButton.tooltip = shortcuts.tooltip("Delete the selection", for: .delete)
        createButton.command = EntityCreateCommand.id.rawValue
        duplicateButton.command = EntityDuplicateCommand.id.rawValue
        deleteButton.command = EntityDeleteCommand.id.rawValue
        // Rows select (double click: frame it, view.frameSelection; rename: F2, entity.rename; drag: entity.reparent);
        // the triangles only show or hide children.
        tree.itemCommands = ["row": SelectionSetCommand.id.rawValue, "toggle": SceneHierarchyCommand.id.rawValue]
        tree.command = EntityRenameCommand.id.rawValue  // its rename field
        // Icon-only: the titles stay their labels, the tooltips say what they do.
        for (button, icon) in [(createButton!, "plus"), (duplicateButton!, "copy"), (deleteButton!, "trash-2")] {
            button.icon = EditorIcons.named(icon)
            button.showsTitle = false
        }
        let buttons = HStack(spacing: 6, [createButton, duplicateButton, deleteButton])
        buttons.wraps = true  // a narrow panel puts them on two rows instead of cutting Delete off
        deleteButton.action = { [unowned self] in
            if let onDelete { onDelete() } else { session.run(EntityDeleteCommand.self, .init()) }
        }
        // The empty state lies over the tree, which still takes drops and right-clicks around it.
        let addCamera = EmptyStateView.button("Add Camera", icon: "video", role: .primary, command: EntityCreateCommand.id,
                                              name: "hierarchyAddCamera") { [unowned self] in create(.camera) }
        addCamera.tooltip = "Create a camera looking at the Scene view's pivot (the Game view shows what it sees)"
        let addCube = EmptyStateView.button("Add Cube", icon: "box", command: EntityCreateCommand.id, name: "hierarchyAddCube") { [unowned self] in
            create(.cube)
        }
        addCube.tooltip = "Create a cube at the Scene view's pivot"
        let more = EmptyStateView.button("More…", command: EntityCreateCommand.id, name: "hierarchyAddMore") { [unowned self] in
            showCreateMenu()
        }
        more.tooltip = "The Create menu: other shapes, an empty entity"
        emptyState.buttons.addChildren([addCamera, addCube, more])
        emptyState.buttons.isHidden = false
        emptyState.style.position = .absolute(.fill())
        emptyState.isHidden = true
        let treeArea = Widget(name: "hierarchyTreeArea")
        treeArea.style.grow = 1
        treeArea.style.shrink = 1
        treeArea.addChildren([tree, emptyState])
        view.addChildren([buttons, treeArea])

        tree.onSelectionChange = { [unowned self] _ in pushSelectionFromTree() }
        tree.onDoubleClick = { [unowned self] node in
            guard let id = node.userData as? EntityID else { return }
            pushSelectionFromTree()
            session.run(ViewFrameSelectionCommand.self, .init(entities: [id]))
        }
        tree.onSelect = { [unowned self] _ in pushSelectionFromTree() }
        tree.onRename = { [unowned session] node, title in
            guard let id = node.userData as? EntityID else { return false }
            session.run(EntityRenameCommand.self, .init(entity: id, name: title))
            return true
        }
        tree.onMove = { [unowned session] nodes, parent, index in
            let ids = nodes.compactMap { $0.userData as? EntityID }
            guard ids.count == nodes.count else { return false }
            return session.run(EntityReparentCommand.self, .init(entities: ids, parent: parent?.userData as? EntityID, index: index)) != nil
        }
        session.selection.observe { [unowned self] _ in applySelectionToTree() }
        sync(force: true)
    }

    /// The node showing `id`, if it is in the tree.
    public func node(for id: EntityID) -> TreeNode? {
        guard let node = nodes[id], isInTree(node) else { return nil }
        return node
    }

    /// Rebuilds the tree if the world's hierarchy or names changed (or always, with `force`).
    public func sync(force: Bool = false) {
        for (button, command) in [(duplicateButton!, EntityDuplicateCommand.id), (deleteButton!, EntityDeleteCommand.id)] {
            let enabled = session.commands.isAvailable(command)
            if button.isEnabled != enabled { button.isEnabled = enabled }
        }

        guard force || (!tree.isDragging && tree.renamingNode == nil) else { return }
        let world = session.world
        let structure = Self.structure(of: world, name: session.displayName(of:), icon: {
            (EditorIcons.entityKind($0, in: world).kind, EditorIcons.entityIcon($0, in: world))
        })
        guard force || structure != shownStructure else { return }
        shownStructure = structure
        rebuild(structure)
        if emptyState.isHidden != !structure.isEmpty { emptyState.isHidden = !structure.isEmpty }
    }

    /// Creates `template` at the spawn position (the empty state's buttons, the Create menu).
    private func create(_ template: EntityTemplate) {
        session.run(EntityCreateCommand.self, .init(template: template, position: spawnPosition()))
    }

    /// The world's tree as depth-first rows.
    static func structure(of world: World, name: (Entity) -> String,
                          icon: ((Entity) -> (kind: EditorIcons.EntityKind, icon: VectorIcon))? = nil) -> [Row] {
        var rows: [Row] = []
        func visit(_ entity: Entity, _ depth: Int) {
            guard let id = world.ensureID(of: entity) else { return }
            let main = icon?(entity)
            rows.append(Row(id: id, depth: depth, title: name(entity), icon: main?.icon, isPrefab: main?.kind == .prefab))
            for child in world.children(of: entity) { visit(child, depth + 1) }
        }
        for root in world.roots { visit(root, 0) }
        return rows
    }

    private func rebuild(_ rows: [Row]) {
        applyingSelection = true
        defer { applyingSelection = false }
        var roots: [TreeNode] = []
        var stack: [TreeNode] = []
        for node in nodes.values { node.removeAllChildren() }
        for row in rows {
            let node = nodes[row.id] ?? TreeNode(row.title, isExpanded: true, userData: row.id)
            nodes[row.id] = node
            node.title = row.title
            node.icon = row.icon
            node.iconColor = row.isPrefab ? EditorIcons.prefabColor(theme: tree.theme) : nil
            stack.removeLast(stack.count - row.depth)
            if let parent = stack.last { parent.addChild(node) } else { roots.append(node) }
            stack.append(node)
        }
        // Forget nodes of long-gone entities, but keep recently deleted ones (undo brings them back).
        if nodes.count > 4 * rows.count + 64 {
            let live = Set(rows.map(\.id))
            nodes = nodes.filter { live.contains($0.key) }
        }
        tree.roots = roots
        applySelectionToTree(reveal: false)
    }

    private func isInTree(_ node: TreeNode) -> Bool {
        var top = node
        while let parent = top.parent { top = parent }
        return tree.roots.contains { $0 === top }
    }

    private func applySelectionToTree(reveal: Bool = true) {
        let wasApplying = applyingSelection
        applyingSelection = true
        defer { applyingSelection = wasApplying }
        let selection = session.selection
        let selected = selection.ids.compactMap { node(for: $0) }
        let primary = selection.primary.flatMap { node(for: $0) } ?? selected.last
        tree.setSelection(selected, primary: primary, reveal: reveal)
    }

    private func pushSelectionFromTree() {
        guard !applyingSelection else { return }
        let ids = tree.selectedNodes.compactMap { $0.userData as? EntityID }
        session.run(SelectionSetCommand.self, .init(entities: ids, primary: tree.selectedNode?.userData as? EntityID))
    }

    /// The prefab actions for the primary selection (none without a project or a selection).
    func prefabMenuItems() -> [(String, CommandID, () -> Void)] {
        guard session.commands.isAvailable(PrefabCreateCommand.id), let entity = session.selection.primaryEntity(in: session.world),
              let id = session.world.id(of: entity) else { return [] }
        var items: [(String, CommandID, () -> Void)] = [
            ("Create Prefab", PrefabCreateCommand.id, { [unowned session] in session.run(PrefabCreateCommand.self, .init(entity: id)) }),
        ]
        if let link = session.world.prefabLink(of: entity) {
            items.append(("Select Prefab Asset", AssetSelectCommand.id, { [unowned session] in
                session.run(AssetSelectCommand.self, .init(asset: link.prefab))
            }))
            if session.isPrefabFile(link.prefab.asset) {
                items.append(("Apply All to Prefab", PrefabApplyCommand.id, { [unowned session] in
                    session.run(PrefabApplyCommand.self, .init(entity: id))
                }))
            }
            items.append(("Revert All", PrefabRevertCommand.id, { [unowned session] in session.run(PrefabRevertCommand.self, .init(entity: id)) }))
            items.append(("Unpack Prefab", PrefabUnpackCommand.id, { [unowned session] in
                session.run(PrefabUnpackCommand.self, .init(entity: id))
            }))
        }
        return items
    }

    /// The Create menu's prefab actions, by the command they run.
    static func prefabMenuIcon(_ command: CommandID) -> VectorIcon? {
        switch command {
        case PrefabCreateCommand.id: EditorIcons.named("package-plus")
        case AssetSelectCommand.id: EditorIcons.named("package-open")
        case PrefabApplyCommand.id: EditorIcons.named("package-check")
        case PrefabRevertCommand.id: EditorIcons.named("rotate-ccw")
        case PrefabUnpackCommand.id: EditorIcons.named("unlink")
        default: nil
        }
    }

    private func showCreateMenu() {
        guard let context = view.context else { return }
        var items: [(String, CommandID, () -> Void)] = EntityTemplate.allCases.map { template in
            (template.title, EntityCreateCommand.id, { [unowned self] in create(template) })
        }
        let templateIcons = EntityTemplate.allCases.map { Optional(EditorIcons.template($0)) }
        items += prefabMenuItems()
        let menu = PopupMenu(items: items.map(\.0), anchor: createButton)
        menu.itemCommandIDs = items.map { $0.1.rawValue }
        menu.itemIcons = templateIcons + items.dropFirst(templateIcons.count).map { Self.prefabMenuIcon($0.1) }
        menu.onSelect = { index in items[index].2() }
        context.presentOverlay(menu)
    }
}
