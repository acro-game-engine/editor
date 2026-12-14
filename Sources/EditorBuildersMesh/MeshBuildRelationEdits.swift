import Engine
import Foundation

// The edits behind the Mesh Builder's relation rows and drags (MeshBuilderView+Relations.swift,
// MeshBuilderWorkspace+Relations.swift): an attached part dragged over its target, Detach,
// anchors added, renamed and removed, and the files an include part may draw. Pure functions on
// parts and builds, so the tests run them without a window; the callers make each one undo step.
//
// Dragging an attached part (the Move gizmo) slides it over its target instead of writing a
// `position` the next build would replace:
//
// - The drag's part of the move along the surface normal where the part sits (the start's)
//   adds to `offset`.
// - The rest slides the surface point by the same amount and is projected back onto the target
//   the way the attachment reads it: with `at` fractions, the slid point's place across the
//   target's box on the two axes across the view from `from` (clamped 0–1) becomes the new `at`;
//   with `near` and `from`, the slid point becomes `near`; with `near` alone (the closest point),
//   the closest surface point to it becomes `near`. An anchor attachment keeps its anchor (only
//   `offset` changes).
// - The part's center is then that surface point, out along its normal by the offset (and a
//   `flush` part's reach, as at the start). An aligned part (`align: "normal"`) turns with the
//   normal. Where the slid line misses the target the last place that met it is kept.
// - The Rotate gizmo writes `rotation`: for an aligned part in the turned frame (about the part's
//   own axes after its `axis` is turned to the normal), as the attachment applies it.

enum MeshBuildRelationEdits {
    // MARK: Attach geometry (as EngineMeshBuild/MeshBuildAttach.swift works it out)

    /// The two world axes across a view along `d`, as seen: [x, y] from the front or back, [z, y]
    /// from a side, [x, z] from above or below (`MeshBuildAttach.acrossAxes`).
    static func acrossAxes(_ d: Vec3) -> [Int] {
        let a = Vec3(abs(d.x), abs(d.y), abs(d.z))
        let main = a.x >= a.y && a.x >= a.z ? 0 : a.y >= a.z ? 1 : 2
        return main == 0 ? [2, 1] : main == 1 ? [0, 2] : [0, 1]
    }

    /// The names of `acrossAxes(d)` ("x", "y", "z").
    static func acrossAxisNames(_ d: Vec3) -> [String] { acrossAxes(d).map { ["x", "y", "z"][$0] } }

    /// The part axis `align` turns to the normal ("y" by default), nil for an unknown name.
    static func axisVector(_ name: String?) -> Vec3? {
        guard let name = name?.lowercased().trimmingCharacters(in: .whitespaces), !name.isEmpty else { return Vec3(0, 1, 0) }
        let sign: Float = name.hasPrefix("-") ? -1 : 1
        switch name.trimmingCharacters(in: CharacterSet(charactersIn: "+-")) {
        case "x": return Vec3(sign, 0, 0)
        case "y": return Vec3(0, sign, 0)
        case "z": return Vec3(0, 0, sign)
        default: return nil
        }
    }

    /// The shortest turn taking unit `a` to unit `b` (the attachment's).
    static func arc(_ a: Vec3, _ b: Vec3) -> Quat {
        let d = dot(a, b)
        if d > 0.999999 { return .identity }
        if d < -0.999999 {
            var perpendicular = cross(a, Vec3(1, 0, 0))
            if length(perpendicular) < 1e-3 { perpendicular = cross(a, Vec3(0, 0, 1)) }
            return Quat(angle: .pi, axis: normalize(perpendicular))
        }
        return Quat(angle: acosf(max(-1, min(1, d))), axis: normalize(cross(a, b)))
    }

    static func isAligned(_ attach: MeshBuildAttach) -> Bool { attach.align?.lowercased() == "normal" }

    /// The target part an attachment names and the anchor on it (nil: a surface point).
    /// `parts` are the names that exist (the file's, copies and included parts).
    static func target(of part: MeshBuildPart, in parts: Set<String>) -> (part: String, anchor: String?) {
        let attach = part.attach ?? MeshBuildAttach()
        var name = attach.to.flatMap { $0.isEmpty ? nil : $0 } ?? part.parent
        var anchor: String?
        if case .anchor(let a) = attach.at { anchor = a }
        if !parts.contains(name), let dot = name.lastIndex(of: ".") {
            let owner = String(name[..<dot]), a = String(name[name.index(after: dot)...])
            if parts.contains(owner), !a.isEmpty {
                name = owner
                anchor = a
            }
        }
        return (name, anchor)
    }

