import EditorCore
import Engine
import Foundation

// Quests (EngineScene/Gameplay/Quests, ACRO_NEEDS 12): `.quest` files for agents building
// content, a preview of a quest's chain, rewards, references and drop rates, and in play mode a
// player's quest log and actions for playtests.
//
// ```
// quest.new {folder: "Quests", quest: {id: "wolfCull", giver: "Ranger Ilsa", objectives: [{type: "kill", target: "Wolf", count: 5}], next: "peltsForIlsa"}}
// quest.edit {id: "wolfCull", updateObjectives: {"0": {"count": 8}}, rewards: {"xp": 300}}
// quest.preview {id: "peltsForIlsa"}                        // chain, totals, drop sources, references in the open scene
// quest.state {entity: "<player>", op: "accept", quest: "wolfCull"}   // while playing
// ```

public enum EditorQuestCommands {
    public static let all: [any EditorCommand.Type] = [
        QuestNewCommand.self, QuestGetCommand.self, QuestSetCommand.self, QuestEditCommand.self, QuestOpenCommand.self, QuestPreviewCommand.self,
        QuestExamplesCommand.self, QuestStateCommand.self,
    ]

    static let formatDoc = """
        A .quest file (every key optional): id (what loot `quest` entries, Phase components, dialogues and other quests call it; \
        default the file name), title, description, summary, completion, itemTable (for warnings), giver (the NPC offering it: a \
        Name or Tag; empty: anywhere), turnIn (default the giver), dialogue (a .dialogue whose event nodes quest.accept / \
        quest.turnIn {quest} offer and complete it), objectives [{type: kill (target: a creature's name, tag or spawner prefab) | \
        collect (item; counted from the bags, taken at turn-in unless keep) | gather (target interactable, optional item given per \
        use) | interact (target) | deliver (item to the NPC target; at turn-in when it is the turn-in NPC) | escort (target NPC to \
        area; its death fails the quest) | reach (area entity or position, radius 5) | useItem (item, optionally near area) | event \
        (event: fired by world.questEvent / Visual Script), count (1), text, optional, groupCredit (true: kills and events count for \
        group members near)}], prerequisites (quest ids turned in), level, classes, factions (Health.team), flags ("name" or \
        "!name"), requires (a stat formula), next (the chain's next quest), autoAcceptNext, repeatable, daily, shareable (true), \
        rewards {xp (the xp pool, else xp base stat), money, items [{item, count}], choices [{item, count}] (pick one at turn-in), \
        reputation {faction: amount} (reputation.<faction> base stat), loot (a .loot rolled for the player), flags (set at turn-in)}. \
        A Phase component {quest, state: inLog/notInLog/active/ready/turnedIn/notTurnedIn/accepted/notAccepted, flag, requires} \
        shows an entity only to players who meet it. Problems come back as `warnings`.
        """
}

extension EditorSession {
    public func isQuestFile(_ id: AssetID) -> Bool { assets?.isQuestFile(id) ?? false }

    func resolveQuest(_ asset: AssetReference?, _ path: String?, _ questID: String?, _ title: String) throws -> (AssetID, QuestDefinition) {
        if asset == nil, path == nil, let questID {
            guard let id = assets?.questAsset(id: questID), let quest = assets?.questContents(of: id) else {
                throw CommandError.failed("\(title): no .quest file has the id '\(questID)'")
            }
            return (id, quest)
        }
        let id = try resolveAsset(asset, path: path, title)
        guard isQuestFile(id), let quest = assets?.questContents(of: id) else {
            let error = assets?.record(id)?.importError.map { " (\($0))" } ?? ""
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .quest file\(error)")
        }
        return (id, quest)
    }

    /// Makes the editor's world read quests, loot tables and items from the project.
    func prepareQuests() {
        prepareLoot()
        if world.quests.definitionLoader == nil { world.useQuests(from: { [weak self] in self?.assets }) }
    }

