import Engine
import Foundation

/// The Weather builder tools (ACRO_NEEDS item 25): `weather.new`, `weather.get`, `weather.set`,
/// `weather.edit`, `weather.assign`, `weather.open` (WeatherWorkspace.swift), `weather.preview`,
/// `weather.examples`, `weather.state`, `weather.force` and `weather.schedule`.
@MainActor
public enum EditorWeatherCommands {
    public static let all: [any EditorCommand.Type] = [
        WeatherNewCommand.self, WeatherGetCommand.self, WeatherSetCommand.self, WeatherEditCommand.self, WeatherAssignCommand.self,
        WeatherOpenCommand.self, WeatherPreviewCommand.self, WeatherExamplesCommand.self, WeatherStateCommand.self,
        WeatherForceCommand.self, WeatherScheduleCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .weather profile (every key optional): types [{name, base (a built-in type to start from: \
        \(WeatherType.builtinNames.joined(separator: ", "))), precipitation none|rain|snow|sand|ash, intensity 0..1, \
        cloudCoverage 0..1, cloudType 0 stratus..1 cumulus, cloudDensity (x), cloudDarkness 0..1 (storm bases), rainShafts 0..1, \
        sunlight (x direct light), ambient (x), fogDensity per m (0.002 haze, 0.02 fog), fogColor [r,g,b], windStrength (0 calm, \
        1 windy, 2+ storm), gustiness 0..1, wetness 0..1, puddles 0..1, snowCover 0..1, lightning (flashes/min), \
        lightningBrightness, dust 0..1 (screen-space blowing dust/sand/ash), dustColor, sound ("builtin:rain|heavyRain|wind|sand|ash" \
        or an audio asset), soundVolume, duration [min, max] seconds, next {"type": weight} (the Markov schedule), weight \
        (start / fallback likelihood), modifiers {"visibility": 0.5, "aggroRadius": 0.7}}], transitionTime s (60), \
        windDirection [x, z], seed, wettingTime / dryingTime / snowingTime / meltingTime s. Presets: \
        \(WeatherPreset.allCases.map { "\($0.rawValue) (\($0.summary))" }.joined(separator: "; ")). A scene uses it with a \
        WeatherVolume (profile: path, "asset:<id>" or "preset:<name>"; zone: the name that seeds the schedule, so every server \
        agrees; indoor: true masks weather inside; shape box|sphere, size, radius, blendDistance (borders blend), priority, weight, \
        isGlobal).
        """
}

extension EditorSession {
    /// Writes a weather profile to "`name`.weather" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createWeatherAsset(in folder: String, name: String = "New Weather",
                                   profile: WeatherProfile = WeatherPreset.temperate.profile) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Weather") else {
            log.error("New Weather: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".weather"))
        do {
            let id = try assets.createWeather(profile, at: path)
            log.info("Created weather profile \(path)")
            return id
        } catch {
            log.error("New Weather failed: \(error)")
            return nil
        }
    }

    public func isWeatherFile(_ id: AssetID) -> Bool { assets?.isWeatherProfile(id) == true }

    /// Replaces the contents of the profile `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyWeather(_ profile: WeatherProfile, to id: AssetID, label: String = "Edit Weather") -> [String]? {
        guard let assets, let old = assets.weatherProfile(of: id) else {
            log.error("\(label): \(id) isn't a readable .weather file")
            return nil
        }
        guard old != profile else { return [] }
        let command = WeatherFileEditCommand(asset: id, old: old, new: profile, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    func resolveWeather(_ target: some WeatherTarget, _ title: String) throws -> (AssetID, WeatherProfile) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isWeatherFile(id), let profile = assets?.weatherProfile(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .weather file")
        }
        return (id, profile)
    }

    /// The editor world's weather reads the project's `.weather` files.
    func connectWeather(_ world: World) {
        world.useWeatherAssets { [weak self] in self?.assets }
    }
}

/// Makes profile edits undoable: performing writes `new`, reverting writes `old` back.
public struct WeatherFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: WeatherProfile
    public let new: WeatherProfile
    let warnings = PostFXFileEditCommand.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: WeatherProfile, new: WeatherProfile, in database: AssetDatabase, label: String = "Edit Weather") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ profile: WeatherProfile) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeWeather(profile, to: asset)
    }
}

/// Arguments naming a `.weather` file.
public protocol WeatherTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct WeatherResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// Every key, defaults included.
    public var profile: WeatherProfile
    public var warnings: [String]
}

extension WeatherResult {
    @MainActor init(_ id: AssetID, _ profile: WeatherProfile, warnings: [String] = [], in session: EditorSession) {
        let record = session.assets?.record(id)
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", profile: profile,
                  warnings: Array(Set(profile.validationWarnings() + warnings)).sorted() + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

public enum WeatherNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Weather" (the file gets ".weather").
        public var name: String?
        /// A `WeatherPreset` (default temperate).
        public var preset: String?
        /// Keys to override on top of the preset (`types` replaces the list).
        public var settings: JSONValue?
        public init(folder: String? = nil, name: String? = nil, preset: String? = nil, settings: JSONValue? = nil) {
            self.folder = folder
            self.name = name
            self.preset = preset
            self.settings = settings
        }
    }

    public static let id: CommandID = "weather.new"
    public static let title = "New Weather"
    public static let doc = "Writes a .weather profile in `folder` (default: the Assets root) from a `preset` (default temperate) with optional `settings` overrides, and imports it. Returns the asset, its contents and warnings. Use it with weather.assign, tweak it with weather.edit. " + EditorWeatherCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeatherResult {
        var profile = try WeatherEditCommand.preset(named: arguments.preset) ?? WeatherPreset.temperate.profile
        if let settings = arguments.settings { profile = try WeatherEditCommand.merged(profile, with: settings) }
        let id = try session.commands.require(session.createWeatherAsset(in: arguments.folder ?? "", name: arguments.name ?? "New Weather",
                                                                         profile: profile), title)
        return WeatherResult(id, profile, in: session)
    }
}

public enum WeatherGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        /// Or the path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "weather.get"
    public static let title = "Get Weather"
    public static let doc = "Reads a .weather profile: every key (defaults included) and warnings (out-of-range values, `next` naming unknown types, types that never happen)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeatherResult {
        let (id, profile) = try session.resolveWeather(arguments, title)
        return WeatherResult(id, profile, in: session)
    }
}

public enum WeatherSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents (omitted keys take their defaults).
        public var profile: WeatherProfile?
        /// Or a preset.
        public var preset: String?
        public init(asset: AssetReference? = nil, path: String? = nil, profile: WeatherProfile? = nil, preset: String? = nil) {
            self.asset = asset
            self.path = path
            self.profile = profile
            self.preset = preset
        }
    }

    public static let id: CommandID = "weather.set"
    public static let title = "Set Weather"
    public static let doc = "Replaces a .weather profile's whole contents (`profile`, or a `preset`) and reimports it; volumes using it update. Undoable. " + EditorWeatherCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeatherResult {
        let (id, _) = try session.resolveWeather(arguments, title)
        guard let profile = try arguments.profile ?? WeatherEditCommand.preset(named: arguments.preset) else {
            throw CommandError.failed("\(title): give `profile` or `preset`")
        }
        let warnings = try session.commands.require(session.applyWeather(profile, to: id, label: title), title)
        return WeatherResult(id, profile, warnings: warnings, in: session)
    }
}

public enum WeatherEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Start over from this preset before applying the changes.
        public var preset: String?
        /// Top-level keys to change (`transitionTime`, `windDirection`, `seed`, ...; `types` replaces the list).
        public var changes: JSONValue?
        /// Per type, by name: keys to change, e.g. {"storm": {"lightning": 8}}. A name not in the profile is added (from its
        /// built-in type if it has one).
        public var types: [String: JSONValue]?
        /// Types to remove, by name.
        public var removeTypes: [String]?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, changes: JSONValue? = nil,
                    types: [String: JSONValue]? = nil, removeTypes: [String]? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.changes = changes
            self.types = types
            self.removeTypes = removeTypes
        }
    }

    public static let id: CommandID = "weather.edit"
    public static let title = "Edit Weather"
    public static let doc = "Changes a .weather profile in one undoable step: optionally restart from a `preset`, merge top-level `changes`, change keys of `types` by name (adding new ones, from their built-in type when the name is one), and `removeTypes`. Returns the full contents and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeatherResult {
        let (id, original) = try session.resolveWeather(arguments, title)
        let profile = try edited(original, with: arguments)
        let warnings = try session.commands.require(session.applyWeather(profile, to: id, label: title), title)
        return WeatherResult(id, profile, warnings: warnings, in: session)
    }

    /// `profile` with the edits applied (pure, for tests).
    public static func edited(_ profile: WeatherProfile, with arguments: Arguments) throws -> WeatherProfile {
        var result = try preset(named: arguments.preset) ?? profile
        if let changes = arguments.changes { result = try merged(result, with: changes) }
        for (name, change) in (arguments.types ?? [:]).sorted(by: { $0.key < $1.key }) {
            let index = result.types.firstIndex { $0.name == name }
            let base = index.map { result.types[$0] } ?? WeatherType.builtin(name).map { t -> WeatherType in
                var t = t
                t.name = name
                t.base = WeatherType.builtinNames.first { $0.lowercased() == name.lowercased() }
                return t
            } ?? WeatherType(name: name)
            let type = try mergedType(base, with: change)
            if let index { result.types[index] = type } else { result.types.append(type) }
        }
        if let remove = arguments.removeTypes { result.types.removeAll { remove.contains($0.name) } }
        return result
    }

    static func preset(named name: String?) throws -> WeatherProfile? {
        guard let name else { return nil }
        guard let preset = WeatherPreset.named(name) else {
            throw CommandError.failed("Unknown weather preset '\(name)'; use \(WeatherPreset.allCases.map(\.rawValue).joined(separator: ", "))")
        }
        return preset.profile
    }

    static func merged(_ profile: WeatherProfile, with changes: JSONValue) throws -> WeatherProfile {
        guard case .object = changes else { throw CommandError.failed("settings/changes must be an object of keys") }
        return try merge(profile, changes, what: "weather")
    }

    static func mergedType(_ type: WeatherType, with changes: JSONValue) throws -> WeatherType {
        guard case .object(let fields) = changes else { throw CommandError.failed("a type's changes must be an object of keys") }
        // A new `base` restarts the type from that built-in one.
        if case .string(let base)? = fields["base"], base != type.base {
            guard var fresh = WeatherType.builtin(base) else {
                throw CommandError.failed("Unknown built-in weather type '\(base)'; use \(WeatherType.builtinNames.joined(separator: ", "))")
            }
            fresh.name = type.name
            fresh.base = base
            fresh.next = type.next
            fresh.weight = type.weight
            return try merge(fresh, .object(fields.filter { $0.key != "base" }), what: "weather type")
        }
        return try merge(type, changes, what: "weather type")
    }

    private static func merge<T: Codable>(_ value: T, _ changes: JSONValue, what: String) throws -> T {
        guard let current = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(value)) else { return value }
        func merge(_ base: JSONValue, _ change: JSONValue, path: String) throws -> JSONValue {
            guard case .object(var fields) = base, case .object(let edits) = change else { return change }
            for (key, value) in edits {
                // `next` and `modifiers` are free-form maps: replaced whole.
                if path.isEmpty, key == "next" || key == "modifiers" { fields[key] = value; continue }
                guard let old = fields[key] else {
                    if path.isEmpty, what == "weather type", key == "base" {
                        fields[key] = value
                        continue
                    }
                    throw CommandError.failed("Unknown \(what) key '\(path)\(key)'")
                }
                fields[key] = try merge(old, value, path: path + key + ".")
            }
            return .object(fields)
        }
        let result = try merge(current, changes, path: "")
        do {
            return try JSONDecoder().decode(T.self, from: JSONEncoder().encode(result))
        } catch {
            throw CommandError.failed("Invalid \(what) value: \(error)")
        }
    }
}

public enum WeatherAssignCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset ("greyhollow") instead of a file.
        public var preset: String?
        /// A WeatherVolume entity (default: the scene's global one, made if missing).
        public var entity: EntityID?
        /// The zone's name (seeds the schedule), when making or changing a volume.
        public var zone: String?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, entity: EntityID? = nil, zone: String? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.entity = entity
            self.zone = zone
        }
    }

    public static let id: CommandID = "weather.assign"
    public static let title = "Assign Weather"
    public static let doc = "Uses a .weather profile (or `preset`) in the scene: sets WeatherVolume.profile (and `zone`) on `entity`, or on the scene's global WeatherVolume (an entity named Weather is made when there is none). Undoable."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let world = session.world
        let value: String, path: String
        if let preset = arguments.preset {
            guard let found = WeatherPreset.named(preset) else { _ = try WeatherEditCommand.preset(named: preset); return PathResult(path: "") }
            value = "preset:" + found.rawValue
            path = value
        } else {
            let (id, _) = try session.resolveWeather(arguments, title)
            value = AssetReference(id).description
            path = session.assets?.path(of: id) ?? ""
        }
        var entity: Entity?
        if let id = arguments.entity { entity = try world.require(id) }
        if entity == nil {
            world.query(WeatherVolume.self) { e, v in if v.isGlobal, entity == nil || e.index < entity!.index { entity = e } }
        }
        var made = false
        if entity == nil {
            let created = try session.commands.require(session.run(EntityCreateCommand.self, .init(template: .empty, name: "Weather")), title)
            entity = try world.require(created.entity)
            made = true
        }
        guard let entity, let entityID = world.ensureID(of: entity) else { throw CommandError.failed("\(title): entity has no id") }
        if !world.has(WeatherVolume.self, for: entity) {
            _ = try session.commands.require(session.run(ComponentAddCommand.self, .init(entity: entityID, component: WeatherVolume.componentName)), title)
        }
        var fields: [(String, JSONValue)] = [("profile", .string(value))]
        if made { fields.append(("isGlobal", .bool(true))) }
        if let zone = arguments.zone { fields.append(("zone", .string(zone))) }
        for (field, json) in fields {
            _ = try session.commands.require(session.run(ComponentSetFieldCommand.self, .init(
                entity: entityID, component: WeatherVolume.componentName, path: field, value: json)), title)
        }
        return PathResult(path: path)
    }
}

public enum WeatherExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One preset's full profile (else a list of all of them and the built-in types).
        public var preset: String?
        public init(preset: String? = nil) { self.preset = preset }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var summary: String
        public var profile: WeatherProfile?
    }

    public static let id: CommandID = "weather.examples"
    public static let title = "Weather Examples"
    public static let doc = "Lists the weather presets (zone climates: temperate, greyhollow, frostquill, paleReaches, saltpanFlats, blackglassWaste; single types: clear, rain, storm, snow, sandstorm, ashfall, fog); with `preset`, returns that preset's whole profile to copy into weather.new/weather.set."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [Example] {
        if let name = arguments.preset {
            guard let preset = WeatherPreset.named(name) else { _ = try WeatherEditCommand.preset(named: name); return [] }
            return [Example(name: preset.rawValue, summary: preset.summary, profile: preset.profile)]
        }
        return WeatherPreset.allCases.map { Example(name: $0.rawValue, summary: $0.summary, profile: nil) }
    }
}

public enum WeatherStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Where to measure (default: the editor camera's pivot... the world origin when unknown).
        public var position: Vec3?
        /// The play world instead of the edited scene (when playing).
        public var play: Bool?
        public init(position: Vec3? = nil, play: Bool? = nil) {
            self.position = position
            self.play = play
        }
    }

    public struct Zone: Codable, Equatable, Sendable {
        public var zone: String
        public var profile: String
        public var type: String
        public var previous: String
        /// Seconds since it began and until it ends (weather clock), and how far it has blended in (0..1).
        public var elapsed: Double
        public var remaining: Double
        public var blend: Float
        public var forced: Bool
    }

    public struct Result: Codable, Equatable, Sendable {
        public var zones: [Zone]
        public var type: String
        public var presence: Float
        public var outdoors: Float
        public var rain: Float
        public var snow: Float
        public var sand: Float
        public var ash: Float
        public var cloudCoverage: Float
        public var fogDensity: Float
        public var windStrength: Float
        public var wetness: Float
        public var snowCover: Float
        public var lightning: Float
        public var dust: Float
        public var modifiers: [String: Float]
    }

    public static let id: CommandID = "weather.state"
    public static let title = "Weather State"
    public static let doc = "Reads the scene's weather: each zone (WeatherVolume) with its type now, the type it is blending from, how long it has run and has left, and the blended conditions at `position` (precipitation by kind, clouds, fog, wind, surfaces, lightning, dust, gameplay modifiers)."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = arguments.play == true ? session.gameWorld : session.world
        session.connectWeather(world)
        let weather = world.weather
        let now = weather.now
        let zones = weather.zones().map { item -> Zone in
            let s = weather.state(zone: item.zone, profileKey: item.profile, at: now)
            return Zone(zone: item.zone, profile: item.profile, type: s.type, previous: s.previous, elapsed: now - s.start,
                        remaining: s.end - now, blend: s.blend(at: now), forced: s.forced)
        }
        let c = weather.conditions(at: arguments.position ?? .zero, time: now)
        return Result(zones: zones, type: c.presence > 0 ? c.dominant : "none", presence: c.presence, outdoors: c.outdoors,
                      rain: c.rain, snow: c.snow, sand: c.sand, ash: c.ash, cloudCoverage: c.cloudCoverage, fogDensity: c.fogDensity,
                      windStrength: c.windStrength, wetness: c.wetness, snowCover: c.snowCover, lightning: c.lightning, dust: c.dust,
                      modifiers: c.modifiers)
    }
}

public enum WeatherForceCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The zone (default: the first zone of the scene).
        public var zone: String?
        /// The type to force (empty or omitted: back to the schedule).
        public var type: String?
        /// Seconds (default 1800).
        public var duration: Double?
        /// Seconds to blend in (default: the profile's transitionTime).
        public var transition: Float?
        /// The play world instead of the edited scene (when playing; on a server, clients follow).
        public var play: Bool?
        public init(zone: String? = nil, type: String? = nil, duration: Double? = nil, transition: Float? = nil, play: Bool? = nil) {
            self.zone = zone
            self.type = type
            self.duration = duration
            self.transition = transition
            self.play = play
        }
    }

    public static let id: CommandID = "weather.force"
    public static let title = "Force Weather"
    public static let doc = "Forces a weather `type` on a zone for `duration` seconds (a GM override, blended in over `transition`); no `type` returns the zone to its schedule. With `play`, acts on the running game (a server replicates it to every client). Returns the zone's state."
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeatherStateCommand.Result {
        let world = arguments.play == true ? session.gameWorld : session.world
        session.connectWeather(world)
        let zones = world.weather.zones()
        guard let zone = arguments.zone.flatMap({ name in zones.first { $0.zone == name } }) ?? (arguments.zone == nil ? zones.first : nil) else {
            throw CommandError.failed("\(title): no zone \(arguments.zone.map { "'\($0)' " } ?? "")in the scene (add a WeatherVolume, or weather.assign)")
        }
        if let type = arguments.type, !type.isEmpty, let profile = world.weather.profile(zone.profile), profile.type(named: type) == nil,
           WeatherType.builtin(type) == nil {
            throw CommandError.failed("\(title): '\(type)' is neither a type of \(zone.profile) (\(profile.types.map(\.name).joined(separator: ", "))) nor built in")
        }
        world.weather.force(zone: zone.zone, profileKey: zone.profile, type: arguments.type.flatMap { $0.isEmpty ? nil : $0 },
                            duration: arguments.duration ?? 1800, transition: arguments.transition)
        return try WeatherStateCommand.run(.init(play: arguments.play), in: session)
    }
}

public enum WeatherScheduleCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset.
        public var preset: String?
        /// The zone name that seeds the schedule (default "zone").
        public var zone: String?
        /// Weather clock seconds to start at (default now) and hours to list (default 24).
        public var from: Double?
        public var hours: Double?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, zone: String? = nil, from: Double? = nil,
                    hours: Double? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.zone = zone
            self.from = from
            self.hours = hours
        }
    }

    public struct Segment: Codable, Equatable, Sendable {
        public var type: String
        public var start: Double
        public var minutes: Double
    }

    public struct Result: Codable, Equatable, Sendable {
        public var segments: [Segment]
        /// Share of the time each type covers.
        public var shares: [String: Double]
    }

    public static let id: CommandID = "weather.schedule"
    public static let title = "Weather Schedule"
    public static let doc = "Lists the weather a profile (or `preset`) gives a `zone` over the next `hours` (default 24) from `from` (weather clock seconds since 1970; default now): each type with its start and length, and each type's share of the time. Every server computes the same list for the same zone."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let profile: WeatherProfile
        if let preset = arguments.preset {
            profile = try session.commands.require(try WeatherEditCommand.preset(named: preset), title)
        } else {
            profile = try session.resolveWeather(arguments, title).1
        }
        let from = arguments.from ?? Date().timeIntervalSince1970
        let to = from + min(max(arguments.hours ?? 24, 0.1), 24 * 30) * 3600
        let timeline = WeatherSchedule.timeline(profile, zone: arguments.zone ?? "zone", from: from, to: to)
        var shares: [String: Double] = [:]
        let segments = timeline.map { s -> Segment in
            let start = max(s.start, from), end = min(s.end, to)
            shares[s.type, default: 0] += max(end - start, 0)
            return Segment(type: s.type, start: s.start, minutes: (s.end - s.start) / 60)
        }
        let total = max(to - from, 1)
        return Result(segments: segments, shares: shares.mapValues { ($0 / total * 1000).rounded() / 1000 })
    }
}