    /// Where an attached part was when a drag began, in the model's space.
    struct AttachDragStart: Equatable {
        var attach: MeshBuildAttach
        /// The surface (or anchor) point and normal the build worked out.
        var point: Vec3
        var normal: Vec3
        /// The part's center.
        var center: Vec3
        /// On an anchor: the drag only changes `offset`.
        var anchored: Bool
    }

    struct AttachDragResult: Equatable {
        var attach: MeshBuildAttach
        var point: Vec3
        var normal: Vec3
        /// The part's new center, in the model's space.
        var center: Vec3
        /// The turn of an aligned part from its start (identity when not aligned or the normal is the same).
        var turn: Quat
    }

    /// The attachment after its part's center is dragged from `start.center` to `center` (see the
    /// notes at the top); `target` is the target's surface in the model's space (unused on an
    /// anchor). Nil when the slid point doesn't meet the target.
    static func dragAttached(_ start: AttachDragStart, to center: Vec3, target: MeshSurfaceBVH?) -> AttachDragResult? {
        let n0 = length(start.normal) > 1e-9 ? normalize(start.normal) : Vec3(0, 1, 0)
        let delta = center - start.center
        let along = dot(delta, n0)
        let oldOffset = start.attach.offset ?? 0
        let reach = dot(start.center - start.point, n0) - oldOffset  // what `flush` adds (0 without it)
        var attach = start.attach
        let offset = round(oldOffset + along, 1e5)
        attach.offset = offset == 0 ? nil : offset
        var point = start.point, normal = n0
        let slid = start.point + (delta - n0 * along)
        if !start.anchored {
            guard let target else { return nil }
            if attach.from == nil, attach.near != nil {
                guard let c = target.closestPoint(to: slid) else { return nil }
                point = c.point
                normal = target.normals[c.triangle]
                attach.near = tidy(point)
            } else {
                guard let toViewer = (attach.from ?? .named("top")).direction else { return nil }
                var through = (target.lo + target.hi) / 2
                if attach.near != nil {
                    through = tidy(slid)
                    attach.near = through
                } else {
                    var uv = Vec2(0.5, 0.5)
                    for (k, axis) in acrossAxes(toViewer).enumerated() {
                        let extent = target.hi[axis] - target.lo[axis]
                        let f = extent > 1e-9 ? (slid[axis] - target.lo[axis]) / extent : 0.5
                        uv[k] = round(min(max(f, 0), 1), 1e4)
                        through[axis] = target.lo[axis] + extent * uv[k]
                    }
                    attach.at = .fractions(uv)
                }
                let distance = length(target.hi - target.lo) + length(through - (target.lo + target.hi) / 2) + 1
                let origin = through + toViewer * distance
                guard let hit = target.firstHit(from: origin, direction: -toViewer, maxDistance: distance * 2) else { return nil }
                point = origin - toViewer * hit.t
                normal = target.normals[hit.triangle]
            }
        }
        var turn = Quat.identity
        if isAligned(attach), let axis = axisVector(attach.axis) {
            turn = (arc(axis, normal) * arc(axis, n0).inverse).normalized
        }
        return AttachDragResult(attach: attach, point: point, normal: normal, center: point + normal * ((attach.offset ?? 0) + reach),
                                turn: turn)
    }

    /// The `rotation` an aligned part is written with so it ends up turned `world` (the model's
    /// space) on a surface with `normal`: the turn after its axis is turned to the normal.
    static func alignedRotation(world: Quat, normal: Vec3, axis: String?) -> Vec3 {
        guard let a = axisVector(axis), length(normal) > 1e-9 else { return world.eulerDegrees }
        return tidy((arc(a, normalize(normal)).inverse * world).normalized.eulerDegrees, 1e4)
    }

    /// The part with its attachment baked in (`attachment`: the build's report for it): the
    /// worked-out position (and rotation when aligned) written, `attach` removed.
    static func detached(_ part: MeshBuildPart, attachment: MeshBuildAttachment?) -> MeshBuildPart {
        var p = part
        if let attachment {
            p.position = attachment.position
            if let rotation = attachment.rotation { p.rotation = rotation }
        }
        p.attach = nil
        return p
    }

    // MARK: Anchors

    /// A part's anchor names, sorted (the order the rows and handles use).
    static func anchorNames(of part: MeshBuildPart) -> [String] { (part.anchors ?? [:]).keys.sorted() }