    func questResult(_ id: AssetID, _ quest: QuestDefinition) -> QuestFileResult {
        let warnings = (assets?.questProblems(quest, asset: id) ?? quest.problems()) + (assets?.record(id)?.importError.map { ["import failed: \($0)"] } ?? [])
        return QuestFileResult(asset: id, path: assets?.path(of: id) ?? "", quest: quest, summary: quest.summaryLine, outline: quest.outline, warnings: warnings)
    }

    /// Where each name the quest refers to is found: entities in the open scene (by name or tag),
    /// spawners whose prefab matches, prefab files in the project.
    func questReferences(_ quest: QuestDefinition) -> [QuestReference] {
        var roles: [(String, String)] = []
        func add(_ name: String, _ role: String) { if !name.isEmpty, !roles.contains(where: { $0 == (name, role) }) { roles.append((name, role)) } }
        add(quest.giver, "giver")
        add(quest.turnIn, "turnIn")
        for (i, o) in quest.objectives.enumerated() {
            if [.kill, .gather, .interact, .deliver, .escort].contains(o.type) { add(o.target, "objectives.\(i) \(o.type.rawValue)") }
            add(o.area, "objectives.\(i) area")
        }
        let world = self.world
        var spawnerPrefabs: [(Entity, String)] = []
        world.query(Spawner.self) { entity, _ in
            if let def = world.spawnerDefinition(entity) {
                for p in [def.prefab, def.rare?.prefab ?? ""] where !p.isEmpty { spawnerPrefabs.append((entity, p)) }
            }
        }
        func stem(_ path: String) -> String {
            let file = path.split(separator: "/").last.map(String.init) ?? path
            return file.split(separator: ".").first.map(String.init) ?? file
        }
        let prefabs = assets?.allRecords.filter { $0.path.lowercased().hasSuffix(".prefab") }.map(\.path) ?? []
        return roles.map { name, role in
            var found: [String] = world.questEntities(name).map { e in
                (world.get(Name.self, for: e)?.value ?? "entity") + (world.get(Phase.self, for: e).map { " (phased: \($0.summary))" } ?? "")
            }
            for (spawner, prefab) in spawnerPrefabs where prefab.caseInsensitiveCompare(name) == .orderedSame || stem(prefab).caseInsensitiveCompare(name) == .orderedSame {
                found.append("spawner \(world.get(Name.self, for: spawner)?.value ?? "") of \(prefab)")
            }
            for p in prefabs where p.caseInsensitiveCompare(name) == .orderedSame || stem(p).caseInsensitiveCompare(name) == .orderedSame {
                found.append("prefab \(p)")
            }
            return QuestReference(name: name, role: role, found: found)
        }
    }
}

/// What the quest file tools return.
public struct QuestFileResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var quest: QuestDefinition
    /// "Wolf Cull: 1 objective, from Ranger Ilsa, rewards 250 xp, 40 money, then peltsForIlsa"
    public var summary: String
    /// One line per objective, then requirements and rewards.
    public var outline: [String]
    public var warnings: [String]
}

/// Where a name a quest uses was found.
public struct QuestReference: Codable, Equatable, Sendable {
    public var name: String
    /// giver, turnIn, "objectives.0 kill", "objectives.2 area".
    public var role: String
    /// "Ranger Ilsa", "spawner Wolves of Mobs/Wolf.prefab", "prefab Mobs/Wolf.prefab"; empty: not found.
    public var found: [String]
}

