import EditorCore
import Engine
import Foundation

// Targeting, threat, combat state and factions (EngineScene/Gameplay/Targeting), for agent
// playtests: select targets like a player (set, tab through what's in front of the camera,
// click a pixel), read an NPC's threat table and who it attacks, check who is in combat, and
// start a faction table.
//
// ```
// target.tab {entity: "<player>"}                      // next unit in front of the scene camera
// target.click {entity: "<player>", x: 640, y: 360, source: "game"}
// threat.get {entity: "<mob>"}                          // table, victim, what it takes to pull
// combat.state {entity: "<player>"}
// factions.newTable {folder: "Data"}                    // Data/factions.table
// ```

public enum EditorTargetingCommands {
    public static let all: [any EditorCommand.Type] = [
        TargetGetCommand.self, TargetSetCommand.self, TargetTabCommand.self, TargetClickCommand.self, ThreatGetCommand.self,
        CombatStateCommand.self, FactionsGetCommand.self, FactionsNewTableCommand.self,
    ]

    static let threatRulesDoc = """
        Threat: damage 1 per point × the attacker's threat multiplier (its `threat` stat, or the modifiers on it: a tank stance \
        aura `multiply 1.5`) × the ability's `threat`; healing 0.5 per effective point split across the NPCs fighting the healer \
        or the healed; a taunt raises the taunter to the top and fixates the NPC for its duration. The NPC keeps its victim until \
        another unit has more than 110% of the victim's threat in melee range (Threat.meleeRange, 5 m) or 130% farther away.
        """
}

/// A unit's targets as the tools report them.
public struct TargetResult: Codable, Equatable, Sendable {
    public var entity: EntityID
    public var target: EntityID?
    public var targetName: String?
    public var focus: EntityID?
    public var focusName: String?
    /// What the target is targeting.
    public var targetOfTarget: EntityID?
    public var targetOfTargetName: String?
    /// hostile, neutral or friendly: the target's reaction to the entity.
    public var reaction: FactionReaction?
    public var distance: Float?
    public var lineOfSight: Bool?
    public var faction: String
    public var inCombat: Bool
}

extension EditorSession {
    /// Makes the editor's world read the project's faction table (play mode's gameplay systems do it too).
    func prepareTargeting() {
        if world.targeting.factionLoader == nil, world.targeting.factions == nil {
            world.useFactions(from: { [weak self] in self?.assets })
        }
    }

    func targetResult(_ entity: Entity) -> TargetResult {
        let world = self.world
        func id(_ e: Entity?) -> EntityID? { e.flatMap { world.id(of: $0) } }
        func name(_ e: Entity?) -> String? { e.map { displayName(of: $0) } }
        let target = world.target(of: entity), focus = world.focusTarget(of: entity), tot = world.targetOfTarget(of: entity)
        return TargetResult(entity: world.toolID(entity), target: id(target), targetName: name(target), focus: id(focus), focusName: name(focus),
                            targetOfTarget: id(tot), targetOfTargetName: name(tot),
                            reaction: target.map { world.reaction(entity, $0) },
                            distance: target.map { length(world.eyePosition(of: $0) - world.eyePosition(of: entity)) },
                            lineOfSight: target.map { world.hasLineOfSight(entity, $0) },
                            faction: world.faction(of: entity), inCombat: world.isInCombat(entity))
    }
}

public enum TargetGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }

    public static let id: CommandID = "target.get"
    public static let title = "Get Target"
    public static let doc = "An entity's selected target and focus target (Target component), target of target, the target's reaction to it (hostile/neutral/friendly, from the faction table or teams), distance, line of sight, its faction (Health.team) and whether it is in combat."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> TargetResult {
        session.prepareTargeting()
        return session.targetResult(try session.world.require(arguments.entity))
    }
}

