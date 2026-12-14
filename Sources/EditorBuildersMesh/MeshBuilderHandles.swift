import EditorCore
import Engine
import Foundation

// Viewport handles for the selected sweep (or ribbon) and loft in the Mesh Builder tab.
//
// - Sweep: the path is drawn as a line through the part's parent chain (mirror / repeat copies
//   get none), with a dot per point. Drag a dot to move the point in the camera's plane; click
//   one to select it, then drag the Move gizmo's arrows or planes for one axis or plane.
// - Loft: the sections' rings and their centers on the axis. Drag a center along the axis to
//   change `at`; drag the square on a ring's edge to change that `size`.
// - Cage: the smoothed cage's edges (welded with its mirror image when mirrored) as a wireframe
//   over the smooth surface, with a dot per point of the file's cage; points drag like path
//   points (camera plane, or the Move gizmo once selected), and a point on a welded mirror plane
//   stays on it. The mirror half follows because it is the same points reflected.
// - The toolbar's Insert / Delete / Up / Down act on the selected point or section; a selected
//   cage point gets Extrude (the faces round it) and Loop (a cut across its longest edge). A click
//   away from the handles drops the handle selection (and picks as usual).
//
// Each drag is one undo step (MeshBuilderLiveEdit.swift); the model follows while dragging.
// Points are read and written only through MeshBuildHandleEdits.

@MainActor
final class MeshBuildHandleTool: ViewportTool {
    enum Kind: Equatable, Sendable {
        /// A sweep's path point.
        case pathPoint(Int)
        /// A loft section's center (dragged along the axis).
        case section(Int)
        /// The edge of a loft section's ring along its size component (0 across, 1 other).
        case sectionSize(Int, Int)
        /// A cage's point.
        case cagePoint(Int)
        /// One of the part's anchors (by its place in `MeshBuildRelationEdits.anchorNames`).
        case anchor(Int)

        var index: Int {
            switch self {
            case .pathPoint(let i), .section(let i), .sectionSize(let i, _), .cagePoint(let i), .anchor(let i): i
            }
        }

        /// A point moved freely (camera plane or the Move gizmo).
        var isPoint: Bool {
            switch self {
            case .pathPoint, .cagePoint, .anchor: true
            default: false
            }
        }
    }

    struct Handle {
        var kind: Kind
        /// World position.
        var position: Vec3
    }

    /// The part whose handles are shown: its name, its build values and the matrix from its raw
    /// values (meters as written) to the world (the part's world matrix times its size).
    struct Target {
        var name: String
        var part: MeshBuildPart
        var matrix: Mat4
    }

    weak var workspace: MeshBuilderWorkspace?
    /// The selected point or section (its part and kind).
    private(set) var selected: (part: String, kind: Kind)?
    private(set) var hovered: Kind?
    /// Pixels from a handle's center that still grab it.
    var pickRadius: Float = 9
    /// The gizmo that moves a selected path point along an axis or plane (on a stand-in entity).
    let gizmo = TransformGizmo()
    private let proxyWorld = World()
    private let proxy: Entity

    private enum DragMode {
        /// In the camera's plane through `plane`, keeping the grab offset.
        case cameraPlane(plane: Vec3, normal: Vec3, offset: Vec3)
        /// Along the line through `origin` (raw space) in `direction`, from parameter `start` where `value` was.
        case line(origin: Vec3, direction: Vec3, start: Float, value: Float, scale: Float)
        /// With the gizmo on the stand-in.
        case gizmo
    }

    private struct Drag {
        var part: String
        var kind: Kind
        var mode: DragMode
    }

    private var drag: Drag?
    /// "Add anchor on surface": the next click on the selected part adds an anchor there
    /// (MeshBuilderWorkspace+Relations.swift).
    var addsAnchorOnClick = false

    init() {
        proxy = proxyWorld.spawn(Transform(), Name("Handle"))
        gizmo.mode = .translate
    }

    var isDragging: Bool { drag != nil }

    static func phase(_ phase: ViewportPointerPhase) -> ViewportPointer.Phase {
        switch phase {
        case .moved: .moved
        case .pressed: .pressed
        case .dragged: .dragged
        case .released: .released
        }
    }

    // MARK: State

