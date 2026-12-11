import EditorCore
import Engine
import Foundation

// MMO NPC behavior (EngineScene/Gameplay/NPC), for agents building zones: place spawners,
// tune them, preview their counts and respawn times, and while playing read a mob's state
// (aggro radius, home, leash, evading) and an encounter's.
//
// ```
// spawner.new {name: "Wolves", position: [40, 0, 12], settings: {prefab: "Mobs/Wolf.prefab", count: 3, radius: 8, group: "den"}}
// spawner.set {entity: "<spawner>", settings: {respawnTime: 60, rare: {prefab: "Mobs/OldGrey.prefab", chance: 0.1}}}
// spawner.preview {entity: "<spawner>", players: 10}
// mob.get {entity: "<wolf>", unit: "<player>"}            // while playing
// encounter.get {entity: "<area>"}
// ```

public enum EditorMobCommands {
    public static let all: [any EditorCommand.Type] = [
        SpawnerNewCommand.self, SpawnerGetCommand.self, SpawnerSetCommand.self, SpawnerPreviewCommand.self, MobGetCommand.self,
        EncounterGetCommand.self,
    ]

    static let settingsKeys = ["prefab", "count", "radius", "points", "respawnTime", "minLevel", "maxLevel", "group", "patrolPath", "behavior",
                               "rare", "dynamicRespawn"]

    static let settingsDoc = """
        Spawner settings (every key optional): prefab (path under Assets/ or asset:<id>), count (1), radius (5 m; random spots), \
        points ([[x, y, z]] offsets used in turn instead of the radius), respawnTime (300 s), minLevel / maxLevel (0: the prefab's), \
        group (social pack id), patrolPath (a .path), behavior (tree for spawns without one; default "MMO Mob"), \
        rare {prefab, chance (0.1 per (re)spawn once its timer passed), timer (seconds after start or its death), points}, \
        dynamicRespawn {radius (0: off), perPlayer (0.1 faster per player), threshold (1 player), minimum (0.25 of respawnTime)}.
        """
}

/// A spawner as the tools report it.
public struct SpawnerInfo: Codable, Equatable, Sendable {
    public struct Slot: Codable, Equatable, Sendable {
        public var entity: EntityID?
        public var alive: Bool
        public var rare: Bool
        /// Seconds (at normal speed) until it respawns, when it has no living spawn.
        public var respawnIn: Float?
    }

    public var entity: EntityID
    public var name: String
    /// The .spawner file used instead of the component's own settings ("" when none).
    public var asset: String
    public var settings: SpawnerDefinition
    public var position: Vec3
    /// Where it spawns (its points, else spots spread around its radius).
    public var spots: [Vec3]
    public var warnings: [String]
    /// While playing.
    public var alive: Int?
    public var playersNearby: Int?
    public var currentRespawnTime: Float?
    public var rareAlive: EntityID?
    public var rareReadyIn: Float?
    public var slots: [Slot]?
}

extension EditorSession {
    func spawnerInfo(_ entity: Entity) -> SpawnerInfo {
        let world = self.world
        if world.mobs.spawnerLoader == nil { world.useMobs(from: { [weak self] in self?.assets }) }
        let component = world.get(Spawner.self, for: entity) ?? Spawner()
        let def = world.spawnerDefinition(entity) ?? component.settings
        var warnings = assets.map { $0.spawnerProblems(def) } ?? def.problems()
        if !component.asset.isEmpty, world.mobs.spawnerLoader?(component.asset) == nil {
            warnings.insert("asset '\(component.asset)' isn't a .spawner in the project: using the component's own settings", at: 0)
        }
        let c = world.worldMatrix(of: entity).c3
        let status = world.spawnerStatus(entity)
        func id(_ e: Entity?) -> EntityID? { e.flatMap { world.id(of: $0) ?? world.ensureID(of: $0) } }
        return SpawnerInfo(entity: world.ensureID(of: entity) ?? EntityID(high: 0, low: 0), name: displayName(of: entity), asset: component.asset,
                           settings: def, position: Vec3(c.x, c.y, c.z), spots: world.spawnerSpots(entity), warnings: warnings,
                           alive: status?.alive, playersNearby: status?.playersNearby, currentRespawnTime: status?.currentRespawnTime,
                           rareAlive: id(status?.rareAlive), rareReadyIn: status?.rareReadyIn,
                           slots: status?.slots.map { slot in
                               let alive = slot.entity.map { e in world.isAlive(e) && world.get(Health.self, for: e)?.dead == false } ?? false
                               return SpawnerInfo.Slot(entity: id(slot.entity), alive: alive, rare: slot.isRare, respawnIn: alive ? nil : slot.respawnIn)
                           })
    }

