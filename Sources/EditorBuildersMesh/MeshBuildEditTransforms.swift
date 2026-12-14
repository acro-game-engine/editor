import EditorCore
import Engine
import EngineMCP
import Foundation

// Relative and pattern edits for `meshBuild.edit`: `updateParts` keys may be glob patterns
// ("Leg*", "* Left", "Wheel ?") or comma-separated lists of names and patterns, and its
// `moveBy`, `rotateBy`, `scaleBy` and `about` fields change parts relative to where they are;
// `transformParts` is a list of such moves.
//
// - Names match the file's parts (not mirror / repeat copies). `*` matches any run of
//   characters, `?` one. A name or pattern that matches nothing is an error listing close names.
// - `moveBy` [x, y, z] meters, `rotateBy` [x, y, z] degrees (about X, then Y, then Z, fixed
//   axes) and `scaleBy` (a number or [x, y, z]) work in the model's space (for parts on the root,
//   the parent's space is the same), applied in that order around `about`: a part name (its
//   origin) or a point [x, y, z] (default: each part's own origin, so rotateBy turns a part in
//   place and scaleBy only grows it). A part whose parent (at any depth) is also selected moves
//   and turns with it instead of on its own; scaleBy still grows it and scales its offset in its
//   parent. Sizes scale along the part's own axes (exact for parts turned by right angles).

/// Parts named by a name, a glob pattern or a list of them.
public struct MeshBuildPartSelector: Codable, Equatable, Sendable, JSONSchemaProviding {
    public var patterns: [String]

    public init(_ patterns: [String]) { self.patterns = patterns }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let one = try? c.decode(String.self) { patterns = [one] } else { patterns = try c.decode([String].self) }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        if patterns.count == 1 { try c.encode(patterns[0]) } else { try c.encode(patterns) }
    }

    public static var jsonSchema: JSON {
        ["description": "A part name, a glob pattern (\"Leg*\", \"* Left\"; * any run of characters, ? one) or a list of them.",
         "anyOf": [["type": "string"], ["type": "array", "items": ["type": "string"]]]]
    }
    public static var jsonSchemaSample: MeshBuildPartSelector? { MeshBuildPartSelector(["Part"]) }
}

/// A pivot: a part's name (its origin) or a point [x, y, z] in the model's space.
public enum MeshBuildPivot: Codable, Equatable, Sendable, JSONSchemaProviding {
    case part(String)
    case point(Vec3)

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let name = try? c.decode(String.self) { self = .part(name) } else { self = .point(try c.decode(Vec3.self)) }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .part(let name): try c.encode(name)
        case .point(let p): try c.encode(p)
        }
    }

    public static var jsonSchema: JSON {
        ["description": "A part's name (its origin) or a point [x, y, z] in the model's space.",
         "anyOf": [["type": "string"], ["type": "array", "items": ["type": "number"], "minItems": 3, "maxItems": 3]]]
    }
    public static var jsonSchemaSample: MeshBuildPivot? { .point(.zero) }
}

/// A scale: one number for all axes or [x, y, z].
public struct MeshBuildScaleBy: Codable, Equatable, Sendable, JSONSchemaProviding {
    public var factor: Vec3

    public init(_ factor: Vec3) { self.factor = factor }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let x = try? c.decode(Float.self) { factor = Vec3(repeating: x) } else { factor = try c.decode(Vec3.self) }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        if factor.x == factor.y && factor.y == factor.z { try c.encode(factor.x) } else { try c.encode(factor) }
    }

    public static var jsonSchema: JSON {
        ["description": "A factor for all axes, or [x, y, z].",
         "anyOf": [["type": "number"], ["type": "array", "items": ["type": "number"], "minItems": 3, "maxItems": 3]]]
    }
    public static var jsonSchemaSample: MeshBuildScaleBy? { MeshBuildScaleBy(Vec3(1, 1, 1)) }
}

/// One relative change of `meshBuild.edit`'s `transformParts`.
public struct MeshBuildPartTransform: Codable, Equatable, Sendable {
    /// The parts: a name, a pattern or a list.
    public var parts: MeshBuildPartSelector
    /// Meters, the model's space.
    public var moveBy: Vec3?
    /// Degrees about X, then Y, then Z (fixed axes of the model).
    public var rotateBy: Vec3?
    public var scaleBy: MeshBuildScaleBy?
    /// The pivot of rotateBy and scaleBy (default: each part's own origin).
    public var about: MeshBuildPivot?

