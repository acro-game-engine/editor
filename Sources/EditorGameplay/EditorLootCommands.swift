import EditorCore
import Engine
import Foundation

// Loot tables and vendors (EngineScene/Gameplay/Loot, ACRO_NEEDS 11): `.loot` and `.vendor` files
// for agents building content, a drop-rate preview, and in play mode group setup, corpse state
// and vendor trades for playtests.
//
// ```
// loot.new {folder: "Loot", example: "Ogre Boss"}
// loot.edit {path: "Loot/Ogre Boss.loot", updateEntries: {"0.1": {"weight": 3}}, addEntries: [{item: "wolfPelt", chance: 50}]}
// loot.preview {path: "Loot/Ogre Boss.loot", rolls: 10000, class: "warrior", quests: ["ogreTusks"]}
// vendor.new {folder: "Vendors", example: "Blacksmith"}
// loot.group {id: "party", members: ["p1", "p2"], mode: "needBeforeGreed", threshold: "rare"}   // while playing
// vendor.trade {vendor: "<npc>", entity: "<player>", op: "buy", index: 0}                         // while playing
// ```

public enum EditorLootCommands {
    public static let all: [any EditorCommand.Type] = [
        LootNewCommand.self, LootGetCommand.self, LootSetCommand.self, LootEditCommand.self, LootPreviewCommand.self, LootExamplesCommand.self,
        LootGroupCommand.self, LootStateCommand.self,
        VendorNewCommand.self, VendorGetCommand.self, VendorSetCommand.self, VendorEditCommand.self, VendorExamplesCommand.self, VendorTradeCommand.self,
    ]

    static let formatDoc = """
        A .loot file (every key optional): name, description, itemTable (a .table, for warnings), rolls (1: times the entries roll), \
        pick (0: each entry rolls its own chance; n: n entries chosen by weight), money (a range: 5, "10-20" or {min, max}; the \
        smallest coin) + moneyChance (%), entries [{item | money | table (another .loot, rolled count times) | entries (a nested \
        group, with its own pick), chance (% , default 100), weight (in a pick group, default 1; an entry with nothing is a weighted \
        "nothing"), count (a range), properties (per-instance data), conditions on the looter: level (a range on the `level` stat), \
        classes ("warrior, paladin" or a list), requires (a stat formula: "strength >= 20"), quest (the looter has the quest: \
        item 12's hook, world.loot.hasQuest), flag (world.loot.hasFlag), perPlayer (each eligible player rolls it for themselves \
        and only they see it; quest entries are per player)}]. A LootDropper component makes a mob roll it on death \
        (shared items and money for the tagger's group, per-player items for each member); world.rollLootTable(path, for:) \
        rolls it for chests and rewards. Problems come back as `warnings`.
        """

    static let vendorDoc = """
        A .vendor file (every key optional): name, greeting, itemTable (for warnings), items [{item, price (money per purchase), \
        cost [{item, count}] (items taken per purchase), currencies ({"honor": 50}: other currencies taken per purchase, \
        Inventory.currencies), count (items per purchase, 1), stock (purchases before it sells out; 0 \
        unlimited), restock (seconds after the first purchase from full until it refills)}], buyback (12: sold items each player can \
        buy back), repairs (false), repairCost (money per durability point, 1), sellRate (× an item's sellPrice, 1), range (6 m). \
        A Vendor component {file, items} makes an entity sell it; servers run NetVendorServer.
        """
}

// MARK: Files

/// Makes `.loot` / `.vendor` edits undoable: performing writes `new`, reverting writes `old` back.
public struct GameplayFileEditCommand: UndoCommand {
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

extension EditorSession {
    public func isLootFile(_ id: AssetID) -> Bool { assets?.isLootTable(id) ?? false }
    public func isVendorFile(_ id: AssetID) -> Bool { assets?.isVendorFile(id) ?? false }

    /// Writes `data` to a new "`name`.`ext`" (or "… 2") in `folder`. Returns its id.
    func createGameplayFile(in folder: String, name: String, ext: String, title: String, _ create: (AssetDatabase, String) throws -> AssetID) throws -> AssetID {
        guard let assets, checkAssetPaths([folder, name], title) else { throw CommandError.failed(noProjectReason) }
        let path = assets.uniquePath(Self.join(folder, name + "." + ext))
        do {
            let id = try create(assets, path)
            log.info("Created \(path)")
            return id
        } catch {
            throw CommandError.failed("\(title) failed: \(error)")
        }
    }