public enum QuestNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// The file name (default: the quest's title, else its id, else "New Quest").
        public var name: String?
        /// The contents. Omitted: the example `example`, else Wolf Cull.
        public var quest: QuestDefinition?
        /// An example's name or id (quest.examples).
        public var example: String?
        public init(folder: String? = nil, name: String? = nil, quest: QuestDefinition? = nil, example: String? = nil) {
            self.folder = folder
            self.name = name
            self.quest = quest
            self.example = example
        }
    }

    public static let id: CommandID = "quest.new"
    public static let title = "New Quest"
    public static let doc = "Writes a .quest file in `folder` (default: the Assets root) and imports it: `quest` as given, else the example `example` (quest.examples), else Wolf Cull. Returns the quest, a summary, an outline and warnings (including next / prerequisite quests no file defines yet: make the chain's files and the warnings go). Change it with quest.edit, check it with quest.preview. " + EditorQuestCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> QuestFileResult {
        var quest = arguments.quest
        if quest == nil {
            let name = arguments.example ?? "Wolf Cull"
            guard let example = QuestExamples.named(name) else {
                throw CommandError.failed("\(title): no example '\(name)' (\(QuestExamples.all.map(\.name).joined(separator: ", ")))")
            }
            quest = example.quest
        }
        let q = quest!
        if !q.id.isEmpty, let other = session.assets?.questAsset(id: q.id) {
            throw CommandError.failed("\(title): \(session.assets?.path(of: other) ?? "another file") already has the quest id '\(q.id)'")
        }
        let name = arguments.name ?? (!q.title.isEmpty ? q.title : !q.id.isEmpty ? q.id : "New Quest")
        let id = try session.createGameplayFile(in: arguments.folder ?? "", name: name, ext: "quest", title: title) { try $0.createQuest(q, at: $1) }
        return session.questResult(id, session.assets?.questContents(of: id) ?? q)
    }
}

public enum QuestGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        /// Or the quest's id.
        public var id: String?
        public init(asset: AssetReference? = nil, path: String? = nil, id: String? = nil) {
            self.asset = asset
            self.path = path
            self.id = id
        }
    }

    public static let id: CommandID = "quest.get"
    public static let title = "Get Quest"
    public static let doc = "Reads a .quest file (by asset, path or quest id) as stored (defaults left out), with a summary, an outline and warnings (no objectives, impossible counts, objectives missing a target / item / area, formulas that don't parse, items missing from its itemTable, files and quests that aren't in the project, a duplicate id, a dialogue without quest.accept / quest.turnIn nodes for it). quest.preview also checks the names it uses against the open scene."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> QuestFileResult {
        let (id, quest) = try session.resolveQuest(arguments.asset, arguments.path, arguments.id, title)
        return session.questResult(id, quest)
    }
}

public enum QuestSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public var id: String?
        /// The new contents. Omitted keys take their defaults.
        public var quest: QuestDefinition
        public init(asset: AssetReference? = nil, path: String? = nil, id: String? = nil, quest: QuestDefinition) {
            self.asset = asset
            self.path = path
            self.id = id
            self.quest = quest
        }
    }

    public static let id: CommandID = "quest.set"
    public static let title = "Set Quest"
    public static let doc = "Replaces a .quest file's whole contents and reimports it (a running game reads it for the next request; players' progress is kept by objective index). Undoable. For a few changes, quest.edit is shorter."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> QuestFileResult {
        let (id, _) = try session.resolveQuest(arguments.asset, arguments.path, arguments.id, title)
        _ = try session.applyGameplayFile(arguments.quest.fileData(), to: id, label: title)
        return session.questResult(id, session.assets?.questContents(of: id) ?? arguments.quest)
    }
}

