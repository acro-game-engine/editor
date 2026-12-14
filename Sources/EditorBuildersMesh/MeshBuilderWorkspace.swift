import EditorCore
import Engine
import Foundation

// The Mesh Builder tab: a scene-view style workspace for one `.meshbuild` file, tabbed with the
// Scene view. The model is shown alone in a viewport of its own (its own `World`, renderer,
// camera, selection and undo stack for gizmo drags), with the `MeshBuilderView` form beside it.
//
// - Click a part to select it (the form follows, and picking a part in the form selects it in
//   the view; clicking a mirror / repeat copy selects the part it comes from); the toolbar's Move / Rotate / Scale gizmos (W / E / R) edit it, and the drag is
//   written to the file when it ends (scale grows the part's size).
// - Orbit with right-drag (or middle-drag, or Alt + left-drag), pan with Shift, zoom with the wheel.
// - Animate plays the model's autoplay animations live; turning it off puts the parts back.
// - A sculpt's children have no mesh of their own (they are part of the sculpt's surface): a
//   selected one shows its shape as a wireframe ghost. A sculpt whose children have several looks
//   draws a mesh per look on nodes under it; clicking one selects the sculpt.
// - A selected sweep shows its path and point handles, a loft its sections' rings with handles
//   (MeshBuilderHandles.swift; the toolbar's Insert / Delete / Up / Down act on the selected one),
//   and a lathe, extrude or profiled sweep opens the 2D profile panel under the view
//   (MeshBuilderProfileEditor.swift). Each drag is one undo step; the model follows live; Esc
//   cancels a handle or gizmo drag (`cancelDrag`).
// - The UI tools reach the view too: ui.click / ui.drag / ui.scroll {viewport: "meshBuilder"} and
//   view.screenshot {viewport: "meshBuilder"} (EditorCore/EditorUICommands.swift).
//
// The file is the truth: every edit is written as one undo step of the editor (Ctrl+Z), the model
// reimports, and the workspace rebuilds its copy (also after edits from MCP or other panels).

@MainActor
public final class MeshBuilderWorkspace {
    public let session: EditorSession
    /// The panel's content.
    public let view: VStack
    /// The mesh build being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    /// The parts form beside the viewport.
    public private(set) var builder: MeshBuilderView?
    /// The model and its lighting, apart from the scene.
    public let world = World()
    public let selection = EditorSelection()
    public let viewport = ViewportController(camera: EditorCamera(pivot: Vec3(0, 0.5, 0), yaw: -0.6, pitch: 0.45, distance: 6))
    /// Whether the animations are playing in the view.
    public private(set) var isPreviewingAnimation = false
    /// Set by the host to render (nil without a GPU: the workspace still edits, it just draws nothing).
    public var device: RenderDevice?
    public var quality = RenderQuality.high