    /// The selected part when it has handles (a sweep's path or a loft's sections), with its matrix.
    func target() -> Target? {
        guard let workspace, !workspace.isPreviewingAnimation, let builder = workspace.builder, let name = builder.selectedPart,
              let part = builder.editingBuild.parts.first(where: { $0.name == name }),
              MeshBuildHandleEdits.pathPoints(of: part) != nil || MeshBuildHandleEdits.sections(of: part) != nil
                || MeshBuildHandleEdits.cagePoints(of: part) != nil || part.anchors?.isEmpty == false,
              let world = workspace.partMatrix(name) else { return nil }
        let s = part.size
        let size = Vec3(abs(s.x) > 1e-6 ? abs(s.x) : 1, abs(s.y) > 1e-6 ? abs(s.y) : 1, abs(s.z) > 1e-6 ? abs(s.z) : 1)
        return Target(name: name, part: part, matrix: world * Mat4.scale(size))
    }

    /// Drops the selection when its part is no longer selected or the point is gone.
    func validateSelection() {
        guard let selected, drag == nil else { return }
        guard let target = target(), target.name == selected.part, handles(of: target).contains(where: { $0.kind == selected.kind }) else {
            self.selected = nil
            return
        }
    }

    func select(_ kind: Kind?) {
        guard let kind, let target = target() else {
            selected = nil
            return
        }
        selected = (target.name, kind)
    }

    /// The handles of `target`, in world space.
    func handles(of target: Target, unitsPerPoint: (Vec3) -> Float = { _ in 0 }) -> [Handle] {
        let m = target.matrix
        // A sweep's path, or a loft's spine (whose sections follow below).
        var result = (MeshBuildHandleEdits.pathPoints(of: target.part) ?? []).enumerated().map {
            Handle(kind: .pathPoint($0.offset), position: transform(m, $0.element))
        }
        result += (MeshBuildHandleEdits.cagePoints(of: target.part) ?? []).enumerated().map {
            Handle(kind: .cagePoint($0.offset), position: transform(m, $0.element))
        }
        let scale = MeshBuildRelationEdits.handleScale(target.part.size)
        result += MeshBuildRelationEdits.anchorNames(of: target.part).enumerated().compactMap { i, name in
            target.part.anchors?[name].map { Handle(kind: .anchor(i), position: transform(m, $0.position / scale)) }
        }
        guard let sections = MeshBuildHandleEdits.sections(of: target.part) else { return result }
        let frames = MeshBuildHandleEdits.sectionFrames(of: target.part)
        guard frames.count == sections.count else { return result }
        for (i, section) in sections.enumerated() {
            let c = frames[i].center
            result.append(Handle(kind: .section(i), position: transform(m, c)))
            for k in 0..<2 {
                let (direction, extent) = sizeDirection(section, frame: frames[i], component: k)
                var p = transform(m, c + direction * extent * MeshBuildHandleEdits.sectionSize(section)[k])
                // A section shrunk to a point keeps its size handles a little way out.
                let minimum = unitsPerPoint(p) * 16
                let world = transform(m, c)
                let reach = length(p - world)
                if reach < minimum {
                    let d = transformDirection(m, direction)
                    if length(d) > 1e-9 { p = world + normalize(d) * minimum }
                }
                result.append(Handle(kind: .sectionSize(i, k), position: p))
            }
        }
        return result
    }

    /// The raw direction of size component `k` and how far the ring reaches along it per unit of size.
    private func sizeDirection(_ section: MeshBuildSection, frame: MeshBuildSectionFrame, component k: Int) -> (Vec3, Float) {
        let direction = k == 0 ? frame.across : frame.other
        var unit = section
        unit.size = Vec2(1, 1)
        let extent = MeshBuildHandleEdits.sectionOutline(unit).map { abs(k == 0 ? $0.x : $0.y) }.max() ?? 0.5
        return (direction, max(extent, 1e-4))
    }

    // MARK: Pointer