    /// Replaces a file's contents as one undo step. Returns the import's warnings.
    func applyGameplayFile(_ data: Data, to id: AssetID, label: String) throws -> [String] {
        guard let assets, let path = assets.path(of: id), let old = try? Data(contentsOf: assets.project.url(forAssetPath: path)) else {
            throw CommandError.failed("\(label): \(id) isn't a readable file")
        }
        guard old != data else { return [] }
        let command = GameplayFileEditCommand(asset: id, old: old, new: data, in: assets, label: label)
        try commands.check(perform(command), label)
        return command.warnings.value
    }

    func resolveLootTable(_ asset: AssetReference?, _ path: String?, _ title: String) throws -> (AssetID, LootTable) {
        let id = try resolveAsset(asset, path: path, title)
        guard isLootFile(id), let table = assets?.lootTableContents(of: id) else {
            let error = assets?.record(id)?.importError.map { " (\($0))" } ?? ""
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .loot file\(error)")
        }
        return (id, table)
    }

    func resolveVendorFile(_ asset: AssetReference?, _ path: String?, _ title: String) throws -> (AssetID, VendorDefinition) {
        let id = try resolveAsset(asset, path: path, title)
        guard isVendorFile(id), let vendor = assets?.vendorContents(of: id) else {
            let error = assets?.record(id)?.importError.map { " (\($0))" } ?? ""
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .vendor file\(error)")
        }
        return (id, vendor)
    }

    /// Makes the editor's world read loot tables and vendors from the project.
    func prepareLoot() {
        prepareItems()
        if world.loot.tableLoader == nil { world.useLootTables(from: { [weak self] in self?.assets }) }
    }

    func lootResult(_ id: AssetID, _ table: LootTable) -> LootResult {
        let path = assets?.path(of: id) ?? ""
        let warnings = (assets?.lootTableProblems(table, path: path) ?? table.problems(path: path))
            + (assets?.record(id)?.importError.map { ["import failed: \($0)"] } ?? [])
        return LootResult(asset: id, path: path, table: table, summary: table.summaryLine, outline: table.outline, warnings: warnings)
    }

    func vendorResult(_ id: AssetID, _ vendor: VendorDefinition) -> VendorResult {
        let warnings = (assets?.vendorProblems(vendor) ?? vendor.problems()) + (assets?.record(id)?.importError.map { ["import failed: \($0)"] } ?? [])
        return VendorResult(asset: id, path: assets?.path(of: id) ?? "", vendor: vendor, offers: vendor.items.map(\.summary), warnings: warnings)
    }
}

/// What the loot table tools return.
public struct LootResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var table: LootTable
    /// "Ogre Boss: 4 entries, money 150-300, per-player entries"
    public var summary: String
    /// One line per entry, nested ones indented ("1: 25% · one of 3").
    public var outline: [String]
    public var warnings: [String]
}

/// What the vendor file tools return.
public struct VendorResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var vendor: VendorDefinition
    /// One line per offer ("copperSword for 120 (stock 3, restock 600 s)").
    public var offers: [String]
    public var warnings: [String]
}

// MARK: Loot tables

public enum LootNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default: the table's name, else "New Loot" (the file gets ".loot").
        public var name: String?
        /// The contents. Omitted: the example `example`, else Wolf.
        public var table: LootTable?
        /// An example's name (loot.examples).
        public var example: String?
        public init(folder: String? = nil, name: String? = nil, table: LootTable? = nil, example: String? = nil) {
            self.folder = folder
            self.name = name
            self.table = table
            self.example = example
        }
    }

    public static let id: CommandID = "loot.new"
    public static let title = "New Loot Table"
    public static let doc = "Writes a .loot file in `folder` (default: the Assets root) and imports it: `table` as given, else the example `example` (loot.examples), else Wolf. Returns the table, a summary, an outline of its entries and warnings. Change it with loot.edit, check its drop rates with loot.preview, and give a mob a LootDropper {table: path}. " + EditorLootCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LootResult {
        var table = arguments.table
        if table == nil {
            let name = arguments.example ?? "Wolf"
            guard let example = LootExamples.named(name) else {
                throw CommandError.failed("\(title): no example '\(name)' (\(LootExamples.all.map(\.name).joined(separator: ", ")))")
            }
            table = example.table
        }
        let name = arguments.name ?? (table!.name.isEmpty ? "New Loot" : table!.name)
        let id = try session.createGameplayFile(in: arguments.folder ?? "", name: name, ext: "loot", title: title) { try $0.createLootTable(table!, at: $1) }
        return session.lootResult(id, table!)
    }
}

public enum LootGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The .loot file.
        public var asset: AssetReference?
        /// Or its path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "loot.get"
    public static let title = "Get Loot Table"
    public static let doc = "Reads a .loot file as stored (defaults left out), with a summary, an outline of its entries and warnings (impossible chances and counts, entries giving two things, formulas that don't parse, referenced tables missing or the file itself, items missing from its itemTable)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LootResult {
        let (id, table) = try session.resolveLootTable(arguments.asset, arguments.path, title)
        return session.lootResult(id, table)
    }
}