    package let viewportWidget = ViewportWidget(name: "meshBuilderViewport", label: "Mesh Builder viewport")
    private let undo: UndoStack
    private let title = Label("Mesh Builder", role: .heading, name: "meshBuilderTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "meshBuilderSidebar")
    private var toolButtons: [EditorTool: Button] = [:]
    private let animateToggle = Checkbox("Animate", kind: .toggleSwitch, name: "meshBuilderAnimate")
    private var root: Entity?
    private(set) var partEntities: [String: Entity] = [:]
    /// Path point and loft section handles (MeshBuilderHandles.swift).
    let handleTool = MeshBuildHandleTool()
    /// The 2D profile panel under the view, and its editor.
    let profileEditor = MeshBuildProfileEditor()
    private let profilePanel = VStack(spacing: 4, padding: EdgeInsets(top: 4, left: 8, bottom: 6, right: 8), name: "meshBuilderProfilePanel")
    private let profileTitle = Label("Profile", role: .secondary, name: "meshBuilderProfileTitle")
    private var profileDelete: Button?
    private let handleBar = HStack(spacing: 4, name: "meshBuilderHandleBar")
    private let handleTitle = Label("", role: .caption, name: "meshBuilderHandleTitle")
    private var handleButtons: [String: Button] = [:]
    /// Mirror / repeat copies (shown, not in the file) → the part each comes from.
    private(set) var copySources: [String: String] = [:]
    private var shownRevision = -1
    /// The part last agreed on by the form and the view's selection.
    private var syncedPart: String?
    private var needsFraming = false
    /// The view each file was last shown with (restored when it is opened again).
    private var cameras: [AssetID: EditorCamera] = [:]
    /// The tab of each session, for `meshBuild.viewCamera`.
    nonisolated(unsafe) private static var workspaces: [ObjectIdentifier: WeakWorkspace] = [:]
    private struct WeakWorkspace { weak var workspace: MeshBuilderWorkspace? }
    /// The Mesh Builder tab showing `session`'s files (nil: no window).
    static func of(_ session: EditorSession) -> MeshBuilderWorkspace? { workspaces[ObjectIdentifier(session)]?.workspace }

    private var renderer: SceneRenderer?
    /// Seconds the tab has been shown: plants sway by it (`SceneRenderer.windClock`) even while
    /// the model's world stands still.
    private var windClock: Float = 0
    private var target: RenderTarget?
    private var outline: SelectionOutlineRenderer?
    private var toolRenderer: DebugDrawRenderer?
    public private(set) var transformTool: TransformTool?
    private var sizer = ViewportTargetSizer()
    private var currentView: SceneView?
    private var pixelScale: Float = 1
    private let gizmos = DebugDraw()
    private let toolDraw = DebugDraw()
    private var wasDragging = false
    /// A Move drag of an attached part (MeshBuilderWorkspace+Relations.swift).
    var attachDrag: AttachDrag?
    /// The wireframe of the last sculpt child shown as a ghost, by its part.
    private var ghost: (part: MeshBuildPart, lines: [(Vec3, Vec3)])?

    public init(session: EditorSession) {
        self.session = session
        undo = UndoStack(world: world)
        MeshBuildPreviewEnvironment.studio.spawnLights(in: world)
        world.spawn(Name("Environment"), MeshBuildPreviewEnvironment.studio.sceneEnvironment)
        world.addBuiltinAnimationSystems()
        view = VStack(spacing: 0, name: "meshBuilderWorkspace")
        handleTool.workspace = self
        layOutChrome()
        showEmpty()
        Self.workspaces[ObjectIdentifier(session)] = WeakWorkspace(workspace: self)
    }

    // MARK: Camera

    /// The view camera in `meshBuild.preview`'s terms: yaw degrees around the model (0 from the
    /// front at -Z, 90 from the right at +X), pitch degrees above, distance from the pivot.
    public var cameraAngles: (yaw: Float, pitch: Float, distance: Float, pivot: Vec3) {
        let c = viewport.camera
        var yaw = (Float.pi - c.yaw) * 180 / .pi
        yaw = (yaw + 180).truncatingRemainder(dividingBy: 360)
        if yaw < 0 { yaw += 360 }
        return (yaw - 180, c.pitch * 180 / .pi, c.distance, c.pivot)
    }

    /// Sets the view camera (`meshBuild.viewCamera`): what isn't given stays. `focus` puts the
    /// pivot on a part's center (framing it unless `distance` is given) or on a point. Throws for
    /// an unknown part.
    public func setCamera(yaw: Float?, pitch: Float?, distance: Float?, focus: MeshBuildPreviewFocus?) throws {
        if let asset, let assets = session.assets, assets.revision(of: asset) != shownRevision { rebuildModel() }
        if needsFraming, !partEntities.isEmpty { frameModel() }  // a file just opened: start from its framing
        var camera = viewport.camera
        switch focus {
        case .part(let name)?:
            let owner = builder?.build.gatheringSculpts().sculptOf[name] ?? name
            guard let box = modelBox(only: name) ?? modelBox(only: owner) else {
                throw CommandError.failed("No part named \(name) with a mesh in the Mesh Builder view (parts: \(partEntities.keys.sorted().joined(separator: ", ")))")
            }
            camera.frame(Bounds(center: (box.lo + box.hi) / 2, halfExtent: pointwiseMax((box.hi - box.lo) / 2, Vec3(repeating: 0.01))))
        case .point(let p)?:
            camera.pivot = p
        case nil:
            break
        }
        if let yaw { camera.yaw = Float.pi - yaw * .pi / 180 }
        if let pitch { camera.pitch = min(max(pitch * .pi / 180, -EditorCamera.pitchLimit), EditorCamera.pitchLimit) }
        if let distance { camera.distance = min(max(distance, EditorCamera.distanceRange.lowerBound), EditorCamera.distanceRange.upperBound) }
        viewport.camera = camera
        needsFraming = false
    }

    // MARK: Opening

    /// Shows `id` (a `.meshbuild` file); false if it isn't one.
    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isMeshBuildFile(id), let builder = MeshBuilderView(session: session, asset: id, showsTitle: false) else { return false }
        if asset != id {
            // Each file keeps its own view: reopened, it comes back as it was left.
            if let asset { cameras[asset] = viewport.camera }
            asset = id
            self.builder = builder
            selection.clear()
            syncedPart = nil
            shownRevision = -1
            if let saved = cameras[id] {
                viewport.camera = saved
                needsFraming = false
            } else {
                needsFraming = true
            }
            sidebar.removeAllChildren()
            sidebar.addChild(builder.view)
        }
        title.text = session.assets?.record(id)?.fileName ?? "Mesh Builder"
        title.icon = EditorIcons.asset(.model)
        return true
    }

