import EditorCore
import Engine
import Foundation

// The Weapon tab: a form for a `.weapon` file. The sidebar has a property grid per section of the
// file (firing, burst or charge for those fire modes, damage, recoil, spread, projectile for
// projectile weapons, ammo, effects, aim), every key shown with its default. The main area plots
// a magazine fired as fast as the weapon allows, simulated with its own runtime (what
// `weapon.preview` draws): the recoil path with each shot's pellets and the first and last
// spread cones, and the first shot's spread; Aiming and Moving switches re-run it with those
// spread multipliers. Below are the numbers and the file's warnings. Every change is written to
// the file as one undo step and the plot runs again.

/// The names of the form's sections (each a proxy component the grid shows).
protocol WeaponFormTag { static var name: String { get } }
enum WeaponFiringTag: WeaponFormTag { static let name = "Firing" }
enum WeaponBurstTag: WeaponFormTag { static let name = "Burst" }
enum WeaponChargeTag: WeaponFormTag { static let name = "Charge" }
enum WeaponDamageTag: WeaponFormTag { static let name = "Damage" }
enum WeaponRecoilTag: WeaponFormTag { static let name = "Recoil" }
enum WeaponSpreadTag: WeaponFormTag { static let name = "Spread" }
enum WeaponProjectileTag: WeaponFormTag { static let name = "Projectile" }
enum WeaponAmmoTag: WeaponFormTag { static let name = "Ammo" }
enum WeaponEffectsTag: WeaponFormTag { static let name = "Effects" }
enum WeaponAimTag: WeaponFormTag { static let name = "Aim" }

/// A section of the form: the part's JSON with every key (defaults included).
struct WeaponFormSection<Tag: WeaponFormTag>: Component {
    static var componentName: String { "Weapon" + Tag.name }
    var json: JSONValue
    init(json: JSONValue) { self.json = json }
    init(from decoder: any Decoder) throws { json = try JSONValue(from: decoder) }
    func encode(to encoder: any Encoder) throws { try json.encode(to: encoder) }
}

/// Edits one `.weapon` file.
@MainActor
public final class WeaponWorkspace {
    public let session: EditorSession
    public let view: VStack
    /// The file being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    public private(set) var weapon: WeaponDefinition?
    /// The last simulation the plot shows.
    public private(set) var simulation: WeaponPreviewSimulation?
    /// The plot's spread multipliers.
    public var aiming = false
    public var moving = false