public enum TargetSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The unit to select (omit or null: clear).
        public var target: EntityID?
        /// Set the focus target instead.
        public var focus: Bool?
        /// Network play: select it as this client (its player is `entity`) and wait for the server.
        public var client: Int?
        public init(entity: EntityID, target: EntityID? = nil, focus: Bool? = nil, client: Int? = nil) {
            self.entity = entity
            self.target = target
            self.focus = focus
            self.client = client
        }
    }

    public static let id: CommandID = "target.set"
    public static let title = "Set Target"
    public static let doc = "While playing: selects `target` (null clears) as the entity's target, or its focus target with `focus: true`, with the checks a server makes (a unit with Health, within 100 m). A hit on a child selects the unit it belongs to. Returns what target.get does (the server's). " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Targeting runs in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> TargetResult {
        session.prepareTargeting()
        let world = session.world
        let entity = try world.require(arguments.entity)
        let unit = try arguments.target.map { try world.require($0) }
        if let index = arguments.client {
            let gameplay = try session.netGameplay(client: index, player: arguments.entity, title)
            guard let targets = gameplay.targets else { throw CommandError.failed("\(title): client \(index) runs no targeting service") }
            let clientWorld = targets.world
            let replica = try arguments.target.map { id in
                try clientWorld.entity(for: id).orThrow("\(title): client \(index) doesn't see \(id)")
            }
            var reply: TargetReply?
            let previous = targets.onReply
            targets.onReply = { answer in
                previous?(answer)
                reply = answer
            }
            defer { targets.onReply = previous }
            if let failure = targets.setTarget(replica, focus: arguments.focus == true) { throw CommandError.failed("\(title): \(failure.message)") }
            try session.awaitNetAnswer(title) { reply != nil }
            if let reply, !reply.accepted {
                throw CommandError.failed("\(title): the server refused it (\(reply.failure))")
            }
            return session.targetResult(entity)
        }
        if let failure = world.setTarget(unit, for: entity, focus: arguments.focus == true) {
            throw CommandError.failed("\(title): \(failure.message)")
        }
        return session.targetResult(entity)
    }
}

public enum TargetTabCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The player pressing tab.
        public var entity: EntityID
        /// The camera to look from (default: the scene's camera; without one, the entity's eyes and facing).
        public var camera: EntityID?
        /// Or an explicit eye position and forward direction.
        public var eye: Vec3?
        public var forward: Vec3?
        /// Meters (default 40) and the cone's full angle in degrees (default 120).
        public var range: Float?
        public var angle: Float?
        public init(entity: EntityID, camera: EntityID? = nil, eye: Vec3? = nil, forward: Vec3? = nil, range: Float? = nil, angle: Float? = nil) {
            self.entity = entity
            self.camera = camera
            self.eye = eye
            self.forward = forward
            self.range = range
            self.angle = angle
        }
    }

    public struct Candidate: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var name: String
        public var distance: Float
        /// Degrees off the camera's forward direction.
        public var angle: Float
        /// Lower is better: distance × (1 + angle / half the cone).
        public var score: Float
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The unit selected (null: nothing attackable in front; the target didn't change).
        public var selected: EntityID?
        public var selectedName: String?
        /// Every unit tab can pick now, best first.
        public var candidates: [Candidate]
        public var target: TargetResult
    }

    public static let id: CommandID = "target.tab"
    public static let title = "Tab Target"
    public static let doc = "While playing: presses tab for `entity`: selects the next attackable (hostile or neutral), living unit in line of sight within `range` (40 m) and a cone of `angle` degrees (120) in front of the camera, best score first (distance × (1 + angle off center / half the cone)). Presses within 5 s of each other walk the candidates without repeats until each had its turn. Returns the selection, every candidate with its score, and target.get's result."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Targeting runs in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareTargeting()
        let world = session.world
        let entity = try world.require(arguments.entity)
        var eye = world.eyePosition(of: entity), forward = world.abilityFacing(entity)
        if let camera = try arguments.camera.map({ try world.require($0) }) ?? RenderPrep.findCamera(in: world)?.entity {
            (eye, forward) = world.cameraEyeAndForward(camera)
        }
        if let e = arguments.eye { eye = e }
        if let f = arguments.forward { forward = f }
        let candidates = world.tabTargetCandidates(for: entity, eye: eye, forward: forward, range: arguments.range, angle: arguments.angle)
        let selected = world.tabTarget(for: entity, eye: eye, forward: forward, range: arguments.range, angle: arguments.angle)
        return Result(selected: selected.flatMap { world.id(of: $0) }, selectedName: selected.map { session.displayName(of: $0) },
                      candidates: candidates.map {
                          Candidate(entity: world.toolID($0.unit), name: session.displayName(of: $0.unit), distance: $0.distance,
                                    angle: $0.angle, score: $0.score)
                      },
                      target: session.targetResult(entity))
    }
}