    func handlePointer(_ event: ViewportPointerEvent, context: ViewportToolContext) -> Bool {
        if let button = event.button, button != .left { return false }
        let view = ViewportProjection(context.view, size: context.viewportSize, pixelScale: context.pixelScale)
        let pointer = ViewportPointer(position: event.position, phase: Self.phase(event.phase), modifiers: event.modifiers)
        switch event.phase {
        case .moved:
            guard let target = target() else {
                hovered = nil
                return false
            }
            if isPointSelected(target) {
                placeProxy(target)
                _ = gizmo.handle(pointer, view: view, world: proxyWorld, selection: [proxy], primary: proxy)
            }
            hovered = gizmo.hovered == nil ? hit(event.position, target: target, view: view)?.kind : nil
            return false

        case .pressed:
            if addsAnchorOnClick, !event.modifiers.contains(.alt) {
                addsAnchorOnClick = false
                return workspace?.addAnchorOnSurface(at: event.position, view: view) ?? false
            }
            guard !event.modifiers.contains(.alt), let target = target() else { return false }
            // The selected point's gizmo first, then the handles.
            if isPointSelected(target), let kind = selected?.kind, kind.isPoint {
                placeProxy(target)
                gizmo.snapping.isEnabled = context.snapping
                gizmo.snapping.translateStep = context.snapSteps.translateStep
                if gizmo.handle(pointer, view: view, world: proxyWorld, selection: [proxy], primary: proxy) != nil {
                    beginDrag(target, kind: kind, mode: .gizmo)
                    return true
                }
            }
            guard let handle = hit(event.position, target: target, view: view) else {
                // A click away from the handles drops the handle selection; picking goes on as usual.
                selected = nil
                return false
            }
            selected = (target.name, handle.kind)
            guard let mode = dragMode(for: handle, target: target, at: event.position, view: view) else { return true }
            beginDrag(target, kind: handle.kind, mode: mode)
            return true

        case .dragged:
            guard let drag else { return false }
            update(drag, pointer: pointer, view: view, context: context)
            return true

        case .released:
            guard let drag else { return false }
            update(drag, pointer: pointer, view: view, context: context)
            if case .gizmo = drag.mode {
                _ = gizmo.handle(pointer, view: view, world: proxyWorld, selection: [proxy], primary: proxy)
            }
            self.drag = nil
            workspace?.builder?.endLiveEdit()
            return true
        }
    }

    /// Cancels a drag (Esc), putting the part back. False when nothing was being dragged.
    @discardableResult
    func cancelDrag() -> Bool {
        guard drag != nil else { return false }
        if case .gizmo = drag?.mode { _ = gizmo.cancel(world: proxyWorld) }
        drag = nil
        workspace?.builder?.cancelLiveEdit()
        return true
    }

    private func isPointSelected(_ target: Target) -> Bool {
        guard let selected, selected.part == target.name else { return false }
        return selected.kind.isPoint
    }

    private func placeProxy(_ target: Target) {
        guard drag == nil, let selected, let handle = handles(of: target).first(where: { $0.kind == selected.kind }) else { return }
        proxyWorld.add(Transform(position: handle.position), to: proxy)
        proxyWorld.propagateTransforms()
    }

    private func beginDrag(_ target: Target, kind: Kind, mode: DragMode) {
        drag = Drag(part: target.name, kind: kind, mode: mode)
        let label = switch kind {
        case .pathPoint: "Move Path Point"
        case .section: "Move Section"
        case .sectionSize: "Size Section"
        case .cagePoint: "Move Cage Point"
        case .anchor: "Move Anchor"
        }
        workspace?.builder?.beginLiveEdit(label: label)
    }

    private func dragMode(for handle: Handle, target: Target, at point: Vec2, view: ViewportProjection) -> DragMode? {
        switch handle.kind {
        case .pathPoint, .cagePoint, .anchor:
            let ray = view.ray(through: point)
            guard let hit = intersect(ray, planePoint: handle.position, normal: view.forward) else { return nil }
            return .cameraPlane(plane: handle.position, normal: view.forward, offset: handle.position - hit)
        case .section(let i):
            guard let sections = MeshBuildHandleEdits.sections(of: target.part), sections.indices.contains(i) else { return nil }
            let frames = MeshBuildHandleEdits.sectionFrames(of: target.part)
            guard frames.indices.contains(i) else { return nil }
            let axis = MeshBuildHandleEdits.loftAxis(target.part)
            // Along the axis, or along the spine's direction there (`at` is then a fraction of its length).
            let c = frames[i].center, direction = frames[i].forward
            guard let s = lineParameter(view.ray(through: point), origin: c, direction: direction, matrix: target.matrix) else { return nil }
            return .line(origin: c, direction: direction, start: s, value: sections[i].at.split(axis).along,
                         scale: 1 / max(frames[i].metersPerAt, 1e-6))
        case .sectionSize(let i, let k):
            guard let sections = MeshBuildHandleEdits.sections(of: target.part), sections.indices.contains(i) else { return nil }
            let frames = MeshBuildHandleEdits.sectionFrames(of: target.part)
            guard frames.indices.contains(i) else { return nil }
            let c = frames[i].center
            let (direction, extent) = sizeDirection(sections[i], frame: frames[i], component: k)
            guard let s = lineParameter(view.ray(through: point), origin: c, direction: direction, matrix: target.matrix) else { return nil }
            return .line(origin: c, direction: direction, start: s, value: MeshBuildHandleEdits.sectionSize(sections[i])[k], scale: 1 / extent)
        }
    }

