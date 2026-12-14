import EditorCore
import Engine
import EngineMCP
import Foundation

// `meshBuild.cage`: edits a subdivision cage part by operations (extrude, inset, insert loop,
// bevel, crease, delete, bridge, move / scale / rotate with falloff, relax, flatten) on
// selections, as one undo step. The operations are the engine's (EngineMeshBuild/MeshBuildCageOps.swift),
// so the Mesh Builder's cage rows (MeshBuilderView+Cage.swift) do the same.

public enum MeshBuildCageCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The cage part's name.
        public var part: String
        /// The operations, applied in order (all or nothing).
        public var ops: [MeshBuildCageOp]
        public init(asset: AssetReference? = nil, path: String? = nil, part: String, ops: [MeshBuildCageOp]) {
            self.asset = asset
            self.path = path
            self.part = part
            self.ops = ops
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var asset: AssetID
        public var path: String
        public var part: String
        /// The cage's point and face counts after the operations.
        public var points: Int
        public var faces: Int
        /// What each operation made or changed (indices after it) and its warnings.
        public var ops: [MeshBuildCageOpResult]
        /// The part's groups after the operations.
        public var pointGroups: [String: [Int]]?
        public var faceGroups: [String: [Int]]?
        /// The cage points' box (part space).
        public var cageBounds: MeshBuildCageBounds?
        /// The operations' warnings (prefixed with their index) and the model's.
        public var warnings: [String]
        public var bounds: MeshBuildBounds?
        public var triangles: Int?
    }

    public struct MeshBuildCageBounds: Codable, Equatable, Sendable {
        public var min: Vec3
        public var max: Vec3
        public var size: Vec3
    }

    public static let id: CommandID = "meshBuild.cage"
    public static let title = "Edit Mesh Build Cage"
    /// What the tool does (its description, with `opsDoc`'s names).
    static let summaryDoc = """
        Edits a cage part (shape cage) of a .meshbuild file by operations instead of index lists, in one undoable step: `part` \
        names it, `ops` is a list applied in order (all or nothing; a cage on `from` is written out first). Returns each op's \
        result (`points` / `faces` it made or changed, indices after it), the point and face counts, the groups, the cage's \
        box, the model's bounds, triangles and warnings.
        """
    public static let doc = summaryDoc + " Ops: " + MeshBuildCageOpKind.allCases.map(\.rawValue).joined(separator: ", ") + "; selections by points, faces, edges, group, box, sphere, where, plane, facing, nearest, loop, ring, boundary, all or last. Every op's arguments, the selection keys and groups are in meshBuild.docs {topic: \"cage\"} (with the cage part's own keys): read it first. A finger from a hand's tip face: {\"op\":\"extrude\",\"select\":{\"group\":\"Index Base\"},\"distance\":[0.035,0.025,0.02],\"scale\":[0.95,0.9,0.75],\"as\":\"Index Tip\"}."
    /// Selections, groups and every op (the `cage` topic of meshBuild.docs).
    static let opsDoc = """
        Selection (`select`): keys intersect; {"points": [i]}, {"faces": [i]}, {"edges": [[a,b]]}, {"group": "Name"} (or a \
        list), {"box": {"min","max"} or {"center","size"}}, {"sphere": {"center","radius"}}, {"where": {"y": {">": 1.5}, "x": \
        [0.1, 0.3], "z": 0}} (> >= < <=, a [low, high] range or a value), {"plane": {"point","normal"}} (the side it faces), \
        {"facing": {"direction": "front"|"back"|"up"|"down"|"left"|"right"|[x,y,z], "within": 45}}, {"nearest": {"point": \
        [x,y,z], "count": 1}} (among what the other keys select), {"loop": [a,b]} (the edge loop through edge a-b), {"ring": [a,b]} (the edges across the quad \
        strip through it), {"boundary": true}, {"all": true}, {"last": true} (the previous op's result); then "union" / \
        "intersect" / "subtract": [selections], "grow" / "shrink": rings of neighbours. Shorthands: "Name" (a group), "all", \
        "last", [i, j] (points). Faces give their points; points give the faces whose points are all selected. Positions \
        are the points and face centers; front is -Z, right +X. \
        Groups: the part's pointGroups / faceGroups {name: [indices]} stay valid through every op; "as": "Name" writes an \
        op's result to a group (op "group" just names a selection, "ungroup" {names} removes groups). \
        Ops ("op"): extrude {select faces, distance m (a list: one per step), steps, scale (each step's size across the \
        direction vs the one before; a list per step; 0 closes to a point), direction "normal" (default, the faces' average) \
        | "each" (every point along its own normal) | a name | [x,y,z], offset [x,y,z] m added per step}: grows a limb or \
        finger with tapered rings in one call; the end faces are the result. inset {select faces, amount m, depth m (push \
        out; negative in), individual}. insertLoop {edge [a,b], at 0-1 from a (a list: several loops) or cuts n}: cuts the \
        ring of quads crossing the edge (a loop near an edge tightens the surface there). bevel {select edges (loop, edges, \
        or points: the edges between them), width m}: supporting loops that far each side, so the edge stays crisp. crease \
        {select edges, sharpness 0-10 (default 10; 0 removes)}. corner {select points, on}. delete {select faces}: opens a \
        hole (an eye socket, a neck opening; the result is the hole's border). bridge {select: a point on one open border, \
        with: a point on another, segments, twist}: joins two borders with the same number of points with quads. move {select, \
        by [x,y,z] or to [x,y,z] (the selection's center goes there)}, scale {by factor or [x,y,z], about}, rotate {degrees \
        [x,y,z] or one angle with axis, about}, all three with falloff m (points nearby follow smoothly less). relax \
        {select (default all), iterations 4, strength 0.5}: Taubin smoothing that evens points without shrinking. flatten \
        {select, plane (default: best fit), amount 0-1}, projectTo {select, plane or sphere {center, radius}}. \
        On a welded mirror cage (mirror with weld), points on the mirror plane stay on it and edges on the plane are where \
        the half continues (extrude makes no wall there; centers and normals count the mirror image). After each op, faces \
        collapsed to fewer than 3 points are dropped, points landing on another point are merged, faces wound against \
        their neighbours are flipped, with warnings; faces stay counter-clockwise from outside. Read indices with \
        meshBuild.get or {"op":"select"}. Example, a finger from a hand's tip face: {"op":"extrude","select":{"group":"Index \
        Base"},"distance":[0.035,0.025,0.02],"scale":[0.95,0.9,0.75],"as":"Index Tip"}.
        """
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, original) = try session.resolveMeshBuild(arguments, title)
        let (build, results) = try edited(original, part: arguments.part, ops: arguments.ops)
        if build != original {
            _ = try session.commands.require(session.applyMeshBuild(build, to: id, label: title), title)
        }
        let summary = MeshBuildResult(id, build, in: session)
        let part = build.parts.first { $0.name == arguments.part }!
        let points = part.points ?? []
        let box = points.isEmpty ? nil : Bounds(enclosing: points)
        let opWarnings = results.enumerated().flatMap { i, r in r.warnings.map { "ops[\(i)] \(r.op): \($0)" } }
        return Result(asset: id, path: summary.path, part: part.name, points: points.count, faces: part.faces?.count ?? 0, ops: results,
                      pointGroups: part.pointGroups, faceGroups: part.faceGroups,
                      cageBounds: box.map { (b: Bounds) in MeshBuildCageBounds(min: b.center - b.halfExtent, max: b.center + b.halfExtent, size: b.halfExtent * 2) },
                      warnings: opWarnings + summary.warnings, bounds: summary.bounds, triangles: summary.triangles)
    }

    /// `build` with the cage part `part` changed by `ops` (pure, for tests and the UI).
    public static func edited(_ build: MeshBuild, part name: String, ops: [MeshBuildCageOp]) throws -> (MeshBuild, [MeshBuildCageOpResult]) {
        guard let index = build.parts.firstIndex(where: { $0.name == name }) else { throw CommandError.failed("No part named \(name)") }
        let part = build.parts[index]
        guard var cage = MeshBuildCageEdit(part: part) else {
            throw CommandError.failed("Part \(name) is a \(part.shape.rawValue), not a cage (shape \"cage\")")
        }
        guard !ops.isEmpty else { throw CommandError.failed("ops is empty") }
        let results: [MeshBuildCageOpResult]
        do {
            results = try cage.apply(ops)
        } catch let error as MeshBuildCageOpError {
            throw CommandError.failed(error.message)
        }
        var build = build
        let changesNothing = ops.allSatisfy { $0.op == .select }
        if !changesNothing { build.parts[index] = cage.applied(to: part) }
        return (build, results)
    }
}

