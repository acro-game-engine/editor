import Engine
import Foundation

// The edits behind the Mesh Builder's viewport handles (MeshBuilderHandles.swift) and its 2D
// profile panel (MeshBuilderProfileEditor.swift): moving, inserting, deleting and reordering a
// sweep's path points, a loft's sections and a lathe's or extrude's profile points. Pure
// functions on a part, so the tests run them without a window; the callers wrap each in one
// undo step (`MeshBuilderView.updatePart`, or a live edit for drags).
//
// Values are the file's: path points and sections are meters as written (the mesh multiplies
// them by `size`), profiles are [x, y] meters. Handles read points only through `pathPoints` /
// `sections` / `profilePoints` and write through the `set…` functions here, so a new place a
// part keeps points (a loft `path`, say) only needs these helpers taught about it.

enum MeshBuildHandleEdits {
    // MARK: Path points

    /// The fewest points a path keeps.
    static let minimumPathPoints = 2

    /// The part's editable path (a sweep's or ribbon's `path`, or a loft's spine), nil when it has none.
    static func pathPoints(of part: MeshBuildPart) -> [Vec3]? {
        switch part.shape {
        case .sweep: part.path ?? []
        case .loft: part.path
        default: nil
        }
    }

    /// Whether the path joins its end back to its start.
    static func pathIsClosed(_ part: MeshBuildPart) -> Bool { part.shape == .sweep && (part.closed ?? false) }

    /// Whether the path is straight segments (else a smooth spline through the points).
    static func pathIsStraight(_ part: MeshBuildPart) -> Bool { part.straight ?? false }

    /// Writes `points` back as the part's path (and keeps `radii` the same length when it has them).
    static func setPathPoints(_ points: [Vec3], radii: [Float]? = nil, in part: inout MeshBuildPart) {
        guard part.shape == .sweep || (part.shape == .loft && part.path != nil) else { return }
        part.path = points
        if let radii, part.shape == .sweep { part.radii = radii.allSatisfy { $0 == 1 } ? nil : radii }
    }

    /// Whether the path is drawn straight: a sweep's `straight`; a loft's spine is always a smooth curve.
    static func pathCurveIsStraight(_ part: MeshBuildPart) -> Bool { part.shape == .sweep && pathIsStraight(part) }

    /// The per-point section sizes, one per point (missing ones are 1).
    static func pathRadii(of part: MeshBuildPart, count: Int) -> [Float] {
        let radii = part.radii ?? []
        return (0..<count).map { $0 < radii.count ? radii[$0] : 1 }
    }

    /// Moves point `i` to `p`.
    static func movePathPoint(_ i: Int, to p: Vec3, in part: inout MeshBuildPart) {
        guard var points = pathPoints(of: part), points.indices.contains(i) else { return }
        points[i] = p
        setPathPoints(points, in: &part)
    }

    /// Adds a point after `i`: halfway along the curve to the next point, or past the end
    /// continuing the last step (open paths). Returns its index.
    @discardableResult
    static func insertPathPoint(after i: Int, in part: inout MeshBuildPart) -> Int? {
        guard var points = pathPoints(of: part), !points.isEmpty, points.indices.contains(i) else { return nil }
        let closed = pathIsClosed(part), n = points.count
        let hadRadii = part.radii != nil
        var radii = pathRadii(of: part, count: n)
        let point: Vec3, k: Float
        if i == n - 1 && !closed {
            let step = n >= 2 ? points[n - 1] - points[n - 2] : Vec3(0, 0.2, 0)
            point = points[n - 1] + step
            k = radii[n - 1]
        } else {
            let j = (i + 1) % n
            point = pathCurveIsStraight(part) ? (points[i] + points[j]) / 2 : curvePoint(points, span: i, t: 0.5, closed: closed)
            k = (radii[i] + radii[j]) / 2
        }
        points.insert(point, at: i + 1)
        radii.insert(k, at: i + 1)
        setPathPoints(points, radii: hadRadii ? radii : nil, in: &part)
        return i + 1
    }

    /// Removes point `i` (a path keeps at least two). Returns the point to select next.
    @discardableResult
    static func removePathPoint(_ i: Int, in part: inout MeshBuildPart) -> Int? {
        guard var points = pathPoints(of: part), points.indices.contains(i), points.count > minimumPathPoints else { return nil }
        var radii = part.radii.map { _ in pathRadii(of: part, count: points.count) }
        points.remove(at: i)
        radii?.remove(at: i)
        setPathPoints(points, radii: radii, in: &part)
        return min(i, points.count - 1)
    }