    private func update(_ drag: Drag, pointer: ViewportPointer, view: ViewportProjection, context: ViewportToolContext) {
        guard let workspace, let builder = workspace.builder, let target = target(), target.name == drag.part else { return }
        let inverse = target.matrix.inverse
        let step = context.snapping ? context.snapSteps.translateStep : 0
        switch drag.mode {
        case .cameraPlane(let plane, let normal, let offset):
            guard let hit = intersect(view.ray(through: pointer.position), planePoint: plane, normal: normal), drag.kind.isPoint else { return }
            var raw = transform(inverse, hit + offset)
            if step > 0 { raw = MeshBuildHandleEdits.snap(raw, step: step) }
            movePoint(drag, to: raw, builder: builder)
        case .gizmo:
            _ = gizmo.handle(pointer, view: view, world: proxyWorld, selection: [proxy], primary: proxy)
            guard drag.kind.isPoint, let position = proxyWorld.get(Transform.self, for: proxy)?.position else { return }
            movePoint(drag, to: transform(inverse, position), builder: builder)
        case .line(let origin, let direction, let start, let value, let scale):
            guard let s = lineParameter(view.ray(through: pointer.position), origin: origin, direction: direction, matrix: target.matrix) else { return }
            var v = value + (s - start) * scale
            if step > 0 { v = MeshBuildHandleEdits.snap(v, step: step) }
            switch drag.kind {
            case .section(let i):
                builder.liveEditPart(drag.part) { MeshBuildHandleEdits.moveSection(i, along: v, in: &$0) }
            case .sectionSize(let i, let k):
                builder.liveEditPart(drag.part) { MeshBuildHandleEdits.resizeSection(i, component: k, to: max(v, 0), in: &$0) }
            case .pathPoint, .cagePoint, .anchor:
                break
            }
        }
    }

    /// Moves the dragged path or cage point to `raw` (meters as written).
    private func movePoint(_ drag: Drag, to raw: Vec3, builder: MeshBuilderView) {
        switch drag.kind {
        case .pathPoint(let i): builder.liveEditPart(drag.part) { MeshBuildHandleEdits.movePathPoint(i, to: raw, in: &$0) }
        case .cagePoint(let i): builder.liveEditPart(drag.part) { MeshBuildHandleEdits.moveCagePoint(i, to: raw, in: &$0) }
        case .anchor(let i):
            builder.liveEditPart(drag.part) { part in
                let names = MeshBuildRelationEdits.anchorNames(of: part)
                guard names.indices.contains(i), var anchor = part.anchors?[names[i]] else { return }
                anchor.position = MeshBuildRelationEdits.anchorPosition(raw: raw, size: part.size)
                part.anchors?[names[i]] = anchor
            }
        default: break
        }
    }

    // MARK: Buttons

    /// What the toolbar's handle buttons say about the selection ("Point 2 of 5"), nil with none.
    var selectionTitle: String? {
        guard let selected, let target = target(), target.name == selected.part else { return nil }
        switch selected.kind {
        case .pathPoint(let i): return "Point \(i + 1) of \(MeshBuildHandleEdits.pathPoints(of: target.part)?.count ?? 0)"
        case .section(let i), .sectionSize(let i, _): return "Section \(i + 1) of \(MeshBuildHandleEdits.sections(of: target.part)?.count ?? 0)"
        case .cagePoint(let i): return "Cage point \(i) (of 0-\((MeshBuildHandleEdits.cagePoints(of: target.part)?.count ?? 1) - 1))"
        case .anchor(let i):
            let names = MeshBuildRelationEdits.anchorNames(of: target.part)
            return names.indices.contains(i) ? "Anchor \(names[i])" : nil
        }
    }