public enum TargetClickCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The player clicking.
        public var entity: EntityID
        /// The pixel, from the top left, in the image view.screenshot returns for the same view arguments.
        public var x: Float
        public var y: Float
        /// The view, as for view.pick: "game" (default here), "viewport" or "camera" with eye and target.
        public var source: ScreenshotSource?
        public var camera: EntityID?
        public var eye: Vec3?
        public var target: Vec3?
        public var fov: Float?
        public var width: Int?
        public var height: Int?
        public var maxSize: Int?
        public init(entity: EntityID, x: Float, y: Float, source: ScreenshotSource? = nil, camera: EntityID? = nil, eye: Vec3? = nil,
                    target: Vec3? = nil, fov: Float? = nil, width: Int? = nil, height: Int? = nil, maxSize: Int? = nil) {
            self.entity = entity
            self.x = x
            self.y = y
            self.source = source
            self.camera = camera
            self.eye = eye
            self.target = target
            self.fov = fov
            self.width = width
            self.height = height
            self.maxSize = maxSize
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// What the click hit (any entity) and the unit it selected (null: no unit there; the target didn't change).
        public var hit: EntityID?
        public var selected: EntityID?
        public var target: TargetResult
    }

    public static let id: CommandID = "target.click"
    public static let title = "Click Target"
    public static let doc = "While playing: clicks pixel (`x`, `y`) of a view (as view.pick; default the game camera) for `entity`: the unit the click hits first (a hit on its body parts or gear counts; a wall in front hides it) becomes its target. Returns what it hit, what it selected and target.get's result."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Targeting runs in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareTargeting()
        let world = session.world
        let entity = try world.require(arguments.entity)
        let spec = ViewSpec(source: arguments.source ?? .game, camera: arguments.camera, eye: arguments.eye, target: arguments.target,
                            fov: arguments.fov, width: arguments.width, height: arguments.height, maxSize: arguments.maxSize)
        let resolved = try session.resolveView(spec)
        let image = downsampledSize(width: resolved.width, height: resolved.height, maxSize: spec.maxSize)
        let point = Vec2(arguments.x * Float(resolved.width) / Float(image.width), arguments.y * Float(resolved.height) / Float(image.height))
        let projection = ViewportProjection(resolved.view, size: Vec2(Float(resolved.width), Float(resolved.height)))
        let pick = session.pick(projection.ray(through: point))
        var selected: Entity?
        if let hitID = pick.entity, let hit = world.entity(for: hitID), let unit = world.damageable(hit) {
            if let failure = world.setTarget(unit, for: entity) { throw CommandError.failed("\(title): \(failure.message)") }
            selected = unit
        }
        return Result(hit: pick.entity, selected: selected.flatMap { world.id(of: $0) }, target: session.targetResult(entity))
    }
}