    /// Closes the file (the panel shows how to open one).
    public func close() {
        if let asset { cameras[asset] = viewport.camera }
        asset = nil
        builder = nil
        if let root { world.despawn(root) }
        root = nil
        partEntities = [:]
        selection.clear()
        showEmpty()
    }

    // MARK: Chrome

    private func layOutChrome() {
        let bar = HStack(spacing: 6, padding: EdgeInsets(top: 6, left: 10, bottom: 6, right: 10), name: "meshBuilderToolbar")
        title.style.shrink = 1
        bar.addChild(title)
        bar.addChild(Spacer())
        for tool in EditorTool.allCases {
            let button = Button(tool.title, name: "meshBuilderTool.\(tool.rawValue)") { [unowned self] in session.tool = tool }
            button.tooltip = "\(tool.title) the selected part with the gizmo"
            toolButtons[tool] = button
            bar.addChild(button)
        }
        handleBar.addChild(handleTitle)
        let handleActions: [(String, String, String, () -> Void)] = [
            ("Insert", "meshBuilderHandleInsert", "Insert a point (halfway along the curve) or section after the selected one",
             { [unowned self] in handleTool.insertAfterSelection() }),
            ("Delete", "meshBuilderHandleDelete", "Delete the selected point or section", { [unowned self] in handleTool.removeSelection() }),
            ("Up", "meshBuilderHandleUp", "Move the selected point earlier along the path (a section: its shape one place down the axis)",
             { [unowned self] in handleTool.reorderSelection(by: -1) }),
            ("Down", "meshBuilderHandleDown", "Move the selected point later along the path (a section: its shape one place up the axis)",
             { [unowned self] in handleTool.reorderSelection(by: 1) }),
            // Cage points (MeshBuildCageOps.swift via MeshBuildHandleEdits).
            ("Extrude", "meshBuilderHandleCageExtrude", "Extrude the cage faces around the selected point outward (meshBuild.cage does more)",
             { [unowned self] in handleTool.cageOperation(extrude: true) }),
            ("Loop", "meshBuilderHandleCageLoop", "Cut an edge loop across the ring of quads through the selected point's longest edge",
             { [unowned self] in handleTool.cageOperation(extrude: false) }),
        ]
        for (title, name, tooltip, action) in handleActions {
            let button = Button(title, name: name, action: action)
            button.tooltip = tooltip
            button.command = MeshBuildEditCommand.id.rawValue
            handleButtons[name] = button
            handleBar.addChild(button)
        }
        handleBar.addChild(Separator(.vertical))
        handleBar.isHidden = true
        bar.addChild(handleBar)
        let frame = Button("Frame", name: "meshBuilderFrame") { [unowned self] in frameModel() }
        frame.tooltip = "Fit the whole model in the view"
        bar.addChild(frame)
        animateToggle.onChange = { [unowned self] on in setPreviewingAnimation(on) }
        animateToggle.tooltip = "Play the model's animations here"
        bar.addChild(animateToggle)
        let closeButton = Button("Close", name: "meshBuilderClose") { [unowned self] in self.close() }
        closeButton.tooltip = "Stop editing this mesh build"
        bar.addChild(closeButton)

        viewportWidget.style.grow = 1
        viewportWidget.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "meshBuilderSidebarScroll")
        scroll.style.width = 340
        let profileBar = HStack(spacing: 6, name: "meshBuilderProfileBar")
        profileTitle.style.shrink = 1
        let insert = Button("Insert", name: "meshBuilderProfileInsert") { [unowned self] in profileEditor.insertAfterSelected() }
        insert.tooltip = "Insert a point halfway along the edge after the selected point (or drag an edge's middle ring)"
        let delete = Button("Delete", name: "meshBuilderProfileDelete") { [unowned self] in profileEditor.removeSelected() }
        delete.tooltip = "Delete the selected point (Delete or Backspace)"
        for button in [insert, delete] { button.command = MeshBuildEditCommand.id.rawValue }
        profileDelete = delete
        let snap = Checkbox("Snap to grid", isOn: profileEditor.snaps, name: "meshBuilderProfileSnap") { [unowned self] on in
            profileEditor.snaps = on
        }
        snap.tooltip = "Round dragged points to the grid's step"
        profileBar.addChildren([profileTitle, Spacer(), insert, delete, snap])
        profileEditor.style.height = 220
        profileEditor.onSelectionChange = { [unowned self] in updateProfilePanel() }
        profilePanel.addChildren([profileBar, profileEditor])
        profilePanel.isHidden = true
        let column = VStack(spacing: 0, alignment: .stretch, name: "meshBuilderViewColumn", [viewportWidget, profilePanel])
        column.style.grow = 1
        column.style.shrink = 1
        let body = HStack(spacing: 0, alignment: .stretch, name: "meshBuilderBody", [column, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
    }

    private func showEmpty() {
        title.text = "Mesh Builder"
        title.icon = EditorIcons.asset(.model)
        sidebar.removeAllChildren()
        let note = Label("Double-click a .meshbuild file in the Assets panel to edit it here, or make one with the Assets panel's "
                         + "New Mesh Build (right-click).", role: .caption)
        note.wraps = true
        let new = Button("New Mesh Build", role: .primary, name: "meshBuilderNew") { [unowned self] in
            if let id = session.run(MeshBuildNewCommand.self, .init())?.asset { session.run(MeshBuildOpenCommand.self, .init(asset: AssetReference(id))) }
        }
        new.command = MeshBuildNewCommand.id.rawValue
        sidebar.addChildren([note, HStack(spacing: 6, [new, Spacer()])])
        viewportWidget.placeholder = "No mesh build open"
    }

    // MARK: Per frame

    /// Handles this frame's pointer (`input`: nil when the keyboard and mouse belong elsewhere),
    /// keeps the copy in step with the file and the form with the selection. Call before layout.
    public func update(input: ViewportInput?, dt: Float) {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        builder?.refresh()  // applies the form's pending edit (writes the file)
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            if shownRevision >= 0 { builder?.reload() }
            rebuildModel()
        }
        updateToolButtons()

        let gizmoTool = isPreviewingAnimation ? nil : transformTool
        handleTool.validateSelection()
        viewport.tools = isPreviewingAnimation ? [] : [handleTool] + (gizmoTool.map { [$0] } ?? [])
        viewport.rect = viewportWidget.isEffectivelyVisible ? viewportWidget.frame : .zero
        if var input, viewportWidget.isEffectivelyVisible {
            // Right-drag orbits here (no fly mode in a model view).
            for set in [\ViewportInput.pressed, \ViewportInput.released, \ViewportInput.down] where input[keyPath: set].contains(.right) {
                input[keyPath: set].remove(.right)
                input[keyPath: set].insert(.middle)
            }
            input.move = .zero
            viewport.update(input) { [unowned self] view in toolContext(view: view) }
        }
        followAttachedDrag(wasDragging: wasDragging)  // an attached part slides over its target
        let dragging = transformTool?.isDragging ?? false
        if wasDragging && !dragging { commitGizmoEdit() }
        wasDragging = dragging
        builder?.flushLiveEdit()  // a handle or profile drag: the file (and so the model) follows
        updateHandleBar()
        updateProfilePanel()

        syncSelection()
        windClock = (windClock + max(dt, 0)).truncatingRemainder(dividingBy: 3600)
        if isPreviewingAnimation {
            world.update(dt: Double(dt))
        } else {
            world.propagateTransforms()
        }
    }

