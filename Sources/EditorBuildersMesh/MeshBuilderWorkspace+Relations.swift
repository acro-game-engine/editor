import EditorCore
import Engine
import Foundation

// Relations in the Mesh Builder's view (MeshBuildRelationEdits.swift has the rules):
//
// - Dragging an attached part with the Move gizmo slides it over its target: every frame the
//   gizmo's position is projected onto the target (the part shows where the build will put it,
//   turning with the surface when aligned), and on release the new `at` / `near` / `offset` is
//   written as one undo step. Esc puts it back as for any gizmo drag. Rotate writes `rotation`
//   in the attachment's frame; Scale only grows `size`.
// - "Add anchor on surface" (the Anchors rows): the next click on the selected part adds an
//   anchor where it lands, with the surface's normal.
// - Anchors draw as pink dots (MeshBuilderHandles.swift) with a tick along their normal.

extension MeshBuilderWorkspace {
    /// A Move drag of an attached part in progress.
    struct AttachDrag {
        var part: String
        var start: MeshBuildRelationEdits.AttachDragStart
        /// The target's surface in the model's space (nil on an anchor).
        var target: MeshSurfaceBVH?
        /// The part's parent's world matrix and rotation.
        var parent: Mat4
        var parentRotation: Quat
        /// The part's local rotation as the build placed it.
        var startRotation: Quat
        /// The last place that met the target.
        var last: MeshBuildRelationEdits.AttachDragResult?
        /// The gizmo's last position (local) and the transform written over it.
        var raw: Vec3?
        var shown: Transform?
    }

    /// Runs `body` with the project's include loader (so included parts are there).
    func withIncludes<T>(_ body: () -> T) -> T {
        guard MeshBuild.includeLoader == nil, let loader = session.meshBuildIncludeLoader else { return body() }
        return MeshBuild.$includeLoader.withValue(loader, operation: body)
    }

    /// The selected part when it is attached (and in the file).
    private var attachedSelection: (name: String, part: MeshBuildPart, entity: Entity)? {
        guard let builder, let name = builder.selectedPart, copySources[name] == nil,
              let part = builder.editingBuild.parts.first(where: { $0.name == name }), part.attach != nil,
              let entity = partEntities[name] else { return nil }
        return (name, part, entity)
    }

    private func makeAttachDrag(_ name: String, part: MeshBuildPart, entity: Entity) -> AttachDrag? {
        guard let builder else { return nil }
        let build = builder.editingBuild
        let expansion = withIncludes { build.expansion() }
        guard let attachment = expansion.attached.first(where: { $0.part == name }), let attach = part.attach else { return nil }
        let parent = world.parent(of: entity).map { world.get(GlobalTransform.self, for: $0)?.matrix ?? world.worldMatrix(of: $0) } ?? .identity
        let (targetName, anchor) = MeshBuildRelationEdits.target(of: part, in: Set(expansion.build.parts.map(\.name)))
        var surface: MeshSurfaceBVH?
        if anchor == nil {
            guard let placed = withIncludes({ build.placedParts() }).first(where: { $0.name == targetName }), let g = placed.geometry else { return nil }
            surface = MeshSurfaceBVH(g, matrix: placed.matrix)
            if surface == nil { return nil }
        }
        let start = MeshBuildRelationEdits.AttachDragStart(attach: attach, point: attachment.point, normal: attachment.normal,
                                                           center: point(parent, attachment.position), anchored: anchor != nil)
        return AttachDrag(part: name, start: start, target: surface, parent: parent, parentRotation: Quat(rotationMatrix: parent),
                          startRotation: Quat(eulerDegrees: attachment.rotation ?? part.rotation))
    }

    /// The transform that shows `result` (the part's local transform, `base` for the rest).
    private func shown(_ result: MeshBuildRelationEdits.AttachDragResult, drag: AttachDrag, base: Transform) -> Transform {
        var t = base
        t.position = point(drag.parent.inverse, result.center)
        if MeshBuildRelationEdits.isAligned(result.attach) {
            t.rotation = (drag.parentRotation.inverse * result.turn * drag.parentRotation * drag.startRotation).normalized
        }
        return t
    }

    /// Call each frame after the view's pointer: while the Move gizmo drags an attached part, the
    /// part is shown on its target where the drag would put it.
    func followAttachedDrag(wasDragging: Bool) {
        guard transformTool?.isDragging == true, session.tool == .move, let selection = attachedSelection,
              let t = world.get(Transform.self, for: selection.entity) else {
            if !wasDragging { attachDrag = nil }
            return
        }
        let (name, part, entity) = selection
        if attachDrag?.part != name { attachDrag = makeAttachDrag(name, part: part, entity: entity) }
        guard var drag = attachDrag else { return }
        // The gizmo writes only when its position changes: otherwise the part still shows our place.
        let raw = drag.shown == t ? (drag.raw ?? t.position) : t.position
        drag.raw = raw
        if let result = MeshBuildRelationEdits.dragAttached(drag.start, to: point(drag.parent, raw), target: drag.target) { drag.last = result }
        if let result = drag.last {
            let placed = shown(result, drag: drag, base: t)
            world.add(placed, to: entity)
            drag.shown = placed
        }
        attachDrag = drag
    }

