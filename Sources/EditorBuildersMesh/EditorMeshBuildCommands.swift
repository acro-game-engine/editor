import EditorCore
import Engine
import EngineMCP
import Foundation

/// The mesh builder tools: `meshBuild.new`, `meshBuild.get`, `meshBuild.set`, `meshBuild.edit`.
@MainActor
public enum EditorMeshBuildCommands {
    public static let all: [any EditorCommand.Type] = [
        MeshBuildNewCommand.self,
        MeshBuildGetCommand.self,
        MeshBuildSetCommand.self,
        MeshBuildEditCommand.self,
        MeshBuildCageCommand.self,  // EditorMeshBuildCageCommand.swift
        MeshBuildOpenCommand.self,
        MeshBuildViewCameraCommand.self,
        MeshBuildPreviewCommand.self,
        MeshBuildCompareCommand.self,
        MeshBuildQueryCommand.self,
        MeshBuildExamplesCommand.self,
        MeshBuildDocsCommand.self,  // MeshBuildDocs.swift
    ]

    /// The core meshBuild.new carries (set and edit point to it): the conventions, the shape names, the most-used keys and the loop. The full reference is split into
    /// `meshBuild.docs` topics (MeshBuildDocs.swift), so an agent loads only what it needs.
    static let coreDoc: String =
        "A mesh build is a model made of `parts` (and optional `animations`); every key is optional. " + conventionsDoc + " Shapes: "
            + MeshBuildShape.allCases.map(\.rawValue).joined(separator: "|") + " (a group has no mesh: a pivot for children). "
            + "Most-used part keys: name, shape, parent, position, rotation, size, segments, color [r,g,b] 0-1, look, wear, roughness, metallic, glow, bevel, mirror, repeat, profile (lathe/extrude), path (sweep), sections (loft), blend/smooth (sculpt children), attach. "
            + workflowDoc + " The full reference is in meshBuild.docs {topic} (several: {topic: [\"sculpt\", \"looks\"]}); read the topics you use before building: "
            + MeshBuildDocs.topicList + "."

    /// What meshBuild.set and meshBuild.edit say about the format (meshBuild.new carries the core).
    static let pointerDoc = "Parts and animations as in meshBuild.new (its description has the conventions); meshBuild.docs {topic} has the full reference: " + MeshBuildDocs.topicNames + "."

    /// The file's part keys (the `conventions` topic).
    static let partsDoc = """
        A mesh build is a model made of shapes: `parts` (each: name, shape \
        group|box|sphere|hemisphere|cylinder|cone|capsule|torus|tube|plane|wedge|pyramid|lathe|extrude|sculpt|sweep|loft|foliage|include|cage|text|decal, parent (another part's name; \
        children move with it), position [x,y,z] m: the part's center in the parent's space, rotation [x,y,z] degrees \
        (about X, then Y, then Z, fixed axes; children inherit it), size [x,y,z] m (the box the shape fills; lathe/extrude/sweep/loft: a multiplier, see the shapes and curves topics), segments, \
        thickness (tube wall), color [r,g,b] 0-1 sRGB, opacity, texture (path under Assets/ such as "Textures/brick.png" \
        or a .proctex, or "asset:<id>"), textureScale [u,v], worldUV (texture keeps its size in meters), metallic, \
        roughness, glow [r,g,b] emitted color, glowStrength, material (a .material asset replacing the look)) and \
        `animations` (see the animation topic). Every key is optional. A group part has no mesh: use it as a pivot (hinge, \
        turret) for animated children. Other part keys: groom (a .groom file: fur grown on the part, see groom.apply), \
        physicsMaterial (a .physmat asset: friction, bounce and sounds when it collides). File keys besides parts and \
        animations: ao (looks topic), lod, lodDistances, impostor and wind (plants topic).
        """

    /// Units, axes and the origin (in the core and the `conventions` topic).
    static let conventionsDoc = """
        Conventions: meters; +Y is up, the model's front faces -Z (the engine's forward), +X is its right. The origin is \
        the model's base center: it stands on y=0, so a 1 m box on the ground has position [0,0.5,0]. A part's position \
        is its center in the parent's space; rotation [x,y,z] degrees turns it about X, then Y, then Z (fixed axes), and \
        children inherit it. Cylinders, cones, capsules and tubes run along Y: a wheel on an axle along X (a vehicle \
        facing -Z) needs rotation [0,0,90], one on an axle along Z [90,0,0]. Real sizes: person 1.8 m, door 2 x 0.9 m, \
        table top 0.75 m high, chair seat 0.45 m, car about 4.5 x 1.5 x 1.8 m (long, high, wide).
        """

