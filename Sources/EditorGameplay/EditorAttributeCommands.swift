import EditorCore
import Engine
import Foundation

// Stats, modifiers and resource pools on an entity (EngineScene/Gameplay/Attributes.swift), for
// agent playtests: read the computed values with a breakdown, set base values, add and remove
// modifiers by source (equip / unequip, an aura starting / ending), spend and gain pool resources.
// In edit mode the changes are undo steps; while playing they change the live world.
//
// ```
// attributes.newTable {folder: "Data", name: "stats"}                // a starter stat table
// attributes.get {entity: "…", stat: "attackPower"}                   // values + breakdown + warnings
// attributes.addModifier {entity: "…", modifiers: [{stat: "strength", value: 10, source: "item:sword"}]}
// attributes.removeModifiers {entity: "…", source: "item:sword"}
// attributes.spend {entity: "…", pool: "mana", amount: 30}           // ok false when there isn't enough
// ```

public enum EditorAttributeCommands {
    public static let all: [any EditorCommand.Type] = [
        AttributesGetCommand.self, AttributesSetCommand.self, AttributesAddModifierCommand.self, AttributesRemoveModifiersCommand.self,
        AttributesSpendCommand.self, AttributesGainCommand.self, AttributesNewTableCommand.self,
    ]

    static let rulesDoc = """
        A stat's value: base (the entity's `base` value, else the stat table's) or its formula → + every add → \
        × (1 + sum of percent/100) → × every multiply → the override with the highest priority (last added on a tie) \
        replaces it → clamped to the stat's min/max.
        """
}

/// An entity's attributes as the tools report them.
public struct AttributesResult: Codable, Equatable, Sendable {
    public var entity: EntityID
    public var table: String
    /// Every stat's computed value.
    public var values: [String: Float]
    /// The entity's own base values.
    public var base: [String: Float]
    public var modifiers: [StatModifier]
    /// Sources with modifiers, in the order first added.
    public var sources: [String]
    public var pools: [ResourcePool]
    public var inCombat: Bool
    /// What every client sees (VisibleStats).
    public var visible: VisibleStats?
    /// Health after the stats applied, if it has one.
    public var health: Float?
    public var healthMax: Float?
    /// Breakdowns of the asked-for stats (or all, with `breakdown: true`).
    public var breakdowns: [StatBreakdown]
    /// Problems: formulas that don't parse, unknown stats, cycles, modifiers on stats that don't exist, a missing table.
    public var warnings: [String]
}

extension EditorSession {
    /// Makes the editor's world read stat tables from the project (play mode's gameplay systems do it too).
    func prepareAttributes() {
        if world.attributeState.tableSheet == nil {
            world.useStatTables(from: { [weak self] in self?.assets })
        }
    }

    func requireAttributes(_ id: EntityID, _ title: String) throws -> (Entity, Attributes) {
        prepareAttributes()
        let entity = try world.require(id)
        guard let attributes = world.get(Attributes.self, for: entity) else {
            throw CommandError.failed("\(title): the entity has no Attributes (component.add {component: \"Attributes\"} first)")
        }
        return (entity, attributes)
    }

    /// Writes `attributes` (recomputed) to `entity`: an undo step in edit mode.
    func storeAttributes(_ attributes: Attributes, on entity: Entity, label: String) throws {
        var updated = attributes
        if let sheet = world.attributeState.sheet(for: updated) { updated.recompute(with: sheet) }
        try commands.check(perform(try SetComponentCommand(entity, to: updated, in: world, label: label)), label)
        // While playing, Health and VisibleStats follow at once (in edit mode they would be
        // changes outside the undo step; the gameplay system applies them when play starts).
        if isPlaying { world.refreshAttributes(entity) }
    }

    /// The tool result for `id`'s attributes, computed fresh (edit mode has no running system)
    /// without changing the world.
    func attributesResult(_ id: EntityID, stats: [String] = [], all: Bool = false) throws -> AttributesResult {
        let entity = try world.require(id)
        var a = try commands.require(world.get(Attributes.self, for: entity), "Attributes")
        let sheet = world.attributeState.sheet(for: a)
        if let sheet { a.recompute(with: sheet) }
        let names = all ? a.values.keys.sorted() : stats
        let health = world.get(Health.self, for: entity)
        var healthMax = health?.max
        if !a.healthMaxStat.isEmpty, let value = a.values[a.healthMaxStat] { healthMax = Swift.max(value, 0) }
        let breakdowns = names.compactMap { name in
            sheet.map { $0.breakdown(of: name, base: a.base, modifiers: a.modifiers, values: a.values) } ?? world.statBreakdown(name, of: entity)
        }
        let visible = sheet.map { a.visible(with: $0) } ?? world.get(VisibleStats.self, for: entity)
        return AttributesResult(entity: id, table: a.table, values: a.values, base: a.base, modifiers: a.modifiers, sources: a.sources,
                                pools: a.pools, inCombat: a.inCombat, visible: visible,
                                health: health?.current, healthMax: healthMax, breakdowns: breakdowns,
                                warnings: world.attributeWarnings(of: entity))
    }
}

