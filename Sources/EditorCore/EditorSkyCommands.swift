import Engine
import Foundation

/// The Sky builder tools (ACRO_NEEDS item 23): `sky.new`, `sky.get`, `sky.set`, `sky.edit`,
/// `sky.assign`, `sky.open` (SkyWorkspace.swift), `sky.preview`, `sky.examples` and `sky.time`.
@MainActor
public enum EditorSkyCommands {
    public static let all: [any EditorCommand.Type] = [
        SkyNewCommand.self, SkyGetCommand.self, SkySetCommand.self, SkyEditCommand.self, SkyAssignCommand.self,
        SkyOpenCommand.self, SkyPreviewCommand.self, SkyExamplesCommand.self, SkyTimeCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .sky profile is the physically based sky of SceneEnvironment.sky = "atmosphere" (every key optional): \
        atmosphere {planetRadius km (6360), atmosphereHeight km (100), rayleighScattering [r,g,b] per Mm (5.802, 13.558, 33.1: \
        a blue sky; more red: a red sky), rayleighScaleHeight km (8), mieScattering per Mm (3.996; higher = hazier, paler), \
        mieAbsorption (0.444; higher = smoggy), mieColor [r,g,b], mieScaleHeight km (1.2), mieAnisotropy (0.8: glow around the sun), \
        ozoneAbsorption [r,g,b], groundAlbedo [r,g,b], multipleScattering (1), sunIlluminance (3 = a bright day, the light's \
        intensity), sunColor, sunDiameter degrees (0.9), sunDiskIntensity, moonIlluminance (0.08), moonColor, moonDiameter degrees, \
        starBrightness, nightSkyColor, aerialPerspectiveScale (4: haze over distant geometry, x world distance)}; \
        clouds {enabled, coverage 0..1, type 0 stratus..1 cumulus, density, bottom/top meters (1500/4000), windDirection [x,z], \
        windSpeed m/s, weatherScale km per weather tile, detail 0..1 (wispy edges), color, shadowStrength 0..1, silverLining, seed}; \
        tints [{hour 0..24, sky, sun, ambient, fog, clouds (rgb multipliers), exposure EV, saturation, contrast, gain [r,g,b]}] \
        interpolated by hour (wrapping at midnight); nightExposure EV (2.5) added at full night. Presets: \
        \(SkyPreset.allCases.map { "\($0.rawValue) (\($0.summary))" }.joined(separator: "; ")). The scene uses it with \
        SceneEnvironment.skyProfile (path, "asset:<id>" or "preset:<name>"); SkyVolume components (profile, shape box|sphere, \
        size, radius, blendDistance, priority, weight, isGlobal) blend zone skies over it; a TimeOfDay component (time, \
        dayLength s, speed, startTime, latitude, dayOfYear, northAngle, moonPhase, moonCycleDays, drivesLight) moves the sun \
        and moon and drives the first DirectionalLight.
        """
}

extension EditorSession {
    /// Writes a sky profile to "`name`.sky" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createSkyAsset(in folder: String, name: String = "New Sky", profile: SkyProfile = SkyPreset.earth.profile) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Sky") else {
            log.error("New Sky: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".sky"))
        do {
            let id = try assets.createSky(profile, at: path)
            log.info("Created sky profile \(path)")
            return id
        } catch {
            log.error("New Sky failed: \(error)")
            return nil
        }
    }

    public func isSkyFile(_ id: AssetID) -> Bool { assets?.isSkyProfile(id) == true }

    /// Replaces the contents of the profile `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applySky(_ profile: SkyProfile, to id: AssetID, label: String = "Edit Sky") -> [String]? {
        guard let assets, let old = assets.skyProfile(of: id) else {
            log.error("\(label): \(id) isn't a readable .sky file")
            return nil
        }
        guard old != profile else { return [] }
        let command = SkyFileEditCommand(asset: id, old: old, new: profile, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    func resolveSky(_ target: some SkyTarget, _ title: String) throws -> (AssetID, SkyProfile) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isSkyFile(id), let profile = assets?.skyProfile(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .sky file")
        }
        return (id, profile)
    }
}

/// Makes profile edits undoable: performing writes `new`, reverting writes `old` back.
public struct SkyFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: SkyProfile
    public let new: SkyProfile
    let warnings = PostFXFileEditCommand.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: SkyProfile, new: SkyProfile, in database: AssetDatabase, label: String = "Edit Sky") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ profile: SkyProfile) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeSky(profile, to: asset)
    }
}

/// Arguments naming a `.sky` file.
public protocol SkyTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct SkyResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// Every key, defaults included.
    public var profile: SkyProfile
    public var warnings: [String]
}

extension SkyResult {
    @MainActor init(_ id: AssetID, _ profile: SkyProfile, warnings: [String] = [], in session: EditorSession) {
        let record = session.assets?.record(id)
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", profile: profile,
                  warnings: Array(Set(profile.validationWarnings() + warnings)).sorted() + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

public enum SkyNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Sky" (the file gets ".sky").
        public var name: String?
        /// A `SkyPreset` (default earth).
        public var preset: String?
        /// Keys to override on top of the preset (nested objects merge: {"clouds": {"coverage": 0.7}}).
        public var settings: JSONValue?
        public init(folder: String? = nil, name: String? = nil, preset: String? = nil, settings: JSONValue? = nil) {
            self.folder = folder
            self.name = name
            self.preset = preset
            self.settings = settings
        }
    }

    public static let id: CommandID = "sky.new"
    public static let title = "New Sky"
    public static let doc = "Writes a .sky profile in `folder` (default: the Assets root) from a `preset` (default earth) with optional `settings` overrides (nested objects merge), and imports it. Returns the asset, its contents and warnings. Use it with sky.assign, tweak it with sky.edit. " + EditorSkyCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SkyResult {
        var profile = try SkyEditCommand.preset(named: arguments.preset) ?? SkyPreset.earth.profile
        if let settings = arguments.settings { profile = try SkyEditCommand.merged(profile, with: settings) }
        let id = try session.commands.require(session.createSkyAsset(in: arguments.folder ?? "", name: arguments.name ?? "New Sky", profile: profile), title)
        return SkyResult(id, profile, in: session)
    }
}

public enum SkyGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, SkyTarget {
        public var asset: AssetReference?
        /// Or the path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "sky.get"
    public static let title = "Get Sky"
    public static let doc = "Reads a .sky profile: every key (defaults included) and warnings about out-of-range values."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SkyResult {
        let (id, profile) = try session.resolveSky(arguments, title)
        return SkyResult(id, profile, in: session)
    }
}

public enum SkySetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, SkyTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents (omitted keys take their defaults, not the file's old values).
        public var profile: SkyProfile?
        /// Or a preset.
        public var preset: String?
        public init(asset: AssetReference? = nil, path: String? = nil, profile: SkyProfile? = nil, preset: String? = nil) {
            self.asset = asset
            self.path = path
            self.profile = profile
            self.preset = preset
        }
    }

    public static let id: CommandID = "sky.set"
    public static let title = "Set Sky"
    public static let doc = "Replaces a .sky profile's whole contents (`profile`, or a `preset`) and reimports it; scenes and volumes using it update. Undoable. For a few changes, sky.edit is shorter. " + EditorSkyCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SkyResult {
        let (id, _) = try session.resolveSky(arguments, title)
        guard let profile = try arguments.profile ?? SkyEditCommand.preset(named: arguments.preset) else {
            throw CommandError.failed("\(title): give `profile` or `preset`")
        }
        let warnings = try session.commands.require(session.applySky(profile, to: id, label: title), title)
        return SkyResult(id, profile, warnings: warnings, in: session)
    }
}

public enum SkyEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, SkyTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Start over from this preset before applying `changes`.
        public var preset: String?
        /// Keys to change; nested objects merge, e.g. {"clouds": {"coverage": 0.7}, "atmosphere": {"mieScattering": 10}}.
        public var changes: JSONValue?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, changes: JSONValue? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.changes = changes
        }
    }

    public static let id: CommandID = "sky.edit"
    public static let title = "Edit Sky"
    public static let doc = "Changes some keys of a .sky profile in one undoable step: optionally restart from a `preset`, then merge `changes` (nested objects merge; `tints` replaces the whole list). Returns the full contents and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SkyResult {
        let (id, original) = try session.resolveSky(arguments, title)
        let profile = try edited(original, with: arguments)
        let warnings = try session.commands.require(session.applySky(profile, to: id, label: title), title)
        return SkyResult(id, profile, warnings: warnings, in: session)
    }

    /// `profile` with the edits applied (pure, for tests).
    public static func edited(_ profile: SkyProfile, with arguments: Arguments) throws -> SkyProfile {
        var result = try preset(named: arguments.preset) ?? profile
        if let changes = arguments.changes { result = try merged(result, with: changes) }
        return result
    }

    static func preset(named name: String?) throws -> SkyProfile? {
        guard let name else { return nil }
        guard let preset = SkyPreset(rawValue: name.lowercased()) else {
            throw CommandError.failed("Unknown sky preset '\(name)'; use \(SkyPreset.allCases.map(\.rawValue).joined(separator: ", "))")
        }
        return preset.profile
    }

    /// `profile` with `changes` merged in (objects recursively; unknown keys refused).
    static func merged(_ profile: SkyProfile, with changes: JSONValue) throws -> SkyProfile {
        guard case .object = changes else { throw CommandError.failed("settings/changes must be an object of keys") }
        guard let current = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(profile)) else { return profile }
        func merge(_ base: JSONValue, _ change: JSONValue, path: String) throws -> JSONValue {
            guard case .object(var fields) = base, case .object(let edits) = change else { return change }
            for (key, value) in edits {
                guard let old = fields[key] else { throw CommandError.failed("Unknown sky key '\(path)\(key)'") }
                fields[key] = try merge(old, value, path: path + key + ".")
            }
            return .object(fields)
        }
        let result = try merge(current, changes, path: "")
        do {
            return try JSONDecoder().decode(SkyProfile.self, from: JSONEncoder().encode(result))
        } catch {
            throw CommandError.failed("Invalid sky value: \(error)")
        }
    }
}

public enum SkyAssignCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, SkyTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset ("pale") instead of a file.
        public var preset: String?
        /// A SceneEnvironment or SkyVolume entity (default: the scene's environment, made if missing).
        public var entity: EntityID?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, entity: EntityID? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.entity = entity
        }
    }

    public static let id: CommandID = "sky.assign"
    public static let title = "Assign Sky"
    public static let doc = "Uses a .sky profile (or `preset`) for the scene: sets SceneEnvironment.skyProfile and sky = atmosphere on the scene's environment entity (made when missing), or SkyVolume.profile when `entity` has a SkyVolume. Undoable."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let world = session.world
        let value: String, path: String
        if let preset = arguments.preset {
            guard SkyPreset(rawValue: preset.lowercased()) != nil else { _ = try SkyEditCommand.preset(named: preset); return PathResult(path: "") }
            value = "preset:" + preset.lowercased()
            path = value
        } else {
            let (id, _) = try session.resolveSky(arguments, title)
            value = AssetReference(id).description
            path = session.assets?.path(of: id) ?? ""
        }
        var entity: Entity?
        if let id = arguments.entity { entity = try world.require(id) }
        if entity == nil {
            world.query(SceneEnvironment.self) { e, _ in if entity == nil || e.index < entity!.index { entity = e } }
        }
        if entity == nil {
            let made = try session.commands.require(session.run(EntityCreateCommand.self, .init(template: .empty, name: "Environment")), title)
            entity = try world.require(made.entity)
        }
        guard let entity, let entityID = world.ensureID(of: entity) else { throw CommandError.failed("\(title): entity has no id") }
        if world.has(SkyVolume.self, for: entity) {
            _ = try session.commands.require(session.run(ComponentSetFieldCommand.self, .init(
                entity: entityID, component: SkyVolume.componentName, path: "profile", value: .string(value))), title)
            return PathResult(path: path)
        }
        if !world.has(SceneEnvironment.self, for: entity) {
            _ = try session.commands.require(session.run(ComponentAddCommand.self, .init(entity: entityID, component: SceneEnvironment.componentName)), title)
        }
        for (field, json) in [("sky", JSONValue.string("atmosphere")), ("skyProfile", .string(value))] {
            _ = try session.commands.require(session.run(ComponentSetFieldCommand.self, .init(
                entity: entityID, component: SceneEnvironment.componentName, path: field, value: json)), title)
        }
        return PathResult(path: path)
    }
}

public enum SkyTimeCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The hour to set (0..24).
        public var time: Float?
        public var speed: Float?
        public var dayLength: Float?
        public var latitude: Float?
        public var dayOfYear: Int?
        public var moonPhase: Float?
        public init(time: Float? = nil, speed: Float? = nil, dayLength: Float? = nil, latitude: Float? = nil, dayOfYear: Int? = nil,
                    moonPhase: Float? = nil) {
            self.time = time
            self.speed = speed
            self.dayLength = dayLength
            self.latitude = latitude
            self.dayOfYear = dayOfYear
            self.moonPhase = moonPhase
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var clock: TimeOfDay
        /// Degrees above the horizon.
        public var sunElevation: Float
        public var sunDirection: Vec3
        public var moonDirection: Vec3
    }

    public static let id: CommandID = "sky.time"
    public static let title = "Set Time of Day"
    public static let doc = "Reads or sets the scene's TimeOfDay (made on the environment entity when missing): time (hour 0-24), speed, dayLength (s), latitude, dayOfYear, moonPhase. Returns the clock and the sun's elevation and the sun and moon directions. With no arguments, only reads. Undoable."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        var clock = world.timeOfDay()?.clock ?? TimeOfDay()
        let changes = arguments != Arguments()
        if let time = arguments.time { clock.time = min(max(time, 0), 23.999) }
        if let speed = arguments.speed { clock.speed = speed }
        if let dayLength = arguments.dayLength { clock.dayLength = max(dayLength, 1) }
        if let latitude = arguments.latitude { clock.latitude = min(max(latitude, -90), 90) }
        if let day = arguments.dayOfYear { clock.dayOfYear = min(max(day, 1), 365) }
        if let phase = arguments.moonPhase { clock.moonPhase = min(max(phase, 0), 1) }
        if changes {
            var entity = world.timeOfDay()?.entity
            if entity == nil { world.query(SceneEnvironment.self) { e, _ in if entity == nil { entity = e } } }
            if entity == nil {
                let made = try session.commands.require(session.run(EntityCreateCommand.self, .init(template: .empty, name: "Time of Day")), title)
                entity = try world.require(made.entity)
            }
            guard let entity, let id = world.ensureID(of: entity) else { throw CommandError.failed("\(title): no entity") }
            if !world.has(TimeOfDay.self, for: entity) {
                _ = try session.commands.require(session.run(ComponentAddCommand.self, .init(entity: id, component: TimeOfDay.componentName)), title)
            }
            func number(_ value: Double) throws -> JSONValue { try JSONDecoder().decode(JSONValue.self, from: Data("\(value)".utf8)) }
            let fields: [(String, JSONValue)] = try [("time", number(Double(clock.time))), ("speed", number(Double(clock.speed))),
                                                 ("dayLength", number(Double(clock.dayLength))), ("latitude", number(Double(clock.latitude))),
                                                 ("dayOfYear", number(Double(clock.dayOfYear))), ("moonPhase", number(Double(clock.moonPhase)))]
            for (field, json) in fields {
                _ = try session.commands.require(session.run(ComponentSetFieldCommand.self, .init(
                    entity: id, component: TimeOfDay.componentName, path: field, value: json)), title)
            }
        }
        return Result(clock: clock, sunElevation: clock.sunElevation, sunDirection: clock.sunDirection, moonDirection: clock.moonDirection)
    }
}

public enum SkyExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One preset's full profile (else a list of all of them).
        public var preset: String?
        public init(preset: String? = nil) { self.preset = preset }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var summary: String
        public var profile: SkyProfile?
    }

    public static let id: CommandID = "sky.examples"
    public static let title = "Sky Examples"
    public static let doc = "Lists the sky presets (earth, clear, overcast, stormy, pale: the Pale Reaches, red: the Blackglass Waste, golden) with what each looks like; with `preset`, returns that preset's whole profile to copy into sky.new/sky.set."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [Example] {
        if let name = arguments.preset {
            guard let preset = SkyPreset(rawValue: name.lowercased()) else { _ = try SkyEditCommand.preset(named: name); return [] }
            return [Example(name: preset.rawValue, summary: preset.summary, profile: preset.profile)]
        }
        return SkyPreset.allCases.map { Example(name: $0.rawValue, summary: $0.summary, profile: nil) }
    }
}

public enum SkyPreviewCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable, SkyTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset instead of a file.
        public var preset: String?
        /// The hours to show, one tile each (default 6, 12, 18.5, 23).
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

    public static let id: CommandID = "sky.preview"
    public static let title = "Preview Sky"
    public static let doc = "Returns one PNG of a .sky profile (or `preset`) over a sample plain with spheres, pillars and distant mountains, one tile per hour (`hours`, default dawn 6, noon 12, sunset 18.5, night 23; `size` tile width, default 384). Clouds take a few frames to settle, so tiles are a little noisier than the game. Needs the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.host?.canRender == true }
    public static func unavailableReason(in session: EditorSession) -> String? { "previews need the editor window and GPU (the editor is running headless)" }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let key: String
        var warnings: [String] = []
        if let preset = arguments.preset {
            _ = try SkyEditCommand.preset(named: preset)
            key = "preset:" + preset.lowercased()
        } else {
            let (id, profile) = try session.resolveSky(arguments, title)
            key = AssetReference(id).description
            warnings = profile.validationWarnings()
        }
        guard let host = session.host else { throw CommandError.failed(unavailableReason(in: session) ?? "No window") }
        let hours = (arguments.hours ?? [6, 12, 18.5, 23]).prefix(6)
        let width = min(max(arguments.size ?? 384, 128), 1024), height = width * 9 / 16
        var tiles: [CommandFuture<[Image]>] = []
        var views: [WorldCaptureView] = []
        for hour in hours {
            let world = SkyWorkspace.sampleWorld(profile: key, hour: hour)
            let eye = Vec3(0, 2.5, 22)
            let view = SceneView(view: Mat4.lookAt(eye: eye, target: eye + Vec3(0, 0.12, -1)),
                                 projection: Mat4.perspective(fovY: .pi / 3, aspect: Float(width) / Float(height), near: 0.2, far: 40000),
                                 clearColor: Vec4(0, 0, 0, 1))
            let label = String(format: "%02d:%02d", Int(hour), Int(hour.truncatingRemainder(dividingBy: 1) * 60))
            views.append(WorldCaptureView(view: view, width: width, height: height, title: label))
            guard let future = host.capture(world: world, views: [views.last!]) else {
                throw CommandError.failed("This editor can't render previews")
            }
            tiles.append(future)
        }
        let summary = "\(key) at " + hours.map { String(format: "%g h", $0) }.joined(separator: ", ")
        // Every hour is a world of its own; the result waits for all of them.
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

    /// Two tiles per row.
    static func compose(_ tiles: [Image], gap: Int = 2) -> Image {
        guard let first = tiles.first else { return Image(width: 1, height: 1, pixels: [0, 0, 0, 255]) }
        let columns = min(tiles.count, 2), rows = (tiles.count + 1) / 2
        let w = first.width, h = first.height
        let width = columns * w + (columns - 1) * gap, height = rows * h + (rows - 1) * gap
        var pixels = [UInt8](repeating: 20, count: width * height * 4)
        for (index, tile) in tiles.enumerated() where tile.width == w && tile.height == h {
            let x0 = (index % columns) * (w + gap), y0 = (index / columns) * (h + gap)
            for row in 0..<h {
                let source = row * w * 4, destination = ((y0 + row) * width + x0) * 4
                pixels.replaceSubrange(destination..<(destination + w * 4), with: tile.pixels[source..<(source + w * 4)])
            }
        }
        return Image(width: width, height: height, pixels: pixels)
    }
}