public enum LootSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults.
        public var table: LootTable
        public init(asset: AssetReference? = nil, path: String? = nil, table: LootTable) {
            self.asset = asset
            self.path = path
            self.table = table
        }
    }

    public static let id: CommandID = "loot.set"
    public static let title = "Set Loot Table"
    public static let doc = "Replaces a .loot file's whole contents and reimports it (running games pick it up for the next corpse). Undoable. For a few changes, loot.edit is shorter."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LootResult {
        let (id, _) = try session.resolveLootTable(arguments.asset, arguments.path, title)
        _ = try session.applyGameplayFile(arguments.table.fileData(), to: id, label: title)
        return session.lootResult(id, arguments.table)
    }
}

public enum LootEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        /// Top-level fields to change, e.g. {"rolls": 2, "money": "10-30"}.
        public var fields: JSONValue?
        /// Entry paths to remove: "2" (top level) or "1.0" (the first entry of entry 1's group).
        public var removeEntries: [String]?
        /// Entry path → fields to change, e.g. {"0": {"chance": 40}, "1.2": {"weight": 3}}.
        public var updateEntries: [String: JSONValue]?
        /// Entries to append (to the top level, or to the group at `addTo`).
        public var addEntries: [LootEntry]?
        /// The group entry path `addEntries` go into ("" or omitted: the top level).
        public var addTo: String?
        public init(asset: AssetReference? = nil, path: String? = nil, fields: JSONValue? = nil, removeEntries: [String]? = nil,
                    updateEntries: [String: JSONValue]? = nil, addEntries: [LootEntry]? = nil, addTo: String? = nil) {
            self.asset = asset
            self.path = path
            self.fields = fields
            self.removeEntries = removeEntries
            self.updateEntries = updateEntries
            self.addEntries = addEntries
            self.addTo = addTo
        }
    }

    public static let id: CommandID = "loot.edit"
    public static let title = "Edit Loot Table"
    public static let doc = "Changes part of a .loot file in one undoable step, in this order: fields (top-level keys), updateEntries (by entry path: \"0\", or \"1.2\" inside entry 1's group), removeEntries (paths), addEntries (appended to the top level or to the group at `addTo`). Returns the table, its outline and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LootResult {
        let (id, original) = try session.resolveLootTable(arguments.asset, arguments.path, title)
        let table = try edited(original, arguments)
        _ = try session.applyGameplayFile(table.fileData(), to: id, label: title)
        return session.lootResult(id, table)
    }

    static func indices(_ path: String) throws -> [Int] {
        let parts = path.split(separator: ".").map { Int($0) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil }) else { throw CommandError.failed("\(title): '\(path)' isn't an entry path (\"0\", \"1.2\")") }
        return parts.map { $0! }
    }

    /// Runs `body` on the entry list that holds `path`'s last index (the top level or a group).
    static func withList(_ entries: inout [LootEntry], _ path: [Int], _ label: String, _ body: (inout [LootEntry], Int) throws -> Void) throws {
        guard let first = path.first, entries.indices.contains(first) || path.count == 1 else { throw CommandError.failed("\(title): no entry \(label)") }
        if path.count == 1 { return try body(&entries, first) }
        try withList(&entries[first].entries, Array(path.dropFirst()), label, body)
    }

    /// The edit applied to `original` (pure, for tests).
    static func edited(_ original: LootTable, _ a: Arguments) throws -> LootTable {
        var table = original
        if let fields = a.fields { table = try EditorBuilderSupport.merged(table, fields, "fields") }
        for (key, changes) in (a.updateEntries ?? [:]).sorted(by: { $0.key < $1.key }) {
            try withList(&table.entries, try indices(key), key) { list, i in
                guard list.indices.contains(i) else { throw CommandError.failed("\(title): no entry \(key)") }
                list[i] = try EditorBuilderSupport.merged(list[i], changes, "entry \(key)")
            }
        }
        // Deepest and last first, so earlier paths stay valid.
        let removals = try (a.removeEntries ?? []).map { try indices($0) }.sorted { $0.lexicographicallyPrecedes($1) }.reversed()
        for path in removals {
            let key = path.map(String.init).joined(separator: ".")
            try withList(&table.entries, path, key) { list, i in
                guard list.indices.contains(i) else { throw CommandError.failed("\(title): no entry \(key)") }
                list.remove(at: i)
            }
        }
        if let add = a.addEntries, !add.isEmpty {
            if let to = a.addTo, !to.isEmpty {
                try withList(&table.entries, try indices(to), to) { list, i in
                    guard list.indices.contains(i) else { throw CommandError.failed("\(title): no entry \(to)") }
                    list[i].entries += add
                }
            } else {
                table.entries += add
            }
        }
        return table
    }
}