    /// Swaps point `i` with its neighbour `step` (-1 earlier, +1 later) along the path, its
    /// section size going with it. Returns the point's new index.
    @discardableResult
    static func reorderPathPoint(_ i: Int, by step: Int, in part: inout MeshBuildPart) -> Int? {
        guard var points = pathPoints(of: part), points.indices.contains(i), points.indices.contains(i + step), step != 0 else { return nil }
        var radii = part.radii.map { _ in pathRadii(of: part, count: points.count) }
        points.swapAt(i, i + step)
        radii?.swapAt(i, i + step)
        setPathPoints(points, radii: radii, in: &part)
        return i + step
    }

    /// The path as drawn: the smooth curve through the points (centripetal Catmull-Rom, like the
    /// sweep), or the points themselves when straight.
    static func pathCurve(_ points: [Vec3], closed: Bool, straight: Bool, stepsPerSpan: Int = 12) -> [Vec3] {
        let n = points.count
        guard n >= 2 else { return points }
        if straight { return closed ? points + [points[0]] : points }
        var curve: [Vec3] = []
        let spans = closed ? n : n - 1
        for span in 0..<spans {
            for k in 0..<stepsPerSpan { curve.append(curvePoint(points, span: span, t: Float(k) / Float(stepsPerSpan), closed: closed)) }
        }
        curve.append(closed ? points[0] : points[n - 1])
        return curve
    }

    /// The point at `t` (0...1) along span `span` (from point `span` to the next) of the sweep's spline.
    static func curvePoint(_ points: [Vec3], span: Int, t: Float, closed: Bool) -> Vec3 {
        let n = points.count
        func point(_ i: Int) -> Vec3 {
            if closed { return points[((i % n) + n) % n] }
            if i < 0 { return points[0] * 2 - points[1] }
            if i >= n { return points[n - 1] * 2 - points[n - 2] }
            return points[i]
        }
        return centripetal(point(span - 1), point(span), point(span + 1), point(span + 2), t)
    }

    /// Centripetal Catmull-Rom between p1 and p2 (the same spline as `MeshGeometry.sweep`).
    static func centripetal(_ p0: Vec3, _ p1: Vec3, _ p2: Vec3, _ p3: Vec3, _ t: Float) -> Vec3 {
        func knot(_ ti: Float, _ a: Vec3, _ b: Vec3) -> Float { ti + max(length(b - a).squareRoot(), 1e-4) }
        let t0: Float = 0, t1 = knot(t0, p0, p1), t2 = knot(t1, p1, p2), t3 = knot(t2, p2, p3)
        let u = t1 + (t2 - t1) * t
        func lerp(_ a: Vec3, _ b: Vec3, _ ta: Float, _ tb: Float) -> Vec3 { a * ((tb - u) / (tb - ta)) + b * ((u - ta) / (tb - ta)) }
        let a1 = lerp(p0, p1, t0, t1), a2 = lerp(p1, p2, t1, t2), a3 = lerp(p2, p3, t2, t3)
        let b1 = lerp(a1, a2, t0, t2), b2 = lerp(a2, a3, t1, t3)
        return lerp(b1, b2, t1, t2)
    }

    // MARK: Cage points

    /// A cage's editable points (meters as written; a cage still on `from` gives its ready-made
    /// points, in the unit box that `size` stretches), nil when the part isn't a cage.
    static func cagePoints(of part: MeshBuildPart) -> [Vec3]? {
        guard part.shape == .cage else { return nil }
        return part.points ?? MeshBuildCage.start(part.from ?? MeshBuildCageStart()).points
    }

    /// The part as the viewport draws it: with its weld axes set like the expansion sets them.
    static func cageForDrawing(_ part: MeshBuildPart) -> MeshBuildPart {
        var part = part
        if part.weldsMirror { part.cageWeldAxes = part.mirror?.axes ?? [] }
        return part
    }

    /// The smoothed cage's edges (points in the part's space, meters with `size` applied): the
    /// welded cage when the part welds to its mirror image.
    static func cageWireframe(of part: MeshBuildPart) -> (points: [Vec3], edges: [(Int, Int)])? {
        guard part.shape == .cage else { return nil }
        var ignored: [String] = []
        guard let mesh = cageForDrawing(part).cageMesh(warnings: &ignored) else { return nil }
        return (mesh.cage.points, mesh.cage.edges)
    }