    public init(parts: MeshBuildPartSelector, moveBy: Vec3? = nil, rotateBy: Vec3? = nil, scaleBy: MeshBuildScaleBy? = nil,
                about: MeshBuildPivot? = nil) {
        self.parts = parts
        self.moveBy = moveBy
        self.rotateBy = rotateBy
        self.scaleBy = scaleBy
        self.about = about
    }

    var isEmpty: Bool { moveBy == nil && rotateBy == nil && scaleBy == nil }
}

enum MeshBuildEditTransforms {
    /// The relative fields of an `updateParts` entry.
    static let relativeKeys: Set<String> = ["moveBy", "rotateBy", "scaleBy", "about"]

    /// Whether `pattern` matches `name` (`*` any run, `?` one character).
    static func glob(_ pattern: String, _ name: String) -> Bool {
        let p = Array(pattern), n = Array(name)
        var pi = 0, ni = 0, star = -1, mark = 0
        while ni < n.count {
            if pi < p.count && (p[pi] == "?" || p[pi] == n[ni]) {
                pi += 1
                ni += 1
            } else if pi < p.count && p[pi] == "*" {
                star = pi
                mark = ni
                pi += 1
            } else if star >= 0 {
                pi = star + 1
                mark += 1
                ni = mark
            } else {
                return false
            }
        }
        while pi < p.count && p[pi] == "*" { pi += 1 }
        return pi == p.count
    }