public enum LootPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        /// A table to preview without a file (instead of asset/path).
        public var table: LootTable?
        /// How many rolls to simulate (1000; at most 1,000,000).
        public var rolls: Int?
        public var seed: UInt64?
        /// The looter conditions are checked against. Nothing given: every condition passes.
        public var level: Float?
        public var `class`: String?
        public var stats: [String: Float]?
        public var quests: [String]?
        public var flags: [String]?
        /// "all" (default), "shared" (what the group shares) or "personal" (one player's own: quest and perPlayer entries).
        public var pass: String?
        public init(asset: AssetReference? = nil, path: String? = nil, table: LootTable? = nil, rolls: Int? = nil, seed: UInt64? = nil,
                    level: Float? = nil, class: String? = nil, stats: [String: Float]? = nil, quests: [String]? = nil, flags: [String]? = nil,
                    pass: String? = nil) {
            self.asset = asset
            self.path = path
            self.table = table
            self.rolls = rolls
            self.seed = seed
            self.level = level
            self.class = `class`
            self.stats = stats
            self.quests = quests
            self.flags = flags
            self.pass = pass
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var preview: LootPreview
        /// "wolfPelt 70.1% (×1-2, avg 1.5)", "money 60.2% (avg 5.0)", "nothing 28.4%".
        public var lines: [String]
        public var warnings: [String]
    }

    public static let id: CommandID = "loot.preview"
    public static let title = "Preview Loot"
    public static let doc = "Simulates `rolls` rolls (1000) of a .loot file (or an inline `table`) and reports how often each item drops (rate 0-1), its count range and average, how often money drops and its average, and how often nothing does. Referenced tables are followed. Give level / class / stats / quests / flags to check conditions as that looter (none: every condition passes), and pass \"shared\" or \"personal\" to see only the group's or one player's part. Deterministic for a `seed`."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareLoot()
        var warnings: [String] = []
        let table: LootTable
        if let inline = arguments.table {
            table = inline
            warnings = session.assets?.lootTableProblems(inline) ?? inline.problems()
        } else {
            let (id, file) = try session.resolveLootTable(arguments.asset, arguments.path, title)
            table = file
            warnings = session.lootResult(id, file).warnings
        }
        let rolls = min(max(arguments.rolls ?? 1000, 1), 1_000_000)
        let given = arguments.level != nil || arguments.class != nil || arguments.stats != nil || arguments.quests != nil || arguments.flags != nil
        let looter = given ? LootLooter(level: arguments.level, characterClass: arguments.class ?? "", stats: arguments.stats ?? [:],
                                        quests: Set(arguments.quests ?? []), flags: Set(arguments.flags ?? [])) : .anyone
        let pass: LootPass
        switch arguments.pass ?? "all" {
        case "all": pass = .all
        case "shared": pass = .shared
        case "personal": pass = .personal
        default: throw CommandError.failed("\(title): pass is all, shared or personal")
        }
        let world = session.world
        let preview = table.simulate(rolls: rolls, seed: arguments.seed ?? 1, for: looter, pass: pass, resolve: { world.loot.table($0) })
        return Result(preview: preview, lines: preview.lines, warnings: warnings)
    }
}

public enum LootExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var examples: [LootExamples.Example]
    }

    public static let id: CommandID = "loot.examples"
    public static let title = "Loot Examples"
    public static let doc = "Returns .loot tables to copy or adapt, written for the starter item table (item.newTable): Wolf (chances, counts, money), Common Drops (one of N by weight with a weighted nothing), Ogre Boss (a pick group, a reference to Common Drops, a per-player quest item, money), Class Loot (class, level, stat and flag conditions). Pass `name` for one; loot.new {example} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let name = arguments.name else { return Result(examples: LootExamples.all) }
        guard let found = LootExamples.named(name) else {
            throw CommandError.failed("\(title): no example '\(name)' (\(LootExamples.all.map(\.name).joined(separator: ", ")))")
        }
        return Result(examples: [found])
    }
}

// MARK: Play mode

/// The loot state the play-mode tools report.
public struct LootStateResult: Codable, Equatable, Sendable {
    public struct Roll: Codable, Equatable, Sendable {
        public var id: UInt32
        public var item: String
        public var quality: String
        public var eligible: [String]
        public var choices: [String: String]
        public var secondsLeft: Double
    }
    public struct Corpse: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var table: String
        public var tagger: String
        public var rolled: Bool
        public var items: [String]
        public var locked: [UInt64]
        public var personal: [String: [String]]
        public var looters: [String]
        public var money: Int
    }
    public var groups: [LootGroup]
    public var rolls: [Roll]
    public var corpse: Corpse?
    /// The last loot events ("rollStarted axe", "rolled tank need 87", "won tank").
    public var events: [String]
}