    /// `base` with the top-level keys of `patch` (a JSON object) replaced.
    func mergedSpawnerSettings(_ base: SpawnerDefinition, _ patch: JSONValue?) throws -> SpawnerDefinition {
        guard let patch else { return base }
        let baseObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(base)) as? [String: Any] ?? [:]
        guard let patchObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(patch)) as? [String: Any] else {
            throw CommandError.failed("settings must be an object")
        }
        let known = Set(EditorMobCommands.settingsKeys)
        if let unknown = patchObject.keys.sorted().first(where: { !known.contains($0) }) {
            throw CommandError.failed("settings: unknown key '\(unknown)' (known: \(known.sorted().joined(separator: ", ")))")
        }
        let merged = baseObject.merging(patchObject) { _, new in new }
        do {
            return try JSONDecoder().decode(SpawnerDefinition.self, from: JSONSerialization.data(withJSONObject: merged))
        } catch {
            throw CommandError.failed("settings: \(error)")
        }
    }
}


public enum SpawnerNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The entity's name (default "Spawner").
        public var name: String?
        public var position: Vec3?
        public var parent: EntityID?
        /// Spawner settings (see the doc); omitted keys keep their defaults.
        public var settings: JSONValue?
        /// Use this existing .spawner file instead of settings.
        public var asset: String?
        /// Or write the settings to a new .spawner file at this path (under Assets/) and use it.
        public var file: String?
        public init(name: String? = nil, position: Vec3? = nil, parent: EntityID? = nil, settings: JSONValue? = nil, asset: String? = nil,
                    file: String? = nil) {
            self.name = name
            self.position = position
            self.parent = parent
            self.settings = settings
            self.asset = asset
            self.file = file
        }
    }

    public static let id: CommandID = "spawner.new"
    public static let title = "New Spawner"
    public static let doc = "Places a spawner in the scene (an entity with a Spawner component at `position`), as one undoable step: while playing it keeps `count` copies of a prefab alive around it, respawning each after it dies (faster with players near), with an optional rare and social pack. Spawned mobs get MobBehavior (aggro, social aggro, leash and evade at 60 m), Threat, Target and the stock \"MMO Mob\" behavior tree when the prefab has none. `file` also writes the settings to a .spawner file the component uses (shared by many spawners); `asset` uses an existing one. The Scene view shows its radius and points. Returns spawner.get's result. " + EditorMobCommands.settingsDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SpawnerInfo {
        let world = session.world
        let settings = try session.mergedSpawnerSettings(SpawnerDefinition(), arguments.settings)
        var asset = arguments.asset ?? ""
        if let file = arguments.file, !file.isEmpty {
            guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
            let path = file.hasSuffix(".spawner") ? file : file + ".spawner"
            let id = try assets.createSpawner(settings, at: path.hasPrefix("Assets/") ? String(path.dropFirst(7)) : path)
            asset = assets.path(of: id) ?? path
        }
        let parent = try arguments.parent.map { try world.require($0) }
        let command = try SpawnCommand(components: [Transform(position: arguments.position ?? .zero), Spawner(asset: asset, settings)],
                                       name: arguments.name ?? "Spawner", parent: parent, in: world, label: title)
        try session.commands.check(session.perform(command), title)
        guard let id = command.rootIDs.first, let entity = world.entity(for: id) else { throw CommandError.failed("\(title): the spawner wasn't created") }
        return session.spawnerInfo(entity)
    }
}

public enum SpawnerGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }

    public static let id: CommandID = "spawner.get"
    public static let title = "Get Spawner"
    public static let doc = "A spawner's settings (from its .spawner file when it uses one), position, spawn spots, warnings (no prefab, prefabs or paths missing from the project, impossible numbers) and, while playing, its live state: spawns alive, each slot (its mob, rare or not, seconds to respawn), players nearby and the respawn time that gives, the rare and its timer."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SpawnerInfo {
        let entity = try session.world.require(arguments.entity)
        guard session.world.has(Spawner.self, for: entity) else { throw CommandError.failed("\(title): the entity has no Spawner") }
        return session.spawnerInfo(entity)
    }
}