    /// The file's parts `patterns` name, in file order; throws listing close names for one that matches nothing.
    static func match(_ patterns: [String], in build: MeshBuild) throws -> [String] {
        let names = build.parts.map(\.name)
        var matched = Set<String>()
        for raw in patterns {
            // An exact name first (names may contain commas or wildcards); then a list "A, B".
            let pieces = names.contains(raw) ? [raw] : raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            for pattern in pieces where !pattern.isEmpty {
                let hits = names.contains(pattern) ? [pattern]
                    : pattern.contains("*") || pattern.contains("?") ? names.filter { glob(pattern, $0) } : []
                guard !hits.isEmpty else {
                    let close = MeshBuildNames.closest(to: pattern.replacingOccurrences(of: "*", with: "").replacingOccurrences(of: "?", with: ""),
                                                       in: names)
                    let copies = build.needsExpansion ? build.expansion().copies.filter { $0 == pattern || glob(pattern, $0) } : []
                    var message = pattern.contains("*") || pattern.contains("?") ? "No part matches '\(pattern)'" : "No part named \(pattern)"
                    if !copies.isEmpty { message += " (\(copies.prefix(3).map { "'\($0)'" }.joined(separator: ", ")) is a mirror/repeat copy: edit the part it comes from)" }
                    if !close.isEmpty { message += "; close names: \(close.map { "'\($0)'" }.joined(separator: ", "))" }
                    throw CommandError.failed(message)
                }
                matched.formUnion(hits)
            }
        }
        return names.filter { matched.contains($0) }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    /// Splits an `updateParts` entry into its field changes and its relative transform.
    static func split(_ fields: [String: JSONValue], key: String) throws -> ([String: JSONValue], MeshBuildPartTransform?) {
        var plain = fields
        var relative: [String: JSONValue] = [:]
        for k in relativeKeys { if let v = plain.removeValue(forKey: k) { relative[k] = v } }
        guard !relative.isEmpty else { return (plain, nil) }
        relative["parts"] = .string(key)
        do {
            let transform = try JSONDecoder().decode(MeshBuildPartTransform.self, from: JSONEncoder().encode(JSONValue.object(relative)))
            if transform.isEmpty, relative["about"] != nil {
                throw CommandError.failed("updateParts[\(key)]: `about` needs moveBy, rotateBy or scaleBy")
            }
            return (plain, transform)
        } catch let error as CommandError {
            throw error
        } catch {
            throw CommandError.failed("updateParts[\(key)]: moveBy and rotateBy are [x, y, z], scaleBy a number or [x, y, z], about a part name or [x, y, z]")
        }
    }

    /// A part's frame in the model's space, through its parents (as written in the file).
    struct Frame {
        var position: Vec3
        var rotation: Quat
        static let identity = Frame(position: .zero, rotation: .identity)
    }

    static func frames(_ build: MeshBuild) -> [String: Frame] {
        var firstIndex: [String: Int] = [:]
        for (i, part) in build.parts.enumerated() where firstIndex[part.name] == nil { firstIndex[part.name] = i }
        var out: [String: Frame] = [:]
        func frame(_ i: Int, _ depth: Int) -> Frame {
            let part = build.parts[i]
            if let f = out[part.name] { return f }
            var f = Frame(position: part.position, rotation: Quat(eulerDegrees: part.rotation))
            if depth < build.parts.count, let p = firstIndex[part.parent], p != i {
                let parent = frame(p, depth + 1)
                f = Frame(position: parent.position + parent.rotation * f.position, rotation: parent.rotation * f.rotation)
            }
            out[part.name] = f
            return f
        }
        for i in build.parts.indices { _ = frame(i, 0) }
        return out
    }

    static func tidy(_ v: Vec3, _ scale: Float) -> Vec3 {
        func f(_ x: Float) -> Float {
            let r = (x * scale).rounded() / scale
            return r == 0 ? 0 : r
        }
        return Vec3(f(v.x), f(v.y), f(v.z))
    }

    /// A scale along the model's axes seen along a frame's own axes (the diagonal of Rᵀ S R).
    static func local(_ s: Vec3, _ q: Quat) -> Vec3 {
        let axes = [q * Vec3(1, 0, 0), q * Vec3(0, 1, 0), q * Vec3(0, 0, 1)]
        return Vec3(dot(axes[0] * axes[0], s), dot(axes[1] * axes[1], s), dot(axes[2] * axes[2], s))
    }

    /// Applies `transform` to `build`.
    static func apply(_ transform: MeshBuildPartTransform, to build: inout MeshBuild) throws {
        guard !transform.isEmpty else { throw CommandError.failed("transformParts: give moveBy, rotateBy or scaleBy") }
        let names = try match(transform.parts.patterns, in: build)
        let selected = Set(names)
        let frames = frames(build)
        var pivot: Vec3?
        switch transform.about {
        case .part(let name):
            guard let f = frames[name] else {
                let close = MeshBuildNames.closest(to: name, in: build.parts.map(\.name))
                throw CommandError.failed("about: no part named \(name)" + (close.isEmpty ? "" : "; close names: \(close.map { "'\($0)'" }.joined(separator: ", "))"))
            }
            pivot = f.position
        case .point(let p): pivot = p
        case nil: break
        }
        let turn = Quat(eulerDegrees: transform.rotateBy ?? .zero)
        let scale = transform.scaleBy?.factor ?? Vec3(1, 1, 1)
        let move = transform.moveBy ?? .zero
        for (i, part) in build.parts.enumerated() where selected.contains(part.name) {
            // Is a parent (at any depth) selected too? Then this part follows it.
            var up = part.parent, follows = false, steps = 0
            while !up.isEmpty, steps < build.parts.count {
                if selected.contains(up) { follows = true; break }
                up = build.parts.first { $0.name == up }?.parent ?? ""
                steps += 1
            }
            let own = frames[part.name] ?? .identity
            if transform.scaleBy != nil { build.parts[i].size = part.size * local(scale, own.rotation) }
            if follows {
                // Its offset in the scaled parent grows with it.
                if transform.scaleBy != nil, let parent = frames[part.parent] {
                    build.parts[i].position = tidy(part.position * local(scale, parent.rotation), 1e5)
                }
                continue
            }
            let parent = part.parent.isEmpty ? Frame.identity : frames[part.parent] ?? .identity
            let center = pivot ?? own.position
            let world = center + turn * ((own.position - center) * scale) + move
            build.parts[i].position = tidy(parent.rotation.inverse * (world - parent.position), 1e5)
            if transform.rotateBy != nil {
                build.parts[i].rotation = tidy((parent.rotation.inverse * turn * own.rotation).normalized.eulerDegrees, 1e4)
            }
        }
    }
}
