import EditorCore
import Engine
import Foundation

/// The ability tools (ACRO_NEEDS 8): `.ability` files (`ability.new`, `.get`, `.set`, `.edit`,
/// `.open`, `.preview`, `.examples`), `.aura` files (`aura.new`, `.get`, `.set`, `.edit`,
/// `.open`), and in play mode `ability.cast`, `ability.state` and `ability.log`.
@MainActor
public enum EditorAbilityCommands {
    public static let all: [any EditorCommand.Type] = [
        AbilityNewCommand.self, AbilityGetCommand.self, AbilitySetCommand.self, AbilityEditCommand.self, AbilityOpenCommand.self,
        AbilityPreviewCommand.self, AbilityExamplesCommand.self,
        AuraNewCommand.self, AuraGetCommand.self, AuraSetCommand.self, AuraEditCommand.self, AuraOpenCommand.self,
        AbilityCastCommand.self, AbilityStateCommand.self, AbilityLogCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        An .ability file (every key optional): name, description, icon, school (damage school: frost, fire, physical…; \
        silence blocks non-physical), cost [{pool (any resource pool: mana, rage, energy, comboPoints…), amount, \
        percentOfMax}], cooldown (s; with charges > 1 the recharge per charge), charges, gcdCategory ("global"; "none" = off \
        the GCD), gcd (s; default the Caster's globalCooldown 1.5), castTime (s, 0 = instant), channel (s) + ticks, range, \
        minRange, targeting {type self|unit|friendlyUnit|ground|cone|line, radius (ground area / splash), angle (cone \
        degrees), width (line), maxTargets, affects enemies|allies|all}, requirements [{pool|stat + min/max, behindTarget, \
        aura (+ on caster|target, missing), stance, form, flag, targetHealthBelow (%), combat in|out, message}], interruptible, pushback \
        (s per hit, max 2), castWhileMoving, projectile {speed m/s, prefab}, effects [{type damage|heal|applyAura|resource|\
        knockback|teleport|interrupt|dispel|taunt|summon|triggerAbility|threat, amount, formula (over the caster's stats and pools, \
        with amount, rank, stacks: "amount + spellPower * 0.8"), school, on target|caster, chance (%), aura (an id in \
        `auras` or a .aura path), stacks, pool, distance, to aim|forward|behindTarget|target (teleport), lockout \
        (interrupt s), dispelType + count, duration (taunt/summon), percent (threat: -100 drops it), prefab + pet {mode assist|passive|stay, followDistance, \
        attackRange, speed, attackAbility, attackDamage, attackInterval, attackSchool} (summon), ability + rank \
        (trigger)}], auras [{id, name, description, icon, duration (0 = until removed), period + tick [damage/heal/resource \
        effects, × stacks], harmful, dispelType (magic, curse, poison, disease…), maxStacks, refresh \
        duration|pandemic|add|none, stacking perCaster|shared, modifiers [{stat, kind add|percent|multiply|override, value, \
        perStack}] (applied to the unit's Attributes with the aura as source), crowdControl stun|root|silence|fear|slow \
        (diminishing returns on players: 100/50/25%/immune within 18 s), breakOnDamage, school}], ranks [{level, cost, \
        castTime, cooldown, range, amounts (per effect)}], lineOfSight (default true: the target must be in sight), threat \
        (multiplies the threat its damage and healing cause). Units cast with a Caster component (spellbook, globalCooldown, \
        stance/form/flags, player); game code calls world.cast(path, by:target:aim:). Problems come back as `warnings`.
        """
}

// MARK: Session helpers

extension EditorSession {
    /// Writes an ability to "`name`.ability" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createAbilityAsset(in folder: String, name: String = "New Ability", ability: AbilityDefinition) -> AssetID? {
        createAbilityFile(in: folder, name: name, ext: "ability", title: "New Ability") { try $0.createAbility(ability, at: $1) }
    }

    @discardableResult
    public func createAuraAsset(in folder: String, name: String = "New Aura", aura: AuraDefinition) -> AssetID? {
        createAbilityFile(in: folder, name: name, ext: "aura", title: "New Aura") { try $0.createAura(aura, at: $1) }
    }

    private func createAbilityFile(in folder: String, name: String, ext: String, title: String,
                                   _ create: (AssetDatabase, String) throws -> AssetID) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], title) else {
            log.error("\(title): no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + "." + ext))
        do {
            let id = try create(assets, path)
            log.info("Created \(path)")
            return id
        } catch {
            log.error("\(title) failed: \(error)")
            return nil
        }
    }

    public func isAbilityFile(_ id: AssetID) -> Bool { assets?.isAbility(id) ?? false }
    public func isAuraFile(_ id: AssetID) -> Bool { assets?.isAura(id) ?? false }

    /// Replaces an `.ability` or `.aura` file's contents as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyAbilityFile(_ data: Data, to id: AssetID, label: String) -> [String]? {
        guard let assets, let path = assets.path(of: id), let old = try? Data(contentsOf: assets.project.url(forAssetPath: path)) else {
            log.error("\(label): \(id) isn't a readable file")
            return nil
        }
        guard old != data else { return [] }
        let command = AbilityFileEditCommand(asset: id, old: old, new: data, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    @discardableResult
    public func applyAbility(_ ability: AbilityDefinition, to id: AssetID, label: String = "Edit Ability") -> [String]? {
        guard let data = try? ability.fileData() else { return nil }
        return applyAbilityFile(data, to: id, label: label)
    }

    @discardableResult
    public func applyAura(_ aura: AuraDefinition, to id: AssetID, label: String = "Edit Aura") -> [String]? {
        guard let data = try? aura.fileData() else { return nil }
        return applyAbilityFile(data, to: id, label: label)
    }

    func resolveAbility(_ target: some AbilityTarget, _ title: String) throws -> (AssetID, AbilityDefinition) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isAbilityFile(id), let ability = assets?.abilityContents(of: id) else {
            let error = assets?.record(id)?.importError.map { " (\($0))" } ?? ""
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .ability file\(error)")
        }
        return (id, ability)
    }

    func resolveAura(_ target: some AbilityTarget, _ title: String) throws -> (AssetID, AuraDefinition) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isAuraFile(id), let aura = assets?.auraContents(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .aura file")
        }
        return (id, aura)
    }

    /// Problems with `ability` as the project sees it.
    func abilityWarnings(_ ability: AbilityDefinition, path: String) -> [String] {
        assets?.abilityProblems(ability, path: path) ?? ability.problems(path: path)
    }

    /// Makes the live world read abilities from the project (play mode's gameplay systems do it too).
    func prepareAbilities() {
        if world.abilities.abilityLoader == nil { world.useAbilities(from: { [weak self] in self?.assets }) }
    }
}

/// Makes ability and aura file edits undoable: performing writes `new`, reverting writes `old` back.
public struct AbilityFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: Data
    public let new: Data
    let warnings = EditorBuilderSupport.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: Data, new: Data, in database: AssetDatabase, label: String) {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ data: Data) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeAbilityFile(data, to: asset)
    }
}

/// Arguments naming an `.ability` or `.aura` file.
public protocol AbilityTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the ability editing tools return.
public struct AbilityResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var name: String
    /// "1.5 s cast · 20 mana · 30 m · unit · global GCD"
    public var summary: String
    /// One line per effect, in order ("1: damage 30 frost").
    public var effects: [String]
    /// One line per aura in the file.
    public var auras: [String]
    public var requirements: [String]
    public var ranks: Int
    public var warnings: [String]
}

extension AbilityDefinition {
    /// "1.5 s cast · 20 mana · 30 m · unit · global GCD · 8 s cooldown"
    public var summaryLine: String {
        var parts: [String] = []
        if channel > 0 {
            parts.append("\(AbilityFormat.number(channel)) s channel (\(ticks) ticks)")
        } else {
            parts.append(castTime > 0 ? "\(AbilityFormat.number(castTime)) s cast" : "instant")
        }
        for c in cost where c.amount > 0 { parts.append("\(AbilityFormat.number(c.amount))\(c.percentOfMax ? "%" : "") \(c.pool)") }
        if range > 0 { parts.append("\(AbilityFormat.number(range)) m") }
        parts.append(targeting.type.rawValue + (targeting.radius > 0 ? " r\(AbilityFormat.number(targeting.radius))" : ""))
        parts.append(usesGCD ? "\(gcdCategory) GCD" : "off GCD")
        if cooldown > 0 { parts.append("\(AbilityFormat.number(cooldown)) s cooldown" + (charges > 1 ? " × \(charges) charges" : "")) }
        if let projectile, projectile.speed > 0 { parts.append("projectile \(AbilityFormat.number(projectile.speed)) m/s") }
        return parts.joined(separator: " · ")
    }
}

extension AuraDefinition {
    public var summaryLine: String {
        var parts = ["\(id.isEmpty ? displayName : id): \(harmful ? "debuff" : "buff")",
                     duration > 0 ? "\(AbilityFormat.number(duration)) s" : "until removed"]
        if period > 0 { parts.append("every \(AbilityFormat.number(period)) s: " + tick.map(\.summary).joined(separator: ", ")) }
        if maxStacks > 1 { parts.append("up to \(maxStacks) stacks") }
        if let crowdControl { parts.append(crowdControl.rawValue) }
        for m in modifiers { parts.append("\(m.stat) \(m.kind == .percent ? "\(AbilityFormat.number(m.value))%" : "\(m.kind.rawValue) \(AbilityFormat.number(m.value))")") }
        if !dispelType.isEmpty { parts.append("dispel: \(dispelType)") }
        return parts.joined(separator: " · ")
    }
}

extension AbilityResult {
    @MainActor init(_ id: AssetID, _ ability: AbilityDefinition, in session: EditorSession) {
        let record = session.assets?.record(id)
        let path = record?.path ?? ""
        self.init(asset: id, path: path, name: ability.name, summary: ability.summaryLine,
                  effects: ability.effects.enumerated().map { "\($0.offset): \($0.element.summary)" },
                  auras: ability.auras.map(\.summaryLine), requirements: ability.requirements.map(\.summary), ranks: ability.maxRank,
                  warnings: session.abilityWarnings(ability, path: path) + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

// MARK: .ability tools

public enum AbilityNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default: the ability's name, else "New Ability" (the file gets ".ability").
        public var name: String?
        /// The contents. Omitted: the example `example`, else Frost Bolt.
        public var ability: AbilityDefinition?
        /// An example's name (ability.examples).
        public var example: String?
        public init(folder: String? = nil, name: String? = nil, ability: AbilityDefinition? = nil, example: String? = nil) {
            self.folder = folder
            self.name = name
            self.ability = ability
            self.example = example
        }
    }

    public static let id: CommandID = "ability.new"
    public static let title = "New Ability"
    public static let doc = "Writes an .ability file in `folder` (default: the Assets root) and imports it: `ability` as given, else the example `example` (ability.examples), else Frost Bolt. Returns a summary, effects, auras and warnings. Change it with ability.edit, try it with ability.preview. " + EditorAbilityCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AbilityResult {
        var ability = arguments.ability
        if ability == nil {
            let name = arguments.example ?? "Frost Bolt"
            guard let example = AbilityExamples.named(name) else {
                throw CommandError.failed("\(title): no example '\(name)' (\(AbilityExamples.all.map(\.name).joined(separator: ", ")))")
            }
            ability = example.ability
        }
        let name = arguments.name ?? (ability!.name.isEmpty ? "New Ability" : ability!.name.replacingOccurrences(of: " ", with: ""))
        let id = try session.commands.require(session.createAbilityAsset(in: arguments.folder ?? "", name: name, ability: ability!), title)
        return AbilityResult(id, ability!, in: session)
    }
}

public enum AbilityGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        /// The .ability file.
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
        public var ability: AbilityDefinition
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "ability.get"
    public static let title = "Get Ability"
    public static let doc = "Reads an .ability file as stored (defaults left out), a one-line summary and its warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, ability) = try session.resolveAbility(arguments, title)
        let summary = AbilityResult(id, ability, in: session)
        return Result(asset: id, path: summary.path, ability: ability, summary: summary.summary, warnings: summary.warnings)
    }
}

public enum AbilitySetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults, not the file's old values.
        public var ability: AbilityDefinition
        public init(asset: AssetReference? = nil, path: String? = nil, ability: AbilityDefinition) {
            self.asset = asset
            self.path = path
            self.ability = ability
        }
    }

    public static let id: CommandID = "ability.set"
    public static let title = "Set Ability"
    public static let doc = "Replaces an .ability file's whole contents and reimports it (running games pick it up). Undoable. For a few changes, ability.edit is shorter."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AbilityResult {
        let (id, _) = try session.resolveAbility(arguments, title)
        _ = try session.commands.require(session.applyAbility(arguments.ability, to: id, label: title), title)
        return AbilityResult(id, arguments.ability, in: session)
    }
}

public enum AbilityEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Top-level fields to change, e.g. {"castTime": 2, "cost": [{"pool": "mana", "amount": 30}], "targeting": {"type": "ground", "radius": 5}}.
        public var fields: JSONValue?
        /// Effect indices to remove.
        public var removeEffects: [Int]?
        /// Effect index → fields to change, e.g. {"0": {"amount": 40}}.
        public var updateEffects: [String: JSONValue]?
        /// Effects to append.
        public var addEffects: [AbilityEffect]?
        /// Aura ids to remove from the file.
        public var removeAuras: [String]?
        /// Aura id → fields to change, e.g. {"chilled": {"duration": 6}}.
        public var updateAuras: [String: JSONValue]?
        /// Auras to add (or replace by id).
        public var addAuras: [AuraDefinition]?
        public var removeRequirements: [Int]?
        public var addRequirements: [AbilityRequirement]?
        /// Replaces the ranks.
        public var ranks: [AbilityRank]?
        public init(asset: AssetReference? = nil, path: String? = nil, fields: JSONValue? = nil, removeEffects: [Int]? = nil,
                    updateEffects: [String: JSONValue]? = nil, addEffects: [AbilityEffect]? = nil, removeAuras: [String]? = nil,
                    updateAuras: [String: JSONValue]? = nil, addAuras: [AuraDefinition]? = nil, removeRequirements: [Int]? = nil,
                    addRequirements: [AbilityRequirement]? = nil, ranks: [AbilityRank]? = nil) {
            self.asset = asset
            self.path = path
            self.fields = fields
            self.removeEffects = removeEffects
            self.updateEffects = updateEffects
            self.addEffects = addEffects
            self.removeAuras = removeAuras
            self.updateAuras = updateAuras
            self.addAuras = addAuras
            self.removeRequirements = removeRequirements
            self.addRequirements = addRequirements
            self.ranks = ranks
        }
    }

    public static let id: CommandID = "ability.edit"
    public static let title = "Edit Ability"
    public static let doc = "Changes part of an .ability file in one undoable step, in this order: fields (top-level keys merged), removeEffects, updateEffects, addEffects, removeAuras, updateAuras, addAuras, removeRequirements, addRequirements, ranks. Returns the summary, effects, auras and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AbilityResult {
        let (id, original) = try session.resolveAbility(arguments, title)
        let ability = try edited(original, arguments)
        _ = try session.commands.require(session.applyAbility(ability, to: id, label: title), title)
        return AbilityResult(id, ability, in: session)
    }

    /// The edit applied to `original` (pure, for tests and the tab).
    static func edited(_ original: AbilityDefinition, _ a: Arguments) throws -> AbilityDefinition {
        var ability = original
        if let fields = a.fields { ability = try EditorBuilderSupport.merged(ability, fields, "fields") }
        for index in Set(a.removeEffects ?? []).sorted(by: >) {
            guard ability.effects.indices.contains(index) else { throw CommandError.failed("\(title): no effect \(index) (\(ability.effects.count) effects)") }
            ability.effects.remove(at: index)
        }
        for (key, changes) in (a.updateEffects ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let index = Int(key), ability.effects.indices.contains(index) else { throw CommandError.failed("\(title): no effect \(key)") }
            ability.effects[index] = try EditorBuilderSupport.merged(ability.effects[index], changes, "effect \(key)")
        }
        ability.effects += a.addEffects ?? []
        for id in a.removeAuras ?? [] {
            guard ability.auras.contains(where: { $0.id == id }) else { throw CommandError.failed("\(title): no aura '\(id)'") }
            ability.auras.removeAll { $0.id == id }
        }
        for (id, changes) in (a.updateAuras ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let index = ability.auras.firstIndex(where: { $0.id == id }) else { throw CommandError.failed("\(title): no aura '\(id)'") }
            ability.auras[index] = try EditorBuilderSupport.merged(ability.auras[index], changes, "aura \(id)")
        }
        for aura in a.addAuras ?? [] {
            if let index = ability.auras.firstIndex(where: { $0.id == aura.id }) { ability.auras[index] = aura } else { ability.auras.append(aura) }
        }
        for index in Set(a.removeRequirements ?? []).sorted(by: >) {
            guard ability.requirements.indices.contains(index) else { throw CommandError.failed("\(title): no requirement \(index)") }
            ability.requirements.remove(at: index)
        }
        ability.requirements += a.addRequirements ?? []
        if let ranks = a.ranks { ability.ranks = ranks }
        return ability
    }
}

public enum AbilityOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "ability.open"
    public static let title = "Open in Ability Builder"
    public static let doc = "Opens an .ability file in the editor's Ability tab (a form for its settings, effects, auras, requirements and costs, plus a simulated preview of the combat log) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"abilityBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveAbility(arguments, title)
        session.openAbility = id
        session.onOpenAbility?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum AbilityExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One example by name (all when omitted).
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var examples: [AbilityExamples.Example]
    }

    public static let id: CommandID = "ability.examples"
    public static let title = "Ability Examples"
    public static let doc = "Returns warning-free .ability files to copy or adapt: Frost Bolt (cast, projectile, damage, slow aura, ranks), Corruption (DoT, pandemic), Arcane Missiles (channel), Blizzard (ground channel), Cone of Cold (cone), Counterspell (interrupt, off GCD), Hammer of Justice (stun with diminishing returns), Renew (HoT on a friend), Cleanse (dispel), Eviscerate (combo points requirement, formula), Shadowstep (teleport behind, charges), Summon Water Elemental (pet), Taunt. Pass `name` for one; ability.new {example} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let name = arguments.name else { return Result(examples: AbilityExamples.all) }
        guard let found = AbilityExamples.named(name) else {
            throw CommandError.failed("\(title): no example '\(name)' (\(AbilityExamples.all.map(\.name).joined(separator: ", ")))")
        }
        return Result(examples: [found])
    }
}

// MARK: Preview

public enum AbilityPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        public var rank: Int?
        /// Meters from the caster to the target (default: 10, or the range when shorter).
        public var distance: Float?
        /// The caster's stats (spellPower, level…); pools named by costs and requirements start full.
        public var casterStats: [String: Float]?
        /// The target's health (default 1000).
        public var targetHealth: Float?
        /// How many times to cast it, back to back as soon as it can be cast again (default 1, at most 20).
        public var casts: Int?
        /// Seconds to simulate (default: until every effect and aura is over, at most 120).
        public var seconds: Float?
        public init(asset: AssetReference? = nil, path: String? = nil, rank: Int? = nil, distance: Float? = nil, casterStats: [String: Float]? = nil,
                    targetHealth: Float? = nil, casts: Int? = nil, seconds: Float? = nil) {
            self.asset = asset
            self.path = path
            self.rank = rank
            self.distance = distance
            self.casterStats = casterStats
            self.targetHealth = targetHealth
            self.casts = casts
            self.seconds = seconds
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// "0.00 s  Caster begins casting Frost Bolt (1.5 s)." per combat log line.
        public var timeline: [String]
        public var summary: String
        public var casts: Int
        /// Seconds from the first press to the first damage or heal (cast + travel).
        public var firstEffectAt: Float?
        public var totalDamage: Float
        public var totalHealing: Float
        public var damagePerSecond: Float
        public var aurasApplied: [String]
        /// Pool → amount spent.
        public var spent: [String: Float]
        /// Casts that couldn't start, with why.
        public var failures: [String]
        public var warnings: [String]
    }

    public static let id: CommandID = "ability.preview"
    public static let title = "Preview Ability"
    public static let doc = "Simulates an .ability without the game: a caster (Attributes with `casterStats`, pools for its costs) casts it `casts` times at a target dummy `distance` m ahead (a friend for friendly abilities, the aimed point for ground ones) at 60 steps per second. Returns the combat log as a timeline, total damage and healing, DPS, auras applied, resources spent, casts that failed, and warnings. Read-only."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, ability) = try session.resolveAbility(arguments, title)
        let path = session.assets?.path(of: id) ?? "ability"
        return simulate(ability, key: path, arguments: arguments, assets: { [weak session] in session?.assets },
                        warnings: session.abilityWarnings(ability, path: path))
    }

    /// The simulation (for tests and the tab).
    @MainActor static func simulate(_ ability: AbilityDefinition, key: String, arguments: Arguments, assets: @escaping () -> AssetDatabase?,
                                    warnings: [String] = []) -> Result {
        let world = World()
        GameplayComponents.register()
        world.useAbilities(from: assets)
        world.abilities.register(ability, as: key)
        let rank = arguments.rank ?? 1
        let ranked = ability.atRank(rank)
        let friendly = ranked.targeting.type == .friendlyUnit
        let distance = arguments.distance ?? (ranked.range > 0 ? min(10, ranked.range) : 10)
        var pools: [String: ResourcePool] = [:]
        for cost in ranked.cost { pools[cost.pool] = ResourcePool(name: cost.pool, max: 1000) }
        for r in ranked.requirements where !r.pool.isEmpty { pools[r.pool] = ResourcePool(name: r.pool, current: max(r.min ?? 5, 5), max: max(r.min ?? 5, 5)) }
        var stats = (arguments.casterStats ?? [:]).map { StatDefinition(name: $0.key, base: $0.value) }
        if !stats.contains(where: { $0.name == "level" }) { stats.append(StatDefinition(name: "level", base: Float(max(ranked.ranks.last?.level ?? 0, ability.level(forRank: rank))))) }
        let caster = world.spawn(Transform(), Name("Caster"), Health(max: 1000, team: "casters"), Caster(),
                                 Attributes(stats: stats, pools: pools.values.sorted { $0.name < $1.name }))
        let target = world.spawn(Transform(position: Vec3(0, 0, distance)), Name(friendly ? "Friend" : "Target"),
                                 Health(max: arguments.targetHealth ?? 1000, current: friendly ? (arguments.targetHealth ?? 1000) / 2 : nil,
                                        team: friendly ? "casters" : "dummies"),
                                 Caster(), Attributes(stats: [StatDefinition(name: "moveSpeed", base: 7)]))
        world.ensureID(of: caster)
        world.refreshAttributes(caster, force: true)
        world.refreshAttributes(target, force: true)
        let aim: Vec3? = [.ground, .cone, .line].contains(ranked.targeting.type) ? Vec3(0, 0, distance) : nil
        let unitTarget: Entity? = [.unit, .friendlyUnit].contains(ranked.targeting.type) ? target : nil
        let maxCasts = min(max(arguments.casts ?? 1, 1), 20)
        var casts = 0, failures: [String] = []
        var t: Float = 0
        let dt: Float = 1.0 / 60
        let longestAura = (ranked.auras.map(\.duration).max() ?? 0)
        let travel = ranked.projectile.map { $0.speed > 0 ? distance / $0.speed : 0 } ?? 0
        let perCast = max(ranked.castTime, ranked.channel) + travel
        let limit = min(arguments.seconds ?? (perCast * Float(maxCasts) + max(ranked.cooldown, ranked.gcd ?? 1.5) * Float(maxCasts - 1) + longestAura + 1), 120)
        var lastFailure: CastFailure?
        while t <= limit {
            if casts < maxCasts, world.castState(of: caster) == nil {
                let result = world.cast(key, by: caster, target: unitTarget, aim: aim, rank: rank)
                if result.succeeded {
                    casts += 1
                    lastFailure = nil
                } else if let failure = result.failure, ![.onCooldown, .onGlobalCooldown, .noCharges, .alreadyCasting].contains(failure) {
                    if lastFailure != failure { failures.append(String(format: "%.2f s: ", t) + result.message) }
                    lastFailure = failure
                    if failures.count > 10 { break }
                }
            }
            world.updateAbilities(dt: dt)
            world.updateAttributes(dt: dt)
            t += dt
        }
        let log = world.abilities.log
        let timeline = log.filter { $0.kind != .cooldown }.map { String(format: "%6.2f s  ", $0.time) + world.combatLogText($0) }
        let damage = log.filter { $0.kind == .damage || $0.kind == .periodicDamage }.reduce(0) { $0 + $1.amount }
        let healing = log.filter { $0.kind == .heal || $0.kind == .periodicHeal }.reduce(0) { $0 + $1.amount }
        let first = log.first { [.damage, .periodicDamage, .heal, .periodicHeal].contains($0.kind) }.map { Float($0.time) }
        let lastEffect = log.last { [.damage, .periodicDamage, .heal, .periodicHeal].contains($0.kind) }.map { Float($0.time) } ?? 0
        var spent: [String: Float] = [:]
        if let a = world.get(Attributes.self, for: caster) {
            for (name, pool) in pools { spent[name] = pool.current - (a.pool(name)?.current ?? pool.current) }
        }
        let auras = Array(Set(log.filter { $0.kind == .auraApplied }.map(\.auraName))).sorted()
        let dps = lastEffect > 0 ? damage / lastEffect : 0
        let summary = "\(casts) cast\(casts == 1 ? "" : "s"): \(AbilityFormat.number(damage.rounded())) damage, \(AbilityFormat.number(healing.rounded())) healing"
            + (first.map { String(format: ", first effect at %.2f s", $0) } ?? "") + (dps > 0 ? String(format: ", %.1f DPS", dps) : "")
        return Result(timeline: timeline, summary: summary, casts: casts, firstEffectAt: first, totalDamage: damage, totalHealing: healing,
                      damagePerSecond: dps, aurasApplied: auras, spent: spent, failures: failures, warnings: warnings)
    }
}

// MARK: .aura tools

public enum AuraNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        public var name: String?
        /// The contents (default: a 10 s magic debuff slowing moveSpeed by 30%).
        public var aura: AuraDefinition?
        public init(folder: String? = nil, name: String? = nil, aura: AuraDefinition? = nil) {
            self.folder = folder
            self.name = name
            self.aura = aura
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var asset: AssetID
        public var path: String
        public var summary: String
        public var warnings: [String]
    }

    static func result(_ id: AssetID, _ aura: AuraDefinition, _ session: EditorSession) -> Result {
        let record = session.assets?.record(id)
        return Result(asset: id, path: record?.path ?? "", summary: aura.summaryLine,
                      warnings: aura.problems() + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }

    public static let id: CommandID = "aura.new"
    public static let title = "New Aura"
    public static let doc = "Writes a .aura file (a buff or debuff that any ability applies by path: applyAura {aura: \"Spells/Chill.aura\"}) and imports it. Keys as an ability's `auras` entries: name, description, icon, duration, period + tick, harmful, dispelType, maxStacks, refresh, stacking, modifiers, crowdControl, breakOnDamage, school."
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let aura = arguments.aura ?? AuraDefinition(name: "Slow", duration: 10, dispelType: "magic",
                                                    modifiers: [AuraModifier(stat: "moveSpeed", kind: .percent, value: -30)], crowdControl: .slow)
        let name = arguments.name ?? (aura.displayName.isEmpty ? "New Aura" : aura.displayName.replacingOccurrences(of: " ", with: ""))
        let id = try session.commands.require(session.createAuraAsset(in: arguments.folder ?? "", name: name, aura: aura), title)
        return result(id, aura, session)
    }
}

public enum AuraGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var asset: AssetID
        public var path: String
        public var aura: AuraDefinition
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "aura.get"
    public static let title = "Get Aura"
    public static let doc = "Reads a .aura file, a one-line summary and its warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, aura) = try session.resolveAura(arguments, title)
        let r = AuraNewCommand.result(id, aura, session)
        return Result(asset: id, path: r.path, aura: aura, summary: r.summary, warnings: r.warnings)
    }
}

public enum AuraSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        public var aura: AuraDefinition
        public init(asset: AssetReference? = nil, path: String? = nil, aura: AuraDefinition) {
            self.asset = asset
            self.path = path
            self.aura = aura
        }
    }

    public static let id: CommandID = "aura.set"
    public static let title = "Set Aura"
    public static let doc = "Replaces a .aura file's contents and reimports it. Undoable."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AuraNewCommand.Result {
        let (id, _) = try session.resolveAura(arguments, title)
        _ = try session.commands.require(session.applyAura(arguments.aura, to: id, label: title), title)
        return AuraNewCommand.result(id, arguments.aura, session)
    }
}

public enum AuraEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Fields to change, e.g. {"duration": 6, "modifiers": [{"stat": "moveSpeed", "kind": "percent", "value": -40}]}.
        public var fields: JSONValue
        public init(asset: AssetReference? = nil, path: String? = nil, fields: JSONValue) {
            self.asset = asset
            self.path = path
            self.fields = fields
        }
    }

    public static let id: CommandID = "aura.edit"
    public static let title = "Edit Aura"
    public static let doc = "Changes some fields of a .aura file in one undoable step."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AuraNewCommand.Result {
        let (id, original) = try session.resolveAura(arguments, title)
        let aura = try EditorBuilderSupport.merged(original, arguments.fields, "fields")
        _ = try session.commands.require(session.applyAura(aura, to: id, label: title), title)
        return AuraNewCommand.result(id, aura, session)
    }
}

public enum AuraOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "aura.open"
    public static let title = "Open Aura"
    public static let doc = "Opens a .aura file in the Ability tab (its form) and brings the tab to the front."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveAura(arguments, title)
        session.openAbility = id
        session.onOpenAbility?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

// MARK: Play mode

public enum AbilityCastCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Who casts (an entity; it needs a Caster to have a spellbook, else any ability works).
        public var caster: EntityID
        /// The ability's path under Assets/ (or asset:<id>).
        public var ability: String
        public var target: EntityID?
        /// The aimed point (ground abilities; the direction of cones and lines).
        public var aim: Vec3?
        public var rank: Int?
        /// Network play: cast as this client (its player is `caster`): a CastRequest the server checks.
        public var client: Int?
        public init(caster: EntityID, ability: String, target: EntityID? = nil, aim: Vec3? = nil, rank: Int? = nil, client: Int? = nil) {
            self.caster = caster
            self.ability = ability
            self.target = target
            self.aim = aim
            self.rank = rank
            self.client = client
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var succeeded: Bool
        /// Why not (a CastFailure: onCooldown, outOfRange, notEnoughResource…).
        public var failure: String?
        public var message: String
        public var castID: Int
        public var castTime: Float
        public var gcd: Float
    }

    public static let id: CommandID = "ability.cast"
    public static let title = "Cast Ability"
    public static let doc = "While playing: `caster` casts `ability` at `target` / `aim` through the same checks as game code (cost, cooldown, GCD, range, requirements, crowd control). Returns whether it started and why not. Step frames (play.step) to let casts finish; read the result with ability.state and ability.log. " + EditorNetPlay.clientToolDoc.replacingOccurrences(of: "`entity`", with: "`caster`")
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Abilities run in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareAbilities()
        let world = session.world
        let caster = try world.require(arguments.caster)
        let target = try arguments.target.map { try world.require($0) }
        if let index = arguments.client {
            let gameplay = try session.netGameplay(client: index, player: arguments.caster, title)
            guard let abilities = gameplay.abilities else { throw CommandError.failed("\(title): client \(index) runs no ability service") }
            let replica = try arguments.target.map { id in
                guard let entity = abilities.world.entity(for: id) else { throw CommandError.failed("\(title): client \(index) doesn't see \(id)") }
                return entity
            }
            var reply: CastReply?
            let previous = abilities.onReply
            abilities.onReply = { answer, ability in
                previous?(answer, ability)
                reply = answer
            }
            defer { abilities.onReply = previous }
            let pending = abilities.pendingRequests
            let local = abilities.cast(arguments.ability, target: replica, aim: arguments.aim, rank: arguments.rank)
            guard abilities.pendingRequests > pending else {
                return Result(succeeded: false, failure: local.failure?.rawValue, message: local.message, castID: 0, castTime: 0, gcd: 0)
            }
            try session.awaitNetAnswer(title) { reply != nil }
            let answer = reply!
            return Result(succeeded: answer.accepted, failure: answer.failure.isEmpty ? nil : answer.failure, message: answer.message,
                          castID: Int(answer.castID), castTime: answer.castTime, gcd: answer.gcd)
        }
        let result = world.cast(arguments.ability, by: caster, target: target, aim: arguments.aim, rank: arguments.rank)
        return Result(succeeded: result.succeeded, failure: result.failure?.rawValue, message: result.message, castID: result.castID,
                      castTime: result.castTime, gcd: result.gcd)
    }
}

public enum AbilityStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }

    public struct AuraState: Codable, Equatable, Sendable {
        public var id: Int
        public var key: String
        public var name: String
        public var caster: EntityID?
        public var remaining: Float
        public var duration: Float
        public var stacks: Int
        public var harmful: Bool
        public var crowdControl: CrowdControl?
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The cast bar: ability, name, progress 0…1, elapsed, duration, channeled, target.
        public var cast: ActiveCast?
        public var castTarget: EntityID?
        /// Ability → seconds until ready.
        public var cooldowns: [String: Float]
        public var charges: [String: Int]
        /// GCD category → seconds left.
        public var globalCooldowns: [String: Float]
        /// School → seconds locked out.
        public var lockouts: [String: Float]
        public var auras: [AuraState]
        public var crowdControl: [CrowdControl]
        /// Category → applications in the window and seconds until it resets.
        public var diminishingReturns: [String: DiminishingReturns]
        public var movementMultiplier: Float
        public var target: EntityID?
        public var pets: [EntityID]
    }

    public static let id: CommandID = "ability.state"
    public static let title = "Ability State"
    public static let doc = "An entity's ability state now: its cast bar (progress), cooldowns, charges, global cooldowns, school lockouts, auras (remaining, stacks, caster, crowd control), diminishing returns, movement multiplier, attack target and pets."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let entity = try world.require(arguments.entity)
        let timers = world.abilities.timers[entity] ?? CasterTimers()
        func id(_ e: Entity?) -> EntityID? { e.flatMap { world.id(of: $0) } }
        var dr: [String: DiminishingReturns] = [:]
        for (category, value) in world.abilities.diminishing[world.damageable(entity) ?? entity] ?? [:] { dr[category.rawValue] = value }
        return Result(cast: timers.cast, castTarget: id(timers.cast?.target), cooldowns: timers.cooldowns, charges: timers.charges,
                      globalCooldowns: timers.gcd, lockouts: timers.lockouts,
                      auras: world.auras(on: entity).map {
                          AuraState(id: $0.id, key: $0.key, name: $0.name, caster: id($0.caster), remaining: $0.remaining, duration: $0.duration,
                                    stacks: $0.stacks, harmful: $0.harmful, crowdControl: $0.crowdControl)
                      },
                      crowdControl: world.crowdControl(on: entity).sorted { $0.rawValue < $1.rawValue }, diminishingReturns: dr,
                      movementMultiplier: world.movementMultiplier(of: entity), target: id(world.abilityTarget(of: entity)),
                      pets: world.pets(of: entity).compactMap { world.id(of: $0) })
    }
}

public enum AbilityLogCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Lines after this sequence number (default: the last `limit`).
        public var after: Int?
        /// Only lines whose source or target is this entity.
        public var entity: EntityID?
        /// The most lines (default 50).
        public var limit: Int?
        public init(after: Int? = nil, entity: EntityID? = nil, limit: Int? = nil) {
            self.after = after
            self.entity = entity
            self.limit = limit
        }
    }

    public struct Line: Codable, Equatable, Sendable {
        public var sequence: Int
        public var time: Double
        public var kind: CombatLogKind
        public var text: String
        public var source: EntityID?
        public var target: EntityID?
        public var ability: String
        public var aura: String
        public var amount: Float
        public var school: String
    }

    public struct Result: Codable, Equatable, Sendable {
        public var lines: [Line]
        /// The newest sequence number (pass it as `after` next time).
        public var last: Int
    }

    public static let id: CommandID = "ability.log"
    public static let title = "Combat Log"
    public static let doc = "The combat log: every cast start and end, effect (damage, heals, resources, knockbacks, teleports, interrupts, dispels, taunts, summons), aura change, cooldown and death, as text and fields. `after` continues from a previous call."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let state = world.abilities
        var entries = Array(arguments.after.map { state.entries(after: $0) } ?? state.log[...])
        if let id = arguments.entity {
            let entity = try world.require(id)
            entries = entries.filter { $0.source == entity || $0.target == entity }
        }
        let limit = max(arguments.limit ?? 50, 1)
        if entries.count > limit { entries = arguments.after == nil ? Array(entries.suffix(limit)) : Array(entries.prefix(limit)) }
        func id(_ e: Entity?) -> EntityID? { e.flatMap { world.isAlive($0) ? world.id(of: $0) : nil } }
        return Result(lines: entries.map {
            Line(sequence: $0.sequence, time: $0.time, kind: $0.kind, text: world.combatLogText($0), source: id($0.source), target: id($0.target),
                 ability: $0.ability, aura: $0.aura, amount: $0.amount, school: $0.school)
        }, last: state.lastSequence)
    }
}