public enum SpawnerSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The keys to change (others stay).
        public var settings: JSONValue?
        /// Point the spawner at a .spawner file ("" uses its own settings again).
        public var asset: String?
        public init(entity: EntityID, settings: JSONValue? = nil, asset: String? = nil) {
            self.entity = entity
            self.settings = settings
            self.asset = asset
        }
    }

    public static let id: CommandID = "spawner.set"
    public static let title = "Set Spawner"
    public static let doc = "Changes some of a spawner's settings (the keys given; others stay) as one undoable step, or points it at a .spawner file with `asset`. A spawner that uses a .spawner file has the file changed instead (every spawner using it picks it up, while playing too). Returns spawner.get's result. " + EditorMobCommands.settingsDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SpawnerInfo {
        let world = session.world
        let entity = try world.require(arguments.entity)
        guard var component = world.get(Spawner.self, for: entity) else { throw CommandError.failed("\(title): the entity has no Spawner") }
        if let asset = arguments.asset { component.asset = asset }
        if !component.asset.isEmpty, arguments.settings != nil, let assets = session.assets, let id = assets.assetID(forTableValue: component.asset),
           let current = assets.spawnerContents(of: id) {
            let merged = try session.mergedSpawnerSettings(current, arguments.settings)
            try assets.writeAbilityFile(merged.fileData(), to: id)
        } else {
            component.settings = try session.mergedSpawnerSettings(component.settings, arguments.settings)
        }
        let command = try SetComponentCommand(entity, to: component, in: world, label: title)
        try session.commands.check(session.perform(command), title)
        return session.spawnerInfo(entity)
    }
}

public enum SpawnerPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The most players to show respawn times for (default 10).
        public var players: Int?
        public init(entity: EntityID, players: Int? = nil) {
            self.entity = entity
            self.players = players
        }
    }

    public struct RespawnTime: Codable, Equatable, Sendable {
        public var players: Int
        public var seconds: Float
    }

    public struct Result: Codable, Equatable, Sendable {
        public var count: Int
        public var spots: [Vec3]
        /// Spawns killed per hour at most (count × 3600 / respawn time), with no players and with the most.
        public var killsPerHour: Float
        public var killsPerHourBusy: Float
        public var respawnTimes: [RespawnTime]
        /// The rare: its prefab, chance per (re)spawn, timer, and the expected seconds until it shows once
        /// the timer passed (with every spawn killed as soon as it respawns, no players).
        public var rare: SpawnerRare?
        public var rareExpectedWait: Float?
        public var levels: String
        public var warnings: [String]
        public var spawner: SpawnerInfo
    }

    public static let id: CommandID = "spawner.preview"
    public static let title = "Preview Spawner"
    public static let doc = "What a spawner will do, without playing: how many it keeps, where, its respawn time with 0…`players` players near (dynamic respawn), the most kills per hour it allows, its level range, and how long its rare takes to show on average once its timer passed (count spawns respawning, each rolling the chance). The Scene view draws its radius and points (rare points in gold)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let entity = try session.world.require(arguments.entity)
        guard session.world.has(Spawner.self, for: entity) else { throw CommandError.failed("\(title): the entity has no Spawner") }
        let info = session.spawnerInfo(entity)
        let def = info.settings
        let most = max(arguments.players ?? 10, 0)
        let times = (0...most).map { RespawnTime(players: $0, seconds: def.respawnTime(players: $0)) }
        func perHour(_ seconds: Float) -> Float { seconds > 0 ? Float(def.count) * 3600 / seconds : .infinity }
        var wait: Float?
        if let rare = def.rare, rare.chance > 0, def.count > 0 {
            // Each respawn rolls; with every spawn dying at once, count rolls per respawnTime.
            wait = def.respawnTime / Float(def.count) / rare.chance
        }
        let levels = def.maxLevel > 0 ? "\(max(min(def.minLevel, def.maxLevel), 1))–\(def.maxLevel)" : "the prefab's"
        return Result(count: def.count, spots: info.spots, killsPerHour: perHour(times.first?.seconds ?? def.respawnTime),
                      killsPerHourBusy: perHour(times.last?.seconds ?? def.respawnTime), respawnTimes: times, rare: def.rare,
                      rareExpectedWait: wait, levels: levels, warnings: info.warnings, spawner: info)
    }
}