extension EditorSession {
    func lootStateResult(_ entity: EntityID?) throws -> LootStateResult {
        let world = self.world
        var corpse: LootStateResult.Corpse?
        if let entity {
            let e = try world.require(entity)
            let dropper = world.get(LootDropper.self, for: e)
            let loot = world.get(Loot.self, for: e) ?? Loot()
            corpse = LootStateResult.Corpse(entity: entity, table: dropper?.table ?? "", tagger: dropper?.tagger ?? "", rolled: dropper?.rolled ?? false,
                                            items: loot.items.map { "\($0.item) ×\($0.count) #\($0.id)" }, locked: loot.locked,
                                            personal: loot.personal.mapValues { $0.map { "\($0.item) ×\($0.count)" } }, looters: loot.looters, money: loot.money)
        }
        let state = world.loot
        let rolls = state.rolls.values.sorted { $0.id < $1.id }.map { r in
            LootStateResult.Roll(id: r.id, item: r.item, quality: r.quality.rawValue, eligible: r.eligible, choices: r.choices.mapValues(\.rawValue),
                                 secondsLeft: max(0, r.expires - state.time))
        }
        let events = state.events.suffix(20).map { e in
            [e.kind.rawValue, e.item, e.player, e.choice?.rawValue ?? "", e.value != 0 ? "\(e.value)" : "", e.timedOut ? "(timed out)" : ""]
                .filter { !$0.isEmpty }.joined(separator: " ")
        }
        return LootStateResult(groups: state.groups.values.sorted { $0.id < $1.id }, rolls: rolls, corpse: corpse, events: Array(events))
    }
}

public enum LootGroupCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var id: String
        /// Inventory owners (players' Inventory.owner). Empty: removes the group.
        public var members: [String]?
        /// freeForAll, roundRobin, masterLooter, needBeforeGreed (default).
        public var mode: LootMode?
        /// The lowest quality rolled for / held for the master looter (uncommon).
        public var threshold: ItemQuality?
        public var masterLooter: String?
        /// Seconds a roll waits for choices (sets world.loot.rollTimeout).
        public var rollTimeout: Double?
        public init(id: String, members: [String]? = nil, mode: LootMode? = nil, threshold: ItemQuality? = nil, masterLooter: String? = nil,
                    rollTimeout: Double? = nil) {
            self.id = id
            self.members = members
            self.mode = mode
            self.threshold = threshold
            self.masterLooter = masterLooter
            self.rollTimeout = rollTimeout
        }
    }

    public static let id: CommandID = "loot.group"
    public static let title = "Set Loot Group"
    public static let doc = "While playing: makes a loot group (members are Inventory owners; a member leaves any other group), its mode (freeForAll, roundRobin, masterLooter, needBeforeGreed) and quality threshold, or removes it with empty `members`. Social groups (group.state, ACRO_NEEDS 18) set their members' LootGroup themselves; this sets one by hand (tests, games without the social services). Returns loot.state."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Loot groups live in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LootStateResult {
        let world = session.world
        if let timeout = arguments.rollTimeout { world.loot.rollTimeout = max(1, timeout) }
        let old = world.loot.groups[arguments.id]
        let members = arguments.members ?? old?.members ?? []
        if members.isEmpty {
            world.removeLootGroup(arguments.id)
        } else {
            world.setLootGroup(LootGroup(id: arguments.id, members: members, mode: arguments.mode ?? old?.mode ?? .needBeforeGreed,
                                         threshold: arguments.threshold ?? old?.threshold ?? .uncommon,
                                         masterLooter: arguments.masterLooter ?? old?.masterLooter ?? ""))
        }
        return try session.lootStateResult(nil)
    }
}

public enum LootStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// A corpse (or any entity with LootDropper / Loot) to report.
        public var entity: EntityID?
        /// A roll choice to make first: {roll, choice (need/greed/pass), by: a player entity}.
        public var roll: UInt32?
        public var choice: LootChoice?
        public var by: EntityID?
        public init(entity: EntityID? = nil, roll: UInt32? = nil, choice: LootChoice? = nil, by: EntityID? = nil) {
            self.entity = entity
            self.roll = roll
            self.choice = choice
            self.by = by
        }
    }

    public static let id: CommandID = "loot.state"
    public static let title = "Loot State"
    public static let doc = "While playing: the loot groups, rolls in progress (item, quality, who may roll, choices, seconds left), the last loot events and, with `entity`, a corpse's table, tagger, items (locked ones being rolled for or held for the master looter), per-player items, looters and money. With roll + choice + by it first makes that player's need / greed / pass choice. Players take items with world.lootItem (an index into what they see: the shared items, then their own) or, on a server, NetInventoryClient.loot."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Loot rolls run in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LootStateResult {
        if let roll = arguments.roll {
            guard let choice = arguments.choice, let by = arguments.by else { throw CommandError.failed("\(title): a choice needs roll, choice and by") }
            let result = session.world.chooseLoot(roll: roll, choice, by: try session.world.require(by))
            if let failure = result.failure { throw CommandError.failed("\(title): \(failure.rawValue): \(result.message)") }
        }
        return try session.lootStateResult(arguments.entity)
    }
}