    /// Writes a finished gizmo drag of an attached part (one undo step). False when the
    /// selection isn't an attached part (the plain gizmo edit applies).
    func commitAttachedDrag() -> Bool {
        defer { attachDrag = nil }
        guard let builder, let selection = attachedSelection, let t = world.get(Transform.self, for: selection.entity) else { return false }
        let (name, part, entity) = selection
        switch session.tool {
        case .move:
            guard let drag = attachDrag?.part == name ? attachDrag : makeAttachDrag(name, part: part, entity: entity) else { return true }
            let raw = drag.shown == t ? (drag.raw ?? t.position) : t.position
            guard let result = MeshBuildRelationEdits.dragAttached(drag.start, to: point(drag.parent, raw), target: drag.target) ?? drag.last
            else { return true }
            world.add(shown(result, drag: drag, base: t), to: entity)
            builder.updatePart(name, label: "Move Attached Part") { p in
                p.attach = result.attach
                p.position = MeshBuildRelationEdits.tidy(point(drag.parent.inverse, result.center))
            }
        case .rotate:
            guard let attach = part.attach else { return true }
            var rotation = MeshBuildRelationEdits.tidy(t.rotation.eulerDegrees, 1e4)
            if MeshBuildRelationEdits.isAligned(attach) {
                let expansion = withIncludes { builder.editingBuild.expansion() }
                guard let attachment = expansion.attached.first(where: { $0.part == name }) else { return true }
                let parent = world.parent(of: entity).map { world.get(GlobalTransform.self, for: $0)?.matrix ?? world.worldMatrix(of: $0) } ?? .identity
                rotation = MeshBuildRelationEdits.alignedRotation(world: (Quat(rotationMatrix: parent) * t.rotation).normalized,
                                                                  normal: attachment.normal, axis: attach.axis)
            }
            builder.updatePart(name, label: "Rotate Attached Part") { $0.rotation = rotation }
        case .scale:
            guard t.scale != Vec3(1, 1, 1) else { return true }
            builder.updatePart(name, label: "Scale Attached Part") { $0.size *= Vec3(abs(t.scale.x), abs(t.scale.y), abs(t.scale.z)) }
        }
        return true
    }

    // MARK: Anchors

    /// Adds an anchor to the selected part where the ray through `position` (view points) meets
    /// its surface, with the surface's normal (one undo step). True: the click is used.
    func addAnchorOnSurface(at position: Vec2, view: ViewportProjection) -> Bool {
        guard let builder, let name = builder.selectedPart else { return false }
        let build = builder.editingBuild
        guard let placed = withIncludes({ build.placedParts() }).first(where: { $0.name == name }), let g = placed.geometry,
              let surface = MeshSurfaceBVH(g, matrix: placed.matrix) else {
            session.log.warning("Add Anchor: \(name) has no surface to put an anchor on (add one with Add instead)")
            return true
        }
        let ray = view.ray(through: position)
        guard let hit = surface.firstHit(from: ray.origin, direction: ray.direction) else {
            session.log.warning("Add Anchor: the click missed \(name); click on its surface")
            return true
        }
        let inverse = placed.matrix.inverse
        let local = point(inverse, ray.origin + ray.direction * hit.t)
        let n = inverse * Vec4(surface.normals[hit.triangle], 0)
        let normal = Vec3(n.x, n.y, n.z)
        builder.updatePart(name, label: "Add Anchor") { part in
            MeshBuildRelationEdits.addAnchor(MeshBuildAnchor(position: MeshBuildRelationEdits.tidy(local),
                                                             normal: length(normal) > 1e-6 ? MeshBuildRelationEdits.tidy(normalize(normal), 1e4) : nil),
                                             to: &part)
        }
        return true
    }
}

extension MeshBuildHandleTool {
    /// A tick from anchor `i` along its normal (when it has one).
    func drawAnchorNormal(_ i: Int, at position: Vec3, target: Target, length size: Float, into overlay: DebugDraw) {
        let names = MeshBuildRelationEdits.anchorNames(of: target.part)
        guard names.indices.contains(i), let n = target.part.anchors?[names[i]]?.normal, length(n) > 1e-9,
              let world = workspace?.partMatrix(target.name) else { return }
        let d = world * Vec4(normalize(n), 0)
        let direction = Vec3(d.x, d.y, d.z)
        guard length(direction) > 1e-9 else { return }
        overlay.polyline([position, position + normalize(direction) * size], color: Vec4(1, 0.4, 0.85, 1),
                         style: DebugDraw.Style(width: 2, depth: .onTop))
    }
}

private func point(_ m: Mat4, _ p: Vec3) -> Vec3 {
    let r = m * Vec4(p, 1)
    return Vec3(r.x, r.y, r.z) / (abs(r.w) > 1e-12 ? r.w : 1)
}