// The cage operation types take several shapes; the schema probe only sees the first.
extension MeshBuildCageSelection: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        let index: JSON = ["type": "integer"]
        let vector: JSON = ["type": "array", "items": ["type": "number"], "minItems": 3, "maxItems": 3]
        let range: JSON = ["description": "{\">\": v, \">=\": v, \"<\": v, \"<=\": v}, [low, high] or a value (equal)",
                           "oneOf": [["type": "number"], ["type": "array", "items": ["type": "number"]],
                                     ["type": "object", "properties": [">": ["type": "number"], ">=": ["type": "number"],
                                                                       "<": ["type": "number"], "<=": ["type": "number"]]]]]
        let nested: JSON = ["type": "array", "items": ["description": "a selection (same keys)"]]
        return [
            "description": "Points or faces of the cage (see the tool doc). Keys intersect. A string is a group name (\"all\", \"last\"); a list of numbers is points.",
            "oneOf": [
                ["type": "string"],
                ["type": "array", "items": index],
                ["type": "object", "properties": [
                    "all": ["type": "boolean"], "last": ["type": "boolean"],
                    "points": ["type": "array", "items": index], "faces": ["type": "array", "items": index],
                    "edges": ["type": "array", "items": ["type": "array", "items": index]],
                    "group": ["oneOf": [["type": "string"], ["type": "array", "items": ["type": "string"]]]],
                    "box": ["type": "object", "properties": ["min": vector, "max": vector, "center": vector, "size": vector]],
                    "sphere": ["type": "object", "properties": ["center": vector, "radius": ["type": "number"]]],
                    "where": ["type": "object", "properties": ["x": range, "y": range, "z": range]],
                    "plane": ["type": "object", "properties": ["point": vector, "normal": MeshBuildCageDirection.jsonSchema]],
                    "facing": MeshBuildCageFacing.jsonSchema,
                    "nearest": MeshBuildCageNearest.jsonSchema,
                    "loop": ["type": "array", "items": index, "minItems": 2, "maxItems": 2],
                    "ring": ["type": "array", "items": index, "minItems": 2, "maxItems": 2],
                    "boundary": ["type": "boolean"],
                    "union": nested, "intersect": nested, "subtract": nested,
                    "grow": ["type": "integer"], "shrink": ["type": "integer"],
                ]],
            ],
        ]
    }
    public static var jsonSchemaSample: MeshBuildCageSelection? { MeshBuildCageSelection(all: true) }
}