// MARK: Vendors

public enum VendorNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        public var name: String?
        /// The contents. Omitted: the example `example`, else General Goods.
        public var vendor: VendorDefinition?
        public var example: String?
        public init(folder: String? = nil, name: String? = nil, vendor: VendorDefinition? = nil, example: String? = nil) {
            self.folder = folder
            self.name = name
            self.vendor = vendor
            self.example = example
        }
    }

    public static let id: CommandID = "vendor.new"
    public static let title = "New Vendor"
    public static let doc = "Writes a .vendor file in `folder` and imports it: `vendor` as given, else the example `example` (vendor.examples), else General Goods. Give an NPC a Vendor {file: path} to make it sell. Returns the file, one line per offer and warnings. " + EditorLootCommands.vendorDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> VendorResult {
        var vendor = arguments.vendor
        if vendor == nil {
            let name = arguments.example ?? "General Goods"
            guard let example = LootExamples.vendorNamed(name) else {
                throw CommandError.failed("\(title): no example '\(name)' (\(LootExamples.vendors.map(\.name).joined(separator: ", ")))")
            }
            vendor = example.vendor
        }
        let name = arguments.name ?? (vendor!.name.isEmpty ? "New Vendor" : vendor!.name)
        let id = try session.createGameplayFile(in: arguments.folder ?? "", name: name, ext: "vendor", title: title) { try $0.createVendor(vendor!, at: $1) }
        return session.vendorResult(id, vendor!)
    }
}

public enum VendorGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "vendor.get"
    public static let title = "Get Vendor"
    public static let doc = "Reads a .vendor file as stored, one line per offer and warnings (negative numbers, free offers, restock without stock, items missing from its itemTable)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> VendorResult {
        let (id, vendor) = try session.resolveVendorFile(arguments.asset, arguments.path, title)
        return session.vendorResult(id, vendor)
    }
}

public enum VendorSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public var vendor: VendorDefinition
        public init(asset: AssetReference? = nil, path: String? = nil, vendor: VendorDefinition) {
            self.asset = asset
            self.path = path
            self.vendor = vendor
        }
    }

    public static let id: CommandID = "vendor.set"
    public static let title = "Set Vendor"
    public static let doc = "Replaces a .vendor file's whole contents and reimports it (vendors using it pick it up while playing). Undoable."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> VendorResult {
        let (id, _) = try session.resolveVendorFile(arguments.asset, arguments.path, title)
        _ = try session.applyGameplayFile(arguments.vendor.fileData(), to: id, label: title)
        return session.vendorResult(id, arguments.vendor)
    }
}

public enum VendorEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        /// Top-level fields, e.g. {"repairs": true, "buyback": 6}.
        public var fields: JSONValue?
        /// Offer index → fields, e.g. {"0": {"price": 150, "stock": 3}}.
        public var updateItems: [String: JSONValue]?
        public var removeItems: [Int]?
        public var addItems: [VendorItem]?
        public init(asset: AssetReference? = nil, path: String? = nil, fields: JSONValue? = nil, updateItems: [String: JSONValue]? = nil,
                    removeItems: [Int]? = nil, addItems: [VendorItem]? = nil) {
            self.asset = asset
            self.path = path
            self.fields = fields
            self.updateItems = updateItems
            self.removeItems = removeItems
            self.addItems = addItems
        }
    }

    public static let id: CommandID = "vendor.edit"
    public static let title = "Edit Vendor"
    public static let doc = "Changes part of a .vendor file in one undoable step: fields (top-level keys), updateItems (offer index → fields), removeItems (indices), addItems (appended)."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> VendorResult {
        let (id, original) = try session.resolveVendorFile(arguments.asset, arguments.path, title)
        var vendor = original
        if let fields = arguments.fields { vendor = try EditorBuilderSupport.merged(vendor, fields, "fields") }
        for (key, changes) in (arguments.updateItems ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let i = Int(key), vendor.items.indices.contains(i) else { throw CommandError.failed("\(title): no offer \(key)") }
            vendor.items[i] = try EditorBuilderSupport.merged(vendor.items[i], changes, "offer \(key)")
        }
        for i in Set(arguments.removeItems ?? []).sorted(by: >) {
            guard vendor.items.indices.contains(i) else { throw CommandError.failed("\(title): no offer \(i)") }
            vendor.items.remove(at: i)
        }
        vendor.items += arguments.addItems ?? []
        _ = try session.applyGameplayFile(vendor.fileData(), to: id, label: title)
        return session.vendorResult(id, vendor)
    }
}

