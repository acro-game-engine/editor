import EditorCore
import Engine
import Foundation

// Races and character appearances (ACRO_NEEDS 31): list and read races (built-in and `.race`
// files), write a race file to change, and set or read an entity's CharacterAppearance with what
// it builds (meshes, regions its equipment covers, whether the hair is hidden, triangles, build
// time). The character is built while playing (the "appearance" system); in edit mode the tools
// build it in memory to report on it.
//
// ```
// race.list {}
// race.new {from: "elf", folder: "Races", name: "SunElf"}     // a .race file to edit
// appearance.set {entity: "…", race: "dwarf", body: 1, preset: "Brewer", sliders: {height: 0.8}}
// appearance.get {entity: "…"}
// ```

public enum EditorRaceCommands {
    public static let all: [any EditorCommand.Type] = [RaceListCommand.self, RaceGetCommand.self, RaceNewCommand.self,
                                                       AppearanceSetCommand.self, AppearanceGetCommand.self]
}

/// A race as `race.list` reports it.
public struct RaceInfo: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    /// "built-in" or the `.race` file's path.
    public var source: String
    public var bodyTypes: [String]
    public var slots: [String: [String]]
    public var markings: [String]
    public var presets: [String]
    public var warnings: [String]
}

/// A race with its whole definition (`race.get`).
public struct RaceDetail: Codable, Equatable, Sendable {
    public var info: RaceInfo
    public var race: RaceDefinition
}

/// What an appearance builds (`appearance.get` / `appearance.set`).
public struct AppearanceResult: Codable, Equatable, Sendable {
    public var entity: EntityID
    public var appearance: CharacterAppearance
    public var race: String
    public var proportions: CharacterProportions
    public var face: [String: Float]
    public var meshes: [String]
    public var attachments: [String: String]
    public var hiddenRegions: [String]
    public var hairHidden: Bool
    public var triangles: Int
    public var height: Float
    public var buildMilliseconds: Double
    /// Changes validation made, unknown races, missing equipment visuals.
    public var warnings: [String]
}

extension EditorSession {
    var raceLibrary: RaceLibrary { assets?.raceLibrary() ?? RaceLibrary() }

    func raceInfo(_ id: String, _ race: RaceDefinition) -> RaceInfo {
        let path = assets?.allRecords.first { $0.importer == RaceImporter().name && RaceLibrary.id(forPath: $0.path) == id }?.path
        var slots: [String: [String]] = [:]
        for part in race.parts { slots[part.slot, default: []].append(part.id) }
        return RaceInfo(id: id, name: race.name, source: path ?? "built-in", bodyTypes: race.bodyTypes.map(\.name), slots: slots,
                        markings: race.markings.map(\.id), presets: race.presets.map(\.name),
                        warnings: assets.map { $0.raceProblems(race) } ?? race.problems)
    }

    func requireRace(_ id: String, _ title: String) throws -> RaceDefinition {
        guard let race = raceLibrary[id] else {
            throw CommandError.failed("\(title): no race '\(id)' (races: \(raceLibrary.ids.joined(separator: ", ")))")
        }
        return race
    }

    func appearanceResult(_ id: EntityID, _ title: String) throws -> AppearanceResult {
        let entity = try world.require(id)
        guard let appearance = world.get(CharacterAppearance.self, for: entity) else {
            throw CommandError.failed("\(title): the entity has no CharacterAppearance (appearance.set gives it one)")
        }
        let library = raceLibrary
        var warnings: [String] = []
        let raceID = appearance.race.lowercased()
        let race = library[raceID] ?? RaceLibrary.builtIn["human"]!
        if library[raceID] == nil { warnings.append("no race '\(appearance.race)': it builds as a human") }
        var builds: [String: MeshBuild] = CharacterEquipmentSamples.meshBuilds
        builds.merge(world.appearances.meshBuilds) { _, b in b }
        let assets = assets
        let assembly = CharacterAssembler.assemble(race: race, raceID: library[raceID] == nil ? "human" : raceID, appearance: appearance,
                                                   equipment: world.get(EquipmentVisuals.self, for: entity), meshBuild: { path in
            if let build = builds[path] { return build }
            guard let assets, let id = assets.assetID(forTableValue: path), let data = try? assets.fileData(of: id) else { return nil }
            return try? AssetJSON.decoder().decode(MeshBuild.self, from: data)
        })
        for attachment in assembly.attachments {
            if case .prefab(let path, _) = attachment.content, assets?.assetID(forTableValue: path) == nil {
                warnings.append("\(attachment.name): no mesh build '\(path)'")
            }
        }
        return AppearanceResult(entity: id, appearance: assembly.appearance, race: race.name, proportions: assembly.rig.proportions,
                                face: race.face(for: assembly.appearance), meshes: assembly.meshes.map(\.name).sorted(),
                                attachments: Dictionary(assembly.attachments.map { ($0.name, $0.bone) }, uniquingKeysWith: { a, _ in a }),
                                hiddenRegions: assembly.hidden.sorted().map(\.rawValue), hairHidden: assembly.hairHidden,
                                triangles: assembly.triangleCount, height: assembly.rig.height, buildMilliseconds: assembly.seconds * 1000,
                                warnings: warnings + assembly.problems)
    }
}