public enum AttributesGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// Stats to break down (base, formula, each modifier, limits; tooltip lines).
        public var stats: [String]?
        /// Break down every stat.
        public var breakdown: Bool?
        public init(entity: EntityID, stats: [String]? = nil, breakdown: Bool? = nil) {
            self.entity = entity
            self.stats = stats
            self.breakdown = breakdown
        }
    }

    public static let id: CommandID = "attributes.get"
    public static let title = "Get Attributes"
    public static let doc = "Reads an entity's Attributes: every stat's computed value, its base values, modifiers (with sources), resource pools, what every client sees (VisibleStats), Health, warnings, and breakdowns of `stats` (or all with `breakdown: true`). " + EditorAttributeCommands.rulesDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AttributesResult {
        _ = try session.requireAttributes(arguments.entity, title)
        return try session.attributesResult(arguments.entity, stats: arguments.stats ?? [], all: arguments.breakdown == true)
    }
}

public enum AttributesSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// Base values to set; null puts a stat back to the table's base.
        public var base: [String: JSONValue]?
        /// The stat table (.table path under Assets/).
        public var table: String?
        public var inCombat: Bool?
        /// Pool name → current amount (clamped to 0...max).
        public var pools: [String: Float]?
        public init(entity: EntityID, base: [String: JSONValue]? = nil, table: String? = nil, inCombat: Bool? = nil, pools: [String: Float]? = nil) {
            self.entity = entity
            self.base = base
            self.table = table
            self.inCombat = inCombat
            self.pools = pools
        }
    }

    public static let id: CommandID = "attributes.set"
    public static let title = "Set Attributes"
    public static let doc = "Sets an entity's base stat values (`base` {stat: number, or null for the table's}), its stat `table`, `inCombat` (picks regen rules) and pools' current amounts, then recomputes. Returns what attributes.get does."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AttributesResult {
        let (entity, old) = try session.requireAttributes(arguments.entity, title)
        var a = old
        for (stat, value) in arguments.base ?? [:] {
            switch value {
            case .null: a.base[stat] = nil
            case .int(let n): a.base[stat] = Float(n)
            case .double(let d) where d.isFinite: a.base[stat] = Float(d)
            default: throw CommandError.failed("\(title): base '\(stat)' must be a number or null")
            }
        }
        if let table = arguments.table { a.table = table }
        if let inCombat = arguments.inCombat { a.inCombat = inCombat }
        for (name, current) in arguments.pools ?? [:] {
            guard let i = a.pools.firstIndex(where: { $0.name == name }) else {
                throw CommandError.failed("\(title): no pool '\(name)' (pools: \(a.pools.map(\.name).joined(separator: ", ")))")
            }
            a.pools[i].current = Swift.min(Swift.max(current, 0), a.pools[i].max)
        }
        try session.storeAttributes(a, on: entity, label: title)
        return try session.attributesResult(arguments.entity)
    }
}

public enum AttributesAddModifierCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The modifiers: {stat, kind add|percent|multiply|override, value, source, priority, label}.
        public var modifiers: [StatModifier]
        /// Removes the source's existing modifiers first (re-equipping an item, refreshing an aura).
        public var replaceSource: Bool?
        public init(entity: EntityID, modifiers: [StatModifier], replaceSource: Bool? = nil) {
            self.entity = entity
            self.modifiers = modifiers
            self.replaceSource = replaceSource
        }
    }

    public static let id: CommandID = "attributes.addModifier"
    public static let title = "Add Stat Modifiers"
    public static let doc = "Adds stat modifiers to an entity (equipping an item or applying an aura is adding its source's modifiers): each {stat, kind (add, percent, multiply, override; default add), value, source (\"item:sword\", \"aura:blessing\"), priority (overrides only), label (tooltip text)}. With `replaceSource`, the given sources' old modifiers are removed first. Returns the recomputed attributes with breakdowns of the changed stats. " + EditorAttributeCommands.rulesDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AttributesResult {
        let (entity, old) = try session.requireAttributes(arguments.entity, title)
        guard !arguments.modifiers.isEmpty else { throw CommandError.failed("\(title): give at least one modifier") }
        for m in arguments.modifiers where m.stat.isEmpty || !m.value.isFinite {
            throw CommandError.failed("\(title): every modifier needs a stat and a finite value")
        }
        var a = old
        if arguments.replaceSource == true {
            for source in Set(arguments.modifiers.map(\.source)) { a.removeModifiers(source: source) }
        }
        a.modifiers += arguments.modifiers
        try session.storeAttributes(a, on: entity, label: title)
        var seen: Set<String> = []
        return try session.attributesResult(arguments.entity, stats: arguments.modifiers.map(\.stat).filter { seen.insert($0).inserted })
    }
}

public enum AttributesRemoveModifiersCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// Removes every modifier from this source (unequip, aura ends).
        public var source: String?
        /// Or (also) only those on this stat.
        public var stat: String?
        public init(entity: EntityID, source: String? = nil, stat: String? = nil) {
            self.entity = entity
            self.source = source
            self.stat = stat
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var removed: Int
        public var attributes: AttributesResult
    }

    public static let id: CommandID = "attributes.removeModifiers"
    public static let title = "Remove Stat Modifiers"
    public static let doc = "Removes an entity's stat modifiers from `source` (unequipping an item, an aura ending), or on `stat`, or those matching both. Returns how many were removed and the recomputed attributes."
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (entity, old) = try session.requireAttributes(arguments.entity, title)
        guard arguments.source != nil || arguments.stat != nil else { throw CommandError.failed("\(title): give `source` and/or `stat`") }
        var a = old
        a.modifiers.removeAll { m in
            (arguments.source.map { m.source == $0 } ?? true) && (arguments.stat.map { m.stat == $0 } ?? true)
        }
        let removed = old.modifiers.count - a.modifiers.count
        if removed > 0 { try session.storeAttributes(a, on: entity, label: title) }
        return Result(removed: removed, attributes: try session.attributesResult(arguments.entity))
    }
}

/// What attributes.spend and attributes.gain return.
public struct PoolChangeResult: Codable, Equatable, Sendable {
    /// spend: whether there was enough (nothing changes when not). gain: whether anything was added.
    public var ok: Bool
    /// How much changed.
    public var amount: Float
    public var pool: ResourcePool
}

public enum AttributesSpendCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var pool: String
        public var amount: Float
        public init(entity: EntityID, pool: String, amount: Float) {
            self.entity = entity
            self.pool = pool
            self.amount = amount
        }
    }

    public static let id: CommandID = "attributes.spend"
    public static let title = "Spend Resource"
    public static let doc = "Spends `amount` of an entity's resource `pool` (mana, rage, energy, runes…). When there isn't enough, nothing changes and `ok` is false (what an ability's cost check does). Spending restarts regen rules that have a `delay`."
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PoolChangeResult {
        let (entity, old) = try session.requireAttributes(arguments.entity, title)
        guard let pool = old.pool(arguments.pool) else {
            throw CommandError.failed("\(title): no pool '\(arguments.pool)' (pools: \(old.pools.map(\.name).joined(separator: ", ")))")
        }
        var a = old
        guard a.spend(arguments.amount, from: arguments.pool) else { return PoolChangeResult(ok: false, amount: 0, pool: pool) }
        try session.storeAttributes(a, on: entity, label: title)
        let now = session.world.get(Attributes.self, for: entity)?.pool(arguments.pool) ?? pool
        return PoolChangeResult(ok: true, amount: arguments.amount, pool: now)
    }
}

public enum AttributesGainCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var pool: String
        public var amount: Float
        public init(entity: EntityID, pool: String, amount: Float) {
            self.entity = entity
            self.pool = pool
            self.amount = amount
        }
    }

    public static let id: CommandID = "attributes.gain"
    public static let title = "Gain Resource"
    public static let doc = "Adds up to `amount` to an entity's resource `pool` (not past its max). Returns what was added."
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PoolChangeResult {
        let (entity, old) = try session.requireAttributes(arguments.entity, title)
        guard old.pool(arguments.pool) != nil else {
            throw CommandError.failed("\(title): no pool '\(arguments.pool)' (pools: \(old.pools.map(\.name).joined(separator: ", ")))")
        }
        var a = old
        let added = a.gain(arguments.amount, to: arguments.pool)
        if added > 0 { try session.storeAttributes(a, on: entity, label: title) }
        let now = session.world.get(Attributes.self, for: entity)?.pool(arguments.pool) ?? a.pool(arguments.pool)!
        return PoolChangeResult(ok: added > 0, amount: added, pool: now)
    }
}

public enum AttributesNewTableCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "Stats" (the file gets ".table").
        public var name: String?
        public init(folder: String? = nil, name: String? = nil) {
            self.folder = folder
            self.name = name
        }
    }

    public static let id: CommandID = "attributes.newTable"
    public static let title = "New Stat Table"
    public static let doc = "Writes a starter stat table (a .table with columns base, min, max, category, display, formula, visibility; one row per stat: level, strength, agility, intellect, stamina, and derived maxHealth, armor, attackPower, critChance, maxMana, manaRegen, fireDamageTaken) and imports it. Edit it with table.edit like any data table; point an entity's Attributes.table at it. Formulas: + - * / % ^, comparisons and && || ! (1 or 0), min max clamp floor ceil round abs sqrt pow lerp if, `base` for the stat's own base, [names with spaces]. Warnings report formulas that don't parse, unknown stats and cycles."
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> TableResult {
        let table = DataTable.starterStatTable
        let id = try session.commands.require(session.createTableAsset(in: arguments.folder ?? "", name: arguments.name ?? "Stats", table: table), title)
        return TableResult(id, table, in: session)
    }
}