    /// Whether the selection can be deleted / moved by `step`.
    func canRemove() -> Bool {
        guard let selected, let target = target() else { return false }
        if case .cagePoint = selected.kind { return false }  // faces name points by index: no removing
        if case .anchor = selected.kind { return true }
        if case .pathPoint = selected.kind { return (MeshBuildHandleEdits.pathPoints(of: target.part)?.count ?? 0) > MeshBuildHandleEdits.minimumPathPoints }
        return (MeshBuildHandleEdits.sections(of: target.part)?.count ?? 0) > MeshBuildHandleEdits.minimumSections
    }

    /// The selected cage point, nil when the selection is something else.
    var selectedCagePoint: Int? {
        guard let selected, case .cagePoint(let i) = selected.kind else { return nil }
        return i
    }

    /// Extrudes the faces around the selected cage point, or cuts a loop through it (one undo step).
    func cageOperation(extrude: Bool) {
        guard drag == nil, let selected, let i = selectedCagePoint, let builder = workspace?.builder,
              builder.selectedPart == selected.part else { return }
        builder.updatePart(selected.part, label: extrude ? "Extrude Cage Faces" : "Insert Cage Loop") { part in
            if extrude { MeshBuildHandleEdits.extrudeAroundCagePoint(i, in: &part) } else { MeshBuildHandleEdits.insertLoopAtCagePoint(i, in: &part) }
        }
    }

    /// Whether Insert works on the selection (not on cage points).
    func canInsert() -> Bool {
        guard let selected else { return false }
        if case .cagePoint = selected.kind { return false }
        if case .anchor = selected.kind { return false }
        return true
    }

    func canReorder(by step: Int) -> Bool {
        guard let selected, let target = target() else { return false }
        if case .cagePoint = selected.kind { return false }
        if case .anchor = selected.kind { return false }
        let count = if case .pathPoint = selected.kind { MeshBuildHandleEdits.pathPoints(of: target.part)?.count ?? 0 } else {
            MeshBuildHandleEdits.sections(of: target.part)?.count ?? 0
        }
        return (0..<count).contains(selected.kind.index + step)
    }

    /// Inserts a point (halfway along the curve to the next) or section after the selection and selects it.
    func insertAfterSelection() {
        edit(label: { if case .pathPoint = $0 { "Insert Path Point" } else { "Insert Section" } }) { kind, part in
            if case .pathPoint(let i) = kind { return MeshBuildHandleEdits.insertPathPoint(after: i, in: &part).map(Kind.pathPoint) }
            return MeshBuildHandleEdits.insertSection(after: kind.index, in: &part).map(Kind.section)
        }
    }

    func removeSelection() {
        if let selected, case .anchor(let i) = selected.kind, drag == nil, let builder = workspace?.builder, builder.selectedPart == selected.part {
            builder.updatePart(selected.part, label: "Remove Anchor") { part in
                let names = MeshBuildRelationEdits.anchorNames(of: part)
                if names.indices.contains(i) { MeshBuildRelationEdits.removeAnchor(names[i], from: &part) }
            }
            self.selected = nil
            return
        }
        edit(label: { if case .pathPoint = $0 { "Remove Path Point" } else { "Remove Section" } }) { kind, part in
            if case .pathPoint(let i) = kind { return MeshBuildHandleEdits.removePathPoint(i, in: &part).map(Kind.pathPoint) }
            return MeshBuildHandleEdits.removeSection(kind.index, in: &part).map(Kind.section)
        }
    }

    func reorderSelection(by step: Int) {
        edit(label: { if case .pathPoint = $0 { "Reorder Path Point" } else { "Reorder Section" } }) { kind, part in
            if case .pathPoint(let i) = kind { return MeshBuildHandleEdits.reorderPathPoint(i, by: step, in: &part).map(Kind.pathPoint) }
            return MeshBuildHandleEdits.reorderSection(kind.index, by: step, in: &part).map(Kind.section)
        }
    }

    /// One undo step changing the selected part; `change` returns the handle to select after it.
    private func edit(label: (Kind) -> String, _ change: (Kind, inout MeshBuildPart) -> Kind?) {
        guard drag == nil, let selected, let builder = workspace?.builder, builder.selectedPart == selected.part else { return }
        if case .cagePoint = selected.kind { return }
        if case .anchor = selected.kind { return }
        var next: Kind?
        builder.updatePart(selected.part, label: label(selected.kind)) { part in next = change(selected.kind, &part) }
        if let next { self.selected = (selected.part, next) }
    }