    /// Moves cage point `i` to `p` (raw: before `size`). A cage on `from` is written out first
    /// (its points in meters, size [1, 1, 1]). A point on a welded mirror plane stays on it.
    static func moveCagePoint(_ i: Int, to p: Vec3, in part: inout MeshBuildPart) {
        guard part.shape == .cage else { return }
        var p = p
        if part.points == nil {
            let size = Vec3(abs(part.size.x), abs(part.size.y), abs(part.size.z))
            part = part.materializingCage()
            p *= size
        }
        guard var points = part.points, points.indices.contains(i) else { return }
        let s = Vec3(abs(part.size.x), abs(part.size.y), abs(part.size.z))
        let scale = Vec3(s.x > 1e-6 ? s.x : 1, s.y > 1e-6 ? s.y : 1, s.z > 1e-6 ? s.z : 1)
        let drawn = cageForDrawing(part)
        let extent = max(Bounds(enclosing: points.map { $0 * scale }).halfExtent.max() * 2, 1e-3)
        for plane in drawn.cageWeldPlanes {
            let before = dot(plane.normal, points[i] * scale) + plane.offset
            guard abs(before) <= extent * 1e-4 + 1e-5 else { continue }
            let q = p * scale
            p = (q - plane.normal * (dot(plane.normal, q) + plane.offset)) / scale
        }
        points[i] = p
        part.points = points
    }

    /// Extrudes the cage faces around point `i` along their average normal by half its average
    /// edge length (MeshBuildCageOps.swift); the point moves out with them. False when it can't.
    @discardableResult
    static func extrudeAroundCagePoint(_ i: Int, in part: inout MeshBuildPart) -> Bool {
        guard var cage = MeshBuildCageEdit(part: part), cage.points.indices.contains(i) else { return false }
        let around = cage.faces.filter { $0.contains(i) }.flatMap { f in f.indices.compactMap { k in
            f[k] == i ? length(cage.points[f[(k + 1) % f.count]] - cage.points[i]) : nil } }
        guard !around.isEmpty else { return false }
        var op = MeshBuildCageOp(.extrude, select: MeshBuildCageSelection(points: [i], grow: 1))
        op.distance = MeshBuildCageNumbers([around.reduce(0, +) / Float(around.count) * 0.5])
        guard (try? cage.apply(op)) != nil else { return false }
        part = cage.applied(to: part)
        return true
    }

    /// Cuts an edge loop across the ring of quads through point `i`'s longest edge, halfway along it.
    @discardableResult
    static func insertLoopAtCagePoint(_ i: Int, in part: inout MeshBuildPart) -> Bool {
        guard var cage = MeshBuildCageEdit(part: part), cage.points.indices.contains(i) else { return false }
        let neighbours = Set(cage.faces.filter { $0.contains(i) }.flatMap { f in f.indices.compactMap { k -> Int? in
            f[k] == i ? f[(k + 1) % f.count] : f[(k + 1) % f.count] == i ? f[k] : nil } })
        guard let j = neighbours.max(by: { length(cage.points[$0] - cage.points[i]) < length(cage.points[$1] - cage.points[i]) }) else {
            return false
        }
        var op = MeshBuildCageOp(.insertLoop)
        op.edge = [i, j]
        guard (try? cage.apply(op)) != nil else { return false }
        part = cage.applied(to: part)
        return true
    }

    /// Point `i`'s crease state: whether it is a corner point.
    static func isCornerPoint(_ i: Int, of part: MeshBuildPart) -> Bool { part.cornerPoints?.contains(i) ?? false }

    /// Makes point `i` a corner point or not.
    static func setCornerPoint(_ i: Int, _ on: Bool, in part: inout MeshBuildPart) {
        var corners = part.cornerPoints ?? []
        corners.removeAll { $0 == i }
        if on { corners.append(i) }
        part.cornerPoints = corners.isEmpty ? nil : corners.sorted()
    }

    // MARK: Loft sections

    /// The fewest sections a loft keeps.
    static let minimumSections = 2

    /// The part's loft sections, nil when it isn't a loft.
    static func sections(of part: MeshBuildPart) -> [MeshBuildSection]? {
        part.shape == .loft ? (part.sections ?? []) : nil
    }

    static func setSections(_ sections: [MeshBuildSection], in part: inout MeshBuildPart) {
        guard part.shape == .loft else { return }
        part.sections = sections
    }

    /// The loft's axis.
    static func loftAxis(_ part: MeshBuildPart) -> MeshBuildAxis { part.axis ?? .y }

    /// Every section's place in the part's space (meters as written): on the loft's axis or along
    /// its spine (`path`, where `at` is a fraction of its length), turned by `rotate` and `twist`.
    static func sectionFrames(of part: MeshBuildPart) -> [MeshBuildSectionFrame] { part.loftSectionFrames }

