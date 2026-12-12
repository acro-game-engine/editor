import Engine
import Foundation

/// The Water builder tools (Roadmap 5A): `water.new`, `water.get`, `water.set`, `water.edit`,
/// `water.place`, `water.lake` (the Terrain hook), `water.river` (the Path hook), `water.sample`,
/// `water.open` (WaterWorkspace.swift), `water.preview` and `water.examples`.
@MainActor
public enum EditorWaterCommands {
    public static let all: [any EditorCommand.Type] = [
        WaterNewCommand.self, WaterGetCommand.self, WaterSetCommand.self, WaterEditCommand.self, WaterPlaceCommand.self,
        WaterLakeCommand.self, WaterRiverCommand.self, WaterSampleCommand.self, WaterOpenCommand.self, WaterPreviewCommand.self,
        WaterExamplesCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .water profile is a water surface's look and waves (every key optional): waves [{direction degrees (0 +X, 90 +Z), \
        wavelength m, amplitude m, steepness 0..1, speed (x dispersion), phase}] (at most 8; empty: generated from the wind), \
        wind m/s (4; 0 flat, 3 a lake, 8 open sea, 15 a storm: Pierson-Moskowitz peak wavelength and height), windDirection degrees, \
        spread degrees (50), choppiness 0..1 (0.5: crest sharpness), seed, waveScale (x heights); color [r,g,b] linear (the light \
        deep water scatters), shallowColor [r,g,b] (tint of the bed seen through it), absorption [r,g,b] per meter (Beer-Lambert; \
        larger is murkier), clarity m (0: use absorption as is; else how far you see), roughness 0.01..0.3, refraction 0..2, \
        reflectivity 0..1, screenSpaceReflections (true; falls back to reflection probes and the sky), foam {shoreDepth m (foam \
        where the water is shallower), crests 0..1, amount, color, scale m}, ripples (strength), rippleScale m, flowSpeed m/s \
        (rivers), density kg/m³ (buoyancy; 1000 fresh, 1025 sea), drag (x Buoyancy drag). Presets: \
        \(WaterPreset.allCases.map { "\($0.rawValue) (\($0.summary))" }.joined(separator: "; ")). A WaterBody component uses it \
        (profile: path, "asset:<id>" or "preset:<name>"; shape ocean (endless, follows the camera) | box (size [x, z], a lake; \
        the ground cuts the shore) | river (points along the centerline, width); the entity's Y is the rest height). RigidBody \
        entities with a Buoyancy component (points, volume, depthRange, linearDrag, angularDrag, buoyancyScale) float on it.
        """
}

extension EditorSession {
    /// Writes a water profile to "`name`.water" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createWaterAsset(in folder: String, name: String = "New Water", profile: WaterProfile = WaterPreset.lake.profile) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Water") else {
            log.error("New Water: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".water"))
        do {
            let id = try assets.createWater(profile, at: path)
            log.info("Created water profile \(path)")
            return id
        } catch {
            log.error("New Water failed: \(error)")
            return nil
        }
    }

    public func isWaterFile(_ id: AssetID) -> Bool { assets?.isWaterProfile(id) == true }

    /// Replaces the contents of the profile `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyWater(_ profile: WaterProfile, to id: AssetID, label: String = "Edit Water") -> [String]? {
        guard let assets, let old = assets.waterProfile(of: id) else {
            log.error("\(label): \(id) isn't a readable .water file")
            return nil
        }
        guard old != profile else { return [] }
        let command = WaterFileEditCommand(asset: id, old: old, new: profile, in: assets, label: label)
        guard perform(command) else { return nil }
        world.water.invalidate()
        return command.warnings.value
    }

    func resolveWater(_ target: some WaterTarget, _ title: String) throws -> (AssetID, WaterProfile) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isWaterFile(id), let profile = assets?.waterProfile(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .water file")
        }
        return (id, profile)
    }

    /// The `WaterBody.profile` key for a file (`target`) or a `preset` (default `fallback`).
    func waterProfileKey(_ target: some WaterTarget, preset: String?, fallback: WaterPreset, _ title: String) throws -> String {
        if let preset {
            _ = try WaterEditCommand.preset(named: preset)
            return "preset:" + (WaterPreset.named(preset)?.rawValue ?? preset)
        }
        if target.asset != nil || target.path != nil {
            let (id, _) = try resolveWater(target, title)
            return AssetReference(id).description
        }
        return "preset:" + fallback.rawValue
    }

    /// Spawns an entity with `body` at `position` as one undo step. Returns its id.
    func spawnWaterBody(_ body: WaterBody, name: String, at position: Vec3, _ title: String) throws -> EntityID {
        let command = try SpawnCommand(components: [Transform(position: position), body], name: name, in: world, label: title)
        guard perform(command), let id = command.rootIDs.first else { throw CommandError.failed("\(title): couldn't create the entity") }
        return id
    }
}

/// Makes profile edits undoable: performing writes `new`, reverting writes `old` back.
public struct WaterFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: WaterProfile
    public let new: WaterProfile
    let warnings = PostFXFileEditCommand.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: WaterProfile, new: WaterProfile, in database: AssetDatabase, label: String = "Edit Water") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new, world) }
    public mutating func revert(in world: World) throws { try write(old, world) }

    private func write(_ profile: WaterProfile, _ world: World) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeWater(profile, to: asset)
        world.water.invalidate()
    }
}

/// Arguments naming a `.water` file.
public protocol WaterTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct WaterResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// Every key, defaults included.
    public var profile: WaterProfile
    /// The waves the profile makes (explicit, or generated from the wind), and their tallest crest above the rest height.
    public var waves: [WaterWave]
    public var crestHeight: Float
    public var warnings: [String]
}

extension WaterResult {
    @MainActor init(_ id: AssetID, _ profile: WaterProfile, warnings: [String] = [], in session: EditorSession) {
        let record = session.assets?.record(id)
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", profile: profile, waves: profile.resolvedWaves,
                  crestHeight: WaterWaveSet(profile).maxAmplitude,
                  warnings: Array(Set(profile.validationWarnings() + warnings)).sorted() + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

public enum WaterNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Water" (the file gets ".water").
        public var name: String?
        /// A `WaterPreset` (default lake).
        public var preset: String?
        /// Keys to override on top of the preset (nested objects merge: {"foam": {"crests": 0.6}}).
        public var settings: JSONValue?
        public init(folder: String? = nil, name: String? = nil, preset: String? = nil, settings: JSONValue? = nil) {
            self.folder = folder
            self.name = name
            self.preset = preset
            self.settings = settings
        }
    }

    public static let id: CommandID = "water.new"
    public static let title = "New Water"
    public static let doc = "Writes a .water profile in `folder` (default: the Assets root) from a `preset` (default lake) with optional `settings` overrides (nested objects merge), and imports it. Returns the asset, its contents, the waves it makes and warnings. Put it in the scene with water.place, water.lake or water.river; tweak it with water.edit. " + EditorWaterCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterResult {
        var profile = try WaterEditCommand.preset(named: arguments.preset) ?? WaterPreset.lake.profile
        if let settings = arguments.settings { profile = try WaterEditCommand.merged(profile, with: settings) }
        let id = try session.commands.require(session.createWaterAsset(in: arguments.folder ?? "", name: arguments.name ?? "New Water", profile: profile), title)
        return WaterResult(id, profile, in: session)
    }
}

public enum WaterGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        /// Or the path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "water.get"
    public static let title = "Get Water"
    public static let doc = "Reads a .water profile: every key (defaults included), the waves it makes and warnings about out-of-range values."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterResult {
        let (id, profile) = try session.resolveWater(arguments, title)
        return WaterResult(id, profile, in: session)
    }
}

public enum WaterSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents (omitted keys take their defaults, not the file's old values).
        public var profile: WaterProfile?
        /// Or a preset.
        public var preset: String?
        public init(asset: AssetReference? = nil, path: String? = nil, profile: WaterProfile? = nil, preset: String? = nil) {
            self.asset = asset
            self.path = path
            self.profile = profile
            self.preset = preset
        }
    }

    public static let id: CommandID = "water.set"
    public static let title = "Set Water"
    public static let doc = "Replaces a .water profile's whole contents (`profile`, or a `preset`) and reimports it; water bodies using it update. Undoable. For a few changes, water.edit is shorter. " + EditorWaterCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterResult {
        let (id, _) = try session.resolveWater(arguments, title)
        guard let profile = try arguments.profile ?? WaterEditCommand.preset(named: arguments.preset) else {
            throw CommandError.failed("\(title): give `profile` or `preset`")
        }
        let warnings = try session.commands.require(session.applyWater(profile, to: id, label: title), title)
        return WaterResult(id, profile, warnings: warnings, in: session)
    }
}

public enum WaterEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Start over from this preset before applying `changes`.
        public var preset: String?
        /// Keys to change; nested objects merge, e.g. {"wind": 6, "foam": {"crests": 0.5}}.
        public var changes: JSONValue?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, changes: JSONValue? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.changes = changes
        }
    }

    public static let id: CommandID = "water.edit"
    public static let title = "Edit Water"
    public static let doc = "Changes some keys of a .water profile in one undoable step: optionally restart from a `preset`, then merge `changes` (nested objects merge; `waves` replaces the whole list). Returns the full contents, the waves and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterResult {
        let (id, original) = try session.resolveWater(arguments, title)
        let profile = try edited(original, with: arguments)
        let warnings = try session.commands.require(session.applyWater(profile, to: id, label: title), title)
        return WaterResult(id, profile, warnings: warnings, in: session)
    }

    /// `profile` with the edits applied (pure, for tests).
    public static func edited(_ profile: WaterProfile, with arguments: Arguments) throws -> WaterProfile {
        var result = try preset(named: arguments.preset) ?? profile
        if let changes = arguments.changes { result = try merged(result, with: changes) }
        return result
    }

    static func preset(named name: String?) throws -> WaterProfile? {
        guard let name else { return nil }
        guard let preset = WaterPreset.named(name) else {
            throw CommandError.failed("Unknown water preset '\(name)'; use \(WaterPreset.allCases.map(\.rawValue).joined(separator: ", "))")
        }
        return preset.profile
    }

    /// `profile` with `changes` merged in (objects recursively; unknown keys refused).
    static func merged(_ profile: WaterProfile, with changes: JSONValue) throws -> WaterProfile {
        guard case .object = changes else { throw CommandError.failed("settings/changes must be an object of keys") }
        guard let current = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(profile)) else { return profile }
        func merge(_ base: JSONValue, _ change: JSONValue, path: String) throws -> JSONValue {
            guard case .object(var fields) = base, case .object(let edits) = change else { return change }
            for (key, value) in edits {
                guard let old = fields[key] else { throw CommandError.failed("Unknown water key '\(path)\(key)'") }
                fields[key] = try merge(old, value, path: path + key + ".")
            }
            return .object(fields)
        }
        let result = try merge(current, changes, path: "")
        do {
            return try JSONDecoder().decode(WaterProfile.self, from: JSONEncoder().encode(result))
        } catch {
            throw CommandError.failed("Invalid water value: \(error)")
        }
    }
}

/// What the scene tools return: the water entity and its body.
public struct WaterBodyResult: Codable, Equatable, Sendable {
    public var entity: EntityID
    public var body: WaterBody
    /// The rest height (the entity's world Y; a river's points carry their own).
    public var height: Float
    /// `water.lake`: grid samples flooded and the deepest point below the surface (m).
    public var samples: Int?
    public var maxDepth: Float?
}

public enum WaterPlaceCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset instead of a file (default lake; ocean for shape ocean).
        public var preset: String?
        /// An entity whose WaterBody to change (its profile, and shape / size / height when given). Default: a new entity.
        public var entity: EntityID?
        /// ocean, box (default) or river.
        public var shape: WaterBody.Shape?
        /// Box size [x, z] in meters (default 40 x 40).
        public var size: Vec2?
        /// Where to put a new body (its Y is the rest height; default the origin).
        public var position: Vec3?
        public var name: String?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, entity: EntityID? = nil,
                    shape: WaterBody.Shape? = nil, size: Vec2? = nil, position: Vec3? = nil, name: String? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.entity = entity
            self.shape = shape
            self.size = size
            self.position = position
            self.name = name
        }
    }

    public static let id: CommandID = "water.place"
    public static let title = "Place Water"
    public static let doc = "Puts a water surface in the scene: a new entity with a WaterBody (shape ocean, box with `size` [x, z] or river; at `position`, whose Y is the water's rest height) using a .water file or `preset`; or, with `entity`, changes that entity's WaterBody (profile, and shape / size when given). For lakes in a terrain use water.lake, for rivers along a path water.river. Undoable."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterBodyResult {
        let world = session.world
        let shape = arguments.shape ?? .box
        let key = try session.waterProfileKey(arguments, preset: arguments.preset, fallback: shape == .ocean ? .ocean : .lake, title)
        if let entityID = arguments.entity {
            let entity = try world.require(entityID)
            var body = world.get(WaterBody.self, for: entity) ?? WaterBody()
            let had = world.has(WaterBody.self, for: entity)
            body.profile = key
            if let s = arguments.shape { body.shape = s }
            if let size = arguments.size { body.size = size }
            let command: any UndoCommand = had ? try SetComponentCommand(entity, to: body, in: world, label: title)
                : try AddComponentCommand(entity, body, in: world, label: title)
            guard session.perform(command) else { throw CommandError.failed("\(title): couldn't change the entity") }
            return WaterBodyResult(entity: entityID, body: body, height: world.worldMatrix(of: entity).c3.y)
        }
        let body = WaterBody(profile: key, shape: shape, size: arguments.size ?? Vec2(40, 40))
        let position = arguments.position ?? .zero
        let id = try session.spawnWaterBody(body, name: arguments.name ?? (shape == .ocean ? "Ocean" : shape == .river ? "River" : "Water"),
                                            at: position, title)
        return WaterBodyResult(entity: id, body: body, height: position.y)
    }
}

public enum WaterLakeCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        public var preset: String?
        /// The placed terrain (a .terrain instance; default: the first in the scene).
        public var terrain: EntityID?
        /// The water level (world Y).
        public var level: Float
        /// Where the lake is (world X and Z; default the terrain's lowest point).
        public var x: Float?
        public var z: Float?
        public var name: String?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, terrain: EntityID? = nil, level: Float,
                    x: Float? = nil, z: Float? = nil, name: String? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.terrain = terrain
            self.level = level
            self.x = x
            self.z = z
            self.name = name
        }
    }

    public static let id: CommandID = "water.lake"
    public static let title = "Fill Lake"
    public static let doc = "The Terrain Builder's water hook: fills a placed terrain's basin with a lake up to `level` (world Y). Floods the terrain from (`x`, `z`) (default: its lowest point) over the ground below the level and puts a WaterBody box (a .water file or `preset`, default lake) over what it reached, at that height; the shore is where the terrain rises out of it (with foam). Returns the entity, how many grid samples flooded and the deepest point. A flood that reaches the terrain's edge spills over the whole region: lower the level. Undoable."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterBodyResult {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let world = session.world
        let key = try session.waterProfileKey(arguments, preset: arguments.preset, fallback: .lake, title)
        // The placed terrain and its world origin.
        var placed: (Entity, AssetID)?
        var instances: [(Entity, PrefabInstance)] = []
        world.query(PrefabInstance.self) { instances.append(($0, $1)) }
        for (entity, instance) in instances.sorted(by: { $0.0.index < $1.0.index }) {
            guard assets.path(of: instance.prefab.asset)?.lowercased().hasSuffix(".terrain") == true else { continue }
            if let wanted = arguments.terrain, world.id(of: entity) != wanted { continue }
            placed = (entity, instance.prefab.asset)
            break
        }
        guard let (entity, terrainID) = placed, var terrain = assets.terrain(of: terrainID) else {
            throw CommandError.failed("\(title): no placed .terrain in the scene" + (arguments.terrain.map { " with id \($0)" } ?? ""))
        }
        terrain.resolution = terrain.res
        terrain.normalizeData()
        let m = world.worldMatrix(of: entity)
        let origin = Vec3(m.c3.x, m.c3.y, m.c3.z)
        var seed = Vec2(origin.x, origin.z)
        if let x = arguments.x, let z = arguments.z {
            seed = Vec2(x, z)
        } else {
            // The lowest grid sample.
            var best = (Float.infinity, seed)
            for j in 0..<terrain.res {
                for i in 0..<terrain.res where terrain.height(x: i, z: j) < best.0 {
                    let p = terrain.position(x: i, z: j)
                    best = (terrain.height(x: i, z: j), Vec2(origin.x + p.x, origin.z + p.y))
                }
            }
            seed = best.1
        }
        guard let lake = WaterHooks.lake(in: terrain, origin: origin, level: arguments.level, seed: seed) else {
            throw CommandError.failed("\(title): the ground at (\(seed.x), \(seed.y)) is above level \(arguments.level) (or off the terrain)")
        }
        let body = WaterBody(profile: key, shape: .box, size: lake.size)
        let id = try session.spawnWaterBody(body, name: arguments.name ?? "Lake", at: lake.center, title)
        return WaterBodyResult(entity: id, body: body, height: lake.center.y, samples: lake.samples, maxDepth: lake.maxDepth)
    }
}

public enum WaterRiverCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        public var preset: String?
        /// The placed path (a .path instance; default: the first river path in the scene, else the first path).
        public var pathEntity: EntityID?
        /// Meters across (default: the path's water strip, else its widest flat profile).
        public var width: Float?
        /// Meters the surface sits above the path's centerline (default: the water strip's offset).
        public var surfaceOffset: Float?
        /// m/s (default: the profile's flowSpeed).
        public var flowSpeed: Float?
        public var name: String?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, pathEntity: EntityID? = nil, width: Float? = nil,
                    surfaceOffset: Float? = nil, flowSpeed: Float? = nil, name: String? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.pathEntity = pathEntity
            self.width = width
            self.surfaceOffset = surfaceOffset
            self.flowSpeed = flowSpeed
            self.name = name
        }
    }

    public static let id: CommandID = "water.river"
    public static let title = "River Along Path"
    public static let doc = "The Path Builder's water hook: puts a flowing river (a WaterBody of shape river, a .water file or `preset`, default river) along a placed .path, from its first point to its last, following its curve and heights (on its terrain when it follows one). The width and surface height default to the path's water strip (the river preset's \"Water\" profile), else its widest flat profile. Undoable."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WaterBodyResult {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let world = session.world
        let key = try session.waterProfileKey(arguments, preset: arguments.preset, fallback: .river, title)
        var candidates: [(Entity, AssetID, PathBuild)] = []
        var instances: [(Entity, PrefabInstance)] = []
        world.query(PrefabInstance.self) { instances.append(($0, $1)) }
        for (entity, instance) in instances.sorted(by: { $0.0.index < $1.0.index }) {
            guard assets.path(of: instance.prefab.asset)?.lowercased().hasSuffix(".path") == true,
                  let build = assets.pathBuild(of: instance.prefab.asset) else { continue }
            if let wanted = arguments.pathEntity, world.id(of: entity) != wanted { continue }
            candidates.append((entity, instance.prefab.asset, build))
        }
        guard let (entity, pathID, build) = candidates.first(where: { $0.2.kind == .river }) ?? candidates.first,
              let (samples, _) = assets.pathSamples(of: pathID), samples.count >= 2 else {
            throw CommandError.failed("\(title): no placed .path in the scene" + (arguments.pathEntity.map { " with id \($0)" } ?? ""))
        }
        let flats = build.profiles.filter { $0.shape == .flat }
        let strip = flats.first { $0.name.lowercased() == "water" } ?? flats.max { $0.width < $1.width }
        let base = strip?.width ?? 6
        let offset = arguments.surfaceOffset ?? strip?.offset.y ?? 0
        let (points, river) = WaterHooks.river(samples: samples, matrix: world.worldMatrix(of: entity), baseWidth: base, surfaceOffset: offset)
        let width = arguments.width ?? river
        guard points.count >= 2 else { throw CommandError.failed("\(title): the path is too short") }
        // The body sits at the origin; its points are world positions.
        let body = WaterBody(profile: key, shape: .river, width: width, points: points, flowSpeed: arguments.flowSpeed ?? -1, priority: 1)
        let id = try session.spawnWaterBody(body, name: arguments.name ?? "River", at: .zero, title)
        return WaterBodyResult(entity: id, body: body, height: body.points.first?.y ?? 0)
    }
}

public enum WaterSampleCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// World points to ask about.
        public var points: [Vec3]
        /// The wave clock in seconds (default: now).
        public var time: Float?
        public init(points: [Vec3], time: Float? = nil) {
            self.points = points
            self.time = time
        }
    }

    public struct Sample: Codable, Equatable, Sendable {
        public var point: Vec3
        /// The WaterBody covering the point (nil: dry land).
        public var entity: EntityID?
        public var surfaceHeight: Float?
        /// Meters under the surface (negative above it).
        public var depth: Float?
        public var normal: Vec3?
        public var flow: Vec3?
    }

    public static let id: CommandID = "water.sample"
    public static let title = "Sample Water"
    public static let doc = "Asks the scene's water about world `points` at wave time `time` (default now): which WaterBody covers each, the surface's height there (the same Gerstner waves the renderer draws, as buoyancy uses), how deep the point is under it, the surface normal and a river's current. Read-only."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [Sample] {
        let world = session.world
        if let assets = session.assets, !world.water.readsFiles { world.useWaterAssets { [weak assets] in assets } }
        return arguments.points.prefix(1000).map { p in
            guard let s = world.water.sample(at: p, time: arguments.time) else { return Sample(point: p) }
            return Sample(point: p, entity: world.id(of: s.entity), surfaceHeight: s.height, depth: s.height - p.y, normal: s.normal, flow: s.flow)
        }
    }
}

public enum WaterExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One preset's full profile (else a list of all of them).
        public var preset: String?
        public init(preset: String? = nil) { self.preset = preset }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var summary: String
        public var profile: WaterProfile?
    }

    public static let id: CommandID = "water.examples"
    public static let title = "Water Examples"
    public static let doc = "Lists the water presets (\(WaterPreset.allCases.map(\.rawValue).joined(separator: ", "))) with what each looks like; with `preset`, returns that preset's whole profile to copy into water.new/water.set."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [Example] {
        if let name = arguments.preset {
            guard let preset = WaterPreset.named(name) else { _ = try WaterEditCommand.preset(named: name); return [] }
            return [Example(name: preset.rawValue, summary: preset.summary, profile: preset.profile)]
        }
        return WaterPreset.allCases.map { Example(name: $0.rawValue, summary: $0.summary, profile: nil) }
    }
}

public enum WaterPreviewCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset instead of a file.
        public var preset: String?
        /// The hours to show, one tile each (default 10 and 18.5).
        public var hours: [Float]?
        /// Each tile's width in pixels (16:9; default 384).
        public var size: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, hours: [Float]? = nil, size: Int? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.hours = hours
            self.size = size
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "water.preview"
    public static let title = "Preview Water"
    public static let doc = "Returns one PNG of a .water profile (or `preset`) as a lake in a sandy basin with a floating crate and posts, one tile per hour (`hours`, default 10 and 18.5; `size` tile width, default 384). Drawn as the editor's views draw water (waves, reflections, the sun's glint and crest foam over the body color; refraction, screen-space reflections and shore foam are the game camera's). Needs the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.host?.canRender == true }
    public static func unavailableReason(in session: EditorSession) -> String? { "previews need the editor window and GPU (the editor is running headless)" }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let key: String
        var warnings: [String] = []
        if let preset = arguments.preset {
            _ = try WaterEditCommand.preset(named: preset)
            key = "preset:" + (WaterPreset.named(preset)?.rawValue ?? preset)
        } else {
            let (id, profile) = try session.resolveWater(arguments, title)
            key = AssetReference(id).description
            warnings = profile.validationWarnings()
        }
        guard let host = session.host else { throw CommandError.failed(unavailableReason(in: session) ?? "No window") }
        let hours = (arguments.hours ?? [10, 18.5]).prefix(6)
        let width = min(max(arguments.size ?? 384, 128), 1024), height = width * 9 / 16
        var tiles: [CommandFuture<[Image]>] = []
        for hour in hours {
            let world = WaterWorkspace.sampleWorld(profile: key, hour: hour, assets: session.assets)
            world.water.clock = { 20 }
            let view = SceneView(view: Mat4.lookAt(eye: WaterWorkspace.eye, target: WaterWorkspace.target),
                                 projection: Mat4.perspective(fovY: .pi / 3, aspect: Float(width) / Float(height), near: 0.1, far: 20000),
                                 clearColor: Vec4(0, 0, 0, 1))
            let label = String(format: "%02d:%02d", Int(hour), Int(hour.truncatingRemainder(dividingBy: 1) * 60))
            guard let future = host.capture(world: world, views: [WorldCaptureView(view: view, width: width, height: height, title: label)]) else {
                throw CommandError.failed("This editor can't render previews")
            }
            tiles.append(future)
        }
        let summary = "\(key) at " + hours.map { String(format: "%g h", $0) }.joined(separator: ", ")
        let result = CommandFuture<Result>()
        var images = [Image?](repeating: nil, count: tiles.count)
        var left = tiles.count
        for (index, tile) in tiles.enumerated() {
            tile.onFinish { outcome in
                switch outcome {
                case .success(let rendered): images[index] = rendered.first
                case .failure(let error): result.fail(error)
                }
                left -= 1
                guard left == 0 else { return }
                let flat = images.compactMap { $0 }
                guard flat.count == tiles.count else { return result.fail(CommandError.failed("\(title): a view didn't render")) }
                result.resolve(Result(image: CommandImage(png: SkyPreviewCommand.compose(flat)), summary: summary, warnings: warnings))
            }
        }
        return result
    }
}