    /// Sizes the render target to the panel and builds the overlays; call after layout.
    public func prepareFrame(pixelScale: Float) {
        self.pixelScale = pixelScale
        guard asset != nil, viewportWidget.isEffectivelyVisible else {
            currentView = nil
            return
        }
        setUpRenderingIfNeeded()
        if needsFraming, !partEntities.isEmpty {
            frameModel()
            needsFraming = false
        }
        let rect = viewportWidget.frame
        if let target, let size = sizer.update(rect: rect, scale: pixelScale) {
            do { try target.resize(width: size.width, height: size.height) } catch {
                session.log.error("Mesh Builder: resizing the view failed: \(error)")
            }
        }
        let aspect = rect.height > 0 ? rect.width / rect.height : 1
        let view = viewport.view(aspect: target?.aspectRatio ?? aspect, clearColor: session.viewportClearColor)
        currentView = view
        gizmos.removeAll()
        gizmos.grid = DebugGrid(height: 0.002, spacing: 0.5, majorEvery: 2, fadeDistance: 40,
                                minorColor: Vec4(0.2, 0.21, 0.25, 0.5), majorColor: Vec4(0.3, 0.32, 0.38, 0.85))
        toolDraw.removeAll()
        let context = toolContext(view: view)
        for entity in selection.entities(in: world) where world.get(MeshRenderer.self, for: entity) == nil {
            // Groups have no mesh to outline: show their axes; a sculpt child shows its shape as a ghost.
            let matrix = world.get(GlobalTransform.self, for: entity)?.matrix ?? world.worldMatrix(of: entity)
            gizmos.axes(matrix, length: 0.4, style: DebugDraw.Style(width: 2, depth: .onTop))
            if let name = part(of: entity), let lines = ghostLines(for: name) {
                let color = Vec4(1, 0.75, 0.3, 0.55)
                for (a, b) in lines {
                    gizmos.line(MeshBuildSpatial.point(matrix, a), MeshBuildSpatial.point(matrix, b), color: color,
                                style: DebugDraw.Style(width: 1, depth: .onTop))
                }
            }
        }
        if !isPreviewingAnimation {
            handleTool.draw(into: gizmos, gizmoDraw: toolDraw, context: context)
            // A selected point has its own gizmo; the part's waits until it is dropped.
            if handleTool.selected == nil { transformTool?.draw(into: toolDraw, context: context) }
        }
        viewportWidget.texture = target?.texture
        viewportWidget.placeholder = target == nil ? "The Mesh Builder needs the GPU to draw" : nil
        viewportWidget.caption = isPreviewingAnimation ? "Animating" : "Right-drag orbits · Shift pans · wheel zooms"
    }