public enum MobGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// A unit to measure aggro against (its level difference and distance).
        public var unit: EntityID?
        public init(entity: EntityID, unit: EntityID? = nil) {
            self.entity = entity
            self.unit = unit
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var name: String
        public var behavior: MobBehavior
        /// idle, fighting, fleeing, evading, dead (null before it first ran: not playing).
        public var mode: MobMode?
        public var home: Vec3?
        public var distanceFromHome: Float?
        public var evadeReason: String?
        public var level: Int?
        public var victim: EntityID?
        public var threatCount: Int
        /// Against `unit`: its aggro radius, the distance, the reaction and whether it would pull it now.
        public var aggroRadius: Float?
        public var unitDistance: Float?
        public var unitReaction: FactionReaction?
        public var wouldPull: Bool?
        /// Its last events (pulled, assisted, evade, reset, fled, died, spawned).
        public var events: [String]
    }

    public static let id: CommandID = "mob.get"
    public static let title = "Get Mob"
    public static let doc = "An MMO mob's settings (MobBehavior) and, while playing, its state: mode (idle, fighting, fleeing, evading, dead), home and distance from it, why it evades, level, threat victim and table size, and its recent events. With `unit`: its aggro radius against that unit (scaled by level difference), the distance, the reaction (only hostile units are pulled) and whether it would pull it now (in range, in sight)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        session.prepareTargeting()
        let mob = try world.require(arguments.entity)
        guard let behavior = world.get(MobBehavior.self, for: mob) else { throw CommandError.failed("\(title): the entity has no MobBehavior") }
        let state = world.mobState(of: mob)
        let c = world.worldMatrix(of: mob).c3
        let here = Vec3(c.x, c.y, c.z)
        var result = Result(entity: arguments.entity, name: session.displayName(of: mob), behavior: behavior, mode: state?.mode, home: state?.home,
                            distanceFromHome: state.map { length(here - $0.home) }, evadeReason: state?.evadeReason,
                            level: world.unitLevel(mob), victim: world.threatVictim(of: mob).flatMap { world.ensureID(of: $0) },
                            threatCount: world.threatList(of: mob).count,
                            events: world.mobs.events.filter { $0.entity == mob }.suffix(12).map { e in
                                "\(e.kind.rawValue)" + (e.other.map { " \(session.displayName(of: $0))" } ?? "") + (e.text.isEmpty ? "" : " (\(e.text))")
                            })
        if let unitID = arguments.unit {
            let unit = try world.require(unitID)
            let u = world.worldMatrix(of: unit).c3
            let radius = world.aggroRadius(of: mob, against: unit)
            result.aggroRadius = radius
            result.unitDistance = length(Vec3(u.x, u.y, u.z) - here)
            result.unitReaction = world.reaction(mob, unit)
            result.wouldPull = behavior.aggressive && world.aggroCandidate(for: mob, behavior).map { $0 == (world.damageable(unit) ?? unit) } == true
        }
        return result
    }
}

public enum EncounterGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var settings: EncounterArea
        public var boss: String?
        /// waiting, active or won (null before it first ran: not playing).
        public var phase: EncounterPhase?
        public var players: [String]
        public var adds: [String]
        public var phasesPassed: [Float]
        public var wipes: Int
        /// The boss's id in raid lockouts (its lockoutID, else its name).
        public var lockoutID: String
        /// Whether the boss is enraged now (its enrage timer ran out this pull).
        public var enraged: Bool
        public var warnings: [String]
    }

    public static let id: CommandID = "encounter.get"
    public static let title = "Get Encounter"
    public static let doc = "A boss encounter area (EncounterArea): its settings (enrage timer, lockout id), the boss, warnings (no boss, doors that aren't named entities with a Door) and, while playing, its phase (waiting, active, won), the players in the fight, the adds it will reset, the health thresholds passed (encounterPhase events for Visual Script) and how many wipes."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let entity = try world.require(arguments.entity)
        guard let area = world.get(EncounterArea.self, for: entity) else { throw CommandError.failed("\(title): the entity has no EncounterArea") }
        var warnings: [String] = []
        let boss = world.resolve(area.boss)
        if boss == nil { warnings.append("no boss: the encounter never starts") }
        else if let boss, !world.has(Health.self, for: boss) { warnings.append("the boss has no Health") }
        var doorNames = Set<String>()
        world.query(Door.self, Name.self) { _, _, name in doorNames.insert(name.value) }
        for door in area.doors where !doorNames.contains(door) { warnings.append("no entity named '\(door)' with a Door") }
        if area.radius <= 0 { warnings.append("radius \(area.radius): nobody is ever inside") }
        let status = world.encounterStatus(entity)
        return Result(entity: arguments.entity, settings: area, boss: boss.map { session.displayName(of: $0) }, phase: status?.phase,
                      players: status?.players.map { session.displayName(of: $0) } ?? [], adds: status?.adds.map { session.displayName(of: $0) } ?? [],
                      phasesPassed: status?.phasesPassed ?? [], wipes: status?.wipes ?? 0, lockoutID: world.encounterLockoutID(entity),
                      enraged: status?.enraged ?? false, warnings: warnings)
    }
}