    /// What the primitives draw (the `shapes` topic, before `MeshBuildPart.shapesDoc`).
    static let primitivesDoc = """
        Primitives fill their part's `size` box, centered on its origin: box; sphere (an ellipsoid); hemisphere (flat \
        base at the bottom of the box, dome up); cylinder (along Y: diameter size.x by size.z, height size.y); cone (along \
        Y, tip up); capsule (along Y, rounded ends); torus (a ring in XZ, tube thickness size.y); tube (a hollow cylinder \
        along Y, wall `thickness` m); plane (a flat quad in XZ facing up); wedge (a ramp: full height at -Z sloping to \
        nothing at +Z); pyramid (square base, tip up). `segments` sets how smooth round shapes are.
        """

    /// The `animations` key (the `animation` topic).
    static let animationDoc = """
        Animations: `animations` (each: name, autoplay (default true; every autoplay animation plays at once in play \
        mode and games), loop loop|once|pingPong, speed, motions (ready-made: {part, kind spin|bob|swing|pulse|shake, \
        axis x|y|z (the part's own axes), amount (spin: turns, bob/shake: m, swing: degrees, pulse: growth fraction), \
        period seconds}) and tracks (keyframes: {part, property position|rotation|scale, interpolation \
        linear|hermite|step, keys [{time, value [x,y,z]}]}; values are relative to the part's rest pose: position offset \
        in m, rotation degrees added, scale multiplier (1 = unchanged))). Animate a group part to swing its children \
        about the group's origin (a hinge, a turret); a sculpt is one mesh, so animate the sculpt, not its children. \
        meshBuild.edit adds motions and tracks with addMotions / addTracks (into `animation`); meshBuild.preview poses \
        one with `animation` and `time`; mirror and repeat copies play their source's animation mirrored.
        """

    /// What every result reports (the `checks` topic).
    static let resultsDoc = """
        Results include `bounds` (size, min, max, base), `triangles` and warnings about floating, buried, hidden or \
        out-of-scale parts, a model off the ground, parts sunk halfway into others, meshes passing through themselves, walls too thin \
        to see and cages with holes or edges of three faces. meshBuild.get adds every part's world box.
        """

    /// The build loop (in the core and the `checks` topic).
    static let workflowDoc = """
        Workflow: build, look at it with meshBuild.preview and measure it with meshBuild.query (raycasts, surface points, \
        sections, gaps on the real surface), fix the result's warnings, repeat; meshBuild.compare scores it against \
        reference images; meshBuild.examples {technique} has correct builds to copy.
        """

    /// Which tool checks what (the `checks` topic).
    static let checkToolsDoc = """
        Checking tools: meshBuild.preview draws front, right, top and 3/4 views (`mode` wireframe|normals|xray|density \
        for diagnostics, `section` to cut the model open, `focus`/`zoom`/`parts` for close-ups, `labels`, `highlight`); \
        meshBuild.query answers with numbers (where a ray hits, the surface point seen from a side, outlines in a \
        cutting plane, the gap or overlap between two parts); meshBuild.compare overlays reference images and lists \
        where the silhouette and colors differ, with a lathe profile to copy; meshBuild.open and meshBuild.viewCamera \
        show it in the Mesh Builder tab. Each tool's own description has its arguments.
        """