    /// Renders the view; call in `renderOffscreen`.
    public func render(frame: Frame) {
        guard let renderer, let target, let outline, let toolRenderer, let view = currentView, sizer.width > 0 else { return }
        if renderer.assets !== session.assets { renderer.assets = session.assets }
        renderer.windClock = windClock
        renderer.beginViews(world: world, frame: frame, shadowFocus: view)
        let debugView = DebugView(view: view.view, projection: view.projection, viewportSize: (target.width, target.height),
                                  reversedZ: view.reversedZ)
        outline.renderView(view, sceneRenderer: renderer, world: world, selection: selection.entities(in: world),
                           primary: selection.primaryEntity(in: world), into: target, pixelScale: pixelScale, frame: frame,
                           debugDraw: gizmos) { [unowned self] pass in
            toolRenderer.draw(toolDraw, in: pass, view: debugView)
        }
    }

    /// Whether this frame's pointer belongs to the workspace's viewport (a drag in it, or the pointer over it).
    public func hasPointer(_ input: ViewportInput) -> Bool {
        viewportWidget.isEffectivelyVisible && viewport.hasPointer(input)
    }

    // MARK: Model

    private func rebuildModel() {
        guard let asset, let assets = session.assets else { return }
        shownRevision = assets.revision(of: asset)
        if let root { world.despawn(root) }
        root = nil
        partEntities = [:]
        guard let prefab = assets.prefab(AssetReference(asset)), let newRoot = world.instantiate(prefab).first else { return }
        root = newRoot
        // Picking selects by entity id: without one, a click on a part that was never selected
        // from the form selected nothing (the selection was cleared instead).
        world.ensureIDs(inSubtreeOf: newRoot)
        // Included parts too (read from the project; the model reimports when an included file changes).
        let expansion = assets.meshBuild(of: asset).map { file in session.withMeshBuildIncludes(root: assets.path(of: asset)) { file.expansion() } }
        copySources = [:]
        for (part, source) in zip(expansion?.build.parts ?? [], expansion?.sources ?? []) where part.name != source {
            copySources[part.name] = source
        }
        var stack = world.children(of: newRoot)
        while let entity = stack.popLast() {
            if let name = world.get(Name.self, for: entity)?.value, partEntities[name] == nil { partEntities[name] = entity }
            stack += world.children(of: entity)
        }
        // A sculpt with several looks draws them on nodes of its own: clicking one picks the sculpt.
        let partNames = Set(expansion?.build.parts.map(\.name) ?? [])
        for (name, entity) in partEntities where !partNames.contains(name) && world.get(MeshRenderer.self, for: entity) != nil {
            if let parent = world.parent(of: entity), let sculpt = world.get(Name.self, for: parent)?.value, partNames.contains(sculpt) {
                copySources[name] = copySources[sculpt] ?? sculpt
            }
        }
        world.propagateTransforms()
        if let box = modelBox() { MeshBuildPreviewEnvironment.fitShadows(in: world, lo: box.lo, hi: box.hi) }
        selection.set(syncedPart.flatMap { partEntities[$0] }.flatMap { world.ensureID(of: $0) }.map { [$0] } ?? [])
    }