public enum RaceListCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable { public init() {} }
    public static let id: CommandID = "race.list"
    public static let title = "List Races"
    public static let doc = "Lists the races characters can be: the 8 built-in ones (human, elf, dwarf, orc, halfling, troll, beastkin, draconid, each with two body types) and the project's .race files (a file named like a built-in race replaces it; the id is the file name in lower case). Each with its body types, part ids by slot (hair, facialHair, ears, horns, tusks, tail…), markings, presets and warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [RaceInfo] {
        let library = session.raceLibrary
        return library.ids.compactMap { id in library[id].map { session.raceInfo(id, $0) } }
    }
}

public enum RaceGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var race: String
        public init(race: String) { self.race = race }
    }
    public static let id: CommandID = "race.get"
    public static let title = "Get Race"
    public static let doc = "Reads a race's whole definition (the .race JSON): template and style, bodyTypes (name, proportions, face amounts: eyes, ears, earTips, jaw, nose), sliders (name → [min, max] at slider 0 and 1; the body type's value sits at 0.5), skinTones / hairColors / eyeColors (sRGB palettes), outfit colors, parts ({id, slot, bone, position, rotation, scale, build (an inline mesh build) or asset (.meshbuild), scalp (a hair cap's thickness), shells (regions of the body pushed out: beards), color: hair|skin|eyes|marking|fixed, bodies}), markings ({id, color, strokes: ellipsoids in a bone's space}), presets and animationGraph, plus warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> RaceDetail {
        let id = arguments.race.lowercased()
        let race = try session.requireRace(id, title)
        return RaceDetail(info: session.raceInfo(id, race), race: race)
    }
}

public enum RaceNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// A race to start from (default human).
        public var from: String?
        public var folder: String?
        /// The file name (default the race's name): also the new race's id in lower case.
        public var name: String?
        public init(from: String? = nil, folder: String? = nil, name: String? = nil) {
            self.from = from
            self.folder = folder
            self.name = name
        }
    }
    public static let id: CommandID = "race.new"
    public static let title = "New Race"
    public static let doc = "Writes a .race file (JSON) copied from a race (`from`, default human; built-in or the project's) to `folder`/`name`.race and imports it; its id is the file name in lower case, so naming it like a built-in race (Elf.race) replaces that race. Edit the JSON (race.get describes the fields) and reimport: warnings list sliders whose range misses a body type's value, unknown bones, parts that show nothing, presets naming parts the race lacks, missing assets."
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> RaceDetail {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let from = (arguments.from ?? "human").lowercased()
        let race = try session.requireRace(from, title)
        let name = arguments.name ?? race.name
        let folder = arguments.folder ?? "Races"
        let path = (folder.isEmpty ? "" : folder.hasSuffix("/") ? folder : folder + "/") + name + ".race"
        _ = try assets.createRace(race, at: path.hasPrefix("Assets/") ? String(path.dropFirst(7)) : path)
        let id = RaceLibrary.id(forPath: path)
        return RaceDetail(info: session.raceInfo(id, race), race: race)
    }
}