    /// The look part keys and the file's `ao` (the `looks` topic).
    static let looksDoc = """
        Looks: a part's look gives it a realistic surface (generated color, bump, roughness and metal textures, sized in \
        meters, so it looks right at any part size): \(MeshBuildLook.allCases.map(\.rawValue).joined(separator: "|")). \
        Its color tints the look (the average color: a stain for wood, the paint of paintedMetal; leave color out for the \
        look's own); metallic is ignored, roughness (if set) sets the average. lookScale: meters per texture tile \
        (default per look); wear 0-1: grime in low spots, scratches, chipped paint, darker creases, and worn convex edges \
        and corners (paint chipped to bare metal or wood, lighter rubbed wood, stone and leather, polished edges on \
        rusty and plain metal; sharp and bevelled edges count, smooth round sides don't; chips wrap around edges and \
        corners); grain x|y|z: the \
        part axis wood grain, planks and brushing run along (default: y on round shapes, else the longest side). The \
        file's ao (default false; the examples set true) bakes ambient occlusion, darkening parts where they meet; it \
        tessellates every mesh (to about 30k triangles a model), so leave it off for simple or repeated pieces. Use looks for anything meant \
        to look real. Example: {"name": "Lid", "shape": "box", "size": [0.8, 0.05, 0.6], "look": "planks", "wear": 0.4}, \
        {"name": "Hinge", "look": "paintedMetal", "color": [0.1, 0.1, 0.1], "wear": 0.6}. \
        Skin and eyes (no textures; the engine's skin and eye shading): look "skin" (subsurface scattering, \
        two specular lobes, pores; transmission 0-1 lets light through thin parts, off by default) and "lips" (smoother, glossier, a rose tint of the tone), with \
        an optional skin {style realistic|stylized (soft: little scattering, no pores), tone \
        pale|light|medium|tan|brown|deep (used while color is left out; else color is the skin color), subsurface 0-2 \
        (1 real skin), radius m (0.008), falloff [r,g,b], transmission 0-1, roughness, pores 0-1, poreScale per m, \
        sheen 0-1}; look "eye" on a sphere: an eyeball whose iris faces the part's -Z (rotate the part to aim it), \
        with an optional eye {iris blue|green|hazel|brown|grey or [r,g,b], irisSize (0.5 of the radius), pupilSize \
        (0.36 of the iris), limbalRing 0-1, sclera [r,g,b], veins 0-1, irisDepth}; it draws the iris, pupil, cornea and \
        glint itself. Example: {"name": "Face", "shape": "cage", "look": "skin", "color": [0.8, 0.6, 0.49]}, {"name": \
        "Eye Left", "shape": "sphere", "size": [0.024, 0.024, 0.024], "look": "eye", "eye": {"iris": "brown"}}.
        """

    /// The `mirror` / `repeat` part keys (the `symmetry` topic).
    static let symmetryDoc = """
        Symmetry: a part's mirror ("x"|"y"|"z" or ["x","z"]: every combination) adds a mirror image of it and its children \
        across the parent's plane through its origin, and repeat {count (parts in all, the original first), offset [x,y,z] \
        step per copy, radial {axis (default y), angle (total degrees, default 360 = evenly round), radius (ring around \
        the part's own position; omitted: around the parent's origin)}} adds copies "<name> 2", "<name> 3"… (repeat \
        first, then mirror); a mirror copy's name swaps Left/Right or L/R (x), Top/Bottom or Upper/Lower (y), \
        Front/Back (z), else gets " (mirror x)", copies play their source's animations mirrored, tracks and partColors \
        can name them, and results list them in `copies`.
        """
}

extension EditorSession {
    /// Writes a mesh build to "`name`.meshbuild" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createMeshBuildAsset(in folder: String, name: String = "New Model", build: MeshBuild = .starter) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Mesh Build") else {
            log.error("New Mesh Build: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".meshbuild"))
        do {
            let id = try assets.createMeshBuild(build, at: path)
            log.info("Created mesh build \(path)")
            return id
        } catch {
            log.error("New Mesh Build failed: \(error)")
            return nil
        }
    }

    /// Whether `id` is a `.meshbuild` file.
    public func isMeshBuildFile(_ id: AssetID) -> Bool {
        assets?.record(id)?.importer == MeshBuildImporter().name
    }

    /// Replaces the contents of the mesh build `id` as one undo step (undo writes the old
    /// contents back; placed copies follow). Returns the import's warnings, nil on failure.
    /// `previous`: what undo writes back, when the file already holds a live preview of the edit
    /// (a drag in the Mesh Builder writes the file as it goes; the step undoes to where it began).
    @discardableResult
    public func applyMeshBuild(_ build: MeshBuild, to id: AssetID, label: String = "Edit Mesh Build", previous: MeshBuild? = nil) -> [String]? {
        guard let assets, let old = previous ?? assets.meshBuild(of: id) else {
            log.error("\(label): \(id) isn't a readable .meshbuild file")
            return nil
        }
        guard old != build else { return [] }
        let command = MeshBuildFileEditCommand(asset: id, old: old, new: build, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }
}

/// Makes mesh build edits undoable: performing writes `new` to the file, reverting writes `old`
/// back. Each write reimports it and the session rebuilds placed copies.
public struct MeshBuildFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: MeshBuild
    public let new: MeshBuild
    /// The last write's import warnings.
    let warnings = Box<[String]>([])
    private weak var database: AssetDatabase?