    private func part(of entity: Entity) -> String? { partEntities.first { $0.value == entity }?.key }

    /// The edges of the shape of `name` when it is a sculpt child (in its own space), else nil.
    private func ghostLines(for name: String) -> [(Vec3, Vec3)]? {
        guard let build = builder?.build, let part = build.parts.first(where: { $0.name == name }), part.shape != .group,
              build.gatheringSculpts().sculptOf[name] != nil else { return nil }
        if let ghost, ghost.part == part { return ghost.lines }
        var shape = part
        shape.segments = min(part.segments, 16)
        guard let g = shape.geometry() else { return nil }
        // Each edge once, seams welded.
        var ids: [SIMD3<Int32>: Int] = [:], points: [Vec3] = []
        let welded = g.vertices.map { v -> Int in
            let key = SIMD3<Int32>(Int32((v.position.x * 1e4).rounded()), Int32((v.position.y * 1e4).rounded()), Int32((v.position.z * 1e4).rounded()))
            if let id = ids[key] { return id }
            ids[key] = points.count
            points.append(v.position)
            return points.count - 1
        }
        var seen: Set<SIMD2<Int>> = [], lines: [(Vec3, Vec3)] = []
        for t in stride(from: 0, to: g.indices.count - 2, by: 3) {
            for k in 0..<3 {
                let a = welded[Int(g.indices[t + k])], b = welded[Int(g.indices[t + (k + 1) % 3])]
                guard a != b, seen.insert(SIMD2(min(a, b), max(a, b))).inserted else { continue }
                lines.append((points[a], points[b]))
            }
        }
        ghost = (part, lines)
        return lines
    }

    /// The form and the view's selection follow each other: a part picked in the form is
    /// selected in the view, an entity clicked in the view picks its part in the form.
    private func syncSelection() {
        guard let builder else { return }
        if builder.selectedPart != syncedPart {
            syncedPart = builder.selectedPart
            selection.set(syncedPart.flatMap { partEntities[$0] }.flatMap { world.ensureID(of: $0) }.map { [$0] } ?? [])
            return
        }
        var picked = selection.primaryEntity(in: world).flatMap(part(of:))
        if let name = picked, let source = copySources[name] {
            // A mirror / repeat copy isn't in the file: clicking it picks the part it comes from,
            // which the gizmos then edit (the copies follow).
            selection.set(partEntities[source].flatMap { world.ensureID(of: $0) }.map { [$0] } ?? [])
            picked = source
        }
        if picked != syncedPart, picked != nil || selection.ids.isEmpty {
            syncedPart = picked
            builder.selectPart(picked)
        }
    }

    /// Writes a finished gizmo drag to the parts it moved: position and rotation, and a scale
    /// multiplied into the part's size.
    private func commitGizmoEdit() {
        guard let builder else { return }
        if commitAttachedDrag() { return }  // MeshBuilderWorkspace+Relations.swift
        var changes: [String: Transform] = [:]
        for entity in selection.entities(in: world) {
            if let name = part(of: entity), copySources[name] == nil, let transform = world.get(Transform.self, for: entity) { changes[name] = transform }
        }
        guard !changes.isEmpty else { return }
        builder.updateParts(label: "\(session.tool.title) Part") { part in
            guard let t = changes[part.name] else { return }
            part.position = t.position
            part.rotation = t.rotation.eulerDegrees
            if t.scale != Vec3(1, 1, 1) { part.size *= Vec3(abs(t.scale.x), abs(t.scale.y), abs(t.scale.z)) }
        }
    }

    /// Cancels a drag in the view (Esc): a path point / loft section handle, else the part's
    /// gizmo; the part goes back and nothing is written. False when nothing was being dragged.
    @discardableResult
    public func cancelDrag() -> Bool {
        guard viewportWidget.isEffectivelyVisible else { return false }
        if handleTool.cancelDrag() { return true }
        guard transformTool?.cancelDrag(world: world) == true else { return false }
        wasDragging = false  // put back: nothing to write
        return true
    }

