import EditorCore
import Engine
import Foundation

// The spatial checks measured on the meshes themselves rather than their boxes (the box checks
// are in MeshBuildSpatial.swift), on each placed part's triangles under a hierarchy
// (`MeshBuildSurface`, EngineMeshBuild's MeshBuildSurface.swift):
//
// - Contacts: boxes within the contact tolerance are confirmed on the triangles, so a rotated
//   part whose box touches another while its surface doesn't is found floating.
// - Sunk parts: a closed, opaque part with a large share of another closed part's surface inside
//   it, deep enough to see. Joins are meant to overlap a little (a leg in a body, an axle through a
//   wheel), so only a big share counts: the usual cause is a position set to where the part should
//   touch, while positions are centers, which sinks a part halfway. Sculpt children aren't parts
//   (their overlap is the point), and open parts (a tube cage sunk into a body, a plane) are left
//   out because their open ends are meant to be hidden.
// - Meshes crossing themselves (sweeps bent tighter than their radius, profiles that cross,
//   deforms pushed too far): triangles that pass through each other and share no corner.
//   Sculpts (meshed from a distance field) and leaf cards are skipped.
// - Walls too thin to see: closed parts whose surface comes back within a hair of itself.
// - Cages: edges of three or more faces, and a hole the size of one face in an otherwise closed
//   cage (a missing face). (Open cages in a sculpt are left out of it with the importer's own
//   warning, `openCageSculptWarning`.)
//
// Every check has a budget (pairs of parts, triangle pairs, sample points), so big models cost a
// bounded time; past a budget a check says nothing rather than guess.

enum MeshChecks {
    /// Pairs of touching boxes confirmed on the triangles (past it, the boxes decide).
    static let contactPairBudget = 4000
    /// Pairs of overlapping parts measured for sinking.
    static let overlapPairBudget = 300
    /// A part with at least this share of its surface inside another is reported as sunk into it…
    static let sunkShare: Float = 0.4
    /// …when the deepest point is at least this deep (meters) and this share of the part's smallest side.
    static let sunkDepth: Float = 0.01
    static let sunkDepthShare: Float = 0.25
    /// Surfaces this share of the smaller part's largest side apart still touch (with at least the contact tolerance).
    static let contactShare: Float = 0.03
    /// Sample points per part for the overlap and wall checks.
    static let samples = 96
    /// Parts with more triangles than this aren't searched for self-crossings.
    static let selfCrossingTriangleLimit = 20_000
    /// Triangle pairs measured per part, and per model, looking for self-crossings.
    static let selfCrossingBudget = 60_000
    static let selfCrossingModelBudget = 300_000
    /// Crossing triangle pairs needed before a part is reported (a pair or two is round-off)…
    static let selfCrossingPairs = 4
    /// …and, for cages, this share of their triangles (a cage folds a little where points crowd: a thumb against the palm).
    static let cageCrossingShare: Float = 0.05
    /// A wall thinner than this (meters), and than `thinWallShare` of the model's largest side, can't be seen.
    static let thinWall: Float = 0.0002
    static let thinWallShare: Float = 0.0001
}

extension MeshBuildSpatial {
    /// The gap between the surfaces of `placed[i]` and `placed[j]` when it is at most `within`
    /// meters (0 where they cross), else nil. Parts without triangles fall back to their boxes.
    func meshGap(_ i: Int, _ j: Int, within: Float) -> Float? {
        guard let a = surfaceIndex[i], let b = surfaceIndex[j] else {
            let g = Self.gap(placed[i], placed[j])
            return g <= within ? g : nil
        }
        let limit = within == .infinity ? Self.gap(placed[i], placed[j]) + length(placed[i].hi - placed[i].lo) + length(placed[j].hi - placed[j].lo) : within
        return surface.parts[a].mesh.closestPoints(to: surface.parts[b].mesh, maxDistance: limit)?.distance
    }