    /// Whether `name` can name an anchor ("Part.Anchor" splits at the last dot, so no dots).
    static func isValidAnchorName(_ name: String) -> Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !name.contains(".")
    }

    /// Adds an anchor to the part under a new name ("Anchor", "Anchor 2"…) and returns the name.
    @discardableResult
    static func addAnchor(_ anchor: MeshBuildAnchor, named base: String = "Anchor", to part: inout MeshBuildPart) -> String {
        var anchors = part.anchors ?? [:]
        var name = base, n = 2
        while anchors[name] != nil {
            name = "\(base) \(n)"
            n += 1
        }
        anchors[name] = anchor
        part.anchors = anchors
        return name
    }

    /// Removes the anchor (nil `anchors` when it was the last).
    static func removeAnchor(_ name: String, from part: inout MeshBuildPart) {
        part.anchors?[name] = nil
        if part.anchors?.isEmpty == true { part.anchors = nil }
    }

    /// Renames part `owner`'s anchor and every attachment naming it ("Owner.Old" targets and
    /// `at: "Old"` on Owner). False when the new name is taken, empty or has a dot.
    @discardableResult
    static func renameAnchor(_ old: String, to new: String, of owner: String, in build: inout MeshBuild) -> Bool {
        let new = new.trimmingCharacters(in: .whitespaces)
        guard isValidAnchorName(new), let i = build.parts.firstIndex(where: { $0.name == owner }),
              let anchor = build.parts[i].anchors?[old] else { return false }
        if new == old { return true }
        guard build.parts[i].anchors?[new] == nil else { return false }
        build.parts[i].anchors?[old] = nil
        build.parts[i].anchors?[new] = anchor
        for k in build.parts.indices {
            guard var attach = build.parts[k].attach else { continue }
            let to = attach.to.flatMap { $0.isEmpty ? nil : $0 } ?? build.parts[k].parent
            if to == "\(owner).\(old)" {
                attach.to = "\(owner).\(new)"
            } else if to == owner, case .anchor(let a) = attach.at, a == old {
                attach.at = .anchor(new)
            }
            build.parts[k].attach = attach
        }
        return true
    }

    /// An anchor position in the part's own space for a raw handle point (meters as written
    /// divided by `size`, as the handles keep points), and back.
    static func anchorRaw(_ position: Vec3, size: Vec3) -> Vec3 { position / handleScale(size) }
    static func anchorPosition(raw: Vec3, size: Vec3) -> Vec3 { tidy(raw * handleScale(size)) }

    static func handleScale(_ s: Vec3) -> Vec3 {
        Vec3(abs(s.x) > 1e-6 ? abs(s.x) : 1, abs(s.y) > 1e-6 ? abs(s.y) : 1, abs(s.z) > 1e-6 ? abs(s.z) : 1)
    }

    // MARK: Includes

    /// An include `build` value as a path under `Assets/`, lowercased (for comparing).
    static func includeKey(_ path: String) -> String {
        var p = path.trimmingCharacters(in: .whitespaces)
        if p.hasPrefix("Assets/") { p = String(p.dropFirst("Assets/".count)) }
        if p.hasPrefix("./") { p = String(p.dropFirst(2)) }
        return p.lowercased()
    }

    /// The `.meshbuild` files an include part in `current` may draw: every file in `includes`
    /// (path → the paths its include parts name) but `current` and the files that include
    /// `current`, directly or through others (drawing one would loop). Sorted.
    static func includeChoices(current: String, includes: [String: [String]]) -> [String] {
        var graph: [String: [String]] = [:]
        for (path, list) in includes { graph[includeKey(path), default: []] += list.map(includeKey) }
        let me = includeKey(current)
        func reaches(_ start: String) -> Bool {
            var seen: Set<String> = [], stack = [start]
            while let key = stack.popLast() {
                if key == me { return true }
                guard seen.insert(key).inserted else { continue }
                stack += graph[key] ?? []
            }
            return false
        }
        return includes.keys.filter { !reaches(includeKey($0)) }.sorted { $0.lowercased() < $1.lowercased() }
    }

    // MARK: Numbers

    static func round(_ x: Float, _ scale: Float) -> Float {
        let r = (x * scale).rounded() / scale
        return r == 0 ? 0 : r
    }

    static func tidy(_ v: Vec3, _ scale: Float = 1e5) -> Vec3 { Vec3(round(v.x, scale), round(v.y, scale), round(v.z, scale)) }
}