public enum VendorExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var examples: [LootExamples.VendorExample]
    }

    public static let id: CommandID = "vendor.examples"
    public static let title = "Vendor Examples"
    public static let doc = "Returns .vendor files to copy or adapt, for the starter item table: General Goods (stacks for money, a limited item that restocks) and Blacksmith (repairs, an offer that costs items as well as money). Pass `name` for one; vendor.new {example} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let name = arguments.name else { return Result(examples: LootExamples.vendors) }
        guard let found = LootExamples.vendorNamed(name) else {
            throw CommandError.failed("\(title): no example '\(name)' (\(LootExamples.vendors.map(\.name).joined(separator: ", ")))")
        }
        return Result(examples: [found])
    }
}

public enum VendorTradeCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The entity with the Vendor component.
        public var vendor: EntityID
        /// The player trading (an entity with an Inventory).
        public var entity: EntityID
        /// offers (just report), buy, sell, buyback, repair.
        public var op: String?
        /// Offer index (buy) or buyback index.
        public var index: Int?
        /// Purchases (buy) or items (sell; omitted: the whole stack).
        public var count: Int?
        /// The bag slot to sell ("0:3").
        public var at: String?
        /// Network play: trade as this client (its player is `entity`): it opens the vendor
        /// window and sends the VendorRequest, then waits for the server.
        public var client: Int?
        public init(vendor: EntityID, entity: EntityID, op: String? = nil, index: Int? = nil, count: Int? = nil, at: String? = nil,
                    client: Int? = nil) {
            self.vendor = vendor
            self.entity = entity
            self.op = op
            self.index = index
            self.count = count
            self.at = at
            self.client = client
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var ok: Bool
        public var failure: String?
        public var message: String
        /// Money gained (negative: paid) and the player's money after.
        public var money: Int
        public var balance: Int
        public var offers: [VendorOffer]
        public var buyback: [VendorBuyback]
        /// What repairing everything costs (nil: this vendor doesn't repair).
        public var repairCost: Int?
        public var warnings: [String]
    }

    public static let id: CommandID = "vendor.trade"
    public static let title = "Trade with Vendor"
    public static let doc = "While playing: trades as `entity` with `vendor` through the same World API a server runs for clients (one atomic edit of money and items): op offers (report only), buy (offer `index`, `count` purchases), sell (the item `at` a bag slot, `count` of it), buyback (`index` of the player's buyback list) or repair. Returns the result, the player's money, the offers with stock left, the buyback list and the repair cost. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Vendors trade in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareLoot()
        let world = session.world
        let vendor = try world.require(arguments.vendor), player = try world.require(arguments.entity)
        guard world.has(Vendor.self, for: vendor) else { throw CommandError.failed("\(title): the vendor entity has no Vendor component") }
        guard world.has(Inventory.self, for: player) else { throw CommandError.failed("\(title): the player has no Inventory") }
        var result: ItemResult
        if let index = arguments.client, (arguments.op ?? "offers") != "offers" {
            let gameplay = try session.netGameplay(client: index, player: arguments.entity, title)
            guard let vendors = gameplay.vendors else { throw CommandError.failed("\(title): client \(index) runs no vendor service") }
            var reply: VendorReply?
            var wanted: UInt32 = 0
            let previous = vendors.onReply
            vendors.onReply = { answer, request in
                previous?(answer, request)
                if request.request == wanted { reply = answer }
            }
            defer { vendors.onReply = previous }
            func ask(_ send: () -> UInt32) throws -> VendorReply {
                reply = nil
                let pending = vendors.pendingRequests
                wanted = send()
                guard vendors.pendingRequests > pending else { throw CommandError.failed("\(title): client \(index) couldn't send the request") }
                try session.awaitNetAnswer(title) { reply != nil }
                return reply!
            }
            if vendors.window?.vendor != arguments.vendor {
                let opened = try ask { vendors.open(arguments.vendor) }
                guard opened.accepted else { throw CommandError.failed("\(title): the server didn't open the vendor (\(opened.failure): \(opened.message))") }
                try session.awaitNetAnswer(title) { vendors.window?.vendor == arguments.vendor }
            }
            let answer: VendorReply
            switch arguments.op ?? "" {
            case "buy": answer = try ask { vendors.buy(arguments.index ?? 0, quantity: arguments.count ?? 1) }
            case "sell":
                guard let at = try parseLocation(arguments.at, "at", title) else { throw CommandError.failed("\(title): sell needs `at`") }
                let expect = world.get(Inventory.self, for: player)?.item(at: at)?.id ?? 0
                answer = try ask { vendors.sell(at: at, count: arguments.count ?? 0, expect: expect) }
            case "buyback": answer = try ask { vendors.buyBack(arguments.index ?? 0) }
            case "repair": answer = try ask { vendors.repair() }
            default: throw CommandError.failed("\(title): op is offers, buy, sell, buyback or repair")
            }
            result = ItemResult(failure: answer.failure.isEmpty ? nil : ItemFailure(rawValue: answer.failure) ?? .cannotLoot, message: answer.message)
            result.money = answer.money
        } else {
            switch arguments.op ?? "offers" {
            case "offers": result = ItemResult()
            case "buy": result = world.buyFromVendor(vendor, index: arguments.index ?? 0, quantity: arguments.count ?? 1, by: player)
            case "sell":
                guard let at = try parseLocation(arguments.at, "at", title) else { throw CommandError.failed("\(title): sell needs `at`") }
                result = world.sellToVendor(vendor, at: at, count: arguments.count, by: player)
            case "buyback": result = world.buyBack(from: vendor, index: arguments.index ?? 0, by: player)
            case "repair": result = world.repairAtVendor(vendor, by: player)
            default: throw CommandError.failed("\(title): op is offers, buy, sell, buyback or repair")
            }
        }
        let definition = world.vendorDefinition(of: vendor) ?? VendorDefinition()
        var warnings = session.assets?.vendorProblems(definition) ?? definition.problems()
        if let file = world.get(Vendor.self, for: vendor)?.file, !file.isEmpty, world.vendors.definition(file) == nil {
            warnings.insert("file '\(file)' isn't a .vendor in the project", at: 0)
        }
        return Result(ok: result.succeeded, failure: result.failure?.rawValue, message: result.message, money: result.money,
                      balance: world.get(Inventory.self, for: player)?.money ?? 0, offers: world.vendorOffers(of: vendor),
                      buyback: world.vendorBuyback(for: player), repairCost: world.repairCost(of: player, at: vendor), warnings: warnings)
    }
}

