import EditorCore
import Engine
import EngineMCP
import Foundation

// `meshBuild.query`: questions about a mesh build's actual geometry, answered on the CPU (so it
// works in a headless editor too): where a ray meets it, the closest point on a part's surface or
// the surface seen from a side, a part's outline in a cutting plane, and the gap (or overlap)
// between two parts. Everything is measured on each part's generated mesh placed through the
// parent chain in the rest pose (mirror / repeat copies included, a sculpt as one mesh), by
// EngineMeshBuild's `MeshBuildSurface` (MeshBuildSurface.swift). Results are in meters, rounded
// to millimeters, with lists capped so they stay short.

/// Where `surfacePoint` looks from: a side's name or a direction [x, y, z] from the model toward the eye.
public enum MeshBuildQuerySide: Codable, Equatable, Sendable, JSONSchemaProviding {
    case named(String)
    case direction(Vec3)

    static let names: [String: Vec3] = [
        "front": Vec3(0, 0, -1), "back": Vec3(0, 0, 1), "right": Vec3(1, 0, 0), "left": Vec3(-1, 0, 0),
        "top": Vec3(0, 1, 0), "bottom": Vec3(0, -1, 0),
    ]

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let name = try? container.decode(String.self) {
            self = .named(name)
        } else {
            let xyz = try container.decode([Float].self)
            guard xyz.count == 3 else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "from: a side (front, back, left, right, top, bottom) or a direction [x, y, z]")
            }
            self = .direction(Vec3(xyz[0], xyz[1], xyz[2]))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .named(let name): try container.encode(name)
        case .direction(let d): try container.encode([d.x, d.y, d.z])
        }
    }

    public static var jsonSchema: JSON {
        ["description": "A side: front (from -Z), back (+Z), right (+X), left (-X), top (+Y), bottom (-Y); or a direction [x, y, z] from the model toward the eye.",
         "anyOf": [["type": "string", "enum": ["front", "back", "left", "right", "top", "bottom"]],
                   ["type": "array", "items": ["type": "number"], "minItems": 3, "maxItems": 3]]]
    }
    public static var jsonSchemaSample: MeshBuildQuerySide? { .named("front") }

    /// The unit direction toward the eye.
    func toViewer() throws -> Vec3 {
        switch self {
        case .named(let name):
            guard let d = Self.names[name] else {
                throw CommandError.failed("`from` \"\(name)\" isn't a side: front, back, left, right, top or bottom (or a direction [x, y, z])")
            }
            return d
        case .direction(let d):
            guard length(d) > 0 else { throw CommandError.failed("`from` [0, 0, 0] has no direction") }
            return normalize(d)
        }
    }
}

/// A coordinate axis by name.
public enum MeshBuildQueryAxis: String, Codable, CaseIterable, Sendable {
    case x, y, z
    var index: Int { self == .x ? 0 : self == .y ? 1 : 2 }
}

public enum MeshBuildQueryCommand: EditorCommand {
    public struct Ray: Codable, Equatable, Sendable {
        /// Where the ray starts, meters (model space).
        public var origin: Vec3
        /// Which way it goes (any length).
        public var direction: Vec3
        /// Only these parts (default: all).
        public var parts: [String]?
        public init(origin: Vec3, direction: Vec3, parts: [String]? = nil) {
            self.origin = origin
            self.direction = direction
            self.parts = parts
        }
    }

    public struct SurfacePoint: Codable, Equatable, Sendable {
        /// The part (a sculpt child names its sculpt's surface).
        public var part: String
        /// The closest point of the part's surface to this point; with `from`, the line of sight passes through it.
        public var near: Vec3?
        /// Look at the part from this side: the first point of the part along the line of sight (other parts don't block it).
        public var from: MeshBuildQuerySide?
        /// With `from`: where on the part's box the line of sight passes, as fractions 0-1 along the two world axes
        /// across the view as seen, as `attach.at` (front/back: [x, y], left/right: [z, y], top/bottom: [x, z]); default [0.5, 0.5].
        public var at: [Float]?
        public init(part: String, near: Vec3? = nil, from: MeshBuildQuerySide? = nil, at: [Float]? = nil) {
            self.part = part
            self.near = near
            self.from = from
            self.at = at
        }
    }

