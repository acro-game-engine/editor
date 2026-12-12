import EditorCore
import Engine
import Foundation

/// The Cloth Builder tools (Roadmap 6A): `cloth.new`, `cloth.get`, `cloth.set`, `cloth.edit`,
/// `cloth.open` (ClothWorkspace.swift), `cloth.preview`, `cloth.examples`, `cloth.presets` and `cloth.apply` (one
/// undoable call that puts a cloth on a scene entity or a character, like `groom.apply`).
@MainActor
public enum EditorClothCommands {
    public static let all: [any EditorCommand.Type] = [
        ClothNewCommand.self, ClothGetCommand.self, ClothSetCommand.self, ClothEditCommand.self, ClothOpenCommand.self,
        ClothPreviewCommand.self, ClothExamplesCommand.self, ClothPresetsCommand.self, ClothApplyCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .cloth file is simulated cloth (every key optional): shape panel (a sheet size.x wide, size.y tall: flags, banners) | \
        cape (from the shoulders down the back, wider at the hem by flare) | skirt (a cone around the hips, size.x the waist \
        around) | mesh (the mesh of the entity it is put on, skinned or not); size [w, h] m, segments [across, down] (1..64), \
        flare 0..2; pin top | left | right | corners | paint (vertex paint channel pinPaint >= 0.5) | none, pinDepth m (a held \
        strip), bone (on a character: what the pinned edge follows; default chest for capes, hips for skirts); mass kg/m² (cotton \
        0.15, canvas 0.35, leather 0.8), stretch 0..1 (1 doesn't stretch), bend 0..1 (0 silk, 1 card), tether (1.05: at most 5% \
        longer than the path from the pins; 0 off), maxDistance m (skinned cloth's reach from its skinned pose; 0 off), damping \
        0..1, drag 0..4, lift 0..2 (ripples), wind (x the scene's wind and weather), gravity (x), thickness m (kept from \
        colliders), friction 0..1, substeps 1..32 per fixed step, selfCollision, collide, colliders [{bone, center, radius, end \
        (a capsule)}], floor (a world height), color [r,g,b] sRGB, roughness, texture. Presets: \
        \(ClothProfile.presetNames.map { "\($0) (\(ClothProfile.presetSummary($0)))" }.joined(separator: "; ")). A Cloth \
        component (cloth: path, "asset:<id>" or "preset:<name>") simulates its entity's MeshRenderer in play mode at the fixed \
        step: pinned to the entity (or the skinned bones), in the scene's wind, out of nearby CharacterController capsules and \
        sphere / capsule colliders.
        """
}

extension EditorSession {
    /// Writes a cloth profile to "`name`.cloth" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createClothAsset(in folder: String, name: String = "New Cloth", profile: ClothProfile = ClothProfile.preset("flag")!) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Cloth") else {
            log.error("New Cloth: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".cloth"))
        do {
            let id = try assets.createCloth(profile, at: path)
            log.info("Created cloth \(path)")
            return id
        } catch {
            log.error("New Cloth failed: \(error)")
            return nil
        }
    }

    public func isClothFile(_ id: AssetID) -> Bool { assets?.isClothFile(id) == true }

    /// Replaces the contents of the cloth `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyCloth(_ profile: ClothProfile, to id: AssetID, label: String = "Edit Cloth") -> [String]? {
        guard let assets, let old = assets.cloth(of: id) else {
            log.error("\(label): \(id) isn't a readable .cloth file")
            return nil
        }
        guard old != profile else { return [] }
        let command = ClothFileEditCommand(asset: id, contents: .cloth(old), new: .cloth(profile), in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    func resolveCloth(_ target: some ClothTarget, _ title: String) throws -> (AssetID, ClothProfile) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isClothFile(id), let profile = assets?.cloth(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .cloth file")
        }
        return (id, profile)
    }
}

/// Makes cloth edits undoable (the `.cloth` file, or a `.character` whose `cloth` hook changes):
/// performing writes `new`, reverting writes `old` back.
public struct ClothFileEditCommand: UndoCommand {
    public enum Contents: Equatable, Sendable {
        case cloth(ClothProfile)
        case character(CharacterBuild)
    }

    public var label: String
    public let asset: AssetID
    public let old: Contents
    public let new: Contents
    let warnings = Box<[String]>([])
    private weak var database: AssetDatabase?

    final class Box<T> {
        var value: T
        init(_ value: T) { self.value = value }
    }

    public init(asset: AssetID, contents old: Contents, new: Contents, in database: AssetDatabase, label: String = "Edit Cloth") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ contents: Contents) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        switch contents {
        case .cloth(let profile): warnings.value = try database.writeCloth(profile, to: asset)
        case .character(let build): warnings.value = try database.writeCharacter(build, to: asset)
        }
    }
}

/// Arguments naming a `.cloth` file.
public protocol ClothTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct ClothResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// Every key, defaults included.
    public var profile: ClothProfile
    /// Particles and triangles of the generated sheet (0 for the `mesh` shape), and how many are pinned.
    public var particles: Int
    public var triangles: Int
    public var pinned: Int
    public var warnings: [String]
}

extension ClothResult {
    @MainActor init(_ id: AssetID, _ profile: ClothProfile, warnings: [String] = [], in session: EditorSession) {
        let record = session.assets?.record(id)
        let binding = ClothGarment.mesh(profile).map { ClothBinding(geometry: $0, profile: profile) }
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", profile: profile, particles: binding?.particleCount ?? 0,
                  triangles: (binding?.triangles.count ?? 0) / 3, pinned: binding?.pinned.filter { $0 }.count ?? 0,
                  warnings: Array(Set(profile.validationWarnings() + warnings)).sorted() + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

public enum ClothNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Cloth" (the file gets ".cloth").
        public var name: String?
        /// cape, flag (default), skirt or banner.
        public var preset: String?
        /// Keys to override on top of the preset (e.g. {"color": [0.2, 0.3, 0.7], "size": [2, 1.2]}).
        public var settings: JSONValue?
        public init(folder: String? = nil, name: String? = nil, preset: String? = nil, settings: JSONValue? = nil) {
            self.folder = folder
            self.name = name
            self.preset = preset
            self.settings = settings
        }
    }

    public static let id: CommandID = "cloth.new"
    public static let title = "New Cloth"
    public static let doc = "Writes a .cloth file in `folder` (default: the Assets root) from a `preset` (default flag) with optional `settings` overrides, and imports it (a sheet mesh, its material and a preview prefab). Returns the contents, the sheet's particles and pins, and warnings. Put it on something with cloth.apply; tweak it with cloth.edit. " + EditorClothCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> ClothResult {
        var profile = try ClothEditCommand.preset(named: arguments.preset) ?? ClothProfile.preset("flag")!
        if let settings = arguments.settings { profile = try ClothEditCommand.merged(profile, with: settings) }
        let id = try session.commands.require(session.createClothAsset(in: arguments.folder ?? "", name: arguments.name ?? "New Cloth", profile: profile), title)
        return ClothResult(id, profile, in: session)
    }
}

public enum ClothGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, ClothTarget {
        public var asset: AssetReference?
        /// Or the path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "cloth.get"
    public static let title = "Get Cloth"
    public static let doc = "Reads a .cloth file: every key (defaults included), the generated sheet's particles, triangles and pins, and warnings about out-of-range values."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> ClothResult {
        let (id, profile) = try session.resolveCloth(arguments, title)
        return ClothResult(id, profile, in: session)
    }
}

public enum ClothSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, ClothTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents (omitted keys take their defaults, not the file's old values).
        public var profile: ClothProfile?
        /// Or a preset.
        public var preset: String?
        public init(asset: AssetReference? = nil, path: String? = nil, profile: ClothProfile? = nil, preset: String? = nil) {
            self.asset = asset
            self.path = path
            self.profile = profile
            self.preset = preset
        }
    }

    public static let id: CommandID = "cloth.set"
    public static let title = "Set Cloth"
    public static let doc = "Replaces a .cloth file's whole contents (`profile`, or a `preset`) and reimports it; cloth using it restarts with the new settings. Undoable. For a few changes, cloth.edit is shorter. " + EditorClothCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> ClothResult {
        let (id, _) = try session.resolveCloth(arguments, title)
        guard let profile = try arguments.profile ?? ClothEditCommand.preset(named: arguments.preset) else {
            throw CommandError.failed("\(title): give `profile` or `preset`")
        }
        let warnings = try session.commands.require(session.applyCloth(profile, to: id, label: title), title)
        return ClothResult(id, profile, warnings: warnings, in: session)
    }
}

public enum ClothEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, ClothTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Start over from this preset before applying `changes`.
        public var preset: String?
        /// Keys to change, e.g. {"stretch": 0.9, "wind": 2, "segments": [30, 20]}.
        public var changes: JSONValue?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, changes: JSONValue? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.changes = changes
        }
    }

    public static let id: CommandID = "cloth.edit"
    public static let title = "Edit Cloth"
    public static let doc = "Changes some keys of a .cloth file in one undoable step: optionally restart from a `preset`, then merge `changes` (`colliders` replaces the whole list). Returns the full contents, the sheet's particles and pins, and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> ClothResult {
        let (id, original) = try session.resolveCloth(arguments, title)
        let profile = try edited(original, with: arguments)
        let warnings = try session.commands.require(session.applyCloth(profile, to: id, label: title), title)
        return ClothResult(id, profile, warnings: warnings, in: session)
    }

    /// `profile` with the edits applied (pure, for tests).
    public static func edited(_ profile: ClothProfile, with arguments: Arguments) throws -> ClothProfile {
        var result = try preset(named: arguments.preset) ?? profile
        if let changes = arguments.changes { result = try merged(result, with: changes) }
        return result
    }

    static func preset(named name: String?) throws -> ClothProfile? {
        guard let name else { return nil }
        guard let preset = ClothProfile.preset(name) else {
            throw CommandError.failed("Unknown cloth preset '\(name)'; use \(ClothProfile.presetNames.joined(separator: ", "))")
        }
        return preset
    }

    /// `profile` with `changes` merged in (unknown keys refused).
    static func merged(_ profile: ClothProfile, with changes: JSONValue) throws -> ClothProfile {
        guard case .object(let edits) = changes else { throw CommandError.failed("settings/changes must be an object of keys") }
        guard case .object(var fields)? = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(profile)) else { return profile }
        let known = Set(fields.keys).union(["floor"])
        for (key, value) in edits {
            guard known.contains(key) else { throw CommandError.failed("Unknown cloth key '\(key)'") }
            fields[key] = value
        }
        do {
            return try JSONDecoder().decode(ClothProfile.self, from: JSONEncoder().encode(JSONValue.object(fields)))
        } catch {
            throw CommandError.failed("Invalid cloth value: \(error)")
        }
    }
}

public enum ClothExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// A preset to return whole.
        public var preset: String?
        public init(preset: String? = nil) { self.preset = preset }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var summary: String
        public var profile: ClothProfile?
    }

    public static let id: CommandID = "cloth.examples"
    public static let title = "Cloth Examples"
    public static let doc = "Lists the cloth presets (\(ClothProfile.presetNames.joined(separator: ", "))) with what each is for and its cost; with `preset`, returns that preset's whole profile to copy into cloth.new/cloth.set."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [Example] {
        if let name = arguments.preset {
            let profile = try ClothEditCommand.preset(named: name)!
            let key = ClothProfile.presetNames.first { ClothProfile.preset($0) == profile } ?? name
            return [Example(name: key, summary: ClothProfile.presetSummary(key), profile: profile)]
        }
        return ClothProfile.presetNames.map { Example(name: $0, summary: ClothProfile.presetSummary($0), profile: nil) }
    }
}

public enum ClothPresetsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public static let id: CommandID = "cloth.presets"
    public static let title = "Cloth Presets"
    public static let doc = "Every cloth preset (\(ClothProfile.presetNames.joined(separator: ", "))) with its summary and whole profile: the starting points of cloth.new {preset}, cloth.set {preset} and the Cloth tab's preset buttons; \"preset:<name>\" also names one in a Cloth component."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [ClothExamplesCommand.Example] {
        ClothProfile.presetNames.map { .init(name: $0, summary: ClothProfile.presetSummary($0), profile: ClothProfile.preset($0)) }
    }
}

public enum ClothApplyCommand: EditorCommand {
    /// Where the cloth goes: one of `entity` or `character`.
    public struct Target: Codable, Equatable, Sendable {
        /// A scene entity. With a `mesh`-shaped cloth, it (or its first descendant with a MeshRenderer)
        /// gets a Cloth simulating its own mesh; with a generated sheet (panel, cape, skirt), a child
        /// "Cloth" entity drawing the sheet is added under it (a flag on a pole entity).
        public var entity: EntityID?
        /// A .character file (path or "asset:<id>"): the garment is fitted to its rig (`cloth` hook).
        public var character: String?
        /// The garment's name on a character (default the cloth's shape: cape, skirt…), or the child entity's name.
        public var name: String?
        /// Where a new sheet sits in the entity's space (default its origin).
        public var position: Vec3?

        public init(entity: EntityID? = nil, character: String? = nil, name: String? = nil, position: Vec3? = nil) {
            self.entity = entity
            self.character = character
            self.name = name
            self.position = position
        }
    }

    public struct Arguments: Codable, Equatable, Sendable {
        /// The .cloth file (path relative to Assets/ or "asset:<id>"); "preset:<name>" works for {entity} with a mesh.
        public var cloth: String
        public var target: Target
        /// Take the cloth off instead (by `target.name` on a character; every Cloth on and under the entity).
        public var remove: Bool?
        public init(cloth: String, target: Target, remove: Bool? = nil) {
            self.cloth = cloth
            self.target = target
            self.remove = remove
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// What wears the cloth now: entity names, "garment cape".
        public var applied: [String]
        /// Simulated particles over every target.
        public var particles: Int
        /// Missing or unimported files, shapes that don't fit the target, import warnings.
        public var warnings: [String]
    }

    public static let id: CommandID = "cloth.apply"
    public static let title = "Apply Cloth"
    public static let doc = "Puts a .cloth on something in one undoable step. `target`: {entity} (a scene entity: a `mesh`-shaped cloth simulates its own MeshRenderer, skinned or not; a panel / cape / skirt sheet is added as a child entity \"Cloth\" at `position`) or {character, name} (a .character file: the garment is fitted to the rig, skinned to its bone and kept off the body by capsules on the bones; `name` defaults to the cloth's shape). `remove: true` takes it off. The cloth simulates in play mode (and in the Character Builder and Cloth tabs) at the fixed step, in the scene's wind."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let remove = arguments.remove == true
        let target = arguments.target
        guard (target.entity != nil) != (target.character != nil) else {
            throw CommandError.failed("\(title): give exactly one of target.entity or target.character")
        }
        // The profile and its key.
        var profile = ClothProfile()
        var clothID: AssetID?
        var key = ""
        let value = arguments.cloth.trimmingCharacters(in: .whitespaces)
        if !remove || !value.isEmpty {
            if value.hasPrefix("preset:"), let preset = ClothProfile.preset(String(value.dropFirst("preset:".count))) {
                profile = preset
                key = value
            } else {
                guard let id = assets.clothID(value), let found = assets.cloth(of: id) else {
                    throw CommandError.failed("\(title): '\(arguments.cloth)' isn't a .cloth file in the project (or preset:<\(ClothProfile.presetNames.joined(separator: "|"))>)")
                }
                clothID = id
                profile = found
                key = AssetReference(id).description
            }
        }
        var applied: [String] = [], warnings: [String] = [], particles = 0

        if let id = target.entity {
            let world = session.world
            let entity = try world.require(id)
            if remove {
                var targets: [Entity] = []
                var stack = [entity]
                while let e = stack.popLast() {
                    if world.get(Cloth.self, for: e) != nil { targets.append(e) }
                    stack += world.children(of: e)
                }
                guard !targets.isEmpty else { throw CommandError.failed("\(title): nothing under \(world.get(Name.self, for: entity)?.value ?? id.description) wears cloth") }
                session.undo.beginGroup("Remove Cloth")
                defer { session.undo.endGroup() }
                for e in targets {
                    _ = session.removeComponent(named: Cloth.componentName, from: try session.commands.require(world.id(of: e), title))
                    applied.append(world.get(Name.self, for: e)?.value ?? "entity")
                }
                return Result(applied: applied, particles: 0, warnings: [])
            }
            if profile.shape == .mesh {
                var wearer: Entity?
                var stack = [entity]
                while let e = stack.popLast(), wearer == nil {
                    if world.get(MeshRenderer.self, for: e) != nil { wearer = e }
                    stack += world.children(of: e).reversed()
                }
                guard let wearer, let renderer = world.get(MeshRenderer.self, for: wearer) else {
                    throw CommandError.failed("\(title): a mesh-shaped cloth simulates a MeshRenderer, and \(world.get(Name.self, for: entity)?.value ?? id.description) has none")
                }
                try session.commands.check(session.perform(try AddComponentCommand(wearer, Cloth(cloth: key), in: world, label: title)), title)
                applied.append(world.get(Name.self, for: wearer)?.value ?? "entity")
                if let geometry = renderer.mesh.assetReference.flatMap({ assets.mesh($0) }) ?? MeshGeometry.builtin(renderer.mesh) {
                    let binding = ClothBinding(geometry: geometry, profile: profile)
                    particles = binding.particleCount
                    if !binding.pinned.contains(true) && profile.pin != .none {
                        warnings.append("pin '\(profile.pin.rawValue)' holds nothing on this mesh: it will fall")
                    }
                    if geometry.skin != nil && world.get(Skin.self, for: wearer) == nil { warnings.append("the mesh is skinned but the entity has no Skin: it simulates from the bind pose") }
                } else {
                    warnings.append("the mesh '\(renderer.mesh.key)' isn't an asset or built-in mesh: it simulates once it is registered at run time")
                }
            } else {
                guard let clothID else {
                    throw CommandError.failed("\(title): a \(profile.shape.rawValue) sheet needs a .cloth file (its mesh and material are imported); make one with cloth.new")
                }
                let renderer = MeshRenderer(mesh: MeshHandle(AssetReference(clothID, subAsset: ClothResolver.meshSubAsset)),
                                            material: MaterialHandle(AssetReference(clothID, subAsset: ClothResolver.materialSubAsset)))
                let name = target.name ?? "Cloth"
                let command = try SpawnCommand(components: [Transform(position: target.position ?? .zero), renderer, Cloth(cloth: key)],
                                               name: name, parent: entity, in: world, label: title)
                try session.commands.check(session.perform(command), title)
                applied.append(name)
                if let sheet = ClothGarment.mesh(profile) { particles = ClothBinding(geometry: sheet, profile: profile).particleCount }
            }
        } else if let value = target.character {
            guard let id = Self.asset(value, in: assets), let old = assets.character(of: id) else {
                throw CommandError.failed("\(title): '\(value)' isn't a .character file in the project")
            }
            let garment = target.name ?? (remove ? "" : profile.shape.rawValue)
            var new = old
            if remove {
                guard !garment.isEmpty, old.cloth[garment] != nil else {
                    throw CommandError.failed("\(title): give target.name, one of \(old.cloth.keys.sorted().joined(separator: ", "))")
                }
                new.cloth[garment] = nil
            } else {
                guard let clothID else { throw CommandError.failed("\(title): a character needs a .cloth file, not a preset") }
                guard profile.shape != .mesh else {
                    throw CommandError.failed("\(title): a mesh-shaped cloth simulates an existing mesh; a character needs a cape, skirt or panel")
                }
                new.cloth[garment] = assets.path(of: clothID)
                if let fit = old.rig.clothFit(profile) {
                    var sized = profile
                    sized.size = fit.size
                    particles = ClothGarment.mesh(sized).map { ClothBinding(geometry: $0, profile: sized).particleCount } ?? 0
                }
            }
            applied.append("garment \(garment)")
            if new != old {
                let command = ClothFileEditCommand(asset: id, contents: .character(old), new: .character(new), in: assets, label: title)
                try session.commands.check(session.perform(command), title)
                warnings += command.warnings.value.filter { $0.contains("cloth") }
            }
        }
        if !remove, let clothID, let error = assets.record(clothID)?.importError { warnings.append("the cloth didn't import: \(error)") }
        warnings += profile.validationWarnings()
        return Result(applied: applied, particles: particles, warnings: warnings)
    }

    /// The asset `value` names: "asset:<id>[#…]" or a path under `Assets/` (with or without the prefix).
    static func asset(_ value: String, in assets: AssetDatabase) -> AssetID? {
        let value = value.trimmingCharacters(in: .whitespaces)
        if value.hasPrefix(AssetReference.scheme) { return AssetReference(value).flatMap { assets.record($0.asset) != nil ? $0.asset : nil } }
        return assets.id(forPath: value.hasPrefix("Assets/") ? String(value.dropFirst("Assets/".count)) : value)
    }
}

/// Renders a `.cloth` file's preview prefab after the cloth has settled in a breeze.
public enum ClothPreviewCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable, ClothTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The scene's wind strength while it settles (0 calm, 0.5 a breeze, 1 windy; default 0.8).
        public var wind: Float?
        /// Seconds simulated before the picture (default 3).
        public var seconds: Float?
        /// Each tile's size in pixels (square; default 384).
        public var size: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, wind: Float? = nil, seconds: Float? = nil, size: Int? = nil) {
            self.asset = asset
            self.path = path
            self.wind = wind
            self.seconds = seconds
            self.size = size
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "cloth.preview"
    public static let title = "Preview Cloth"
    public static let doc = "Returns one PNG of a .cloth file's preview (a flag or banner on its pole, a cape or skirt on a mannequin), simulated for `seconds` (default 3) in a `wind` (default 0.8), seen from the front three-quarters and the side (`size` tile pixels, default 384). Needs the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) && session.host?.canRender == true }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.project == nil ? noProjectReason : "previews need the editor window and GPU (the editor is running headless)"
    }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let (id, profile) = try session.resolveCloth(arguments, title)
        guard let host = session.host, let assets = session.assets else { throw CommandError.failed(unavailableReason(in: session) ?? "No window") }
        if let error = assets.record(id)?.importError { throw CommandError.failed("\(title): the cloth didn't import: \(error)") }
        let wind = arguments.wind ?? 0.8
        guard let (world, system) = ClothWorkspace.sampleWorld(cloth: id, wind: wind, assets: assets) else {
            throw CommandError.failed("\(title): the preview didn't load")
        }
        let seconds = min(max(arguments.seconds ?? 3, 0), 20)
        let steps = Int(seconds * 60)
        for _ in 0..<steps {
            world.update(dt: 1.0 / 60)
        }
        _ = system
        let bounds = ClothWorkspace.bounds(of: world, assets: assets)
        let size = min(max(arguments.size ?? 384, 96), 1024)
        let center = bounds.center, radius = max(length(bounds.halfExtent), 0.2)
        let fov: Float = 35 * .pi / 180
        let distance = radius / sinf(fov / 2) * 1.05
        func view(_ direction: Vec3) -> SceneView {
            SceneView(view: Mat4.lookAt(eye: center + normalize(direction) * distance, target: center),
                      projection: Mat4.perspective(fovY: fov, aspect: 1, near: max(distance * 0.05, 0.01), far: distance + radius * 4 + 1),
                      clearColor: Vec4(0.12, 0.13, 0.15, 1))
        }
        let behind = profile.shape == .cape
        let views = [WorldCaptureView(view: view(behind ? Vec3(-0.9, 0.35, -1.3) : Vec3(0.9, 0.35, 1.3)), width: size, height: size,
                                      title: behind ? "3/4 back" : "3/4 front"),
                     WorldCaptureView(view: view(Vec3(1, 0.2, 0)), width: size, height: size, title: "Side")]
        let simulation = ClothWorkspace.firstSimulation(in: world, system: system)
        let stretch = simulation.map { String(format: "%.2f", $0.maxStretch) } ?? "-"
        let summary = "\(assets.path(of: id) ?? ""): \(profile.shape.rawValue) \(String(format: "%g x %g", profile.clampedSize.x, profile.clampedSize.y)) m, "
            + "\(simulation?.particleCount ?? 0) particles after \(String(format: "%g", seconds)) s in wind \(String(format: "%g", wind)); longest edge x\(stretch) its rest length"
        guard let future = host.capture(world: world, views: views) else { throw CommandError.failed("This editor can't render previews") }
        let warnings = profile.validationWarnings()
        return future.map { tiles in
            guard tiles.count == views.count else { throw CommandError.failed("\(title): a view didn't render") }
            return Result(image: CommandImage(png: ClothWorkspace.compose(tiles)), summary: summary, warnings: warnings)
        }
    }
}