    final class Box<T> {
        var value: T
        init(_ value: T) { self.value = value }
    }

    public init(asset: AssetID, old: MeshBuild, new: MeshBuild, in database: AssetDatabase, label: String = "Edit Mesh Build") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ build: MeshBuild) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeMeshBuild(build, to: asset)
    }
}

/// Arguments naming a `.meshbuild` file.
public protocol MeshBuildTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

extension EditorSession {
    /// The mesh build named by `target` and its contents.
    func resolveMeshBuild(_ target: some MeshBuildTarget, _ title: String) throws -> (AssetID, MeshBuild) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isMeshBuildFile(id), let build = assets?.meshBuild(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .meshbuild file")
        }
        return (id, build)
    }
}

/// What the editing tools return.
public struct MeshBuildResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// The prefab to place with asset.instantiate ("asset:<id>" works too).
    public var prefab: AssetReference
    /// Part names in file order.
    public var parts: [String]
    public var animations: [String]
    /// Problems to fix: import problems (missing parents, textures, animated parts that don't
    /// exist) and spatial ones (floating, buried, hidden or out-of-scale parts, a model not
    /// standing on y = 0).
    public var warnings: [String]
    /// Where the model is: overall size and extent in meters, and its lowest point (0: on the ground).
    public var bounds: MeshBuildBounds?
    /// Entities placed in the scene (meshBuild.new with `place`).
    public var entities: [EntityID]?
    /// The parts `mirror` and `repeat` add, by name (nil: none).
    public var copies: [String]?
    /// Triangles in the imported model at full detail: keep game models light (a tree well under 15k).
    public var triangles: Int?
    /// Plants (builds with foliage, or `lod` true): triangles at each detail level, full detail
    /// first, then levels 1, 2 and the impostor (MeshBuildLOD.swift); nil without levels.
    public var lodTriangles: [Int]?
    /// Plants: the camera distances in meters where levels 1, 2 and the impostor take over.
    public var lodDistances: [Float]?
    /// Where `attach` put parts: the target, the position (parent space), rotation when aligned, and the
    /// surface point and normal (model space). MeshBuildResult+Relations.swift.
    public var attached: [MeshBuildAttachment]?
    /// What `repeat.along` / `repeat.on` made: copies in all and their spacing.
    public var patterns: [MeshBuildPatternReport]?
    /// Each include part → the .meshbuild file it draws.
    public var includes: [String: String]?
}

extension MeshBuildResult {
    @MainActor init(_ id: AssetID, _ build: MeshBuild, entities: [EntityID]? = nil, includePartBounds: Bool = false,
                    in session: EditorSession) {
        let record = session.assets?.record(id)
        let prefab = record?.objects.first { $0.kind == .prefab }.map { AssetReference(id, subAsset: $0.id) } ?? AssetReference(id)
        let check = MeshBuildCheck.report(build, includePartBounds: includePartBounds, in: session)
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", prefab: prefab, parts: build.parts.map(\.name),
                  animations: build.animations.map(\.name),
                  warnings: (record?.importError.map { ["import failed: \($0)"] } ?? []) + check.warnings,
                  bounds: check.bounds, entities: entities)
        let expansion = build.needsExpansion ? build.expansion() : nil
        let copies = expansion?.copies ?? []
        self.copies = copies.isEmpty ? nil : copies
        if let expansion { setRelations(expansion) }  // MeshBuildResult+Relations.swift
        if let record, let assets = session.assets {
            let meshes = record.objects.filter { $0.kind == .mesh }
            if let model = assets.prefab(prefab), case let levels = MeshBuildResult.levelTriangles(model, assets: assets), !levels.triangles.isEmpty {
                triangles = levels.triangles.first
                lodTriangles = levels.triangles.count > 1 ? levels.triangles : nil
                lodDistances = levels.distances
            } else {
                let total = meshes.reduce(0) { $0 + (assets.mesh(AssetReference(id, subAsset: $1.id))?.indices.count ?? 0) / 3 }
                triangles = meshes.isEmpty ? nil : total
            }
        }
    }
}