public enum AppearanceSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// A whole appearance (else the entity's, or the race's default).
        public var appearance: CharacterAppearance?
        public var race: String?
        public var body: Int?
        /// A preset of the race by name.
        public var preset: String?
        /// Slider name → 0...1, merged over the current ones.
        public var sliders: [String: Float]?
        /// Part slot → part id ("" removes): hair, facialHair, horns, tusks…
        public var parts: [String: String]?
        public var markings: [String]?
        public var skin: Vec3?
        public var hairColor: Vec3?
        public var eyeColor: Vec3?
        public init(entity: EntityID, appearance: CharacterAppearance? = nil, race: String? = nil, body: Int? = nil, preset: String? = nil,
                    sliders: [String: Float]? = nil, parts: [String: String]? = nil, markings: [String]? = nil, skin: Vec3? = nil,
                    hairColor: Vec3? = nil, eyeColor: Vec3? = nil) {
            self.entity = entity
            self.appearance = appearance
            self.race = race
            self.body = body
            self.preset = preset
            self.sliders = sliders
            self.parts = parts
            self.markings = markings
            self.skin = skin
            self.hairColor = hairColor
            self.eyeColor = eyeColor
        }
    }
    public static let id: CommandID = "appearance.set"
    public static let title = "Set Appearance"
    public static let doc = "Gives an entity a CharacterAppearance or changes it (one undo step): a whole `appearance`, or `race` (its default look; race.list), `body` (body type index), `preset` (a preset name of the race), `sliders` (0...1, 0.5 the body type's value: height, build, head, torso, arms, legs, neck; face: eyes, ears, earTips, jaw, nose), `parts` (slot → part id, \"\" removes), `markings`, and sRGB `skin`, `hairColor`, `eyeColor`. The result is validated against the race (changes listed as warnings). While playing the \"appearance\" system builds the skinned character and dresses it with the entity's EquipmentVisuals (covered regions hidden, shells, helmets hiding hair, sheathed weapons). Returns appearance.get's result."
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AppearanceResult {
        let entity = try session.world.require(arguments.entity)
        var a = arguments.appearance ?? session.world.get(CharacterAppearance.self, for: entity) ?? CharacterAppearance()
        var warnings: [String] = []
        if let raceName = arguments.race?.lowercased() {
            let race = try session.requireRace(raceName, title)
            a = race.defaultAppearance(id: raceName, body: arguments.body ?? 0)
        } else if let body = arguments.body {
            a.body = body
        }
        let raceID = a.race.lowercased()
        let race = try session.requireRace(raceID, title)
        if let name = arguments.preset {
            guard let preset = race.presets.first(where: { $0.name.lowercased() == name.lowercased() }) else {
                throw CommandError.failed("\(title): \(race.name) has no preset '\(name)' (\(race.presets.map(\.name).joined(separator: ", ")))")
            }
            a = preset.appearance
            a.race = raceID
        }
        for (k, v) in arguments.sliders ?? [:] { a.sliders[k] = v }
        for (slot, id) in arguments.parts ?? [:] { a.setPart(slot, id) }
        if let markings = arguments.markings { a.markings = markings }
        if let c = arguments.skin { a.skin = c }
        if let c = arguments.hairColor { a.hairColor = c }
        if let c = arguments.eyeColor { a.eyeColor = c }
        let (valid, problems) = race.validated(a, id: raceID)
        warnings += problems
        try session.commands.check(session.perform(try AddComponentCommand(entity, valid, in: session.world, label: title)), title)
        if session.isPlaying { session.world.buildAppearance(entity) }
        var result = try session.appearanceResult(arguments.entity, title)
        result.warnings = warnings + result.warnings
        return result
    }
}

public enum AppearanceGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }
    public static let id: CommandID = "appearance.get"
    public static let title = "Get Appearance"
    public static let doc = "Reads an entity's CharacterAppearance and what it builds: the race, final proportions and face amounts, the skinned meshes (body parts, markings, equipment shells and trims, facial hair), attachments by bone (hair caps, parts, helmets, weapons in hand or sheathed on the back or hip), body regions hidden by equipment (head, torso, upperArms, forearms, hands, thighs, shins, feet), whether a helmet hides the hair, triangles, height and build milliseconds, and warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AppearanceResult {
        try session.appearanceResult(arguments.entity, title)
    }
}