public enum QuestEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public var id: String?
        /// Top-level fields to change, e.g. {"giver": "Ranger Ilsa", "next": "peltsForIlsa", "level": 5}.
        public var fields: JSONValue?
        /// Reward fields to change, e.g. {"xp": 300, "choices": [{"item": "buckler"}]}.
        public var rewards: JSONValue?
        /// Objective index → fields to change, e.g. {"0": {"count": 8}}.
        public var updateObjectives: [String: JSONValue]?
        /// Objective indices to remove.
        public var removeObjectives: [Int]?
        /// Objectives to append.
        public var addObjectives: [QuestObjective]?
        public init(asset: AssetReference? = nil, path: String? = nil, id: String? = nil, fields: JSONValue? = nil, rewards: JSONValue? = nil,
                    updateObjectives: [String: JSONValue]? = nil, removeObjectives: [Int]? = nil, addObjectives: [QuestObjective]? = nil) {
            self.asset = asset
            self.path = path
            self.id = id
            self.fields = fields
            self.rewards = rewards
            self.updateObjectives = updateObjectives
            self.removeObjectives = removeObjectives
            self.addObjectives = addObjectives
        }
    }

    public static let id: CommandID = "quest.edit"
    public static let title = "Edit Quest"
    public static let doc = "Changes part of a .quest file in one undoable step, in this order: fields (top-level keys), rewards (reward keys), updateObjectives (by index), removeObjectives (indices), addObjectives (appended). Returns the quest, its outline and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> QuestFileResult {
        let (id, original) = try session.resolveQuest(arguments.asset, arguments.path, arguments.id, title)
        var quest = try edited(original, arguments)
        // Keep the id the file had (a file without one keeps taking it from its name).
        var setsID = false
        if case .object(let o)? = arguments.fields, o["id"] != nil { setsID = true }
        if !setsID,
           let stored = session.assets.flatMap({ try? $0.fileData(of: id) }).flatMap({ try? QuestDefinition.decode($0) }), stored.id.isEmpty {
            quest.id = ""
        }
        _ = try session.applyGameplayFile(quest.fileData(), to: id, label: title)
        return session.questResult(id, session.assets?.questContents(of: id) ?? quest)
    }

    /// The edit applied to `original` (pure, for tests).
    static func edited(_ original: QuestDefinition, _ a: Arguments) throws -> QuestDefinition {
        var quest = original
        if let fields = a.fields { quest = try EditorBuilderSupport.merged(quest, fields, "fields") }
        if let rewards = a.rewards { quest.rewards = try EditorBuilderSupport.merged(quest.rewards, rewards, "rewards") }
        for (key, changes) in (a.updateObjectives ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let i = Int(key), quest.objectives.indices.contains(i) else { throw CommandError.failed("\(title): no objective \(key)") }
            quest.objectives[i] = try EditorBuilderSupport.merged(quest.objectives[i], changes, "objective \(key)")
        }
        for i in Set(a.removeObjectives ?? []).sorted(by: >) {
            guard quest.objectives.indices.contains(i) else { throw CommandError.failed("\(title): no objective \(i)") }
            quest.objectives.remove(at: i)
        }
        quest.objectives += a.addObjectives ?? []
        return quest
    }
}