public enum MeshBuildNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Model" (the file gets ".meshbuild").
        public var name: String?
        /// The contents (default: one box).
        public var build: MeshBuild?
        /// Also place it in the scene (default false).
        public var place: Bool?
        /// Where to place it.
        public var position: Vec3?
        public init(folder: String? = nil, name: String? = nil, build: MeshBuild? = nil, place: Bool? = nil, position: Vec3? = nil) {
            self.folder = folder
            self.name = name
            self.build = build
            self.place = place
            self.position = position
        }
    }

    public static let id: CommandID = "meshBuild.new"
    public static let title = "New Mesh Build"
    public static let doc = "Writes a .meshbuild file in `folder` (default: the Assets root) and imports it as a model (a prefab of its parts, one mesh and material per part), optionally placing it in the scene (`place`, at `position`; undoable). Returns the asset, its prefab, the part names, `bounds` and warnings. Edit it later with meshBuild.edit (small changes) or meshBuild.set (whole contents); placed copies update. " + EditorMeshBuildCommands.coreDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MeshBuildResult {
        let build = (arguments.build ?? .starter).materializingCages()  // a cage's `from` becomes points to edit
        let id = try session.commands.require(session.createMeshBuildAsset(
            in: arguments.folder ?? "", name: arguments.name ?? "New Model", build: build), title)
        var entities: [EntityID]?
        if arguments.place == true {
            entities = session.instantiate(.asset(id), at: arguments.position ?? .zero)
            try session.commands.check(!(entities ?? []).isEmpty, title)
        }
        return MeshBuildResult(id, build, entities: entities, in: session)
    }
}

/// Problems with a mesh build found without importing: its references (the same ones the
/// importer warns about) and where its parts are (MeshBuildSpatial.swift).
@MainActor
enum MeshBuildCheck {
    /// Reference problems, then spatial warnings, and the bounds.
    static func report(_ build: MeshBuild, includePartBounds: Bool = false, in session: EditorSession)
        -> (warnings: [String], bounds: MeshBuildBounds?) {
        let spatial = spatial(build, includeParts: includePartBounds)
        return (problems(build, in: session) + spatial.warnings, spatial.bounds)
    }

    /// Problems with the references: duplicate names, missing parents, textures, materials and animated parts.
    static func problems(_ build: MeshBuild, in session: EditorSession) -> [String] {
        let expansion = build.expansion()  // mirror / repeat copies count as parts
        var problems: [String] = expansion.warnings
        let names = build.parts.map(\.name)
        let known = Set(expansion.build.parts.map(\.name))
        if Set(names).count != names.count { problems.append("some parts share a name; parenting and animation use the first") }
        for part in build.parts {
            if !part.parent.isEmpty && !known.contains(part.parent) { problems.append("part '\(part.name)' has a missing parent '\(part.parent)'") }
            problems += part.shapeWarnings.map { "part '\(part.name)': \($0)" }
            for (value, kind) in [(part.texture, AssetKind.texture), (part.material, .material)] where !value.isEmpty {
                if MeshBuildCheck.resolve(value, session: session) == nil { problems.append("part '\(part.name)': no \(kind.rawValue) asset '\(value)'") }
            }
        }
        problems += build.sculptWarnings()
        for animation in build.animations {
            for track in animation.allTracks where !known.contains(track.part) {
                problems.append("animation '\(animation.name)' moves a part that doesn't exist: '\(track.part)'")
            }
        }
        return problems
    }

    static func resolve(_ value: String, session: EditorSession) -> AssetID? { EditorBuilderSupport.resolve(value, session: session) }
}

public enum MeshBuildGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        /// The .meshbuild file.
        public var asset: AssetReference?
        /// Or its path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var asset: AssetID
        public var path: String
        public var prefab: AssetReference
        public var build: MeshBuild
        public var warnings: [String]
        /// Overall and per-part boxes in the model's space.
        public var bounds: MeshBuildBounds?
    }

    public static let id: CommandID = "meshBuild.get"
    public static let title = "Get Mesh Build"
    public static let doc = "Reads a .meshbuild file: its parts and animations (every field, defaults included), the prefab to place, warnings (broken references; floating, buried, hidden or out-of-scale parts; a model not standing on y=0) and `bounds`: overall size, min, max and base height plus every part's world box (rest pose, meters)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, build) = try session.resolveMeshBuild(arguments, title)
        let summary = MeshBuildResult(id, build, includePartBounds: true, in: session)
        return Result(asset: id, path: summary.path, prefab: summary.prefab, build: build, warnings: summary.warnings,
                      bounds: summary.bounds)
    }
}

