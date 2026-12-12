import EditorCore
import Engine
import Foundation

// The Brain tab (Roadmap 7B): a form for a `.brain` file. The sidebar has a property grid for
// the brain's settings, then each action (and goap goal) with its considerations, with Add and
// Remove buttons; facts (set, preconditions, effects, conditions) and inline trees are listed and
// edited with brain.edit. The main area shows what the brain would pick (`brain.preview`, from
// its own blackboard) with every consideration's response curve, and while playing becomes the
// live debugger of the selected NPC running it (else the first one): its scores, current action,
// goal and plan, recent switches and what it perceives (`brain.state`). Every change is written
// to the file as one undo step.

protocol BrainFormTag { static var name: String { get } }
enum BrainSettingsTag: BrainFormTag { static let name = "Brain" }
enum BrainActionTag: BrainFormTag { static let name = "Action" }
enum BrainGoalTag: BrainFormTag { static let name = "Goal" }
enum BrainConsiderationTag: BrainFormTag { static let name = "Consideration" }

/// A section of the form: the part's JSON with every key.
struct BrainFormSection<Tag: BrainFormTag>: Component {
    static var componentName: String { Tag.name }
    var json: JSONValue
    init(json: JSONValue) { self.json = json }
    init(from decoder: any Decoder) throws { json = try JSONValue(from: decoder) }
    func encode(to encoder: any Encoder) throws { try json.encode(to: encoder) }
}

/// A consideration's response curve over 0…1, with the last input marked.
final class ResponseCurveView: Widget {
    var consideration: BrainConsideration { didSet { setNeedsDisplay() } }
    /// The input value to mark (nil: none).
    var marker: Double? { didSet { if marker != oldValue { setNeedsDisplay() } } }

    init(_ consideration: BrainConsideration, marker: Double? = nil, name: String = "responseCurve") {
        self.consideration = consideration
        self.marker = marker
        super.init(name: name)
        isHitTestable = false
    }

    override var acceptsFocus: Bool { false }
    override func measureContent(width: Float?) -> Vec2 { Vec2(160, 44) }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let radii = UICornerRadii(theme.smallCornerRadius)
        list.fillRect(frame, color: theme.fieldBackground, radii: radii)
        list.strokeRect(frame, color: theme.controlBorder, width: theme.borderWidth, radii: radii)
        let inner = UIRect(x: frame.x + 3, y: frame.y + 3, width: frame.width - 6, height: frame.height - 6)
        guard inner.width > 2, inner.height > 2 else { return }
        let columns = Int(inner.width.rounded(.down))
        for column in 0..<columns {
            let y = Float(consideration.response(Double(column) / Double(max(columns - 1, 1))))
            let top = inner.y + (1 - y) * (inner.height - 2)
            list.fillRect(UIRect(x: inner.x + Float(column), y: top, width: 1, height: 2), color: theme.accent)
        }
        if let marker {
            let x = Float(consideration.normalized(marker))
            list.fillRect(UIRect(x: inner.x + x * (inner.width - 1.5), y: inner.y, width: 1.5, height: inner.height), color: theme.textColor)
        }
    }
}

/// Edits one `.brain` file and debugs the NPCs running it.
@MainActor
public final class BrainWorkspace {
    public let session: EditorSession
    public let view: VStack
    /// The file being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    public private(set) var brain: Brain?
    /// The NPC the debugger showed last (nil: not playing, or none runs this brain).
    public private(set) var debugged: Entity?