public enum QuestOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public var id: String?
        public init(asset: AssetReference? = nil, path: String? = nil, id: String? = nil) {
            self.asset = asset
            self.path = path
            self.id = id
        }
    }

    public static let id: CommandID = "quest.open"
    public static let title = "Open Quest"
    public static let doc = "Selects a .quest file in the asset browser and shows it in the Inspector: its summary, objectives, requirements, rewards, chain, the names it uses and where they are in the open scene, warnings and a Preview button. Edit it with quest.edit / quest.set or the JSON. view.screenshot {source: \"panel\", panel: \"inspector\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveQuest(arguments.asset, arguments.path, arguments.id, title)
        try session.commands.check(session.selectAsset(AssetReference(id)), title)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum QuestPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public var id: String?
        /// Or a quest that isn't a file yet.
        public var quest: QuestDefinition?
        /// Loot rolls simulated per drop source (2000).
        public var rolls: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, id: String? = nil, quest: QuestDefinition? = nil, rolls: Int? = nil) {
            self.asset = asset
            self.path = path
            self.id = id
            self.quest = quest
            self.rolls = rolls
        }
    }

    public struct Drop: Codable, Equatable, Sendable {
        public var objective: Int
        public var item: String
        /// The .loot table with a per-player entry for this quest and item.
        public var table: String
        /// Items per kill on average while the quest needs them.
        public var perKill: Double
        /// Kills expected to collect `count`.
        public var expectedKills: Double
    }

    public struct Result: Codable, Equatable, Sendable {
        public var summary: String
        public var outline: [String]
        /// The chain through prerequisites and next, in order ("wolfCull → peltsForIlsa → brannsDelivery"), this quest marked with *.
        public var chain: [String]
        /// Rewards over the whole chain.
        public var chainXP: Int
        public var chainMoney: Int
        /// Collect / deliver objectives' quest drops.
        public var drops: [Drop]
        /// The names the quest uses and where they are.
        public var references: [QuestReference]
        public var warnings: [String]
    }

    public static let id: CommandID = "quest.preview"
    public static let title = "Preview Quest"
    public static let doc = "Checks a quest (by asset, path or id, or an inline `quest`) without playing: its chain through prerequisites and next with the total xp and money, each collect or deliver objective's quest drops (.loot tables with a per-player entry for this quest and item: items per kill and kills expected, simulated), where every NPC, creature and area name it uses is found (entities in the open scene by name or tag, spawners and prefabs; phased ones say so), and warnings, including names found nowhere."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareQuests()
        let quest: QuestDefinition
        var warnings: [String]
        if let inline = arguments.quest {
            quest = inline
            warnings = session.assets?.questProblems(inline) ?? inline.problems()
        } else {
            let (id, file) = try session.resolveQuest(arguments.asset, arguments.path, arguments.id, title)
            quest = file
            warnings = session.questResult(id, file).warnings
        }
        let world = session.world
        // The chain: walk prerequisites back (first one) and next forward.
        var chain: [String] = [quest.id]
        var seen: Set<String> = [quest.id]
        var back = quest.prerequisites.first
        while let p = back, !seen.contains(p), chain.count < 64 {
            chain.insert(p, at: 0)
            seen.insert(p)
            back = world.quests.definition(p)?.prerequisites.first
        }
        var forward = quest.next
        while !forward.isEmpty, !seen.contains(forward), chain.count < 64 {
            chain.append(forward)
            seen.insert(forward)
            forward = world.quests.definition(forward)?.next ?? ""
        }
        let defs = chain.map { $0 == quest.id ? quest : world.quests.definition($0) }
        let xp = defs.reduce(0) { $0 + ($1?.rewards.xp ?? 0) }
        let money = defs.reduce(0) { $0 + ($1?.rewards.money ?? 0) }
        let marked = chain.map { $0 == quest.id ? "*\($0)" : (world.quests.definition($0) == nil ? "\($0) (missing)" : $0) }
        // Quest drops.
        var drops: [Drop] = []
        let rolls = min(max(arguments.rolls ?? 2000, 1), 200_000)
        for (i, o) in quest.objectives.enumerated() where (o.type == .collect || o.type == .deliver) && !o.item.isEmpty {
            for path in session.assets?.questDropSources(quest: quest.id, item: o.item) ?? [] {
                guard let table = session.assets?.lootTable(path: path) else { continue }
                let preview = table.simulate(rolls: rolls, seed: 7, for: LootLooter(quests: [quest.id]), pass: .personal, resolve: { world.loot.table($0) })
                let perKill = preview.items.first { $0.item == o.item }.map { $0.rate * $0.averageCount } ?? 0
                drops.append(Drop(objective: i, item: o.item, table: path, perKill: perKill, expectedKills: perKill > 0 ? Double(o.count) / perKill : 0))
            }
        }
        let references = session.questReferences(quest)
        for r in references where r.found.isEmpty {
            warnings.append("\(r.role) '\(r.name)' isn't in the open scene (no entity with that name or tag, spawner or prefab)")
        }
        for (i, o) in quest.objectives.enumerated() where o.type == .collect && !drops.contains(where: { $0.objective == i }) {
            if session.assets?.questDropSources(quest: quest.id, item: o.item).isEmpty != false {
                warnings.append("objectives.\(i): no .loot table drops '\(o.item)' for this quest (a per-player entry {item: \"\(o.item)\", quest: \"\(quest.id)\"}); fine if it comes another way")
            }
        }
        return Result(summary: quest.summaryLine, outline: quest.outline, chain: marked, chainXP: xp, chainMoney: money, drops: drops, references: references,
                      warnings: warnings)
    }
}