    /// Whether `placed[i]` and `placed[j]` touch (their boxes already do): their surfaces come
    /// within the contact tolerance, or one is inside the other (closed) part.
    func touches(_ i: Int, _ j: Int) -> Bool {
        // One box inside the other: the part sits in or around the other (soil in a pot, a bulb in its
        // shade); held as before, without the triangles' say.
        let a = placed[i], b = placed[j], t = Vec3(repeating: Self.contactTolerance)
        if all(a.lo + t, atLeast: b.lo) && all(b.hi, atLeast: a.hi - t) || all(b.lo + t, atLeast: a.lo) && all(a.hi, atLeast: b.hi - t) { return true }
        // Within the tolerance, or a small share of the smaller part (a sail a few centimeters off its mast is still on it).
        let size = Swift.min(Self.largestSide(a), Self.largestSide(b))
        if meshGap(i, j, within: Swift.max(Self.contactTolerance, MeshChecks.contactShare * size)) != nil { return true }
        return insideEachOther(i, j)
    }

    private func all(_ a: Vec3, atLeast b: Vec3) -> Bool { a.x >= b.x && a.y >= b.y && a.z >= b.z }

    static func largestSide(_ p: Placed) -> Float { Swift.max(p.hi.x - p.lo.x, p.hi.y - p.lo.y, p.hi.z - p.lo.z) }

    /// Whether a point of one part is inside the other (closed) part.
    private func insideEachOther(_ i: Int, _ j: Int) -> Bool {
        guard let a = surfaceIndex[i], let b = surfaceIndex[j] else { return true }
        let ma = surface.parts[a].mesh, mb = surface.parts[b].mesh
        return (surface.isClosed(b) && mb.contains(ma.positions[Int(ma.triangles[0].x)]))
            || (surface.isClosed(a) && ma.contains(mb.positions[Int(mb.triangles[0].x)]))
    }

    /// Whether `placed[i]` hangs (at any depth) from a part named `name`.
    func descends(_ i: Int, from name: String) -> Bool {
        var parent = placed[i].part.parent, seen = Set<String>()
        while !parent.isEmpty, seen.insert(parent).inserted {
            if parent == name { return true }
            parent = parents[parent] ?? ""
        }
        return false
    }

    /// A direction in words: "+y" when it runs mostly along an axis, else rounded components.
    static func direction(_ d: Vec3) -> String {
        let l = length(d)
        guard l > 0 else { return "out" }
        let u = d / l
        let a = Vec3(abs(u.x), abs(u.y), abs(u.z))
        let axis = a.x >= a.y && a.x >= a.z ? 0 : a.y >= a.z ? 1 : 2
        if a[axis] > 0.85 { return (u[axis] < 0 ? "-" : "+") + ["x", "y", "z"][axis] }
        return "[\(meters(u.x)), \(meters(u.y)), \(meters(u.z))]"
    }

    static func point(_ p: Vec3) -> String { "[\(meters(p.x)), \(meters(p.y)), \(meters(p.z))]" }

    // MARK: Sunk parts