    public func setPreviewingAnimation(_ on: Bool) {
        guard on != isPreviewingAnimation else { return }
        isPreviewingAnimation = on
        animateToggle.isOn = on
        if !on { rebuildModel() }  // back to the rest pose
    }

    /// Fits the camera to the model.
    public func frameModel() {
        guard let (lo, hi) = modelBox() else { return }
        viewport.frame(Bounds(center: (lo + hi) / 2, halfExtent: pointwiseMax((hi - lo) / 2, Vec3(repeating: 0.1))))
    }

    /// The box of the shown parts (`only`: just that part's), nil when nothing has a mesh.
    func modelBox(only part: String? = nil) -> (lo: Vec3, hi: Vec3)? {
        var lo = Vec3(repeating: .infinity), hi = Vec3(repeating: -.infinity)
        for (name, entity) in partEntities where part == nil || name == part {
            guard let renderer = world.get(MeshRenderer.self, for: entity), let bounds = meshBounds(renderer.mesh) else { continue }
            let matrix = world.get(GlobalTransform.self, for: entity)?.matrix ?? world.worldMatrix(of: entity)
            let b = bounds.transformed(by: matrix)
            lo = pointwiseMin(lo, b.center - b.halfExtent)
            hi = pointwiseMax(hi, b.center + b.halfExtent)
        }
        return lo.x <= hi.x ? (lo, hi) : nil
    }

    // MARK: Handles and the profile panel

    /// The world matrix of part `name` (through its parent chain), nil when it isn't shown.
    func partMatrix(_ name: String) -> Mat4? {
        guard let entity = partEntities[name], copySources[name] == nil else { return nil }
        return world.get(GlobalTransform.self, for: entity)?.matrix ?? world.worldMatrix(of: entity)
    }

    private func updateHandleBar() {
        let title = handleTool.selectionTitle
        handleBar.isHidden = title == nil
        guard let title else { return }
        if handleTitle.text != title { handleTitle.text = title }
        handleButtons["meshBuilderHandleInsert"]?.isEnabled = handleTool.canInsert()
        handleButtons["meshBuilderHandleDelete"]?.isEnabled = handleTool.canRemove()
        handleButtons["meshBuilderHandleUp"]?.isEnabled = handleTool.canReorder(by: -1)
        handleButtons["meshBuilderHandleDown"]?.isEnabled = handleTool.canReorder(by: 1)
        let cagePoint = handleTool.selectedCagePoint != nil
        for name in ["meshBuilderHandleCageExtrude", "meshBuilderHandleCageLoop"] where handleButtons[name]?.isHidden != !cagePoint {
            handleButtons[name]?.isHidden = !cagePoint
        }
    }

    private func updateProfilePanel() {
        profileEditor.builder = builder
        let part = builder?.selectedPart.flatMap { name in builder?.editingBuild.parts.first { $0.name == name } }
        let editable = part.flatMap { MeshBuildHandleEdits.profilePoints(of: $0) } != nil && !isPreviewingAnimation
        profileEditor.partName = editable ? part?.name : nil
        profilePanel.isHidden = !editable
        guard editable, let part else { return }
        let title = switch part.shape {
        case .lathe: "Profile of \(part.name): radius →, height ↑ (spun around the green axis)"
        case .extrude: "Outline of \(part.name): x →, y ↑"
        default: "Section of \(part.name): x across, y up"
        }
        if profileTitle.text != title { profileTitle.text = title }
        profileDelete?.isEnabled = profileEditor.canRemove
        if let i = profileEditor.selectedPoint, i >= profileEditor.points.count { profileEditor.select(nil) }
    }

    // MARK: Helpers

    private func updateToolButtons() {
        for (tool, button) in toolButtons {
            let role: Button.Role = tool == session.tool ? .primary : .normal
            if button.role != role { button.role = role }
        }
    }

    private func meshBounds(_ handle: MeshHandle) -> Bounds? {
        if let reference = handle.assetReference { return session.assets?.mesh(reference)?.bounds }
        return MeshGeometry.builtin(handle)?.bounds
    }

    func toolContext(view: SceneView) -> ViewportToolContext {
        ViewportToolContext(world: world, selection: selection, undo: undo, view: view, viewportRect: viewport.rect,
                            pixelScale: pixelScale, toolMode: session.tool, isPlaying: false,
                            meshBounds: { [unowned self] in meshBounds($0) }, commands: nil, snapping: session.snapping,
                            snapSteps: session.editorSettings.gizmoSnapping(enabled: session.snapping))
    }