    public struct Section: Codable, Equatable, Sendable {
        /// The axis the cutting plane is across (its normal).
        public var axis: MeshBuildQueryAxis
        /// The plane's coordinate on that axis, meters.
        public var at: Float
        /// Only these parts (default: all).
        public var parts: [String]?
        public init(axis: MeshBuildQueryAxis, at: Float, parts: [String]? = nil) {
            self.axis = axis
            self.at = at
            self.parts = parts
        }
    }

    public struct Measure: Codable, Equatable, Sendable {
        public var a: String
        public var b: String
        public init(a: String, b: String) {
            self.a = a
            self.b = b
        }
    }

    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        public var raycast: Ray?
        public var surfacePoint: SurfacePoint?
        /// Several surface points at once (at most 32).
        public var surfacePoints: [SurfacePoint]?
        public var section: Section?
        public var measure: Measure?
        public init(asset: AssetReference? = nil, path: String? = nil, raycast: Ray? = nil, surfacePoint: SurfacePoint? = nil,
                    surfacePoints: [SurfacePoint]? = nil, section: Section? = nil, measure: Measure? = nil) {
            self.asset = asset
            self.path = path
            self.raycast = raycast
            self.surfacePoint = surfacePoint
            self.surfacePoints = surfacePoints
            self.section = section
            self.measure = measure
        }
    }

    /// A point on a part's surface.
    public struct Hit: Codable, Equatable, Sendable {
        public var part: String
        public var point: Vec3
        /// The surface's outward normal there.
        public var normal: Vec3
        /// The point in the part's own space (its position, rotation and parents undone): a paint spot's `center`.
        public var local: Vec3?
        /// Along the ray (raycast), or from `near` (surfacePoint), meters.
        public var distance: Float
        /// Raycast: whether the ray enters the part there (false: it leaves it).
        public var entering: Bool?
    }

    public struct RaycastResult: Codable, Equatable, Sendable {
        /// Nearest first, at most 16.
        public var hits: [Hit]
        /// Hits left out past the cap.
        public var more: Int?
    }

    public struct SurfacePointResult: Codable, Equatable, Sendable {
        public var part: String
        /// The point and normal (nil when the line of sight misses the part).
        public var hit: Hit?
        /// How it was found, or why there is nothing.
        public var note: String
    }

    /// One closed or open outline of a cut: points on the plane's two axes.
    public struct Outline: Codable, Equatable, Sendable {
        public var closed: Bool
        /// [a, b] pairs along `axes`, meters (simplified to 1 mm, at most 48 points).
        public var points: [[Float]]
        /// Closed outlines: the area enclosed, m².
        public var area: Float?
    }

    public struct SectionPart: Codable, Equatable, Sendable {
        public var part: String
        /// The cut's extent on the plane's two axes: size, min and max ([a, b] along `axes`).
        public var size: [Float]
        public var min: [Float]
        public var max: [Float]
        /// At most 8 outlines, largest first.
        public var outlines: [Outline]
        public var more: Int?
    }

    public struct SectionResult: Codable, Equatable, Sendable {
        public var axis: MeshBuildQueryAxis
        public var at: Float
        /// The plane's two axes, the order of every [a, b] pair (x: [z, y], y: [x, z], z: [x, y]).
        public var axes: [String]
        /// Every part's cut together.
        public var size: [Float]?
        public var min: [Float]?
        public var max: [Float]?
        public var parts: [SectionPart]
    }

    public struct MeasureResult: Codable, Equatable, Sendable {
        public var a: String
        public var b: String
        /// The gap between their surfaces (0: touching or crossing).
        public var distance: Float
        /// The closest points (on a, on b); where they cross, a point on the crossing.
        public var pointA: Vec3
        public var pointB: Vec3
        /// Whether the surfaces cross.
        public var crossing: Bool
        /// How deep the deeper part goes into the other (closed parts), and which one.
        public var depth: Float?
        public var deepest: String?
        /// The share of a's surface inside b and of b's inside a (0-1; closed parts).
        public var insideA: Float?
        public var insideB: Float?
    }

    public struct Result: Codable, Equatable, Sendable {
        public var path: String
        public var raycast: RaycastResult?
        public var surfacePoints: [SurfacePointResult]?
        public var section: SectionResult?
        public var measure: MeasureResult?
        /// Each answer in a line.
        public var summary: [String]
    }

    public static let id: CommandID = "meshBuild.query"
    public static let title = "Query Mesh Build"
    public static let doc = "Answers questions about a .meshbuild model's actual geometry (each part's mesh placed through the parent chain, rest pose, mirror/repeat copies included, a sculpt as one mesh; meters, rounded to mm), so you can place things on its real surface and check proportions without guessing from boxes. Any of: `raycast` {origin, direction, parts?}: where the ray crosses the parts, nearest first (point, outward normal, `local`: the point in the part's own space, part, distance, entering). `surfacePoint` {part, near: [x,y,z]}: the closest point of that part's surface (a cage's surface lies inside its points: use this to put paint spots or attached parts on it); or {part, from: \"front\"|\"back\"|\"left\"|\"right\"|\"top\"|\"bottom\" or a direction [x,y,z] toward the eye, at: [u,v] (0-1 across the part's box on the two world axes across the view as seen, as attach's `at`: [x,y] from front/back, [z,y] from a side, [x,z] from top/bottom; default the middle) or near (the line of sight passes through it)}: the first point of the part seen from there (other parts don't block it); each gives the point, its normal and `local` (in the part's own space: use it as a paint spot's center); `surfacePoints`: a list of those. `section` {axis: x|y|z, at, parts?}: each part's outline in that plane (simplified polylines on the plane's two axes, with areas) and its size there: numbers for proportions, a lathe profile, a loft section. `measure` {a, b}: the gap between two parts' surfaces and the closest points, or, where they cross, how deep one sinks into the other and the share of each inside the other. Parts are named as in meshBuild.get (a sculpt child names its sculpt). Also returns a one-line summary per answer. Read-only; works without the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }

    static let maxHits = 16
    static let maxOutlines = 8
    static let maxOutlinePoints = 48
    static let maxSurfacePoints = 32

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, build) = try session.resolveMeshBuild(arguments, title)
        let path = session.assets?.path(of: id) ?? ""
        return try answer(arguments, build: build, path: path)
    }

    /// The answers for `build` (pure, for tests).
    static func answer(_ arguments: Arguments, build: MeshBuild, path: String = "") throws -> Result {
        let points = (arguments.surfacePoint.map { [$0] } ?? []) + (arguments.surfacePoints ?? [])
        guard arguments.raycast != nil || !points.isEmpty || arguments.section != nil || arguments.measure != nil else {
            throw CommandError.failed("\(title) needs a question: raycast, surfacePoint (or surfacePoints), section or measure")
        }
        guard points.count <= maxSurfacePoints else { throw CommandError.failed("\(title): at most \(maxSurfacePoints) surface points a call") }
        let surface = MeshBuildSurface(build)
        guard !surface.parts.isEmpty else { throw CommandError.failed("\(title): the model has no parts with a mesh") }
        let sculptOf = build.expanded().gatheringSculpts().sculptOf
        func part(_ name: String) throws -> Int {
            if let i = surface.index(of: name) { return i }
            if let sculpt = sculptOf[name], let i = surface.index(of: sculpt) { return i }
            let known = surface.parts.map(\.name)
            throw CommandError.failed("No part named \(name) with a mesh (parts: \(known.prefix(40).joined(separator: ", "))\(known.count > 40 ? ", …" : ""))")
        }
        func set(_ names: [String]?) throws -> Set<Int>? { try names.map { Set(try $0.map(part)) } }

        var result = Result(path: path, summary: [])
        if let ray = arguments.raycast {
            guard length(ray.direction) > 0 else { throw CommandError.failed("raycast: direction [0, 0, 0] has no direction") }
            let all = surface.raycast(from: ray.origin, direction: ray.direction, only: try set(ray.parts), limit: 1000)
            let hits = all.prefix(maxHits).map { h in
                Hit(part: h.name, point: mm(h.point), normal: unit(h.normal), local: local(h, surface), distance: MeshBuildSpatial.mm(h.distance),
                    entering: h.entering)
            }
            result.raycast = RaycastResult(hits: Array(hits), more: all.count > maxHits ? all.count - maxHits : nil)
            result.summary.append(hits.first.map { first in
                "raycast: \(all.count) hit\(all.count == 1 ? "" : "s"); first \(first.part) at \(MeshBuildSpatial.point(first.point)), "
                    + "\(MeshBuildSpatial.meters(first.distance)) m along, normal \(MeshBuildSpatial.direction(first.normal))"
            } ?? "raycast: the ray hits nothing")
        }
        if !points.isEmpty {
            result.surfacePoints = try points.map { try surfacePoint($0, surface: surface, part: part(_:)) }
            for p in result.surfacePoints ?? [] {
                result.summary.append("surfacePoint \(p.part): " + (p.hit.map { "\(MeshBuildSpatial.point($0.point)), normal \(MeshBuildSpatial.direction($0.normal))" } ?? p.note))
            }
        }
        if let section = arguments.section {
            let s = sectionResult(section, surface: surface, only: try set(section.parts))
            result.section = s
            if let size = s.size {
                let named = zip(s.axes, size).map { "\(MeshBuildSpatial.meters($0.1)) m along \($0.0)" }.joined(separator: ", ")
                result.summary.append("section \(section.axis.rawValue)=\(MeshBuildSpatial.meters(section.at)): \(s.parts.count) part\(s.parts.count == 1 ? "" : "s") cut, "
                                      + "\(named) in all")
            } else {
                result.summary.append("section \(section.axis.rawValue)=\(MeshBuildSpatial.meters(section.at)): the plane cuts no part")
            }
        }
        if let measure = arguments.measure {
            let a = try part(measure.a), b = try part(measure.b)
            guard a != b else { throw CommandError.failed("measure: a and b are the same mesh (\(surface.parts[a].name))") }
            let p = surface.proximity(a, b)
            let closed = surface.isClosed(a) && surface.isClosed(b)
            let m = MeasureResult(
                a: measure.a, b: measure.b, distance: MeshBuildSpatial.mm(p.distance), pointA: mm(p.pointA), pointB: mm(p.pointB), crossing: p.crossing,
                depth: p.depth > 0 ? MeshBuildSpatial.mm(p.depth) : nil, deepest: p.depth > 0 ? (p.deepestPart == 0 ? measure.a : measure.b) : nil,
                insideA: closed || p.insideA > 0 ? round2(p.insideA) : nil, insideB: closed || p.insideB > 0 ? round2(p.insideB) : nil)
            result.measure = m
            var line = "measure \(measure.a)–\(measure.b): "
            if p.distance > 0 && p.depth == 0 {
                line += "\(MeshBuildSpatial.meters(p.distance)) m apart (closest \(MeshBuildSpatial.point(m.pointA)) and \(MeshBuildSpatial.point(m.pointB)))"
            } else if p.depth > 0 {
                line += "\(m.deepest!) goes \(MeshBuildSpatial.meters(p.depth)) m into the other"
                    + " (\(Int((p.insideA * 100).rounded()))% of \(measure.a) is inside \(measure.b), \(Int((p.insideB * 100).rounded()))% of \(measure.b) inside \(measure.a))"
            } else {
                line += "touching at \(MeshBuildSpatial.point(m.pointA))"
            }
            result.summary.append(line)
        }
        return result
    }

    static func surfacePoint(_ q: SurfacePoint, surface: MeshBuildSurface, part: (String) throws -> Int) throws -> SurfacePointResult {
        let i = try part(q.part)
        let mesh = surface.parts[i].mesh
        func hit(_ h: MeshBuildSurface.Hit) -> Hit {
            Hit(part: q.part, point: mm(h.point), normal: unit(h.normal), local: local(h, surface), distance: MeshBuildSpatial.mm(h.distance))
        }
        guard let from = q.from else {
            guard let near = q.near else {
                throw CommandError.failed("surfacePoint \(q.part): give `near` [x, y, z] (the closest surface point) or `from` (a side) with `at` or `near`")
            }
            guard let h = surface.closestPoint(to: near, only: [i]) else { return SurfacePointResult(part: q.part, note: "no surface") }
            return SurfacePointResult(part: q.part, hit: hit(h), note: "the closest point to \(MeshBuildSpatial.point(near)), \(MeshBuildSpatial.meters(h.distance)) m away")
        }
        let toViewer = try from.toViewer()
        var through: Vec3
        if let near = q.near {
            through = near
        } else {
            let uv = q.at ?? [0.5, 0.5]
            guard uv.count == 2 else { throw CommandError.failed("surfacePoint \(q.part): `at` is [u, v], fractions 0-1 across the part's box") }
            let axes = acrossAxes(toViewer)
            through = (mesh.lo + mesh.hi) / 2
            for (k, axis) in axes.enumerated() { through[axis] = mesh.lo[axis] + (mesh.hi[axis] - mesh.lo[axis]) * uv[k] }
        }
        guard var h = surface.surfacePoint(part: i, toViewer: toViewer, through: through) else {
            return SurfacePointResult(part: q.part, note: "the line of sight through \(MeshBuildSpatial.point(through)) from \(describe(from)) misses \(q.part)")
        }
        // The distance from the point the line passes through, measured along the line.
        h.distance = abs(dot(h.point - through, toViewer))
        return SurfacePointResult(part: q.part, hit: hit(h), note: "seen from \(describe(from)) through \(MeshBuildSpatial.point(mm(through)))")
    }

    /// The two world axes across a view along `d`, as seen (`attach.at` uses the same order,
    /// EngineMeshBuild/MeshBuildAttach.swift): [x, y] from the front or back, [z, y] from a side
    /// (across, then up), [x, z] from above or below.
    static func acrossAxes(_ d: Vec3) -> [Int] {
        let a = Vec3(abs(d.x), abs(d.y), abs(d.z))
        let main = a.x >= a.y && a.x >= a.z ? 0 : a.y >= a.z ? 1 : 2
        return main == 0 ? [2, 1] : main == 1 ? [0, 2] : [0, 1]
    }

    static func describe(_ side: MeshBuildQuerySide) -> String {
        switch side {
        case .named(let name): name
        case .direction(let d): MeshBuildSpatial.point(d)
        }
    }

    static func sectionResult(_ section: Section, surface: MeshBuildSurface, only: Set<Int>?) -> SectionResult {
        let axis = section.axis.index
        // The plane's axes: x → (z, y) as seen from the right, y → (x, z) from above, z → (x, y) from the front.
        let axes = axis == 0 ? [2, 1] : axis == 1 ? [0, 2] : [0, 1]
        let names = axes.map { ["x", "y", "z"][$0] }
        func flat(_ p: Vec3) -> [Float] { axes.map { MeshBuildSpatial.mm(p[$0]) } }
        var lo = Vec3(repeating: .infinity), hi = Vec3(repeating: -.infinity)
        var parts: [SectionPart] = []
        for cut in surface.section(axis: axis, at: section.at, only: only) {
            lo = pointwiseMin(lo, cut.lo)
            hi = pointwiseMax(hi, cut.hi)
            var outlines = zip(cut.polylines, cut.closed).map { points, closed -> Outline in
                var area: Float?
                if closed {
                    var twice: Float = 0
                    for k in points.indices {
                        let p = points[k], q = points[(k + 1) % points.count]
                        twice += p[axes[0]] * q[axes[1]] - q[axes[0]] * p[axes[1]]
                    }
                    area = (abs(twice) / 2 * 1e6).rounded() / 1e6
                }
                var kept = points
                if kept.count > maxOutlinePoints {
                    let step = Float(kept.count) / Float(maxOutlinePoints)
                    kept = (0..<maxOutlinePoints).map { points[Int(Float($0) * step)] }
                }
                return Outline(closed: closed, points: kept.map(flat), area: area)
            }
            outlines.sort { ($0.area ?? 0) > ($1.area ?? 0) }
            let more = outlines.count > maxOutlines ? outlines.count - maxOutlines : nil
            parts.append(SectionPart(part: cut.name, size: flat(cut.hi - cut.lo), min: flat(cut.lo), max: flat(cut.hi),
                                     outlines: Array(outlines.prefix(maxOutlines)), more: more))
        }
        let any = !parts.isEmpty
        return SectionResult(axis: section.axis, at: section.at, axes: names, size: any ? flat(hi - lo) : nil, min: any ? flat(lo) : nil,
                             max: any ? flat(hi) : nil, parts: parts)
    }

    static func mm(_ v: Vec3) -> Vec3 { MeshBuildSpatial.rounded(v) }

    /// A hit's point in its part's own space.
    static func local(_ h: MeshBuildSurface.Hit, _ surface: MeshBuildSurface) -> Vec3 {
        mm(MeshBuildSpatial.point(surface.parts[h.part].placed.matrix.inverse, h.point))
    }
    static func unit(_ v: Vec3) -> Vec3 {
        func r(_ x: Float) -> Float {
            let y = (x * 1000).rounded() / 1000
            return y == 0 ? 0 : y
        }
        return Vec3(r(v.x), r(v.y), r(v.z))
    }
    static func round2(_ x: Float) -> Float { (x * 100).rounded() / 100 }
}