    /// Closed parts with a large share of their surface inside another closed, opaque part.
    func overlapWarnings(hidden: Set<SIMD2<Int>>) -> [String] {
        var pairs: [(i: Int, j: Int, volume: Float)] = []
        for i in placed.indices {
            for j in placed.indices where j > i {
                let lo = pointwiseMax(placed[i].lo, placed[j].lo), hi = pointwiseMin(placed[i].hi, placed[j].hi)
                guard lo.x < hi.x, lo.y < hi.y, lo.z < hi.z else { continue }
                pairs.append((i, j, (hi.x - lo.x) * (hi.y - lo.y) * (hi.z - lo.z)))
            }
        }
        var warnings: [String] = []
        var reported = Set<Int>()
        for pair in pairs.sorted(by: { $0.volume > $1.volume }).prefix(MeshChecks.overlapPairBudget) {
            // A part attached to another (its child, at any depth) sits where it was put on purpose: a bulb in its shade, a corner guard.
            guard !descends(pair.i, from: placed[pair.j].part.name), !descends(pair.j, from: placed[pair.i].part.name) else { continue }
            for (inner, outer) in [(pair.i, pair.j), (pair.j, pair.i)] where !reported.contains(inner) && !hidden.contains(SIMD2(inner, outer)) {
                // Cages are organic pieces meant to sink into each other (limbs into a torso).
                guard let a = surfaceIndex[inner], let b = surfaceIndex[outer], surface.isClosed(a), surface.isClosed(b),
                      placed[outer].part.opacity >= 1, placed[inner].part.shape != .cage, placed[outer].part.shape != .cage else { continue }
                let (share, deepest) = surface.inside(of: b, samplesOf: a, count: MeshChecks.samples)
                guard share >= MeshChecks.sunkShare, share < 0.99, let deepest else { continue }
                let e = placed[inner].hi - placed[inner].lo
                let smallest = Swift.min(e.x, e.y, e.z)
                guard deepest.depth >= MeshChecks.sunkDepth, deepest.depth >= MeshChecks.sunkDepthShare * smallest else { continue }
                reported.insert(inner)
                let name = placed[inner].part.name, other = placed[outer].part.name
                let how = share >= 0.45 && share <= 0.6 ? "half inside" : "\(Int((share * 100).rounded()))% inside"
                warnings.append("part '\(name)' is \(how) '\(other)' (that share of its surface, up to \(Self.meters(deepest.depth)) m deep): "
                                + "positions are part centers, so a part centered on another's surface sinks halfway into it; to rest it on "
                                + "the surface move it about \(Self.meters(deepest.depth)) m toward \(Self.direction(deepest.surface - deepest.point)), "
                                + "or, if they should melt together, make both children of a sculpt")
            }
        }
        return warnings
    }

    // MARK: One mesh at a time

    /// Self-crossing meshes, walls too thin to see, and cages with bad edges or holes.
    func meshWarnings() -> [String] {
        var warnings: [String] = []
        let lo = placed.map(\.lo).reduce(Vec3(repeating: .infinity), pointwiseMin)
        let hi = placed.map(\.hi).reduce(Vec3(repeating: -.infinity), pointwiseMax)
        let overall = Swift.max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
        let thin = Swift.min(MeshChecks.thinWall, overall * MeshChecks.thinWallShare)
        var budget = MeshChecks.selfCrossingModelBudget
        for (i, p) in placed.enumerated() {
            guard let k = surfaceIndex[i] else { continue }
            let mesh = surface.parts[k].mesh
            let name = p.part.name
            if p.part.shape != .sculpt, p.part.shape != .foliage, p.part.shape != .plane,
               mesh.triangles.count <= MeshChecks.selfCrossingTriangleLimit, budget > 0 {
                let share = p.part.shape == .cage ? Int(Float(mesh.triangles.count) * MeshChecks.cageCrossingShare) : 0
                let needed = Swift.max(MeshChecks.selfCrossingPairs, share), limit = Swift.max(64, needed)
                let crossings = mesh.selfIntersections(limit: limit, budget: Swift.min(MeshChecks.selfCrossingBudget, budget))
                budget -= MeshChecks.selfCrossingBudget
                if crossings.count >= needed {
                    let (a, b, c) = mesh.corners(crossings[0].0)
                    let count = crossings.count >= limit ? "\(limit)+" : "\(crossings.count)"
                    warnings.append("part '\(name)' passes through itself (\(count) crossing triangle pairs, e.g. near \(Self.point((a + b + c) / 3))): "
                                    + Self.selfCrossingHint(p.part))
                }
            }
            if let wall = surface.thinnestWall(k, samples: MeshChecks.samples), wall.thickness < thin {
                warnings.append("part '\(name)' has a wall only \(Self.meters(Swift.max(wall.thickness, 0.001)))" + (wall.thickness < 0.001 ? " m or less" : " m")
                                + " thick near \(Self.point(wall.point)), too thin to see (its two sides flicker through each other): "
                                + "give it a real thickness (size, wall or thickness)")
            }
        }
        warnings += cageWarnings()
        return warnings
    }