    // MARK: Drawing

    func draw(into debugDraw: DebugDraw, context: ViewportToolContext) {
        draw(into: debugDraw, gizmoDraw: debugDraw, context: context)
    }

    /// The path or sections and their handles into `overlay`, the selected point's gizmo into `gizmoDraw`.
    func draw(into overlay: DebugDraw, gizmoDraw: DebugDraw, context: ViewportToolContext) {
        guard let target = target() else { return }
        let view = ViewportProjection(context.view, size: context.viewportSize, pixelScale: context.pixelScale)
        let upp = { (p: Vec3) in self.unitsPerPoint(at: p, view: view) }
        let line = DebugDraw.Style(width: 2, depth: .onTop)
        let pathColor = Vec4(0.25, 0.85, 1, 0.9), ringColor = Vec4(1, 0.7, 0.25, 0.85)
        let m = target.matrix
        if let points = MeshBuildHandleEdits.pathPoints(of: target.part) {
            let curve = MeshBuildHandleEdits.pathCurve(points, closed: MeshBuildHandleEdits.pathIsClosed(target.part),
                                                       straight: MeshBuildHandleEdits.pathCurveIsStraight(target.part))
            overlay.polyline(curve.map { transform(m, $0) }, color: pathColor, style: line)
            // Thin lines between the control points, so the order reads where the curve passes near them.
            overlay.polyline(points.map { transform(m, $0) }, closed: MeshBuildHandleEdits.pathIsClosed(target.part),
                             color: Vec4(1, 1, 1, 0.25), style: DebugDraw.Style(width: 1, depth: .onTop))
        }
        if let wire = MeshBuildHandleEdits.cageWireframe(of: target.part), let world = workspace?.partMatrix(target.name) {
            // The cage over the smooth surface (its points are already scaled by size).
            let cageLine = DebugDraw.Style(width: 1, depth: .onTop)
            let points = wire.points.map { transform(world, $0) }
            for (a, b) in wire.edges { overlay.polyline([points[a], points[b]], color: Vec4(0.55, 0.9, 1, 0.55), style: cageLine) }
            let creased = target.part.creases ?? []
            let size = target.part.size
            let raw = MeshBuildHandleEdits.cagePoints(of: target.part) ?? []
            for c in creased where raw.indices.contains(c.a) && raw.indices.contains(c.b) {
                let color = Vec4(1, 0.45, 0.3, 0.6 + 0.04 * min(c.sharpness, 10))
                overlay.polyline([transform(world, raw[c.a] * size), transform(world, raw[c.b] * size)], color: color, style: line)
            }
        }
        if let sections = MeshBuildHandleEdits.sections(of: target.part) {
            let axis = MeshBuildHandleEdits.loftAxis(target.part)
            let frames = MeshBuildHandleEdits.sectionFrames(of: target.part)
            let centers = frames.map(\.center)
            if target.part.path == nil, centers.count == sections.count {  // a spine draws its own curve above
                let order = centers.indices.sorted { sections[$0].at.split(axis).along < sections[$1].at.split(axis).along }
                overlay.polyline(order.map { transform(m, centers[$0]) }, color: pathColor, style: line)
            }
            for (i, section) in sections.enumerated() where frames.indices.contains(i) {
                let f = frames[i]
                let ring = MeshBuildHandleEdits.sectionOutline(section).map { p -> Vec3 in
                    transform(m, f.center + f.across * p.x + f.other * p.y)
                }
                let isSelected = selected?.part == target.name && selected?.kind.index == i
                overlay.polyline(ring, closed: true, color: isSelected ? Vec4(1, 0.9, 0.3, 1) : ringColor, style: line)
            }
        }
        for handle in handles(of: target, unitsPerPoint: upp) {
            let isSelected = selected?.part == target.name && selected?.kind == handle.kind
            let isHovered = hovered == handle.kind
            let color: Vec4 = isSelected ? Vec4(1, 0.85, 0.1, 1) : isHovered ? Vec4(1, 1, 1, 1)
                : { switch handle.kind {
                    case .sectionSize: Vec4(1, 0.6, 0.2, 1)
                    case .anchor: Vec4(1, 0.4, 0.85, 1)
                    default: Vec4(0.3, 0.85, 1, 1)
                } }()
            let radius = upp(handle.position) * (isSelected || isHovered ? 6 : 5)
            let normal = normalize(view.eye - handle.position)
            if case .anchor(let i) = handle.kind {
                drawAnchorNormal(i, at: handle.position, target: target, length: upp(handle.position) * 18, into: overlay)
            }
            if case .sectionSize = handle.kind {
                // A square on the ring's edge.
                let r = radius * 0.9
                let right = normalize(cross(normal, abs(normal.y) < 0.95 ? Vec3(0, 1, 0) : Vec3(1, 0, 0))), up = cross(right, normal)
                let p = handle.position
                overlay.quad(p - right * r - up * r, p + right * r - up * r, p + right * r + up * r, p - right * r + up * r, color: color, depth: .onTop)
                overlay.polyline([p - right * r - up * r, p + right * r - up * r, p + right * r + up * r, p - right * r + up * r], closed: true,
                                 color: Vec4(0, 0, 0, 0.8), style: DebugDraw.Style(width: 1, depth: .onTop))
            } else {
                overlay.disc(center: handle.position, normal: normal, radius: radius, color: color, segments: 16, depth: .onTop)
                overlay.circle(center: handle.position, normal: normal, radius: radius, color: Vec4(0, 0, 0, 0.8), segments: 16,
                               style: DebugDraw.Style(width: 1, depth: .onTop))
            }
        }
        if isPointSelected(target) {
            placeProxy(target)
            gizmo.mode = .translate
            gizmo.draw(into: gizmoDraw, view: view, world: proxyWorld, selection: [proxy], primary: proxy)
        }
    }

