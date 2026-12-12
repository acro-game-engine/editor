import EditorCore
import Engine
import Foundation

/// The brain tools (Roadmap 7B): `brain.new`, `brain.get`, `brain.set`, `brain.edit`,
/// `brain.open`, `brain.examples`, `brain.preview`, `brain.assign` and `brain.state` (the live
/// debugger, with the NPC's perception).
@MainActor
public enum EditorBrainCommands {
    public static let all: [any EditorCommand.Type] = [
        BrainNewCommand.self,
        BrainGetCommand.self,
        BrainSetCommand.self,
        BrainEditCommand.self,
        BrainOpenCommand.self,
        BrainExamplesCommand.self,
        BrainPreviewCommand.self,
        BrainAssignCommand.self,
        BrainStateCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A brain (.brain) is NPC AI that picks what to do, an alternative to a behavior tree at the top: `kind` utility (every \
        action is scored and the best runs) or goap (the most wanted unmet goal is planned for with A* over the actions' \
        preconditions and effects). `actions`: [{id, name?, weight (utility, default 1), considerations [...], tree (a .behavior \
        file) and node (run only that node's subtree), or nodes (an inline behavior tree, first node the root), set {key: value} \
        (written when it starts), cost (goap, default 1), preconditions {fact: value}, effects {fact: value} (written when it \
        succeeds), interruptible (default true), cooldown (s)}]; an action with no tree is instant. `goals` (goap): [{id, \
        priority, considerations, conditions {fact: value}, loop (a standing goal, planned again once met)}]. A consideration \
        is {input, min (0), max (1), curve linear|polynomial|logistic|logit|step|points, slope, exponent, shift, offset, \
        threshold (step), points [[x, y]...], invert, target (for @distance), name}: the input (a blackboard key, or @awareness, \
        @distance, @health, @random, @running, @idle, @current) is mapped to 0…1 between min and max, through the curve; an \
        action's score is weight × its considerations' product (compensated for their count). Facts are blackboard values: \
        true/false (unset is false), numbers (unset is 0), text, null (unset). Brain settings: blackboard (starting values), \
        tickRate (decisions per second, default 4), momentum (the running action's score × 1 + momentum, 0.15), randomness \
        (seeded noise added to scores), speed / turnSpeed (inline trees), maxPlanLength, maxPlanNodes, replanInterval (s, \
        goap). With a Perception component the NPC's blackboard has awareness, perceivedTarget, lastKnownPosition, \
        heardPosition, seesTarget, suspicious and alerted. Problems are reported in `warnings`. An entity runs a brain with a \
        BrainRunner component (brain.assign) while playing.
        """
}

extension EditorSession {
    /// Writes a brain to "`name`.brain" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createBrainAsset(in folder: String, name: String = "New Brain", brain: Brain = .preset(.empty)) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Brain") else {
            log.error("New Brain: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".brain"))
        do {
            let id = try assets.createBrain(brain, at: path)
            log.info("Created brain \(path)")
            return id
        } catch {
            log.error("New Brain failed: \(error)")
            return nil
        }
    }

    /// Whether `id` is a `.brain` file.
    public func isBrainFile(_ id: AssetID) -> Bool { assets?.isBrain(id) ?? false }

    /// Replaces the contents of the brain `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyBrain(_ brain: Brain, to id: AssetID, label: String = "Edit Brain") -> [String]? {
        guard let assets, let old = assets.brainContents(of: id) else {
            log.error("\(label): \(id) isn't a readable .brain file")
            return nil
        }
        guard old != brain else { return [] }
        let command = BrainFileEditCommand(asset: id, old: old, new: brain, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    /// The brain named by `target` and its contents.
    func resolveBrain(_ target: some BrainTarget, _ title: String) throws -> (AssetID, Brain) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isBrainFile(id), let brain = assets?.brainContents(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .brain file")
        }
        return (id, brain)
    }

    /// Everything wrong with `brain`, the behavior trees its actions name included.
    public func brainWarnings(_ brain: Brain) -> [String] {
        let leaves = BehaviorTreeLeaves.names
        return brain.validate(tree: { [weak self] reference in
            BehaviorTreeLibrary.tree(named: reference)?.tree ?? self?.assets?.behaviorTree(reference)?.tree
        }, customLeaves: leaves.isEmpty ? nil : Set(leaves)).map(\.description)
    }
}

/// Makes brain edits undoable: performing writes `new` to the file, reverting writes `old` back.
public struct BrainFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: Brain
    public let new: Brain
    /// The last write's import warnings.
    let warnings = BehaviorFileEditCommand.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: Brain, new: Brain, in database: AssetDatabase, label: String = "Edit Brain") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ brain: Brain) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeBrain(brain, to: asset)
    }
}

/// Arguments naming a `.brain` file.
public protocol BrainTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct BrainResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var kind: String
    /// One line per action ("attack: weight 1, 2 considerations, nodes (3)") and goal.
    public var actions: [String]
    public var goals: [String]
    public var warnings: [String]
}

extension BrainResult {
    @MainActor init(_ id: AssetID, _ brain: Brain, in session: EditorSession) {
        let record = session.assets?.record(id)
        self.init(asset: id, path: record?.path ?? "", kind: brain.kind, actions: brain.actions.map(BrainSummary.line),
                  goals: brain.goals.map(BrainSummary.line),
                  warnings: session.brainWarnings(brain) + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

/// One-line descriptions of a brain's parts (tool results, the Brain tab).
public enum BrainSummary {
    public static func line(_ action: BrainAction) -> String {
        var parts: [String] = []
        if action.weight != 1 { parts.append("weight \(format(action.weight))") }
        if !action.considerations.isEmpty { parts.append(action.considerations.map(\.title).joined(separator: " × ")) }
        if !action.tree.isEmpty { parts.append("tree \(action.tree)" + (action.node.isEmpty ? "" : " › \(action.node)")) }
        else if !action.nodes.isEmpty { parts.append("\(action.nodes.count) inline node\(action.nodes.count == 1 ? "" : "s")") }
        else { parts.append("instant") }
        if action.cost != 1 { parts.append("cost \(format(action.cost))") }
        if !action.preconditions.isEmpty { parts.append("needs " + facts(action.preconditions)) }
        if !action.effects.isEmpty { parts.append("makes " + facts(action.effects)) }
        if !action.set.isEmpty { parts.append("sets " + facts(action.set)) }
        if action.cooldown > 0 { parts.append("cooldown \(format(action.cooldown)) s") }
        if !action.interruptible { parts.append("not interruptible") }
        return "\(action.id): " + parts.joined(separator: ", ")
    }

    public static func line(_ goal: BrainGoal) -> String {
        var parts = ["priority \(format(goal.priority))"]
        if !goal.considerations.isEmpty { parts.append(goal.considerations.map(\.title).joined(separator: " × ")) }
        parts.append("wants " + facts(goal.conditions))
        if goal.loop { parts.append("loops") }
        return "\(goal.id): " + parts.joined(separator: ", ")
    }

    public static func facts(_ facts: [String: JSONValue]) -> String {
        facts.keys.sorted().map { "\($0)=\(BehaviorJSON.text(facts[$0]!))" }.joined(separator: " ")
    }

    public static func format(_ value: Double) -> String {
        value == value.rounded() && abs(value) < 1e9 ? String(Int(value)) : String(format: "%.2f", value)
    }
}

public enum BrainNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Brain" (or the preset's name; the file gets ".brain").
        public var name: String?
        /// empty (default), guard, goapGuard or worker.
        public var preset: BrainPreset?
        public init(folder: String? = nil, name: String? = nil, preset: BrainPreset? = nil) {
            self.folder = folder
            self.name = name
            self.preset = preset
        }
    }

    public static let id: CommandID = "brain.new"
    public static let title = "New Brain"
    public static let doc = "Writes a .brain file in `folder` (default: the Assets root) from a `preset` (" + BrainPreset.allCases.map { "\($0.rawValue): \($0.summary)" }.joined(separator: "; ") + ") and imports it. Returns its actions, goals and warnings. Change it with brain.edit; run it on an entity with brain.assign. " + EditorBrainCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> BrainResult {
        let preset = arguments.preset ?? .empty
        let brain = Brain.preset(preset)
        let name = arguments.name ?? (preset == .empty ? "New Brain" : preset.title)
        let id = try session.commands.require(session.createBrainAsset(in: arguments.folder ?? "", name: name, brain: brain), title)
        return BrainResult(id, brain, in: session)
    }
}

extension BrainPreset {
    /// A file name for the preset ("Guard", "GOAP Guard", "Worker").
    public var title: String {
        switch self {
        case .empty: "New Brain"
        case .guardian: "Guard"
        case .goapGuard: "GOAP Guard"
        case .worker: "Worker"
        }
    }
}

public enum BrainGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, BrainTarget {
        /// The .brain file.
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
        public var brain: Brain
        public var actions: [String]
        public var goals: [String]
        public var warnings: [String]
    }

    public static let id: CommandID = "brain.get"
    public static let title = "Get Brain"
    public static let doc = "Reads a .brain file: its kind, actions, goals and settings as stored, a line per action and goal, and its problems (missing behavior trees and nodes included)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, brain) = try session.resolveBrain(arguments, title)
        let summary = BrainResult(id, brain, in: session)
        return Result(asset: id, path: summary.path, brain: brain, actions: summary.actions, goals: summary.goals, warnings: summary.warnings)
    }
}

public enum BrainSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, BrainTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults, not the file's old values.
        public var brain: Brain
        public init(asset: AssetReference? = nil, path: String? = nil, brain: Brain) {
            self.asset = asset
            self.path = path
            self.brain = brain
        }
    }

    public static let id: CommandID = "brain.set"
    public static let title = "Set Brain"
    public static let doc = "Replaces a .brain file's whole contents and reimports it (NPCs running it while playing switch to it). Undoable. For a few changes, brain.edit is shorter. " + EditorBrainCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> BrainResult {
        let (id, _) = try session.resolveBrain(arguments, title)
        _ = try session.commands.require(session.applyBrain(arguments.brain, to: id, label: title), title)
        return BrainResult(id, arguments.brain, in: session)
    }
}

public enum BrainEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, BrainTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Action ids to delete.
        public var removeActions: [String]?
        /// Actions to add (a taken or empty id gets a fresh one).
        public var addActions: [BrainAction]?
        /// Action id → fields to change (any key of an action; `id` renames; null resets a key).
        public var updateActions: [String: JSONValue]?
        public var removeGoals: [String]?
        public var addGoals: [BrainGoal]?
        /// Goal id → fields to change.
        public var updateGoals: [String: JSONValue]?
        /// Blackboard keys to set (null removes one).
        public var blackboard: [String: JSONValue]?
        public var kind: BrainKind?
        public var tickRate: Double?
        public var momentum: Double?
        public var randomness: Double?
        public var speed: Double?
        public var turnSpeed: Double?
        public var replanInterval: Double?
        /// A preset to start from instead of the file's contents (the other changes apply on top).
        public var preset: BrainPreset?
        public init(asset: AssetReference? = nil, path: String? = nil, removeActions: [String]? = nil, addActions: [BrainAction]? = nil,
                    updateActions: [String: JSONValue]? = nil, removeGoals: [String]? = nil, addGoals: [BrainGoal]? = nil,
                    updateGoals: [String: JSONValue]? = nil, blackboard: [String: JSONValue]? = nil, kind: BrainKind? = nil,
                    tickRate: Double? = nil, momentum: Double? = nil, randomness: Double? = nil, speed: Double? = nil, turnSpeed: Double? = nil,
                    replanInterval: Double? = nil, preset: BrainPreset? = nil) {
            self.asset = asset
            self.path = path
            self.removeActions = removeActions
            self.addActions = addActions
            self.updateActions = updateActions
            self.removeGoals = removeGoals
            self.addGoals = addGoals
            self.updateGoals = updateGoals
            self.blackboard = blackboard
            self.kind = kind
            self.tickRate = tickRate
            self.momentum = momentum
            self.randomness = randomness
            self.speed = speed
            self.turnSpeed = turnSpeed
            self.replanInterval = replanInterval
            self.preset = preset
        }

        var edit: BrainEdit {
            BrainEdit(removeActions: removeActions, addActions: addActions, updateActions: updateActions, removeGoals: removeGoals,
                      addGoals: addGoals, updateGoals: updateGoals, blackboard: blackboard, kind: kind, tickRate: tickRate, momentum: momentum,
                      randomness: randomness, speed: speed, turnSpeed: turnSpeed, replanInterval: replanInterval)
        }
    }

    public static let id: CommandID = "brain.edit"
    public static let title = "Edit Brain"
    public static let doc = "Changes part of a .brain file in one undoable step, in this order: preset (replace everything first), removeActions, addActions, updateActions, removeGoals, addGoals, updateGoals, blackboard, then kind / tickRate / momentum / randomness / speed / turnSpeed / replanInterval. NPCs running it while playing pick up the change. Returns the actions, goals and warnings. Example: {\"addActions\": [{\"id\": \"flee\", \"considerations\": [{\"input\": \"@health\", \"curve\": \"polynomial\", \"invert\": true}], \"nodes\": [{\"id\": \"run\", \"type\": \"flee\", \"target\": \"perceivedTarget\"}]}], \"updateActions\": {\"attack\": {\"weight\": 1.5}}}. " + EditorBrainCommands.formatDoc
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> BrainResult {
        let (id, original) = try session.resolveBrain(arguments, title)
        let brain: Brain
        do { brain = try (arguments.preset.map(Brain.preset) ?? original).applying(arguments.edit) } catch {
            throw CommandError.failed("\(title): \(error)")
        }
        _ = try session.commands.require(session.applyBrain(brain, to: id, label: title), title)
        return BrainResult(id, brain, in: session)
    }
}

public enum BrainOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, BrainTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "brain.open"
    public static let title = "Open in Brain Builder"
    public static let doc = "Opens a .brain file in the editor's Brain tab (a form for its settings, actions, considerations and goals with each response curve drawn; a preview of what it would pick; while playing, a live debugger of the selected NPC: every score and consideration, the current action, the goal and plan, recent switches and what it perceives) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"brainBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveBrain(arguments, title)
        session.openBrain = id
        session.onOpenBrain?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum BrainExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One example by preset name (all when omitted).
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var about: String
        public var brain: Brain
    }

    public struct Result: Codable, Equatable, Sendable {
        public var examples: [Example]
    }

    public static let id: CommandID = "brain.examples"
    public static let title = "Brain Examples"
    public static let doc = "Returns warning-free .brain files to copy or adapt: " + BrainPreset.allCases.filter { $0 != .empty }.map { "\($0.rawValue) (\($0.summary))" }.joined(separator: "; ") + ". Pass `name` for one; brain.new {preset} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let all = BrainPreset.allCases.filter { $0 != .empty }.map { Example(name: $0.rawValue, about: $0.summary, brain: .preset($0)) }
        guard let name = arguments.name else { return Result(examples: all) }
        guard let found = all.first(where: { $0.name.lowercased() == name.lowercased() }) else {
            throw CommandError.failed("\(title): no example '\(name)' (\(all.map(\.name).joined(separator: ", ")))")
        }
        return Result(examples: [found])
    }
}

public enum BrainPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, BrainTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Blackboard values over the brain's own ({"seesTarget": true, "hunger": 80}).
        public var facts: [String: JSONValue]?
        /// Built-in inputs: {"@awareness": 0.6, "@distance": 4, "@health": 0.3}.
        public var inputs: [String: Double]?
        public init(asset: AssetReference? = nil, path: String? = nil, facts: [String: JSONValue]? = nil, inputs: [String: Double]? = nil) {
            self.asset = asset
            self.path = path
            self.facts = facts
            self.inputs = inputs
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var evaluation: BrainEvaluation
        /// "attack 0.95 = sees target 1.00 (1) × sure 0.77 (0.7)" per action (or goal).
        public var lines: [String]
        public var warnings: [String]
    }

    public static let id: CommandID = "brain.preview"
    public static let title = "Preview Brain"
    public static let doc = "What a .brain would pick without playing: scores every action (utility) or goal (goap) from `facts` (blackboard values over its own) and `inputs` (@awareness, @distance, @health…; @health defaults to 1), shows each consideration's input and score, the winning action, and for goap the goal and its plan (cost, states explored). No momentum, cooldowns or randomness. Read-only."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (_, brain) = try session.resolveBrain(arguments, title)
        let evaluation = brain.evaluate(facts: arguments.facts ?? [:], builtins: arguments.inputs ?? [:])
        return Result(evaluation: evaluation, lines: evaluation.scores.map(BrainPreviewCommand.line), warnings: session.brainWarnings(brain))
    }

    /// "attack 0.95 = sees target 1.00 (1) × sure 0.77 (0.7)".
    public static func line(_ score: BrainScore) -> String {
        var text = "\(score.id) " + String(format: "%.2f", score.score)
        if !score.considerations.isEmpty {
            text += " = " + score.considerations.map { "\($0.name) " + String(format: "%.2f", $0.score) + " (\(BrainSummary.format($0.value)))" }
                .joined(separator: " × ")
        }
        if !score.note.isEmpty { text += " [\(score.note)]" }
        return text
    }
}

public enum BrainAssignCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, BrainTarget {
        /// The entity that runs the brain (gets a BrainRunner if it has none).
        public var entity: EntityID
        public var asset: AssetReference?
        public var path: String?
        /// The entity target-based nodes aim at unless the blackboard names one.
        public var target: EntityID?
        /// Walking speed for this entity (0: the brain's or its trees').
        public var speed: Float?
        /// Seeds its random choices (0: from the entity).
        public var seed: Int?
        /// Starting blackboard values for this entity, as text: {"hunger": "50", "home": "0, 0, 4"}.
        public var blackboard: [String: String]?
        /// Also give it a Perception component (sight cone, hearing, memory) if it has none (default true).
        public var perception: Bool?
        public init(entity: EntityID, asset: AssetReference? = nil, path: String? = nil, target: EntityID? = nil, speed: Float? = nil,
                    seed: Int? = nil, blackboard: [String: String]? = nil, perception: Bool? = nil) {
            self.entity = entity
            self.asset = asset
            self.path = path
            self.target = target
            self.speed = speed
            self.seed = seed
            self.blackboard = blackboard
            self.perception = perception
        }
    }

    public static let id: CommandID = "brain.assign"
    public static let title = "Assign Brain"
    public static let doc = "Makes an entity run a .brain while playing: adds or updates its BrainRunner component (brain, optional target entity, speed, seed and blackboard overrides) and, unless `perception` is false, a Perception component (sight cone, hearing and memory; its findings fill the blackboard) as one undoable step. An entity with a BehaviorTreeRunner too runs only the tree. Give what it should notice (the player) a PerceptionTarget component."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveBrain(arguments, title)
        let world = session.world
        let entity = try world.require(arguments.entity)
        var runner = world.get(BrainRunner.self, for: entity) ?? BrainRunner()
        runner.brain = AssetReference(id).description
        if let target = arguments.target {
            _ = try world.require(target)
            runner.target = EntityRef(target)
        }
        if let speed = arguments.speed { runner.speed = speed }
        if let seed = arguments.seed { runner.seed = seed }
        for (key, value) in (arguments.blackboard ?? [:]).sorted(by: { $0.key < $1.key }) {
            if let i = runner.blackboard.firstIndex(where: { $0.key == key }) { runner.blackboard[i].value = value }
            else { runner.blackboard.append(BehaviorBlackboardEntry(key: key, value: value)) }
        }
        var commands: [any UndoCommand] = [try AddComponentCommand(entity, runner, in: world, label: title)]
        if arguments.perception ?? true, !world.has(Perception.self, for: entity) {
            commands.append(try AddComponentCommand(entity, Perception(), in: world, label: title))
        }
        try session.commands.check(session.perform(GroupCommand(title, commands)), title)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum BrainStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The entity (default: the selected one, else the first entity running a brain).
        public var entity: EntityID?
        public init(entity: EntityID? = nil) { self.entity = entity }
    }

    public struct Stimulus: Codable, Equatable, Sendable {
        /// The entity's name or id ("" for a sound with no known source).
        public var source: String
        public var sense: String
        public var awareness: Float
        public var position: Vec3
        public var seen: Bool
        public var tag: String
    }

    public struct Result: Codable, Equatable, Sendable {
        public var entity: EntityID?
        public var brain: String
        public var kind: String
        public var playing: Bool
        /// The running action ("" for none) and for how long.
        public var action: String
        public var actionSeconds: Double
        public var lastResult: String
        /// goap: the goal, the plan with the running step, its cost.
        public var goal: String
        public var plan: [String]
        public var planStep: Int
        public var planCost: Double
        /// "attack 0.95 = sees target 1.00 (1) × sure 0.77 (0.7)" per action (or goal), and the same as data.
        public var lines: [String]
        public var scores: [BrainScore]
        /// Recent switches: "12.40 s attack (decided)".
        public var history: [String]
        public var decisions: Int
        public var blackboard: [String: String]
        /// What its Perception sees, hears and remembers, most aware first.
        public var awareness: Float
        public var perceived: [Stimulus]
        public var problems: [String]
    }

    public static let id: CommandID = "brain.state"
    public static let title = "Brain State"
    public static let doc = "While playing, the live brain debugger: an NPC's last decision (every action's or goal's score with each consideration's input and score), the running action, the goap goal and plan with the step running, recent switches and why, the blackboard, and what its Perception perceives (each stimulus's source, sense, awareness, last known position). The Brain tab shows the same for the selected NPC."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let entity: Entity
        if let id = arguments.entity {
            entity = try world.require(id)
        } else if let selected = session.selection.primaryEntity(in: world), world.has(BrainRunner.self, for: selected) {
            entity = selected
        } else {
            var first: Entity?
            world.query(BrainRunner.self) { e, _ in if first == nil { first = e } }
            guard let first else { throw CommandError.failed("\(title): no entity has a BrainRunner") }
            entity = first
        }
        return result(for: entity, in: session)
    }

    /// The debugger's view of `entity` (also used by the Brain tab).
    static func result(for entity: Entity, in session: EditorSession) -> Result {
        let world = session.world
        let runner = world.get(BrainRunner.self, for: entity)
        let mind = world.brainState(of: entity)
        var blackboard: [String: String] = [:]
        for (key, value) in world.get(BehaviorTreeState.self, for: entity)?.blackboard ?? [:] { blackboard[key] = value.description }
        let perception = world.perceptionState(of: entity)
        let perceived = (perception?.stimuli ?? []).map { s in
            Stimulus(source: s.source.map { session.displayName(of: $0) } ?? "", sense: s.sense.rawValue, awareness: s.awareness, position: s.position,
                     seen: s.seen, tag: s.tag)
        }
        return Result(entity: world.id(of: entity), brain: runner?.brain ?? "", kind: mind?.kind ?? "", playing: session.isPlaying,
                      action: mind?.action ?? "", actionSeconds: mind?.actionTime ?? 0, lastResult: mind?.lastResult?.rawValue ?? "",
                      goal: mind?.goal ?? "", plan: mind?.plan ?? [], planStep: mind?.planStep ?? 0, planCost: mind?.planCost ?? 0,
                      lines: (mind?.scores ?? []).map(BrainPreviewCommand.line), scores: mind?.scores ?? [],
                      history: (mind?.history ?? []).map { String(format: "%.2f s ", $0.time) + ($0.action.isEmpty ? "(nothing)" : $0.action) + " (\($0.reason))" },
                      decisions: mind?.decisions ?? 0, blackboard: blackboard, awareness: perception?.awareness ?? 0, perceived: perceived,
                      problems: (mind?.problems ?? []) + (world.get(BehaviorTreeState.self, for: entity)?.problems ?? []))
    }
}