    static func selfCrossingHint(_ part: MeshBuildPart) -> String {
        switch part.shape {
        case .sweep: "a sweep bent tighter than its radius folds over itself; widen the bends (more distant points) or thin the tube"
        case .lathe, .extrude: "its profile crosses itself; list the profile's points in order around the outline without crossings"
        case .loft: "its sections twist or cross; keep each section's points in the same order and direction"
        case .cage: "the cage's faces fold through each other; move the points so the cage doesn't cross itself"
        default: (part.deform ?? []).isEmpty ? "check its size and segments" : "a deform pushed too far folds it; lower the amounts"
        }
    }

    // MARK: Cages

    /// Cage parts with edges of three or more faces, or a hole of one face in an otherwise closed cage.
    private func cageWarnings() -> [String] {
        var warnings: [String] = []
        for part in parts where part.shape == .cage {
            var ignored: [String] = []
            guard let mesh = part.cageMesh(warnings: &ignored) else { continue }
            let cage = mesh.cage
            var faces: [SIMD2<Int>: Int] = [:]
            var directed: [SIMD2<Int>] = []
            for face in cage.faces where face.count >= 3 {
                for k in face.indices {
                    let a = face[k], b = face[(k + 1) % face.count]
                    faces[SIMD2(Swift.min(a, b), Swift.max(a, b)), default: 0] += 1
                    directed.append(SIMD2(a, b))
                }
            }
            func file(_ p: Int) -> Int { mesh.pointSources.indices.contains(p) ? mesh.pointSources[p].point : p }
            let many = faces.filter { $0.value > 2 }.keys.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
            if !many.isEmpty {
                let list = many.prefix(4).map { "\(file($0.x))-\(file($0.y))" }.joined(separator: ", ")
                warnings.append("cage '\(part.name)' has \(many.count) edge\(many.count == 1 ? "" : "s") shared by three or more faces "
                                + "(points \(list)\(many.count > 4 ? ", …" : "")): a surface edge joins two faces; remove the extra faces "
                                + "or split them onto points of their own")
            }
            // The missing faces run the other way round from the faces beside them.
            let open = directed.filter { faces[SIMD2(Swift.min($0.x, $0.y), Swift.max($0.x, $0.y))] == 1 }.map { SIMD2($0.y, $0.x) }
            let loops = Self.boundaryLoops(open)
            guard !loops.isEmpty else { continue }
            // One small hole in a cage of six faces or more (five left): a face left out, not a tube's or a bowl's opening.
            if loops.count == 1, loops[0].count <= 4, cage.faces.count >= 5 {
                let face = loops[0].map(file)
                warnings.append("cage '\(part.name)' has one hole the size of a face (open edges around points "
                                + "\(face.map(String.init).joined(separator: ", "))): if it should be closed, add the face "
                                + "[\(face.map(String.init).joined(separator: ", "))]")
            }
        }
        return warnings
    }

    /// Directed edges (from, to) followed into loops of points, in their direction.
    static func boundaryLoops(_ edges: [SIMD2<Int>]) -> [[Int]] {
        var next: [Int: [Int]] = [:]
        for e in edges { next[e.x, default: []].append(e.y) }
        var used = Set<SIMD2<Int>>()
        var loops: [[Int]] = []
        for e in edges.sorted(by: { ($0.x, $0.y) < ($1.x, $1.y) }) where !used.contains(e) {
            used.insert(e)
            var loop = [e.x, e.y]
            while let last = loop.last, let n = next[last]?.first(where: { !used.contains(SIMD2(last, $0)) }) {
                used.insert(SIMD2(last, n))
                if n == loop[0] { break }
                loop.append(n)
            }
            loops.append(loop)
        }
        return loops
    }
}