public enum QuestExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var examples: [QuestExamples.Example]
    }

    public static let id: CommandID = "quest.examples"
    public static let title = "Quest Examples"
    public static let doc = "Returns .quest files to copy or adapt, written for the starter item table (item.newTable): a three-step chain (Wolf Cull: kill; Pelts for Ilsa: collect a quest drop, a reward choice, auto-accepting the next; Brann's Delivery: deliver to an NPC phased in after step 2), Errands (gather, interact, reach, an optional use item), Escort, Daily Bounty (a daily with class / faction requirements and a custom event). Pass `name` for one; quest.new {example} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let name = arguments.name else { return Result(examples: QuestExamples.all) }
        guard let found = QuestExamples.named(name) else {
            throw CommandError.failed("\(title): no example '\(name)' (\(QuestExamples.all.map(\.name).joined(separator: ", ")))")
        }
        return Result(examples: [found])
    }
}

// MARK: Play mode

public enum QuestStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The player (an entity with Inventory.owner).
        public var entity: EntityID
        /// accept, abandon, turnIn, share, event, flag, interact (first; omitted: just report).
        public var op: String?
        public var quest: String?
        /// The NPC it talks to (accept, turnIn) or uses (interact).
        public var npc: EntityID?
        /// turnIn: the reward choice.
        public var choice: Int?
        /// event: the event name; flag: the flag.
        public var name: String?
        /// flag: set (true) or clear.
        public var on: Bool?
        /// Network play: send the op (accept, abandon, turnIn, share, interact) as this client's
        /// QuestRequest (its player is `entity`) and wait for the server's reply.
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, quest: String? = nil, npc: EntityID? = nil, choice: Int? = nil, name: String? = nil, on: Bool? = nil,
                    client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.quest = quest
            self.npc = npc
            self.choice = choice
            self.name = name
            self.on = on
            self.client = client
        }
    }

    public struct Entry: Codable, Equatable, Sendable {
        public var quest: String
        public var status: String
        /// "Wolves slain 3/5".
        public var objectives: [String]
    }

    public struct Result: Codable, Equatable, Sendable {
        public var ok: Bool
        public var failure: String?
        public var message: String
        public var granted: [String]
        public var owner: String
        public var log: [Entry]
        public var completed: [String: Int]
        public var flags: [String]
        /// Every known quest's status for this player.
        public var statuses: [String: String]
        /// The last quest events of this player.
        public var events: [String]
    }

    public static let id: CommandID = "quest.state"
    public static let title = "Quest State"
    public static let doc = "While playing: a player's quest log (status and each objective's progress), what it turned in, its flags, every quest's status for it (unavailable, available, active, ready, failed, done) and its last quest events. With `op` it first acts as that player through the same World API a server runs: accept (quest, at npc or any giver in range), abandon, turnIn (quest, choice, at npc), share (to its loot group), event (name: a custom objective event), flag (name, on), interact (npc: credits interact / gather / deliver). " + EditorNetPlay.clientToolDoc + "(ops accept, abandon, turnIn, share and interact; event and flag are server-side only)."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Quests run in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareQuests()
        let world = session.world
        let player = try world.require(arguments.entity)
        guard let owner = world.questOwner(of: player) else { throw CommandError.failed("\(title): that entity has no Inventory.owner") }
        var result = QuestResult()
        let quest = arguments.quest ?? ""
        let npc = try arguments.npc.map { try world.require($0) }
        if let index = arguments.client, let op = arguments.op, !op.isEmpty {
            let ops: [String: QuestOp] = ["accept": .accept, "abandon": .abandon, "turnIn": .turnIn, "share": .share, "interact": .interact]
            guard let questOp = ops[op] else { throw CommandError.failed("\(title): with `client`, op is accept, abandon, turnIn, share or interact") }
            let gameplay = try session.netGameplay(client: index, player: arguments.entity, title)
            guard let quests = gameplay.quests else { throw CommandError.failed("\(title): client \(index) runs no quest service") }
            let pending = quests.pendingRequests
            let request = quests.send(questOp, quest: quest, npc: arguments.npc, choice: arguments.choice)
            guard quests.pendingRequests > pending else { throw CommandError.failed("\(title): client \(index) couldn't send the request") }
            try session.awaitNetAnswer(title) { quests.replies[request] != nil }
            let reply = quests.replies[request]!
            result = reply.accepted ? QuestResult(message: reply.message, quest: reply.quest, granted: reply.granted)
                : .refused(QuestFailure(rawValue: reply.failure) ?? .requirementsNotMet, reply.message, quest: reply.quest)
        }
        switch arguments.client != nil ? "" : arguments.op ?? "" {
        case "": break
        case "accept": result = world.acceptQuest(quest, by: player, from: npc)
        case "abandon": result = world.abandonQuest(quest, by: player)
        case "turnIn": result = world.turnInQuest(quest, choice: arguments.choice, by: player, at: npc)
        case "share": result = world.shareQuest(quest, by: player)
        case "event": world.questEvent(arguments.name ?? "", by: player)
        case "flag": result = world.setQuestFlag(arguments.name ?? "", arguments.on ?? true, for: player)
        case "interact":
            guard let npc else { throw CommandError.failed("\(title): interact needs npc") }
            world.creditInteraction(npc, by: player)
        default: throw CommandError.failed("\(title): op is accept, abandon, turnIn, share, event, flag or interact")
        }
        let record = world.questRecord(owner)
        let log = record.log.map { entry -> Entry in
            let def = world.quests.definition(entry.quest)
            let lines = def?.objectives.enumerated().map { "\($0.element.label) \(entry.count($0.offset))/\($0.element.count)" } ?? []
            return Entry(quest: entry.quest, status: entry.status.rawValue, objectives: lines)
        }
        var statuses: [String: String] = [:]
        for id in world.quests.ids { statuses[id] = world.questStatus(id, for: player).rawValue }
        let events = world.quests.events.filter { $0.owner == owner }.suffix(20).map { e in
            [e.kind.rawValue, e.quest, e.objective >= 0 ? "#\(e.objective) \(e.count)" : "", e.text].filter { !$0.isEmpty }.joined(separator: " ")
        }
        return Result(ok: result.succeeded, failure: result.failure?.rawValue, message: result.message, granted: result.granted, owner: owner, log: log,
                      completed: record.completed, flags: record.flags, statuses: statuses, events: Array(events))
    }
}