    // MARK: Geometry

    private func hit(_ point: Vec2, target: Target, view: ViewportProjection) -> Handle? {
        var best: (handle: Handle, distance: Float)?
        for handle in handles(of: target, unitsPerPoint: { self.unitsPerPoint(at: $0, view: view) }) {
            guard let p = view.project(handle.position) else { continue }
            let d = length(Vec3(p - point, 0))
            // Size squares win ties with a center under them (a section shrunk to a point).
            let bias: Float = { if case .sectionSize = handle.kind { -0.5 } else { 0 } }()
            if d <= pickRadius, best == nil || d + bias < best!.distance { best = (handle, d + bias) }
        }
        return best?.handle
    }

    /// World units per viewport point at `p`.
    func unitsPerPoint(at p: Vec3, view: ViewportProjection) -> Float {
        let right = normalize(Vec3(view.view.c0.x, view.view.c1.x, view.view.c2.x))
        let d = max(length(p - view.eye), 1e-3) * 0.1
        guard let a = view.project(p), let b = view.project(p + right * d) else { return d / 10 }
        let pixels = length(Vec3(b - a, 0))
        return pixels > 1e-6 ? d / pixels : d / 10
    }

    private func intersect(_ ray: Ray, planePoint: Vec3, normal: Vec3) -> Vec3? {
        let denominator = dot(ray.direction, normal)
        guard abs(denominator) > 1e-6 else { return nil }
        return ray.point(at: dot(planePoint - ray.origin, normal) / denominator)
    }

    /// Where along the raw-space line (`origin` + s `direction`) the ray passes closest, in s.
    private func lineParameter(_ ray: Ray, origin: Vec3, direction: Vec3, matrix: Mat4) -> Float? {
        let inverse = matrix.inverse
        let o = transform(inverse, ray.origin), d = transformDirection(inverse, ray.direction)
        let u = direction, w0 = origin - o
        let a = dot(u, u), b = dot(u, d), c = dot(d, d), dd = dot(u, w0), e = dot(d, w0)
        let denominator = a * c - b * b
        guard abs(denominator) > 1e-9 * max(a * c, 1e-12) else { return nil }
        return (b * e - c * dd) / denominator
    }
}

private func transform(_ m: Mat4, _ p: Vec3) -> Vec3 {
    let r = m * Vec4(p, 1)
    return Vec3(r.x, r.y, r.z) / (abs(r.w) > 1e-12 ? r.w : 1)
}

private func transformDirection(_ m: Mat4, _ v: Vec3) -> Vec3 {
    let r = m * Vec4(v, 0)
    return Vec3(r.x, r.y, r.z)
}
