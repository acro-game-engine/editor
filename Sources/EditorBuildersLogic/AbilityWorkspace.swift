import EditorCore
import Engine
import Foundation

// The Ability tab: a form for an `.ability` (or `.aura`) file. The sidebar has a property grid
// per part of the file: the ability's settings (school, cost, cooldown, charges, GCD, cast time,
// channel, range, targeting, projectile…), each cost, effect, requirement and aura (with its
// modifiers and tick effects), with Add and Remove buttons. The main area shows a simulated
// preview (`ability.preview`): the combat log of casting it at a target dummy, with the totals.
// Every change is written to the file as one undo step and the preview runs again.

/// The names of the form's sections (each a proxy component the grid shows).
protocol AbilityFormTag { static var name: String { get } }
enum AbilityCoreTag: AbilityFormTag { static let name = "Ability" }
enum AbilityCostTag: AbilityFormTag { static let name = "Cost" }
enum AbilityEffectTag: AbilityFormTag { static let name = "Effect" }
enum AbilityRequirementTag: AbilityFormTag { static let name = "Requirement" }
enum AbilityAuraTag: AbilityFormTag { static let name = "Aura" }
enum AbilityModifierTag: AbilityFormTag { static let name = "Modifier" }
enum AbilityTickTag: AbilityFormTag { static let name = "Tick" }
enum AbilityProjectileTag: AbilityFormTag { static let name = "Projectile" }

/// A section of the form: the part's JSON with every key (defaults included).
struct AbilityFormSection<Tag: AbilityFormTag>: Component {
    static var componentName: String { Tag.name }
    var json: JSONValue
    init(json: JSONValue) { self.json = json }
    init(from decoder: any Decoder) throws { json = try JSONValue(from: decoder) }
    func encode(to encoder: any Encoder) throws { try json.encode(to: encoder) }
}

/// Edits one `.ability` or `.aura` file.
@MainActor
public final class AbilityWorkspace {
    public let session: EditorSession
    public let view: VStack
    /// The file being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    public private(set) var ability: AbilityDefinition?
    public private(set) var aura: AuraDefinition?
    /// The last preview (`ability.preview`).
    public private(set) var preview: AbilityPreviewCommand.Result?