    /// A section's center in the part's space (meters as written), on a straight loft.
    static func sectionCenter(_ section: MeshBuildSection, axis: MeshBuildAxis) -> Vec3 {
        let (along, offset) = section.at.split(axis)
        let (u, v) = axis.sectionAxes
        var c = Vec3.zero
        c[axis.index] = along
        c[u] = offset.x
        c[v] = offset.y
        return c
    }

    /// A section's size [across, other] (the loft's default when unset).
    static func sectionSize(_ section: MeshBuildSection) -> Vec2 {
        let size = section.size ?? (section.profile == nil ? MeshBuildSection.defaultSize : Vec2(1, 1))
        return Vec2(abs(size.x), abs(size.y))
    }

    /// The section's outline around its center [across, other] (its profile times size, or the
    /// superellipse of its size and roundness), for drawing.
    static func sectionOutline(_ section: MeshBuildSection, count: Int = 32) -> [Vec2] {
        let size = sectionSize(section)
        if let profile = section.profile, profile.count >= 3 { return profile.map { $0 * size } }
        let half = size / 2, power = powf(2, section.roundness ?? 1)
        return (0..<count).map { k in
            let a = Float(k) / Float(count) * 2 * .pi
            func f(_ x: Float) -> Float { x == 0 ? 0 : (x < 0 ? -1 : 1) * powf(abs(x), 2 / power) }
            return Vec2(half.x * f(cosf(a)), half.y * f(sinf(a)))
        }
    }

    /// Moves section `i` to `along` on the axis (a section given by its center keeps its offset).
    static func moveSection(_ i: Int, along: Float, in part: inout MeshBuildPart) {
        guard var list = sections(of: part), list.indices.contains(i) else { return }
        let axis = loftAxis(part)
        switch list[i].at {
        case .along: list[i].at = .along(along)
        case .point(var p): p[axis.index] = along; list[i].at = .point(p)
        }
        setSections(list, in: &part)
    }

    /// Sets size component `k` (0 across, 1 other) of section `i`.
    static func resizeSection(_ i: Int, component k: Int, to value: Float, in part: inout MeshBuildPart) {
        guard var list = sections(of: part), list.indices.contains(i), k == 0 || k == 1 else { return }
        var size = list[i].size ?? (list[i].profile == nil ? MeshBuildSection.defaultSize : Vec2(1, 1))
        size[k] = max(value, 0)
        list[i].size = size
        setSections(list, in: &part)
    }

    /// Adds a section after `i`: halfway to the next one (position, size and roundness), or one
    /// step past the end like the last step. Returns its index.
    @discardableResult
    static func insertSection(after i: Int, in part: inout MeshBuildPart) -> Int? {
        guard var list = sections(of: part), list.indices.contains(i) else { return nil }
        let axis = loftAxis(part)
        var new = list[i]
        if i == list.count - 1 {
            let a = list[i].at.split(axis).along
            let before = list.count >= 2 ? list[i - 1].at.split(axis).along : a - 0.2
            let step = a - before == 0 ? 0.2 : a - before
            switch new.at {
            case .along: new.at = .along(a + step)
            case .point(var p): p[axis.index] = a + step; new.at = .point(p)
            }
        } else {
            let a = list[i], b = list[i + 1]
            switch (a.at, b.at) {
            case (.along(let x), .along(let y)): new.at = .along((x + y) / 2)
            default: new.at = .point((sectionCenter(a, axis: axis) + sectionCenter(b, axis: axis)) / 2)
            }
            if a.size != nil || b.size != nil { new.size = (sectionSize(a) + sectionSize(b)) / 2 }
            if a.profile == nil && b.profile == nil {
                let r = ((a.roundness ?? 1) + (b.roundness ?? 1)) / 2
                new.roundness = abs(r - 1) < 1e-6 ? nil : r
            }
        }
        list.insert(new, at: i + 1)
        setSections(list, in: &part)
        return i + 1
    }

    /// Removes section `i` (a loft keeps at least two). Returns the section to select next.
    @discardableResult
    static func removeSection(_ i: Int, in part: inout MeshBuildPart) -> Int? {
        guard var list = sections(of: part), list.indices.contains(i), list.count > minimumSections else { return nil }
        list.remove(at: i)
        setSections(list, in: &part)
        return min(i, list.count - 1)
    }