// MARK: Inspector

/// The Inspector's section for a `.quest` file: a summary, objectives, requirements and rewards,
/// the chain, where its names are in the open scene, warnings and a Preview button. Editing is
/// through the quest.* tools or the JSON file.
@MainActor
func questInspectorWidgets(session: EditorSession, asset id: AssetID, note: @escaping (String) -> Label) -> [Widget]? {
    guard session.isQuestFile(id) else { return nil }
    guard let quest = session.assets?.questContents(of: id) else { return [note("This quest doesn't import (see the Console).")] }
    let result = session.questResult(id, quest)
    var widgets: [Widget] = [note("A quest (id \(quest.id)): \(result.summary).")]
    widgets.append(note(result.outline.joined(separator: "\n")))
    if !result.warnings.isEmpty { widgets.append(note("Warnings:\n" + result.warnings.joined(separator: "\n"))) }
    let details = note("")
    let preview = Button("Preview", name: "questPreview") { [unowned session] in
        if let r = session.run(QuestPreviewCommand.self, .init(asset: AssetReference(id))) {
            var lines = ["Chain: " + r.chain.joined(separator: " → ") + " (\(r.chainXP) xp, \(r.chainMoney) money)"]
            lines += r.drops.map { "\($0.item) from \($0.table): \(String(format: "%.2f", $0.perKill)) per kill, ~\(Int($0.expectedKills.rounded(.up))) kills" }
            lines += r.references.map { "\($0.role) \($0.name): " + ($0.found.isEmpty ? "not found" : $0.found.joined(separator: ", ")) }
            lines += r.warnings.filter { !result.warnings.contains($0) }
            details.text = lines.joined(separator: "\n")
        }
    }
    preview.command = QuestPreviewCommand.id.rawValue
    preview.tooltip = "Show the chain, quest drops and where the NPCs and creatures it names are in the open scene"
    widgets += [HStack(spacing: 6, [preview, Spacer()]), details]
    return widgets
}