public enum ThreatGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// An NPC (its table) or any unit (the tables it is on).
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }

    public struct Entry: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var name: String
        public var threat: Float
        /// Its threat as a percentage of the victim's.
        public var percentOfVictim: Float?
        /// Within the NPC's melee range (needs 110% to pull; else 130%).
        public var inMelee: Bool
        /// The threat it needs to become the victim (null for the victim).
        public var pullAt: Float?
    }

    public struct Table: Codable, Equatable, Sendable {
        public var npc: EntityID
        public var name: String
        /// Highest first.
        public var entries: [Entry]
        public var victim: EntityID?
        public var victimName: String?
        public var fixate: EntityID?
        public var fixateRemaining: Float?
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The entity's own table (null: it has none: no Threat component, or not engaged).
        public var table: Table?
        /// The tables it is on, with its threat on each.
        public var onTables: [Table]
        public var threatMultiplier: Float
        public var keepsThreat: Bool
    }

    public static let id: CommandID = "threat.get"
    public static let title = "Get Threat"
    public static let doc = "An NPC's threat table (highest first, with each unit's percentage of the victim's threat, whether it is in melee range and the threat it needs to pull), its victim (who it attacks) and fixate; and the tables `entity` is on, with its threat multiplier. " + EditorTargetingCommands.threatRulesDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let entity = try world.require(arguments.entity)
        let unit = world.damageable(entity) ?? entity
        func table(_ npc: Entity) -> Table? {
            guard let t = world.threatTable(of: npc) else { return nil }
            let victimThreat = t.victim.flatMap { t.threat(of: $0) }
            let melee = world.get(Threat.self, for: npc)?.meleeRange ?? 5
            let entries = t.sorted.map { e -> Entry in
                let close = length(world.eyePosition(of: e.unit) - world.eyePosition(of: npc)) <= melee
                let factor = close ? world.targeting.meleeOvertake : world.targeting.rangedOvertake
                return Entry(entity: world.toolID(e.unit), name: session.displayName(of: e.unit), threat: e.threat,
                             percentOfVictim: victimThreat.flatMap { $0 > 0 ? e.threat / $0 * 100 : nil }, inMelee: close,
                             pullAt: e.unit == t.victim ? nil : (victimThreat ?? 0) * factor)
            }
            return Table(npc: world.toolID(npc), name: session.displayName(of: npc), entries: entries, victim: t.victim.flatMap { world.id(of: $0) },
                         victimName: t.victim.map { session.displayName(of: $0) }, fixate: t.fixate.flatMap { world.id(of: $0.unit) },
                         fixateRemaining: t.fixate?.remaining)
        }
        return Result(table: table(unit), onTables: world.threatTables(containing: unit).compactMap(table),
                      threatMultiplier: world.threatMultiplier(of: unit), keepsThreat: world.has(Threat.self, for: unit))
    }
}

public enum CombatStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// A unit (omit: every unit in combat).
        public var entity: EntityID?
        public init(entity: EntityID? = nil) { self.entity = entity }
    }

    public struct Unit: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var name: String
        public var inCombat: Bool
        /// Why: "threat table" (its own), "on threat tables", "timer", "pet".
        public var reasons: [String]
        /// The NPCs whose tables it is on.
        public var tables: [EntityID]
        /// Seconds left on its combat timer (fights between units without threat tables).
        public var timer: Float
        /// Attributes.inCombat (the regen rules it uses), if it has Attributes.
        public var attributesInCombat: Bool?
    }

    public struct Result: Codable, Equatable, Sendable {
        public var units: [Unit]
    }

    public static let id: CommandID = "combat.state"
    public static let title = "Combat State"
    public static let doc = "Whether a unit is in combat and why: it has a threat table, it is on one, its pet is, or its combat timer runs (5 s after a hostile action against a unit without a threat table). Killing or losing every enemy leaves combat at once. Also the tables it is on and Attributes.inCombat (in-/out-of-combat regen). Without `entity`: every unit in combat."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let state = world.targeting
        func unit(_ e: Entity) -> Unit {
            let u = world.damageable(e) ?? e
            var reasons: [String] = []
            if let t = state.tables[u], !t.entries.isEmpty { reasons.append("threat table") }
            let tables = world.threatTables(containing: u)
            if !tables.isEmpty { reasons.append("on threat tables") }
            let timer = state.combatTimers[u] ?? 0
            if timer > 0 { reasons.append("timer") }
            if world.pets(of: u).contains(where: { world.isInCombat($0) }) { reasons.append("pet") }
            return Unit(entity: world.toolID(u), name: session.displayName(of: u), inCombat: world.isInCombat(u), reasons: reasons,
                        tables: tables.compactMap { world.id(of: $0) }, timer: timer, attributesInCombat: world.get(Attributes.self, for: u)?.inCombat)
        }
        if let id = arguments.entity { return Result(units: [unit(try world.require(id))]) }
        return Result(units: state.inCombat.filter { world.isAlive($0) }.sorted { $0.index < $1.index }.map(unit))
    }
}