    private let title = Label("Weapon", role: .heading, name: "weaponBuilderTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "weaponBuilderSidebar")
    private let main = VStack(spacing: 4, padding: EdgeInsets(top: 10, left: 12, bottom: 10, right: 12), name: "weaponBuilderPreview")
    private let plot = WeaponPlotView(name: "weaponBuilderPlot")
    private let aimingToggle = Checkbox("Aiming", name: "weaponBuilderAiming")
    private let movingToggle = Checkbox("Moving", name: "weaponBuilderMoving")
    private let world = World()
    private var grids: [PropertyGrid] = []
    /// Per form entity: how its JSON goes back into the file.
    private var appliers: [Entity: (JSONValue) throws -> Void] = [:]
    private var pending: (weapon: WeaponDefinition, label: String)?
    private var shownRevision = -1

    /// Fields that are whole numbers (everything else edits as a decimal).
    static let integerKeys: Set<String> = ["pellets", "count", "loop", "magazine", "perShot", "seed"]

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 0, name: "weaponBuilderWorkspace")
        layOutChrome()
        showEmpty()
    }

    // MARK: Opening

    /// Shows `id` (a `.weapon` file); false if it isn't one.
    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard let assets = session.assets, let weapon = assets.weaponContents(of: id) else { return false }
        self.weapon = weapon
        asset = id
        pending = nil
        shownRevision = assets.revision(of: id)
        title.text = assets.record(id)?.fileName ?? "Weapon"
        aimingToggle.isEnabled = true
        movingToggle.isEnabled = true
        layOutForm()
        runPreview()
        return true
    }

    public func close() {
        asset = nil
        weapon = nil
        simulation = nil
        showEmpty()
    }

    /// Applies the form's pending edit and follows changes to the file (undo, MCP). Call every frame.
    public func update() {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let pending {
            self.pending = nil
            commit(pending.weapon, label: pending.label)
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
        let bar = HStack(spacing: 6, padding: EdgeInsets(top: 6, left: 10, bottom: 6, right: 10), name: "weaponBuilderToolbar")
        title.style.shrink = 1
        title.icon = EditorIcons.named("crosshair")
        bar.addChild(title)
        bar.addChild(Spacer())
        aimingToggle.tooltip = "Plot it aiming down sights (spread × spread.aiming)"
        aimingToggle.onChange = { [unowned self] on in
            aiming = on
            runPreview()
        }
        movingToggle.tooltip = "Plot it while moving (spread × spread.moving)"
        movingToggle.onChange = { [unowned self] on in
            moving = on
            runPreview()
        }
        bar.addChild(aimingToggle)
        bar.addChild(movingToggle)
        let closeButton = Button("Close", name: "weaponBuilderClose") { [unowned self] in close() }
        closeButton.tooltip = "Stop editing this file"
        bar.addChild(closeButton)
        let mainScroll = ScrollView(main, name: "weaponBuilderPreviewScroll")
        mainScroll.style.grow = 1
        mainScroll.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "weaponBuilderSidebarScroll")
        scroll.style.width = 380
        let body = HStack(spacing: 0, alignment: .stretch, name: "weaponBuilderBody", [mainScroll, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
    }

    private func showEmpty() {
        title.text = "Weapon"
        aimingToggle.isEnabled = false
        movingToggle.isEnabled = false
        clearForm()
        main.removeAllChildren()
        let note = Label("Double-click a .weapon file in the Assets panel to edit it here, or make one with the Assets panel's "
                         + "New Weapon (right-click) or weapon.new.", role: .caption)
        note.wraps = true
        let new = Button("New Weapon", role: .primary, name: "weaponBuilderNew") { [unowned self] in
            if let id = session.run(WeaponNewCommand.self, .init())?.asset { session.run(WeaponOpenCommand.self, .init(asset: AssetReference(id))) }
        }
        new.command = WeaponNewCommand.id.rawValue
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
        guard let weapon else { return }
        // Firing: the top-level keys (the sections have grids of their own).
        var firing = full(weapon)
        if case .object(var fields) = firing {
            for key in ["burst", "charge", "damage", "recoil", "spread", "projectile", "ammo", "effects", "aim"] { fields[key] = nil }
            firing = .object(fields)
        }
        section(WeaponFiringTag.self, firing, "Edit Weapon") { edited, json in
            let top = try Self.decode(WeaponDefinition.self, json)
            let current = edited
            edited = top
            edited.burst = current.burst
            edited.charge = current.charge
            edited.damage = current.damage
            edited.recoil = current.recoil
            edited.spread = current.spread
            edited.projectile = current.projectile
            edited.ammo = current.ammo
            edited.effects = current.effects
            edited.aim = current.aim
        }
        if weapon.fireMode == .burst {
            section(WeaponBurstTag.self, full(weapon.burst), "Edit Burst") { $0.burst = try Self.decode(WeaponBurst.self, $1) }
        }
        if weapon.fireMode == .charge {
            section(WeaponChargeTag.self, full(weapon.charge), "Edit Charge") { $0.charge = try Self.decode(WeaponCharge.self, $1) }
        }
        section(WeaponDamageTag.self, full(weapon.damage), "Edit Damage") { $0.damage = try Self.decode(WeaponDamage.self, $1) }
        // Recoil and spread: the patterns are lists of [up, right] pairs, listed and edited with weapon.edit.
        section(WeaponRecoilTag.self, without(full(weapon.recoil), "pattern"), "Edit Recoil") { edited, json in
            let pattern = edited.recoil.pattern
            edited.recoil = try Self.decode(WeaponRecoil.self, json)
            edited.recoil.pattern = pattern
        }
        sidebar.addChild(patternRow("Recoil pattern", weapon.recoil.pattern, clear: { $0.recoil.pattern = [] }))
        section(WeaponSpreadTag.self, without(full(weapon.spread), "pattern"), "Edit Spread") { edited, json in
            let pattern = edited.spread.pattern
            edited.spread = try Self.decode(WeaponSpread.self, json)
            edited.spread.pattern = pattern
        }
        sidebar.addChild(patternRow("Pellet pattern", weapon.spread.pattern, clear: { $0.spread.pattern = [] }))
        if weapon.delivery == .projectile {
            section(WeaponProjectileTag.self, full(weapon.projectile), "Edit Projectile") { $0.projectile = try Self.decode(WeaponProjectileSettings.self, $1) }
        }
        section(WeaponAmmoTag.self, full(weapon.ammo), "Edit Ammo") { $0.ammo = try Self.decode(WeaponAmmo.self, $1) }
        section(WeaponEffectsTag.self, full(weapon.effects), "Edit Effects") { $0.effects = try Self.decode(WeaponEffects.self, $1) }
        section(WeaponAimTag.self, full(weapon.aim), "Edit Aim") { $0.aim = try Self.decode(WeaponAim.self, $1) }
        let note = Label("Every change is saved to the file. A Weapon component fires it (its weapon path, or the item equipped in a hand or ranged "
                         + "slot whose item table row names it in the weapon column); with playerInput the fire, aimDownSights and reload actions drive it.",
                         role: .caption, name: "weaponBuilderNote")
        note.wraps = true
        sidebar.addChild(Separator())
        sidebar.addChild(note)
    }

    private func patternRow(_ name: String, _ pattern: [Vec2], clear: @escaping (inout WeaponDefinition) -> Void) -> Widget {
        let text = pattern.isEmpty ? "\(name): none" : "\(name): " + pattern.map { "[\(AbilityFormat.number($0.x)), \(AbilityFormat.number($0.y))]" }.joined(separator: " ")
        let label = Label(text + " (weapon.edit changes it)", role: .caption)
        label.wraps = true
        label.style.shrink = 1
        guard !pattern.isEmpty else { return label }
        let button = Button("Clear", name: "weaponBuilderClear\(name.replacingOccurrences(of: " ", with: ""))") { [unowned self] in
            guard var edited = self.weapon else { return }
            clear(&edited)
            stage(edited, "Clear \(name)")
        }
        button.command = WeaponEditCommand.id.rawValue
        return HStack(spacing: 6, [label, Spacer(), button])
    }

    private func without(_ json: JSONValue, _ key: String) -> JSONValue {
        guard case .object(var fields) = json else { return json }
        fields[key] = nil
        return .object(fields)
    }

    private func section<Tag: WeaponFormTag>(_ tag: Tag.Type, _ json: JSONValue, _ label: String,
                                             apply: @escaping (inout WeaponDefinition, JSONValue) throws -> Void) {
        sidebar.addChild(Separator())
        sidebar.addChild(heading(Tag.name))
        let entity = world.spawn(WeaponFormSection<Tag>(json: json))
        let grid = PropertyGrid(world: world, name: "weaponBuilderGrid.\(Tag.name)")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 130
        grid.entity = entity
        grid.command = WeaponEditCommand.id.rawValue
        grid.stringChoices = { _, path in Self.choices(for: path) }
        grid.onFieldEdit = { [unowned self] edit in
            let name = WeaponFormSection<Tag>.componentName
            do { try world.setField(edit.path, of: name, for: entity, to: edit.newValue) } catch {
                session.log.error("Weapon \(edit.path): \(error)")
                return
            }
            guard edit.phase == .ended, let json = try? AssetJSON.value(world.get(WeaponFormSection<Tag>.self, for: entity)) else { return }
            do { try appliers[entity]?(json) } catch { session.log.error("Weapon \(edit.path): \(error)") }
        }
        appliers[entity] = { [unowned self] json in
            guard var edited = self.weapon else { return }
            try apply(&edited, json)
            stage(edited, label)
        }
        grids.append(grid)
        sidebar.addChild(grid)
    }

    /// Dropdown options for enum fields, by the field's name.
    static func choices(for path: String) -> [String]? {
        switch path.split(separator: ".").last.map(String.init) ?? path {
        case "fireMode": return WeaponFireMode.allCases.map(\.rawValue)
        case "delivery": return WeaponDelivery.allCases.map(\.rawValue)
        case "reloadStyle": return WeaponReloadStyle.allCases.map(\.rawValue)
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

    private static func decode<T: Decodable>(_ type: T.Type, _ json: JSONValue) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(json))
    }

    private func stage(_ edited: WeaponDefinition, _ label: String) { pending = (edited, label) }

    /// Writes `edited` to the file as one undo step and shows it.
    public func commit(_ edited: WeaponDefinition, label: String) {
        guard let asset, session.applyWeapon(edited, to: asset, label: label) != nil else { return }
        _ = open(asset)
    }

    // MARK: Preview

    /// Simulates a magazine and shows the plot, the numbers and the warnings.
    public func runPreview() {
        main.removeAllChildren()
        guard let asset, let weapon, let assets = session.assets else { return }
        let path = assets.path(of: asset) ?? ""
        main.addChild(Label(weapon.name.isEmpty ? path : weapon.name, role: .heading))
        let line = Label(weapon.summaryLine, role: .secondary, name: "weaponBuilderSummary")
        line.wraps = true
        main.addChild(line)
        let shots = WeaponPreviewCommand.defaultShots(weapon)
        let simulation = WeaponPreviewSimulation.run(weapon, shots: shots, aiming: aiming, moving: moving)
        self.simulation = simulation
        let summary = WeaponPreviewCommand.summarize(weapon, simulation, requested: shots, charge: 1).summary
        let warnings = session.weaponWarnings(weapon)
        plot.simulation = simulation
        plot.style.height = 320
        main.addChild(plot)
        let numbers = Label(summary, role: .secondary, name: "weaponBuilderPreviewSummary")
        numbers.wraps = true
        main.addChild(numbers)
        let legend = Label("Left: the aim after each shot (yellow to blue), every pellet, the first (cyan) and last (red) spread cones. "
                           + "Right: the first shot's pellets in its cone, and the widest cone reached. Degrees; up is up.", role: .caption)
        legend.wraps = true
        main.addChild(legend)
        if !warnings.isEmpty { main.addChild(Separator()) }
        for warning in warnings {
            let label = Label("⚠ " + warning, role: .caption)
            label.wraps = true
            main.addChild(label)
        }
    }
}

/// The Weapon tab's plot of a `WeaponPreviewSimulation`: the recoil path on the left, the first
/// shot's spread on the right (the same drawing as `weapon.preview`'s image).
@MainActor
public final class WeaponPlotView: Widget {
    public var simulation: WeaponPreviewSimulation? { didSet { setNeedsDisplay() } }

    public override init(name: String = "weaponPlot") {
        super.init(name: name)
        clipsContent = true
    }

    public override func measureContent(width: Float?) -> Vec2 { Vec2(width ?? 520, 320) }

    public override func draw(_ list: UIDrawList, theme: UITheme) {
        list.fillRect(frame, color: UIColor(0.075, 0.085, 0.105, 1))
        guard let simulation, !simulation.shots.isEmpty else {
            list.drawText("Nothing fired.", at: Vec2(frame.x + 12, frame.y + 12), size: 12, color: theme.secondaryTextColor)
            return
        }
        let side = max(min((frame.width - 24) / 2, frame.height - 16), 40)
        let left = UIRect(x: frame.x + 8, y: frame.y + 8, width: side, height: side)
        let right = UIRect(x: left.maxX + 8, y: frame.y + 8, width: side, height: side)
        list.withClip(frame) {
            let extent = simulation.extent
            panel(left, extent: extent, title: "Recoil path ±\(String(format: "%.1f", extent))°", list: list, theme: theme)
            let map = { (p: Vec2) in Self.point(p, in: left, extent: extent) }
            let count = simulation.shots.count
            for (i, points) in simulation.pelletPoints.enumerated() {
                let t = count > 1 ? Float(i) / Float(count - 1) : 0
                for p in points { dot(list, map(p), 1.5, UIColor(0.95, 0.55, 0.25, 0.25 + 0.2 * (1 - t))) }
            }
            if let first = simulation.shots.first { circle(list, map(first.recoil), first.cone / extent * side / 2, UIColor(0.4, 0.8, 1, 0.8)) }
            if let last = simulation.shots.last, count > 1 { circle(list, map(last.recoil), last.cone / extent * side / 2, UIColor(1, 0.4, 0.4, 0.8)) }
            var previous = map(.zero)
            for (i, shot) in simulation.shots.enumerated() {
                let t = count > 1 ? Float(i) / Float(count - 1) : 0
                let color = UIColor(1 - 0.6 * t, 1 - 0.3 * t, 0.3 + 0.5 * t, 1)
                let next = map(shot.recoil + shot.kick)
                list.drawLine(from: previous, to: next, width: 1.5, color: color, cap: .round)
                dot(list, next, 2.5, color)
                previous = next
            }
            dot(list, map(.zero), 3, UIColor(1, 1, 1, 1))

            let spread = simulation.spreadExtent
            panel(right, extent: spread, title: "Spread ±\(String(format: "%.2f", spread))° (first shot)", list: list, theme: theme)
            let center = Self.point(.zero, in: right, extent: spread)
            let scale = side / 2 / spread
            if let first = simulation.shots.first {
                let widest = simulation.shots.map(\.cone).max() ?? first.cone
                if widest > first.cone + 1e-3 { circle(list, center, widest * scale, UIColor(1, 0.4, 0.4, 0.8)) }
                circle(list, center, first.cone * scale, UIColor(0.4, 0.8, 1, 0.9))
                for p in first.pellets { dot(list, Self.point(p, in: right, extent: spread), 3, UIColor(1, 0.8, 0.3, 1)) }
            }
        }
    }

    static func point(_ offset: Vec2, in rect: UIRect, extent: Float) -> Vec2 {
        let half = rect.width / 2, scale = half / max(extent, 1e-3)
        return Vec2(rect.x + half + offset.y * scale, rect.y + half - offset.x * scale)
    }

    private func panel(_ rect: UIRect, extent: Float, title: String, list: UIDrawList, theme: UITheme) {
        list.fillRect(rect, color: UIColor(0.13, 0.14, 0.17, 1))
        let step: Float = extent > 25 ? 10 : extent > 6 ? 5 : extent > 1.5 ? 1 : extent > 0.6 ? 0.25 : 0.1
        var d = step
        while d < extent {
            for sign: Float in [-1, 1] {
                let p = Self.point(Vec2(sign * d, sign * d), in: rect, extent: extent)
                list.drawLine(from: Vec2(p.x, rect.y), to: Vec2(p.x, rect.maxY), color: UIColor(1, 1, 1, 0.05))
                list.drawLine(from: Vec2(rect.x, p.y), to: Vec2(rect.maxX, p.y), color: UIColor(1, 1, 1, 0.05))
            }
            d += step
        }
        let c = Self.point(.zero, in: rect, extent: extent)
        list.drawLine(from: Vec2(c.x, rect.y), to: Vec2(c.x, rect.maxY), color: UIColor(1, 1, 1, 0.18))
        list.drawLine(from: Vec2(rect.x, c.y), to: Vec2(rect.maxX, c.y), color: UIColor(1, 1, 1, 0.18))
        list.drawText(title, at: Vec2(rect.x + 6, rect.y + 4), size: 11, color: theme.secondaryTextColor)
    }

    private func dot(_ list: UIDrawList, _ p: Vec2, _ radius: Float, _ color: UIColor) {
        list.fillRect(UIRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2), color: color, radii: UICornerRadii(radius))
    }

    private func circle(_ list: UIDrawList, _ center: Vec2, _ radius: Float, _ color: UIColor) {
        guard radius > 0.5 else { return }
        let steps = max(Int(radius / 2), 24)
        var previous = center + Vec2(radius, 0)
        for i in 1...steps {
            let a = Float(i) / Float(steps) * 2 * Float.pi
            let next = center + Vec2(cos(a) * radius, sin(a) * radius)
            list.drawLine(from: previous, to: next, color: color)
            previous = next
        }
    }
}