    private let title = Label("Ability", role: .heading, name: "abilityBuilderTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "abilityBuilderSidebar")
    private let main = VStack(spacing: 4, padding: EdgeInsets(top: 10, left: 12, bottom: 10, right: 12), name: "abilityBuilderPreview")
    private let previewButton = Button("Preview", role: .primary, name: "abilityBuilderPreviewButton")
    private let world = World()
    private var grids: [PropertyGrid] = []
    /// Per form entity: how its JSON goes back into the file.
    private var appliers: [Entity: (JSONValue) throws -> Void] = [:]
    private var pending: (ability: AbilityDefinition?, aura: AuraDefinition?, label: String)?
    private var shownRevision = -1

    /// Fields that are whole numbers (everything else edits as a decimal).
    static let integerKeys: Set<String> = ["charges", "ticks", "maxTargets", "stacks", "count", "rank", "maxStacks", "priority", "level"]

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 0, name: "abilityBuilderWorkspace")
        layOutChrome()
        showEmpty()
    }

    // MARK: Opening

    /// Shows `id` (an `.ability` or `.aura` file); false if it isn't one.
    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard let assets = session.assets else { return false }
        if let ability = assets.abilityContents(of: id) {
            self.ability = ability
            aura = nil
        } else if let aura = assets.auraContents(of: id) {
            self.aura = aura
            ability = nil
        } else {
            return false
        }
        asset = id
        pending = nil
        shownRevision = assets.revision(of: id)
        title.text = assets.record(id)?.fileName ?? "Ability"
        previewButton.isEnabled = ability != nil
        layOutForm()
        runPreview()
        return true
    }

    public func close() {
        asset = nil
        ability = nil
        aura = nil
        showEmpty()
    }

    /// Applies the form's pending edit and follows changes to the file (undo, MCP). Call every frame.
    public func update() {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let pending {
            self.pending = nil
            commit(pending.ability, pending.aura, label: pending.label)
        }
        for grid in grids { grid.refresh() }
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            _ = open(asset)
        }
    }

    public var hasPendingEdit: Bool { pending != nil }

    // MARK: Layout

    private func layOutChrome() {
        let bar = HStack(spacing: 6, padding: EdgeInsets(top: 6, left: 10, bottom: 6, right: 10), name: "abilityBuilderToolbar")
        title.style.shrink = 1
        title.icon = EditorIcons.named("sparkles")
        bar.addChild(title)
        bar.addChild(Spacer())
        previewButton.action = { [unowned self] in runPreview() }
        previewButton.command = AbilityPreviewCommand.id.rawValue
        previewButton.tooltip = "Cast it at a target dummy 10 m away and show the combat log"
        bar.addChild(previewButton)
        let closeButton = Button("Close", name: "abilityBuilderClose") { [unowned self] in close() }
        closeButton.tooltip = "Stop editing this file"
        bar.addChild(closeButton)
        let mainScroll = ScrollView(main, name: "abilityBuilderPreviewScroll")
        mainScroll.style.grow = 1
        mainScroll.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "abilityBuilderSidebarScroll")
        scroll.style.width = 380
        let body = HStack(spacing: 0, alignment: .stretch, name: "abilityBuilderBody", [mainScroll, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
    }

    private func showEmpty() {
        title.text = "Ability"
        previewButton.isEnabled = false
        clearForm()
        main.removeAllChildren()
        let note = Label("Double-click an .ability or .aura file in the Assets panel to edit it here, or make one with the Assets panel's "
                         + "New Ability (right-click) or ability.new.", role: .caption)
        note.wraps = true
        let new = Button("New Ability", role: .primary, name: "abilityBuilderNew") { [unowned self] in
            if let id = session.run(AbilityNewCommand.self, .init())?.asset { session.run(AbilityOpenCommand.self, .init(asset: AssetReference(id))) }
        }
        new.command = AbilityNewCommand.id.rawValue
        sidebar.addChildren([note, HStack(spacing: 6, [new, Spacer()])])
    }

    private func clearForm() {
        sidebar.removeAllChildren()
        for entity in appliers.keys { world.despawn(entity) }
        appliers.removeAll()
        grids.removeAll()
    }

    private func heading(_ text: String) -> Label {
        let label = Label(text, role: .secondary)
        label.wraps = true
        return label
    }

    private func layOutForm() {
        clearForm()
        if let ability { layOut(ability) } else if let aura { layOut(aura) }
        let note = Label("Every change is saved to the file. Units cast it with world.cast(path, by:target:) or the Cast Ability visual script node.",
                         role: .caption, name: "abilityBuilderNote")
        note.wraps = true
        sidebar.addChild(note)
    }

    private func layOut(_ ability: AbilityDefinition) {
        // Settings: everything but the lists.
        var core = full(ability)
        if case .object(var fields) = core {
            for key in ["cost", "effects", "auras", "requirements", "ranks", "projectile"] { fields[key] = nil }
            core = .object(fields)
        }
        addGrid(AbilityFormSection<AbilityCoreTag>(json: core)) { [unowned self] json in
            var edited = try decode(AbilityDefinition.self, json)
            let current = self.ability ?? edited
            edited.cost = current.cost
            edited.effects = current.effects
            edited.auras = current.auras
            edited.requirements = current.requirements
            edited.ranks = current.ranks
            edited.projectile = current.projectile
            stage(edited, "Edit Ability")
        }
        // Projectile.
        let projectileToggle = Checkbox("Projectile", name: "abilityBuilderProjectile")
        projectileToggle.isOn = ability.projectile != nil
        projectileToggle.tooltip = "The effects fly to the target as a missile first"
        projectileToggle.onChange = { [unowned self] on in
            guard var edited = self.ability else { return }
            edited.projectile = on ? AbilityProjectile() : nil
            stage(edited, on ? "Add Projectile" : "Remove Projectile")
        }
        sidebar.addChild(projectileToggle)
        if let projectile = ability.projectile {
            addGrid(AbilityFormSection<AbilityProjectileTag>(json: full(projectile))) { [unowned self] json in
                guard var edited = self.ability else { return }
                edited.projectile = try decode(AbilityProjectile.self, json)
                stage(edited, "Edit Projectile")
            }
        }
        // Lists.
        list("Costs", ability.cost, tag: AbilityCostTag.self, describe: { "\($0.amount) \($0.pool)" }, add: AbilityCost(pool: "mana", amount: 10),
             get: { $0.cost }, set: { $0.cost = $1 })
        list("Effects", ability.effects, tag: AbilityEffectTag.self, describe: \.summary, add: AbilityEffect.damage(10),
             get: { $0.effects }, set: { $0.effects = $1 })
        list("Requirements", ability.requirements, tag: AbilityRequirementTag.self, describe: \.summary,
             add: AbilityRequirement(pool: "comboPoints", min: 1), get: { $0.requirements }, set: { $0.requirements = $1 })
        sidebar.addChild(Separator())
        sidebar.addChild(heading("Auras (\(ability.auras.count))"))
        for (i, aura) in ability.auras.enumerated() {
            auraSection(aura, label: aura.summaryLine, remove: { $0.auras.remove(at: i) }) { edited, change in edited.auras[i] = change }
        }
        let addAura = Button("Add Aura", name: "abilityBuilderAddAura") { [unowned self] in
            guard var edited = self.ability else { return }
            let ids = edited.auras.map(\.id)
            var id = "aura", n = 2
            while ids.contains(id) { id = "aura\(n)"; n += 1 }
            edited.auras.append(AuraDefinition(id: id, name: id.capitalized, duration: 10))
            stage(edited, "Add Aura")
        }
        addAura.command = AbilityEditCommand.id.rawValue
        sidebar.addChild(HStack(spacing: 6, [addAura, Spacer()]))
        if !ability.ranks.isEmpty {
            sidebar.addChild(Separator())
            sidebar.addChild(heading("Ranks: \(ability.maxRank) (edit with ability.edit {ranks})"))
            for (i, rank) in ability.ranks.enumerated() {
                let amounts = (rank.amounts ?? []).map { $0.map { AbilityFormat.number($0) } ?? "–" }.joined(separator: ", ")
                let line = Label("Rank \(i + 2): level \(rank.level)" + (amounts.isEmpty ? "" : ", amounts \(amounts)"), role: .caption)
                line.wraps = true
                sidebar.addChild(line)
            }
        }
    }

    private func layOut(_ aura: AuraDefinition) {
        auraSection(aura, label: aura.summaryLine, remove: nil) { [unowned self] _, change in
            // A .aura file: the change is the file.
            self.aura = change
        }
    }

    /// An aura's grid, its modifiers and tick effects. `apply` writes a changed aura into the ability.
    private func auraSection(_ aura: AuraDefinition, label: String, remove: ((inout AbilityDefinition) -> Void)?,
                             apply: @escaping (inout AbilityDefinition, AuraDefinition) -> Void) {
        let row = HStack(spacing: 6, [heading(label), Spacer()])
        if let remove {
            let button = Button("Remove", name: "abilityBuilderRemoveAura.\(aura.id)") { [unowned self] in
                guard var edited = self.ability else { return }
                remove(&edited)
                stage(edited, "Remove Aura")
            }
            row.addChild(button)
        }
        sidebar.addChild(row)
        func change(_ body: @escaping (inout AuraDefinition) throws -> Void, _ label: String) -> (JSONValue?) throws -> Void {
            { [unowned self] _ in
                if var edited = self.ability {
                    guard let index = edited.auras.firstIndex(where: { $0.id == aura.id }) else { return }
                    var changed = edited.auras[index]
                    try body(&changed)
                    apply(&edited, changed)
                    stage(edited, label)
                } else if var file = self.aura {
                    try body(&file)
                    stageAura(file, label)
                }
            }
        }
        var json = full(aura)
        if case .object(var fields) = json {
            fields["modifiers"] = nil
            fields["tick"] = nil
            json = .object(fields)
        }
        addGrid(AbilityFormSection<AbilityAuraTag>(json: json)) { [unowned self] json in
            var edited = try decode(AuraDefinition.self, json)
            edited.modifiers = aura.modifiers
            edited.tick = aura.tick
            try change({ $0 = edited }, "Edit Aura")(nil)
        }
        for (i, modifier) in aura.modifiers.enumerated() {
            let remove = Button("Remove", name: "abilityBuilderRemoveModifier.\(aura.id).\(i)") {
                try? change({ $0.modifiers.remove(at: i) }, "Remove Modifier")(nil)
            }
            sidebar.addChild(HStack(spacing: 6, [Label("Modifier \(i + 1)", role: .caption), Spacer(), remove]))
            addGrid(AbilityFormSection<AbilityModifierTag>(json: full(modifier))) { [unowned self] json in
                let edited = try decode(AuraModifier.self, json)
                try change({ $0.modifiers[i] = edited }, "Edit Modifier")(nil)
            }
        }
        for (i, effect) in aura.tick.enumerated() {
            let remove = Button("Remove", name: "abilityBuilderRemoveTick.\(aura.id).\(i)") {
                try? change({ $0.tick.remove(at: i) }, "Remove Tick")(nil)
            }
            sidebar.addChild(HStack(spacing: 6, [Label("Every period: \(effect.summary)", role: .caption), Spacer(), remove]))
            addGrid(AbilityFormSection<AbilityTickTag>(json: full(effect))) { [unowned self] json in
                let edited = try decode(AbilityEffect.self, json)
                try change({ $0.tick[i] = edited }, "Edit Tick")(nil)
            }
        }
        let addModifier = Button("Add Modifier", name: "abilityBuilderAddModifier.\(aura.id)") {
            try? change({ $0.modifiers.append(AuraModifier(stat: "moveSpeed", kind: .percent, value: -30)) }, "Add Modifier")(nil)
        }
        let addTick = Button("Add Tick", name: "abilityBuilderAddTick.\(aura.id)") {
            try? change({ a in
                a.tick.append(.damage(5))
                if a.period <= 0 { a.period = 2 }
            }, "Add Tick")(nil)
        }
        addModifier.tooltip = "A stat modifier while the aura is on (a percent on moveSpeed slows)"
        addTick.tooltip = "Damage, heal or resource every period (damage or heal over time)"
        sidebar.addChild(HStack(spacing: 6, [addModifier, addTick, Spacer()]))
    }

    private func list<T: Codable, Tag: AbilityFormTag>(_ name: String, _ items: [T], tag: Tag.Type, describe: @escaping (T) -> String, add: T,
                                                     get: @escaping (AbilityDefinition) -> [T], set: @escaping (inout AbilityDefinition, [T]) -> Void) {
        sidebar.addChild(Separator())
        sidebar.addChild(heading("\(name) (\(items.count))"))
        for (i, item) in items.enumerated() {
            let remove = Button("Remove", name: "abilityBuilderRemove\(Tag.name).\(i)") { [unowned self] in
                guard var edited = self.ability else { return }
                var list = get(edited)
                guard list.indices.contains(i) else { return }
                list.remove(at: i)
                set(&edited, list)
                stage(edited, "Remove \(Tag.name)")
            }
            let label = Label("\(i + 1): \(describe(item))", role: .caption)
            label.style.shrink = 1
            sidebar.addChild(HStack(spacing: 6, [label, Spacer(), remove]))
            addGrid(AbilityFormSection<Tag>(json: full(item))) { [unowned self] json in
                guard var edited = self.ability else { return }
                var list = get(edited)
                guard list.indices.contains(i) else { return }
                list[i] = try decode(T.self, json)
                set(&edited, list)
                stage(edited, "Edit \(Tag.name)")
            }
        }
        let addButton = Button("Add \(Tag.name)", name: "abilityBuilderAdd\(Tag.name)") { [unowned self] in
            guard var edited = self.ability else { return }
            set(&edited, get(edited) + [add])
            stage(edited, "Add \(Tag.name)")
        }
        addButton.command = AbilityEditCommand.id.rawValue
        sidebar.addChild(HStack(spacing: 6, [addButton, Spacer()]))
    }

    private func addGrid<C: Component>(_ section: C, apply: @escaping (JSONValue) throws -> Void) {
        let entity = world.spawn(section)
        let grid = PropertyGrid(world: world, name: "abilityBuilderGrid.\(grids.count)")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 130
        grid.entity = entity
        grid.command = AbilityEditCommand.id.rawValue
        grid.stringChoices = { _, path in Self.choices(for: path) }
        grid.onFieldEdit = { [unowned self] edit in
            do { try world.setField(edit.path, of: C.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Ability \(edit.path): \(error)")
                return
            }
            guard edit.phase == .ended, let json = try? AssetJSON.value(world.get(C.self, for: entity)) else { return }
            do { try appliers[entity]?(json) } catch { session.log.error("Ability \(edit.path): \(error)") }
        }
        appliers[entity] = apply
        grids.append(grid)
        sidebar.addChild(grid)
    }

    /// Dropdown options for enum fields, by the field's name.
    static func choices(for path: String) -> [String]? {
        if path == "targeting.type" { return AbilityTargetType.allCases.map(\.rawValue) }
        switch path.split(separator: ".").last.map(String.init) ?? path {
        case "type": return AbilityEffectType.allCases.map(\.rawValue)
        case "affects": return [""] + AbilityAffects.allCases.map(\.rawValue)
        case "on": return AbilityEffectTarget.allCases.map(\.rawValue)
        case "to": return TeleportDestination.allCases.map(\.rawValue)
        case "refresh": return AuraRefresh.allCases.map(\.rawValue)
        case "stacking": return AuraStacking.allCases.map(\.rawValue)
        case "crowdControl": return [""] + CrowdControl.allCases.map(\.rawValue)
        case "kind": return StatModifierKind.allCases.map(\.rawValue)
        case "mode": return PetMode.allCases.map(\.rawValue)
        default: return nil
        }
    }

    // MARK: Edits

    /// `value` as JSON with every key (whole-number fields as integers, the rest as decimals).
    private func full<T: Encodable>(_ value: T) -> JSONValue {
        func fix(_ value: JSONValue, key: String) -> JSONValue {
            switch value {
            case .int(let n) where !Self.integerKeys.contains(key): return .double(Double(n))
            case .object(let fields): return .object(Dictionary(uniqueKeysWithValues: fields.map { ($0.key, fix($0.value, key: $0.key)) }))
            case .array(let items): return .array(items.map { fix($0, key: key) })
            default: return value
            }
        }
        return (try? AbilityFormat.fullJSON(value)).map { fix($0, key: "") } ?? .object([:])
    }

    private func decode<T: Decodable>(_ type: T.Type, _ json: JSONValue) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(json))
    }

    private func stage(_ edited: AbilityDefinition, _ label: String) { pending = (edited, nil, label) }
    private func stageAura(_ edited: AuraDefinition, _ label: String) { pending = (nil, edited, label) }

    private func commit(_ edited: AbilityDefinition?, _ editedAura: AuraDefinition?, label: String) {
        guard let asset else { return }
        if let edited {
            guard session.applyAbility(edited, to: asset, label: label) != nil else { return }
        } else if let editedAura {
            guard session.applyAura(editedAura, to: asset, label: label) != nil else { return }
        }
        _ = open(asset)
    }

    // MARK: Preview

    /// Runs `ability.preview` on the open ability and shows its timeline.
    public func runPreview() {
        main.removeAllChildren()
        guard let asset, let assets = session.assets else { return }
        let path = assets.path(of: asset) ?? ""
        if let ability {
            main.addChild(Label(ability.name.isEmpty ? path : ability.name, role: .heading))
            let summaryLine = Label(ability.summaryLine, role: .secondary)
            summaryLine.wraps = true
            main.addChild(summaryLine)
            let result = AbilityPreviewCommand.simulate(ability, key: path, arguments: .init(), assets: { [weak session] in session?.assets },
                                                        warnings: session.abilityWarnings(ability, path: path))
            preview = result
            show(result)
        } else if let aura {
            main.addChild(Label(aura.displayName, role: .heading))
            let line = Label(aura.summaryLine, role: .secondary)
            line.wraps = true
            main.addChild(line)
            for problem in aura.problems() { main.addChild(warningLabel(problem)) }
        }
    }

    private func warningLabel(_ text: String) -> Label {
        let label = Label("⚠ " + text, role: .caption)
        label.wraps = true
        return label
    }

    private func show(_ result: AbilityPreviewCommand.Result) {
        main.addChild(Separator())
        main.addChild(Label("Preview: cast at a target dummy 10 m away", role: .secondary))
        let summary = Label(result.summary + (result.aurasApplied.isEmpty ? "" : " · auras: " + result.aurasApplied.joined(separator: ", ")),
                            role: .secondary, name: "abilityBuilderPreviewSummary")
        summary.wraps = true
        main.addChild(summary)
        for failure in result.failures { main.addChild(warningLabel("Couldn't cast at \(failure)")) }
        for warning in result.warnings { main.addChild(warningLabel(warning)) }
        main.addChild(Separator())
        for line in result.timeline.prefix(200) {
            let label = Label(line, role: .caption)
            label.wraps = true
            main.addChild(label)
        }
    }
}