    /// Moves section `i`'s shape (size, roundness, profile) one place up or down the stack: it
    /// trades places with its neighbour, each keeping the other's position on the axis (the
    /// skin follows the positions, so swapping only the order would change nothing). Returns
    /// the section's new index.
    @discardableResult
    static func reorderSection(_ i: Int, by step: Int, in part: inout MeshBuildPart) -> Int? {
        guard var list = sections(of: part), list.indices.contains(i), list.indices.contains(i + step), step != 0 else { return nil }
        let j = i + step
        let (atI, atJ) = (list[i].at, list[j].at)
        list.swapAt(i, j)
        list[i].at = atI
        list[j].at = atJ
        setSections(list, in: &part)
        return j
    }

    // MARK: Profiles

    /// The part's 2D profile (lathe and extrude, and a sweep's section outline), nil when it has none to edit.
    static func profilePoints(of part: MeshBuildPart) -> [Vec2]? {
        switch part.shape {
        case .lathe, .extrude: part.profile ?? []
        case .sweep: part.profile
        default: nil
        }
    }

    static func setProfilePoints(_ points: [Vec2], in part: inout MeshBuildPart) { part.profile = points }

    /// Whether the profile is a closed outline (extrude, sweep section) or an open line (lathe).
    static func profileIsClosed(_ part: MeshBuildPart) -> Bool { part.shape != .lathe }

    /// The fewest points the profile keeps.
    static func minimumProfilePoints(_ part: MeshBuildPart) -> Int { part.shape == .lathe ? 2 : 3 }

    /// The profile's edges as (from, to) point indices.
    static func profileEdges(count n: Int, closed: Bool) -> [(Int, Int)] {
        guard n >= 2 else { return [] }
        return (0..<(closed ? n : n - 1)).map { ($0, ($0 + 1) % n) }
    }

    static func moveProfilePoint(_ i: Int, to p: Vec2, in part: inout MeshBuildPart) {
        guard var points = profilePoints(of: part), points.indices.contains(i) else { return }
        points[i] = p
        setProfilePoints(points, in: &part)
    }

    /// Adds a point at the middle of edge `i` (from point `i` to the next). Returns its index.
    @discardableResult
    static func insertProfilePoint(onEdge i: Int, in part: inout MeshBuildPart) -> Int? {
        guard var points = profilePoints(of: part), points.indices.contains(i) else { return nil }
        let closed = profileIsClosed(part), n = points.count
        let point: Vec2
        if i == n - 1 && !closed {
            let step = n >= 2 ? points[n - 1] - points[n - 2] : Vec2(0, 0.1)
            point = points[n - 1] + step
        } else {
            point = (points[i] + points[(i + 1) % n]) / 2
        }
        points.insert(point, at: i + 1)
        setProfilePoints(points, in: &part)
        return i + 1
    }

    /// Removes point `i` (keeping the shape's minimum). Returns the point to select next.
    @discardableResult
    static func removeProfilePoint(_ i: Int, in part: inout MeshBuildPart) -> Int? {
        guard var points = profilePoints(of: part), points.indices.contains(i), points.count > minimumProfilePoints(part) else { return nil }
        points.remove(at: i)
        setProfilePoints(points, in: &part)
        return min(i, points.count - 1)
    }

    /// Swaps profile point `i` with its neighbour `step`. Returns its new index.
    @discardableResult
    static func reorderProfilePoint(_ i: Int, by step: Int, in part: inout MeshBuildPart) -> Int? {
        guard var points = profilePoints(of: part), points.indices.contains(i), points.indices.contains(i + step), step != 0 else { return nil }
        points.swapAt(i, i + step)
        setProfilePoints(points, in: &part)
        return i + step
    }

    /// `value` rounded to the nearest multiple of `step` (unchanged for a step ≤ 0).
    static func snap(_ value: Float, step: Float) -> Float {
        guard step > 0 else { return value }
        let snapped = (value / step).rounded() * step
        return abs(snapped) < step * 1e-4 ? 0 : (snapped * 1e6).rounded() / 1e6
    }

    static func snap(_ p: Vec2, step: Float) -> Vec2 { Vec2(snap(p.x, step: step), snap(p.y, step: step)) }
    static func snap(_ p: Vec3, step: Float) -> Vec3 { Vec3(snap(p.x, step: step), snap(p.y, step: step), snap(p.z, step: step)) }

    /// A round grid step (1, 2 or 5 × 10ⁿ) at least `minimum` long.
    static func niceStep(atLeast minimum: Float) -> Float {
        guard minimum > 0, minimum.isFinite else { return 0.01 }
        let base = powf(10, floorf(log10f(minimum)))
        for m: Float in [1, 2, 5, 10] where base * m >= minimum { return base * m }
        return base * 10
    }
}