    private func setUpRenderingIfNeeded() {
        guard renderer == nil, let device else {
            if transformTool == nil, device == nil {
                let tool = TransformTool(meshes: session.cpuPickMeshes)
                tool.billboardSource = nil
                transformTool = tool
            }
            return
        }
        do {
            let renderer = try SceneRenderer(device: device, quality: quality)
            renderer.assets = session.assets
            MeshBuildPreviewEnvironment.registerStudio(in: renderer)
            self.renderer = renderer
            target = try RenderTarget(device: device, width: 640, height: 360, label: "mesh builder view")
            outline = try SelectionOutlineRenderer(device: device, maskLabel: "mesh builder outline mask")
            toolRenderer = try DebugDrawRenderer(device: device)
            let tool = TransformTool(meshes: renderer)
            tool.billboardSource = nil
            transformTool = tool
            sizer = ViewportTargetSizer()
        } catch {
            session.log.error("Mesh Builder: the view can't render: \(error)")
            self.device = nil
        }
    }
}

public enum MeshBuildOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "meshBuild.open"
    public static let title = "Open in Mesh Builder"
    public static let doc = "Opens a .meshbuild file in the editor's Mesh Builder tab (a viewport showing just the model, with gizmos to place parts, live animation preview and the parts form) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"meshBuilder\"} shows it. The first open frames the model; opening a file again (also after another one) keeps the view it was left with. meshBuild.viewCamera sets the view's camera."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveMeshBuild(arguments, title)
        session.openMeshBuild = id
        session.onOpenMeshBuild?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum MeshBuildViewCameraCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Opens this file first (as meshBuild.open); default: the file open in the tab.
        public var asset: AssetReference?
        public var path: String?
        /// Degrees around the model: 0 looks at its front (from -Z), 90 from its right (+X).
        public var yaw: Float?
        /// Degrees above the horizontal (negative: from below).
        public var pitch: Float?
        /// Meters from the pivot.
        public var distance: Float?
        /// A part (the pivot on its center, framed unless `distance` is given) or a point [x, y, z].
        public var focus: MeshBuildPreviewFocus?

        public init(asset: AssetReference? = nil, path: String? = nil, yaw: Float? = nil, pitch: Float? = nil, distance: Float? = nil,
                    focus: MeshBuildPreviewFocus? = nil) {
            self.asset = asset
            self.path = path
            self.yaw = yaw
            self.pitch = pitch
            self.distance = distance
            self.focus = focus
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var path: String
        public var yaw: Float
        public var pitch: Float
        public var distance: Float
        public var pivot: Vec3
        public var eye: Vec3
    }

    public static let id: CommandID = "meshBuild.viewCamera"
    public static let title = "Set Mesh Builder Camera"
    public static let doc = "Sets the Mesh Builder tab's view camera absolutely, in meshBuild.preview's terms: `yaw` degrees around the model (0 looks at its front from -Z, 90 from its right +X, 180 the back), `pitch` degrees above (negative from below), `distance` meters from the pivot, `focus` a part name (the pivot on its center, framed to fit unless `distance` is given) or a point [x, y, z]. What isn't given stays; no arguments just returns the camera. `path` / `asset` opens that file first (as meshBuild.open). Each file keeps its own view: opening a file again (also after another one) brings back the camera it was left with; the first open frames the model. Returns the camera (yaw, pitch, distance, pivot, eye). Then view.screenshot {source: \"panel\", panel: \"meshBuilder\"} shows it. Needs the editor window."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        if arguments.asset != nil || arguments.path != nil {
            _ = try MeshBuildOpenCommand.run(MeshBuildOpenCommand.Arguments(asset: arguments.asset, path: arguments.path), in: session)
        }
        guard let workspace = MeshBuilderWorkspace.of(session) else {
            throw CommandError.failed("\(title): the Mesh Builder tab needs the editor window (the editor is running headless)")
        }
        guard let asset = workspace.asset else {
            throw CommandError.failed("\(title): no file is open in the Mesh Builder (pass `path`, or call meshBuild.open first)")
        }
        try workspace.setCamera(yaw: arguments.yaw, pitch: arguments.pitch, distance: arguments.distance, focus: arguments.focus)
        let angles = workspace.cameraAngles
        return Result(path: session.assets?.path(of: asset) ?? "", yaw: angles.yaw, pitch: angles.pitch, distance: angles.distance,
                      pivot: angles.pivot, eye: workspace.viewport.camera.eye)
    }
}