    private let title = Label("Brain", role: .heading, name: "brainBuilderTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "brainBuilderSidebar")
    private let main = VStack(spacing: 4, padding: EdgeInsets(top: 10, left: 12, bottom: 10, right: 12), name: "brainBuilderMain")
    private let world = World()
    private var grids: [PropertyGrid] = []
    private var appliers: [Entity: (JSONValue) throws -> Void] = [:]
    private var pending: (brain: Brain, label: String)?
    private var shownRevision = -1
    private var lastDebug = Date.distantPast
    private var wasPlaying = false

    static let integerKeys: Set<String> = ["maxPlanLength", "maxPlanNodes"]

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 0, name: "brainBuilderWorkspace")
        layOutChrome()
        showEmpty()
    }

    // MARK: Opening

    /// Shows `id`; false if it isn't a `.brain` file.
    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard let assets = session.assets, let brain = assets.brainContents(of: id) else { return false }
        self.brain = brain
        asset = id
        pending = nil
        shownRevision = assets.revision(of: id)
        title.text = assets.record(id)?.fileName ?? "Brain"
        layOutForm()
        showMain()
        return true
    }

    public func close() {
        asset = nil
        brain = nil
        debugged = nil
        showEmpty()
    }

    /// Applies the form's pending edit, follows changes to the file and refreshes the debugger while playing. Call every frame.
    public func update() {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let pending {
            self.pending = nil
            commit(pending.brain, label: pending.label)
        }
        for grid in grids { grid.refresh() }
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            _ = open(asset)
            return
        }
        let playing = session.isPlaying
        if playing != wasPlaying || (playing && Date().timeIntervalSince(lastDebug) > 0.25) {
            wasPlaying = playing
            showMain()
        }
    }

    public var hasPendingEdit: Bool { pending != nil }

    // MARK: Layout

    private func layOutChrome() {
        let bar = HStack(spacing: 6, padding: EdgeInsets(top: 6, left: 10, bottom: 6, right: 10), name: "brainBuilderToolbar")
        title.style.shrink = 1
        title.icon = EditorIcons.named("lightbulb")
        bar.addChild(title)
        bar.addChild(Spacer())
        let closeButton = Button("Close", name: "brainBuilderClose") { [unowned self] in close() }
        closeButton.tooltip = "Stop editing this file"
        bar.addChild(closeButton)
        let mainScroll = ScrollView(main, name: "brainBuilderMainScroll")
        mainScroll.style.grow = 1
        mainScroll.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "brainBuilderSidebarScroll")
        scroll.style.width = 380
        let body = HStack(spacing: 0, alignment: .stretch, name: "brainBuilderBody", [mainScroll, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
    }

    private func showEmpty() {
        title.text = "Brain"
        clearForm()
        main.removeAllChildren()
        let note = Label("Double-click a .brain file in the Assets panel to edit it here, or make one with the Assets panel's New Brain "
                         + "(right-click) or brain.new.", role: .caption)
        note.wraps = true
        let new = Button("New Brain", role: .primary, name: "brainBuilderNew") { [unowned self] in
            if let id = session.run(BrainNewCommand.self, .init(preset: .guardian))?.asset { session.run(BrainOpenCommand.self, .init(asset: AssetReference(id))) }
        }
        new.command = BrainNewCommand.id.rawValue
        new.tooltip = "A utility guard: patrol, investigate, search, chase and attack"
        sidebar.addChildren([note, HStack(spacing: 6, [new, Spacer()])])
    }

    private func clearForm() {
        sidebar.removeAllChildren()
        for entity in appliers.keys { world.despawn(entity) }
        appliers.removeAll()
        grids.removeAll()
    }

    private func caption(_ text: String, role: LabelRole = .caption) -> Label {
        let label = Label(text, role: role)
        label.wraps = true
        return label
    }

    private func layOutForm() {
        clearForm()
        guard let brain else { return }
        // Presets.
        let presets = HStack(spacing: 4, [Label("Start from", role: .caption)])
        for preset in BrainPreset.allCases {
            let button = Button(preset.title, name: "brainBuilderPreset.\(preset.rawValue)") { [unowned self] in applyPreset(preset) }
            button.command = BrainEditCommand.id.rawValue
            button.tooltip = preset.summary
            presets.addChild(button)
        }
        sidebar.addChild(presets)
        // Settings.
        addGrid(BrainFormSection<BrainSettingsTag>(json: .object([
            "kind": .string(brain.kind), "tickRate": .double(brain.tickRate), "momentum": .double(brain.momentum),
            "randomness": .double(brain.randomness), "speed": .double(brain.speed), "turnSpeed": .double(brain.turnSpeed),
            "maxPlanLength": .int(Int64(brain.maxPlanLength)), "maxPlanNodes": .int(Int64(brain.maxPlanNodes)), "replanInterval": .double(brain.replanInterval),
        ]))) { [unowned self] json in
            guard var edited = self.brain else { return }
            edited.kind = string(json, "kind") ?? edited.kind
            edited.tickRate = number(json, "tickRate") ?? edited.tickRate
            edited.momentum = number(json, "momentum") ?? edited.momentum
            edited.randomness = number(json, "randomness") ?? edited.randomness
            edited.speed = number(json, "speed") ?? edited.speed
            edited.turnSpeed = number(json, "turnSpeed") ?? edited.turnSpeed
            edited.maxPlanLength = number(json, "maxPlanLength").map { Int($0) } ?? edited.maxPlanLength
            edited.maxPlanNodes = number(json, "maxPlanNodes").map { Int($0) } ?? edited.maxPlanNodes
            edited.replanInterval = number(json, "replanInterval") ?? edited.replanInterval
            stage(edited, "Edit Brain")
        }
        if !brain.blackboard.isEmpty { sidebar.addChild(caption("Blackboard: " + BrainSummary.facts(brain.blackboard))) }
        // Actions.
        sidebar.addChild(Separator())
        sidebar.addChild(caption("Actions (\(brain.actions.count))", role: .secondary))
        for (i, action) in brain.actions.enumerated() { actionSection(action, index: i) }
        let addAction = Button("Add Action", name: "brainBuilderAddAction") { [unowned self] in self.addAction() }
        addAction.command = BrainEditCommand.id.rawValue
        sidebar.addChild(HStack(spacing: 6, [addAction, Spacer()]))
        // Goals.
        if brain.brainKind == .goap || !brain.goals.isEmpty {
            sidebar.addChild(Separator())
            sidebar.addChild(caption("Goals (\(brain.goals.count))", role: .secondary))
            for (i, goal) in brain.goals.enumerated() { goalSection(goal, index: i) }
            let addGoal = Button("Add Goal", name: "brainBuilderAddGoal") { [unowned self] in
                guard var edited = self.brain else { return }
                edited.goals.append(BrainGoal(id: edited.uniqueID("goal"), conditions: ["done": .bool(true)]))
                stage(edited, "Add Goal")
            }
            addGoal.command = BrainEditCommand.id.rawValue
            sidebar.addChild(HStack(spacing: 6, [addGoal, Spacer()]))
        }
        sidebar.addChild(caption("Every change is saved to the file. Facts (set, preconditions, effects, conditions), curve points and inline trees "
                                 + "are edited with brain.edit. An NPC runs it with a BrainRunner component (brain.assign)."))
    }

    private func actionSection(_ action: BrainAction, index i: Int) {
        let remove = Button("Remove", name: "brainBuilderRemoveAction.\(action.id)") { [unowned self] in
            guard var edited = self.brain, edited.actions.indices.contains(i) else { return }
            edited.actions.remove(at: i)
            stage(edited, "Remove Action")
        }
        let line = caption(BrainSummary.line(action))
        line.style.shrink = 1
        sidebar.addChild(HStack(spacing: 6, [line, Spacer(), remove]))
        addGrid(BrainFormSection<BrainActionTag>(json: .object([
            "id": .string(action.id), "name": .string(action.name), "weight": .double(action.weight), "tree": .string(action.tree),
            "node": .string(action.node), "cost": .double(action.cost), "interruptible": .bool(action.interruptible), "cooldown": .double(action.cooldown),
        ]))) { [unowned self] json in
            guard var edited = self.brain, edited.actions.indices.contains(i) else { return }
            var a = edited.actions[i]
            a.id = string(json, "id") ?? a.id
            a.name = string(json, "name") ?? a.name
            a.weight = number(json, "weight") ?? a.weight
            a.tree = string(json, "tree") ?? a.tree
            a.node = string(json, "node") ?? a.node
            a.cost = number(json, "cost") ?? a.cost
            if case .bool(let b)? = field(json, "interruptible") { a.interruptible = b }
            a.cooldown = number(json, "cooldown") ?? a.cooldown
            edited.actions[i] = a
            stage(edited, "Edit Action")
        }
        considerations(action.considerations, owner: action.id, get: { $0.actions.indices.contains(i) ? $0.actions[i].considerations : [] },
                       set: { brain, list in if brain.actions.indices.contains(i) { brain.actions[i].considerations = list } })
    }

    private func goalSection(_ goal: BrainGoal, index i: Int) {
        let remove = Button("Remove", name: "brainBuilderRemoveGoal.\(goal.id)") { [unowned self] in
            guard var edited = self.brain, edited.goals.indices.contains(i) else { return }
            edited.goals.remove(at: i)
            stage(edited, "Remove Goal")
        }
        let line = caption(BrainSummary.line(goal))
        line.style.shrink = 1
        sidebar.addChild(HStack(spacing: 6, [line, Spacer(), remove]))
        addGrid(BrainFormSection<BrainGoalTag>(json: .object([
            "id": .string(goal.id), "name": .string(goal.name), "priority": .double(goal.priority), "loop": .bool(goal.loop),
        ]))) { [unowned self] json in
            guard var edited = self.brain, edited.goals.indices.contains(i) else { return }
            edited.goals[i].id = string(json, "id") ?? goal.id
            edited.goals[i].name = string(json, "name") ?? goal.name
            edited.goals[i].priority = number(json, "priority") ?? goal.priority
            if case .bool(let b)? = field(json, "loop") { edited.goals[i].loop = b }
            stage(edited, "Edit Goal")
        }
        considerations(goal.considerations, owner: goal.id, get: { $0.goals.indices.contains(i) ? $0.goals[i].considerations : [] },
                       set: { brain, list in if brain.goals.indices.contains(i) { brain.goals[i].considerations = list } })
    }

    private func considerations(_ list: [BrainConsideration], owner: String, get: @escaping (Brain) -> [BrainConsideration],
                                set: @escaping (inout Brain, [BrainConsideration]) -> Void) {
        for (k, c) in list.enumerated() {
            let remove = Button("Remove", name: "brainBuilderRemoveConsideration.\(owner).\(k)") { [unowned self] in
                guard var edited = self.brain else { return }
                var items = get(edited)
                guard items.indices.contains(k) else { return }
                items.remove(at: k)
                set(&edited, items)
                stage(edited, "Remove Consideration")
            }
            let curve = ResponseCurveView(c, name: "brainBuilderCurve.\(owner).\(k)")
            curve.style.grow = 1
            sidebar.addChild(HStack(spacing: 6, [Label("× \(c.title)", role: .caption), curve, remove]))
            addGrid(BrainFormSection<BrainConsiderationTag>(json: .object([
                "name": .string(c.name), "input": .string(c.input), "min": .double(c.min), "max": .double(c.max), "curve": .string(c.curve),
                "slope": .double(c.slope), "exponent": .double(c.exponent), "shift": .double(c.shift), "offset": .double(c.offset),
                "threshold": .double(c.threshold), "invert": .bool(c.invert), "target": .string(c.target),
            ]))) { [unowned self] json in
                guard var edited = self.brain else { return }
                var items = get(edited)
                guard items.indices.contains(k) else { return }
                var e = items[k]
                e.name = string(json, "name") ?? e.name
                e.input = string(json, "input") ?? e.input
                e.min = number(json, "min") ?? e.min
                e.max = number(json, "max") ?? e.max
                e.curve = string(json, "curve") ?? e.curve
                e.slope = number(json, "slope") ?? e.slope
                e.exponent = number(json, "exponent") ?? e.exponent
                e.shift = number(json, "shift") ?? e.shift
                e.offset = number(json, "offset") ?? e.offset
                e.threshold = number(json, "threshold") ?? e.threshold
                if case .bool(let b)? = field(json, "invert") { e.invert = b }
                e.target = string(json, "target") ?? e.target
                items[k] = e
                set(&edited, items)
                stage(edited, "Edit Consideration")
            }
        }
        let add = Button("Add Consideration", name: "brainBuilderAddConsideration.\(owner)") { [unowned self] in
            guard var edited = self.brain else { return }
            set(&edited, get(edited) + [BrainConsideration(name: "awareness", input: BrainInput.awareness.rawValue)])
            stage(edited, "Add Consideration")
        }
        add.command = BrainEditCommand.id.rawValue
        add.tooltip = "Another factor of the score: an input through a response curve"
        sidebar.addChild(HStack(spacing: 6, [add, Spacer()]))
    }

    private func addGrid<C: Component>(_ section: C, apply: @escaping (JSONValue) throws -> Void) {
        let entity = world.spawn(section)
        let grid = PropertyGrid(world: world, name: "brainBuilderGrid.\(grids.count)")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 110
        grid.entity = entity
        grid.command = BrainEditCommand.id.rawValue
        grid.stringChoices = { [unowned self] _, path in choices(for: path) }
        grid.onFieldEdit = { [unowned self] edit in
            do { try world.setField(edit.path, of: C.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Brain \(edit.path): \(error)")
                return
            }
            guard edit.phase == .ended, let json = world.get(C.self, for: entity).flatMap({ try? AssetJSON.value($0) }) else { return }
            do { try appliers[entity]?(json) } catch { session.log.error("Brain \(edit.path): \(error)") }
        }
        appliers[entity] = apply
        grids.append(grid)
        sidebar.addChild(grid)
    }

    /// Dropdown options for enum fields.
    private func choices(for path: String) -> [String]? {
        switch path {
        case "kind": return BrainKind.allCases.map(\.rawValue)
        case "curve": return ResponseCurveType.allCases.map(\.rawValue)
        case "tree": return [""] + (session.assets?.behaviorTreeReferences().map(\.description) ?? [])
        default: return nil
        }
    }

    private func field(_ json: JSONValue, _ key: String) -> JSONValue? {
        guard case .object(let fields) = json else { return nil }
        return fields[key]
    }
    private func number(_ json: JSONValue, _ key: String) -> Double? { field(json, key).flatMap(BehaviorJSON.number) }
    private func string(_ json: JSONValue, _ key: String) -> String? {
        guard case .string(let s)? = field(json, key) else { return nil }
        return s
    }

    private func stage(_ edited: Brain, _ label: String) { pending = (edited, label) }

    /// Replaces the brain with a preset (applied on the next `update`, one undo step).
    public func applyPreset(_ preset: BrainPreset) { stage(.preset(preset), "Brain Preset") }

    /// Adds an action that waits a second (applied on the next `update`).
    public func addAction() {
        guard var edited = brain else { return }
        edited.actions.append(BrainAction(id: edited.uniqueID("action"), weight: 0.5, nodes: [BehaviorNode("wait", .wait, ["seconds": .int(1)])]))
        stage(edited, "Add Action")
    }

    /// The main area's text (the preview or the live debugger), for tests and tools.
    public var shownText: [String] {
        func collect(_ widget: Widget) -> [String] {
            var lines: [String] = []
            if let label = widget as? Label { lines.append(label.text) }
            if let bar = widget as? ProgressBar, let text = bar.text { lines.append(text) }
            for child in widget.children { lines += collect(child) }
            return lines
        }
        return collect(main)
    }

    private func commit(_ edited: Brain, label: String) {
        guard let asset, session.applyBrain(edited, to: asset, label: label) != nil else { return }
        _ = open(asset)
    }

    // MARK: Preview and debugger

    /// The NPC the debugger shows: the selected one running this brain, else the first one.
    private func debugEntity() -> Entity? {
        guard session.isPlaying, let asset, let assets = session.assets else { return nil }
        let world = session.world
        func runsThis(_ e: Entity) -> Bool {
            guard let runner = world.get(BrainRunner.self, for: e) else { return false }
            return assets.brainID(for: runner.brain) == asset
        }
        if let selected = session.selection.primaryEntity(in: world), runsThis(selected) { return selected }
        var first: Entity?
        world.query(BrainRunner.self) { e, _ in if first == nil, runsThis(e) { first = e } }
        return first
    }

    private func showMain() {
        lastDebug = Date()
        main.removeAllChildren()
        guard let brain else { return }
        main.addChild(Label("\(brain.brainKind == .goap ? "Goal-oriented (goap)" : "Utility") brain: \(brain.actions.count) actions"
                            + (brain.goals.isEmpty ? "" : ", \(brain.goals.count) goals"), role: .secondary, name: "brainBuilderSummary"))
        for warning in session.brainWarnings(brain) { main.addChild(caption("⚠ " + warning)) }
        main.addChild(Separator())
        debugged = debugEntity()
        if let entity = debugged {
            showDebugger(BrainStateCommand.result(for: entity, in: session), brain: brain)
        } else {
            if session.isPlaying { main.addChild(caption("No NPC runs this brain in the play world.")) }
            showPreview(brain.evaluate(), brain: brain)
        }
    }

    private func scoreRows(_ scores: [BrainScore], brain: Brain, current: String) {
        let best = max(scores.map(\.score).max() ?? 0, 1)
        for score in scores {
            let bar = ProgressBar(value: Float(score.score / best), name: "brainBuilderScore.\(score.id)")
            bar.text = (score.id == current ? "▶ " : "") + score.id + String(format: "  %.2f", score.score) + (score.note.isEmpty ? "" : "  (\(score.note))")
            bar.style.height = 18
            main.addChild(bar)
            let considerations = brain.action(score.id)?.considerations ?? brain.goal(score.id)?.considerations ?? []
            for (k, part) in score.considerations.enumerated() {
                let line = Label("   × \(part.name) " + String(format: "%.2f", part.score) + " (input \(BrainSummary.format(part.value)))", role: .caption)
                line.style.shrink = 1
                var row: [Widget] = [line, Spacer()]
                if considerations.indices.contains(k) {
                    let curve = ResponseCurveView(considerations[k], marker: part.value, name: "brainBuilderDebugCurve.\(score.id).\(k)")
                    curve.style.width = 120
                    curve.style.height = 30
                    row.append(curve)
                }
                main.addChild(HStack(spacing: 6, row))
            }
        }
    }

    private func showPreview(_ evaluation: BrainEvaluation, brain: Brain) {
        main.addChild(Label("Preview: what it picks from its starting blackboard", role: .secondary))
        main.addChild(caption("Picks: \(evaluation.action.isEmpty ? "nothing" : evaluation.action)"
                              + (evaluation.goal.isEmpty ? "" : " · goal \(evaluation.goal), plan \(evaluation.plan.joined(separator: " › ")) (cost \(BrainSummary.format(evaluation.planCost)))")
                              + ". brain.preview takes other blackboard values and inputs; play the scene to debug a running NPC."))
        scoreRows(evaluation.scores, brain: brain, current: brain.brainKind == .goap ? evaluation.goal : evaluation.action)
    }

    private func showDebugger(_ state: BrainStateCommand.Result, brain: Brain) {
        let name = debugged.map { session.displayName(of: $0) } ?? "NPC"
        main.addChild(Label("Live: \(name)", role: .secondary, name: "brainBuilderLive"))
        var line = "Doing: \(state.action.isEmpty ? "nothing" : state.action)" + (state.action.isEmpty ? "" : String(format: " for %.1f s", state.actionSeconds))
        if !state.goal.isEmpty {
            let plan = state.plan.enumerated().map { $0.offset == state.planStep ? "[\($0.element)]" : $0.element }.joined(separator: " › ")
            line += " · goal \(state.goal): \(plan) (cost \(BrainSummary.format(state.planCost)))"
        }
        main.addChild(caption(line, role: .body))
        scoreRows(state.scores, brain: brain, current: state.kind == BrainKind.goap.rawValue ? state.goal : state.action)
        main.addChild(Separator())
        main.addChild(caption(String(format: "Perception: awareness %.2f", state.awareness), role: .secondary))
        for s in state.perceived {
            main.addChild(caption(String(format: "  %@ %@ %.2f", s.source.isEmpty ? (s.tag.isEmpty ? "noise" : s.tag) : s.source, s.sense, s.awareness)
                                  + (s.seen ? " · in sight" : "") + String(format: " · at %.1f, %.1f, %.1f", s.position.x, s.position.y, s.position.z)))
        }
        main.addChild(Separator())
        main.addChild(caption("Recent switches", role: .secondary))
        for entry in state.history.suffix(8).reversed() { main.addChild(caption("  " + entry)) }
        for problem in state.problems { main.addChild(caption("⚠ " + problem)) }
    }
}