extension MeshBuildCageNumbers: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        ["description": "A number or a list of numbers.", "oneOf": [["type": "number"], ["type": "array", "items": ["type": "number"]]]]
    }
    public static var jsonSchemaSample: MeshBuildCageNumbers? { MeshBuildCageNumbers([1]) }
}

extension MeshBuildCageDirection: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        ["description": "front (-Z) | back | up | down | left | right | x | -x | y | -y | z | -z (extrude: normal | each), or [x, y, z].",
         "oneOf": [["type": "string"], ["type": "array", "items": ["type": "number"], "minItems": 3, "maxItems": 3]]]
    }
    public static var jsonSchemaSample: MeshBuildCageDirection? { .named("up") }
}

extension MeshBuildCageFacing: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        ["description": "Facing within `within` degrees (default 45) of a direction; or just the direction.",
         "oneOf": [MeshBuildCageDirection.jsonSchema,
                   ["type": "object", "properties": ["direction": MeshBuildCageDirection.jsonSchema, "within": ["type": "number"]]]]]
    }
    public static var jsonSchemaSample: MeshBuildCageFacing? { MeshBuildCageFacing(.named("up")) }
}

extension MeshBuildCageNearest: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        let vector: JSON = ["type": "array", "items": ["type": "number"], "minItems": 3, "maxItems": 3]
        return ["description": "The `count` (default 1) nearest a point; or just [x, y, z].",
                "oneOf": [vector, ["type": "object", "properties": ["point": vector, "count": ["type": "integer"]]]]]
    }
    public static var jsonSchemaSample: MeshBuildCageNearest? { MeshBuildCageNearest(.zero) }
}