// MARK: Inspector

/// The Inspector's section for a `.loot` or `.vendor` file: a summary, the entries or offers, the
/// warnings and (loot) a button that simulates 1000 rolls and lists the drop rates. Editing is
/// through the loot.* / vendor.* tools or the JSON file; there is no form for nested entries yet.
@MainActor
func lootInspectorWidgets(session: EditorSession, asset id: AssetID, note: @escaping (String) -> Label) -> [Widget]? {
    if session.isLootFile(id) {
        guard let table = session.assets?.lootTableContents(of: id) else { return [note("This loot table doesn't import (see the Console).")] }
        let result = session.lootResult(id, table)
        var widgets: [Widget] = [note("A loot table: \(result.summary). A LootDropper {table} on a mob rolls it when it dies; loot.preview simulates it.")]
        widgets.append(note(result.outline.joined(separator: "\n")))
        if !result.warnings.isEmpty { widgets.append(note("Warnings:\n" + result.warnings.joined(separator: "\n"))) }
        let rates = note("")
        let preview = Button("Preview 1000 Rolls", name: "lootPreview") { [unowned session] in
            if let r = session.run(LootPreviewCommand.self, .init(asset: AssetReference(id), rolls: 1000)) {
                rates.text = r.lines.joined(separator: "\n")
            }
        }
        preview.command = LootPreviewCommand.id.rawValue
        preview.tooltip = "Roll the table 1000 times and show how often each item and money drops"
        widgets += [HStack(spacing: 6, [preview, Spacer()]), rates]
        return widgets
    }
    if session.isVendorFile(id) {
        guard let vendor = session.assets?.vendorContents(of: id) else { return [note("This vendor file doesn't import (see the Console).")] }
        let result = session.vendorResult(id, vendor)
        var lines = ["A vendor\(vendor.name.isEmpty ? "" : " (\(vendor.name))"): \(vendor.items.count) offers, buyback \(vendor.buyback)"
                        + (vendor.repairs ? ", repairs" : "") + ". A Vendor {file} component makes an NPC sell it."]
        lines += result.offers.enumerated().map { "\($0.offset): \($0.element)" }
        var widgets: [Widget] = [note(lines.joined(separator: "\n"))]
        if !result.warnings.isEmpty { widgets.append(note("Warnings:\n" + result.warnings.joined(separator: "\n"))) }
        return widgets
    }
    return nil
}