public enum MeshBuildSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults, not the file's old values.
        public var build: MeshBuild
        public init(asset: AssetReference? = nil, path: String? = nil, build: MeshBuild) {
            self.asset = asset
            self.path = path
            self.build = build
        }
    }

    public static let id: CommandID = "meshBuild.set"
    public static let title = "Set Mesh Build"
    public static let doc = "Replaces a .meshbuild file's whole contents and reimports it; placed copies update. Undoable. For a few changes, meshBuild.edit is shorter. " + EditorMeshBuildCommands.pointerDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MeshBuildResult {
        let (id, _) = try session.resolveMeshBuild(arguments, title)
        let build = arguments.build.materializingCages()  // a cage's `from` becomes points to edit
        _ = try session.commands.require(session.applyMeshBuild(build, to: id, label: title), title)
        return MeshBuildResult(id, build, in: session)
    }
}

public enum MeshBuildEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Parts to remove by name (their children move up to the removed part's parent).
        public var removeParts: [String]?
        /// Parts to add (a name already taken gets " 2"…; the result lists the final names).
        public var addParts: [MeshBuildPart]?
        /// Changes to existing parts: part name → the fields to change, e.g.
        /// {"Wheel": {"color": [0,0,0], "size": [0.6, 0.2, 0.6]}}. A "name" key renames the part
        /// and every reference to it.
        public var updateParts: [String: JSONValue]?
        /// Animations to remove by name.
        public var removeAnimations: [String]?
        /// Animations to add (replacing any with the same name).
        public var addAnimations: [MeshBuildAnimation]?
        /// Ready-made motions to add to the animation named `animation`.
        public var addMotions: [MeshBuildMotion]?
        /// Keyframe tracks to add to the animation named `animation`.
        public var addTracks: [MeshBuildTrack]?
        /// The animation `addMotions` / `addTracks` go into (created when missing). Default: the first animation, else "Idle".
        public var animation: String?
        /// Relative moves of parts by name, pattern or list, after updateParts (MeshBuildEditTransforms.swift).
        public var transformParts: [MeshBuildPartTransform]?
        public init(asset: AssetReference? = nil, path: String? = nil, removeParts: [String]? = nil, addParts: [MeshBuildPart]? = nil,
                    updateParts: [String: JSONValue]? = nil, removeAnimations: [String]? = nil,
                    addAnimations: [MeshBuildAnimation]? = nil, addMotions: [MeshBuildMotion]? = nil,
                    addTracks: [MeshBuildTrack]? = nil, animation: String? = nil, transformParts: [MeshBuildPartTransform]? = nil) {
            self.asset = asset
            self.path = path
            self.removeParts = removeParts
            self.addParts = addParts
            self.updateParts = updateParts
            self.removeAnimations = removeAnimations
            self.addAnimations = addAnimations
            self.addMotions = addMotions
            self.addTracks = addTracks
            self.animation = animation
            self.transformParts = transformParts
        }
    }

    public static let id: CommandID = "meshBuild.edit"
    public static let title = "Edit Mesh Build"
    public static let doc = "Changes part of a .meshbuild file in one undoable step, in this order: removeParts, addParts, updateParts (name → fields to change; \"name\" renames), transformParts, removeAnimations, addAnimations, then addMotions / addTracks into `animation`. " + relativeEditsDoc + " Placed copies update. Returns the part and animation names, `bounds` and warnings (broken references and spatial problems). " + EditorMeshBuildCommands.pointerDoc

    /// Pattern keys and relative moves (here and in the `relations` topic).
    static let relativeEditsDoc = "Edits by pattern and relative moves: an updateParts key may be a glob pattern \"Leg*\", \"* Left\" or a list \"A, B\", and moveBy [x,y,z] m, rotateBy [x,y,z] degrees, scaleBy (number or [x,y,z]) with about (a part or a point; default each part's origin) change parts relative to where they are, in the model's space (a child of a selected part follows it); transformParts [{parts: name, pattern or list, moveBy, rotateBy, scaleBy, about}] does the same as a list."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MeshBuildResult {
        let (id, original) = try session.resolveMeshBuild(arguments, title)
        let build = try edited(original, with: arguments)
        _ = try session.commands.require(session.applyMeshBuild(build, to: id, label: title), title)
        return MeshBuildResult(id, build, in: session)
    }

    /// `build` with the edits of `arguments` applied (pure, for tests and the UI).
    public static func edited(_ build: MeshBuild, with arguments: Arguments) throws -> MeshBuild {
        var build = build
        if let names = arguments.removeParts, !names.isEmpty {
            let missing = names.filter { name in !build.parts.contains { $0.name == name } }
            guard missing.isEmpty else { throw CommandError.failed("No part named \(missing.joined(separator: ", "))") }
            build.removeParts(Set(names))
        }
        for var part in arguments.addParts ?? [] {
            part.name = build.uniquePartName(part.name)
            build.parts.append(part)
        }
        for (key, changes) in (arguments.updateParts ?? [:]).sorted(by: { $0.key < $1.key }) {
            // Keys may be patterns or lists, and moveBy / rotateBy / scaleBy are relative (MeshBuildEditTransforms.swift).
            guard case .object(let allFields) = changes else { throw CommandError.failed("updateParts[\(key)] must be an object of fields") }
            let names = try MeshBuildEditTransforms.match([key], in: build)
            let (fields, relative) = try MeshBuildEditTransforms.split(allFields, key: key)
            if names.count > 1, fields["name"] != nil { throw CommandError.failed("updateParts[\(key)]: \"name\" renames one part, but this matches \(names.count)") }
            var renamed: [String: String] = [:]
            for name in names where !fields.isEmpty {
                guard let index = build.parts.firstIndex(where: { $0.name == name }) else { throw CommandError.failed("No part named \(name)") }
                var json = try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(build.parts[index]))
                guard case .object(var current) = json else { continue }
                for (key, value) in fields { current[key] = value }
                json = .object(current)
                let updated: MeshBuildPart
                do { updated = try JSONDecoder().decode(MeshBuildPart.self, from: JSONEncoder().encode(json)) } catch {
                    throw CommandError.failed("updateParts[\(name)]: \(error)")
                }
                let newName = updated.name
                build.parts[index] = updated
                build.parts[index].name = name
                if newName != name {
                    guard !build.parts.contains(where: { $0.name == newName }) else { throw CommandError.failed("A part is already named \(newName)") }
                    build.renamePart(name, to: newName)
                    renamed[name] = newName
                }
            }
            if var relative {
                relative.parts = MeshBuildPartSelector(names.map { renamed[$0] ?? $0 })
                try MeshBuildEditTransforms.apply(relative, to: &build)
            }
        }
        for transform in arguments.transformParts ?? [] { try MeshBuildEditTransforms.apply(transform, to: &build) }
        if let names = arguments.removeAnimations { build.animations.removeAll { names.contains($0.name) } }
        for animation in arguments.addAnimations ?? [] {
            if let i = build.animations.firstIndex(where: { $0.name == animation.name }) {
                build.animations[i] = animation
            } else {
                build.animations.append(animation)
            }
        }
        let motions = arguments.addMotions ?? [], tracks = arguments.addTracks ?? []
        if !motions.isEmpty || !tracks.isEmpty {
            let name = arguments.animation ?? build.animations.first?.name ?? "Idle"
            if !build.animations.contains(where: { $0.name == name }) { build.animations.append(MeshBuildAnimation(name: name)) }
            let i = build.animations.firstIndex { $0.name == name }!
            build.animations[i].motions += motions
            build.animations[i].tracks += tracks
        }
        return build.materializingCages()  // a cage's `from` becomes points to edit
    }
}

// A sculpt's `simplify` and `bake` take `true` or an object (MeshBuildSculptOptions.swift); the probe only sees the first.
extension MeshBuildSimplify: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        [
            "description": "Sculpts only: decimate the mesh (true, or an object). tolerance: meters the surface may move (default a quarter cell); ratio (0-1) or triangles: a target count.",
            "oneOf": [
                ["type": "boolean"],
                ["type": "object", "properties": ["ratio": ["type": "number"], "triangles": ["type": "integer"], "tolerance": ["type": "number"]]],
            ],
        ]
    }
}

extension MeshBuildBake: JSONSchemaProviding {
    public static var jsonSchema: JSON {
        [
            "description": "Sculpts only: a low mesh with the full mesh's normals and occlusion baked into a texture (true, or an object). textureSize 128-2048 (default 512), ratio: share of triangles kept (default 0.1).",
            "oneOf": [
                ["type": "boolean"],
                ["type": "object", "properties": ["textureSize": ["type": "integer"], "ratio": ["type": "number"]]],
            ],
        ]
    }
}