public enum FactionsGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Two units: their reaction to each other.
        public var a: EntityID?
        public var b: EntityID?
        public init(a: EntityID? = nil, b: EntityID? = nil) {
            self.a = a
            self.b = b
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The faction table in use (the project's factions.table, else the first faction table), if any.
        public var path: String?
        public var factions: [FactionDefinition]
        /// Faction → faction → reaction, for every pair.
        public var reactions: [String: [String: FactionReaction]]
        public var reaction: FactionReaction?
        public var warnings: [String]
    }

    public static let id: CommandID = "factions.get"
    public static let title = "Get Factions"
    public static let doc = "The project's faction table (a .table with a `reaction` column; `factions.table`, else the first by path): each faction (a unit's Health.team) with its default reaction and overrides, every pair's reaction (the less friendly direction wins; a faction is friendly to itself), warnings, and with `a` and `b` the two units' reaction. Without a table: the same non-empty team is friendly, anything else hostile. Hostile and neutral units can be attacked; only friendly ones are allies."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareTargeting()
        let world = session.world
        let found = session.assets?.projectFactionTable()
        let table = world.targeting.factionTable() ?? found?.table.factionTable
        var reactions: [String: [String: FactionReaction]] = [:]
        for a in table?.factions ?? [] {
            for b in table?.factions ?? [] { reactions[a.id, default: [:]][b.id] = table?.reaction(a.id, b.id) }
        }
        var reaction: FactionReaction?
        if let a = arguments.a, let b = arguments.b { reaction = world.reaction(try world.require(a), try world.require(b)) }
        return Result(path: found?.path, factions: table?.factions ?? [], reactions: reactions, reaction: reaction,
                      warnings: found.map { session.tableWarnings($0.table) } ?? [])
    }
}

public enum FactionsNewTableCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "factions" (the file gets ".table"; a project uses `factions.table` first).
        public var name: String?
        public init(folder: String? = nil, name: String? = nil) {
            self.folder = folder
            self.name = name
        }
    }

    public static let id: CommandID = "factions.newTable"
    public static let title = "New Faction Table"
    public static let doc = "Writes a starter faction table (a .table with columns reaction (hostile/neutral/friendly: the default toward other factions), friendly, hostile, neutral (factions it treats differently, comma separated) and display; rows players, guards, merchants, wolves, bandits) and imports it. A row id is a faction: units belong to the faction named by their Health.team. Edit it with table.edit like any data table. Warnings report unknown reactions, overrides naming factions that don't exist and factions that disagree about each other."
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> TableResult {
        let table = DataTable.starterFactionTable
        let id = try session.commands.require(session.createTableAsset(in: arguments.folder ?? "", name: arguments.name ?? "factions", table: table), title)
        return TableResult(id, table, in: session)
    }
}

extension World {
    /// A unit's id for tool results (every unit the tools report is alive; a gone one reads as 0).
    fileprivate func toolID(_ entity: Entity) -> EntityID { ensureID(of: entity) ?? EntityID(high: 0, low: 0) }
}
