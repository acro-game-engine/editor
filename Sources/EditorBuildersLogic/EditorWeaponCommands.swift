import EditorCore
import Engine
import Foundation

/// The weapon tools (Roadmap 6B): `.weapon` files (`weapon.new`, `.get`, `.set`, `.edit`, `.open`,
/// `.preview`, `.examples`) and, while playing, `weapon.fire` and `weapon.state`.
@MainActor
public enum EditorWeaponCommands {
    public static let all: [any EditorCommand.Type] = [
        WeaponNewCommand.self, WeaponGetCommand.self, WeaponSetCommand.self, WeaponEditCommand.self, WeaponOpenCommand.self,
        WeaponPreviewCommand.self, WeaponExamplesCommand.self, WeaponFireCommand.self, WeaponStateCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .weapon file (every key optional): name, description, icon, fireMode semi|burst|auto|charge, fireRate (rounds per \
        minute; burst: between bursts), burst {count, interval s}, charge {time s to full, minimum 0…1 a release fires at, \
        damage (× at full charge), minSpeed (× projectile speed at no charge)}, delivery hitscan|projectile, pellets (rays or \
        projectiles per shot), range (hitscan m), damage {amount, type (a damage type: physical, fire, pierce…), knockback, \
        falloffStart, falloffEnd, falloffMin (× at falloffEnd)}, recoil {pattern [[up, right] degrees per shot of a string], \
        loop (entries at its end that repeat), vertical, horizontal (± random, seeded), recovery (degrees/s back), recoveryDelay, \
        resetTime (s without firing that restarts the pattern), scale}, spread {base (cone half angle, degrees), perShot, max, \
        recovery (degrees/s), aiming (× while aiming down sights), moving (× while moving), pattern [[up, right] fixed pellet \
        offsets: a shotgun]}, projectile {speed m/s, gravity (× world), radius, mass, lifetime s, prefab, explosionRadius, \
        continuous (swept collision: stops at thin walls)}, ammo {magazine (0: straight from the reserve), perShot, item (an \
        inventory item that is the reserve; empty: the Weapon component's reserve, -1 endless), reloadTime, reloadStyle \
        magazine|single, autoReload, startLoaded}, effects {muzzle, tracer, impact (.vfx or prefabs), fire, reload, empty, \
        charge (sounds), muzzleBone, lifetime}, aim {ik (the Animator IK node), bones (its chain when missing), weight, distance}, \
        seed. A wielder has a Weapon component (weapon path, or empty to use the item equipped in a hand or ranged slot whose \
        item table row has a `weapon` column; reserve; playerInput: fire / aimDownSights / reload actions). Problems come back as \
        `warnings`.
        """
}

// MARK: Session helpers

extension EditorSession {
    /// Writes a weapon to "`name`.weapon" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createWeaponAsset(in folder: String, name: String = "New Weapon", weapon: WeaponDefinition) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Weapon") else {
            log.error("New Weapon: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".weapon"))
        do {
            let id = try assets.createWeapon(weapon, at: path)
            log.info("Created \(path)")
            return id
        } catch {
            log.error("New Weapon failed: \(error)")
            return nil
        }
    }

    public func isWeaponFile(_ id: AssetID) -> Bool { assets?.isWeapon(id) ?? false }

    /// Replaces a `.weapon` file's contents as one undo step (the same file edit the ability
    /// tools use). Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyWeapon(_ weapon: WeaponDefinition, to id: AssetID, label: String = "Edit Weapon") -> [String]? {
        guard let data = try? weapon.fileData() else { return nil }
        return applyAbilityFile(data, to: id, label: label)
    }

    func resolveWeapon(_ target: some AbilityTarget, _ title: String) throws -> (AssetID, WeaponDefinition) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isWeaponFile(id), let weapon = assets?.weaponContents(of: id) else {
            let error = assets?.record(id)?.importError.map { " (\($0))" } ?? ""
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .weapon file\(error)")
        }
        return (id, weapon)
    }

    /// Problems with `weapon` as the project sees it.
    func weaponWarnings(_ weapon: WeaponDefinition) -> [String] {
        assets?.weaponProblems(weapon) ?? weapon.problems()
    }
}

/// What the weapon editing tools return.
public struct WeaponResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var name: String
    /// "auto 600 rpm · hitscan · 22 physical · 30 rounds, 2.1 s reload · 150 m"
    public var summary: String
    public var warnings: [String]
}

extension WeaponDefinition {
    /// "auto 600 rpm · hitscan · 22 physical · 30 rounds, 2.1 s reload · 150 m"
    public var summaryLine: String {
        let n = AbilityFormat.number
        var parts: [String] = []
        switch fireMode {
        case .burst: parts.append("burst of \(burst.count) at \(n(fireRate)) rpm")
        case .charge: parts.append("charge \(n(charge.time)) s, \(n(fireRate)) rpm")
        default: parts.append("\(fireMode.rawValue) \(n(fireRate)) rpm")
        }
        parts.append(delivery == .projectile ? "projectile \(n(projectile.speed)) m/s" : "hitscan")
        parts.append((pellets > 1 ? "\(pellets) × " : "") + "\(n(damage.amount)) \(damage.type)")
        if ammo.magazine > 0 {
            parts.append("\(ammo.magazine) round\(ammo.magazine == 1 ? "" : "s"), \(n(ammo.reloadTime)) s \(ammo.reloadStyle == .single ? "per round" : "reload")")
        } else {
            parts.append("no magazine")
        }
        if delivery == .hitscan { parts.append("\(n(range)) m") }
        if delivery == .projectile, projectile.explosionRadius > 0 { parts.append("explodes \(n(projectile.explosionRadius)) m") }
        return parts.joined(separator: " · ")
    }
}

extension WeaponResult {
    @MainActor init(_ id: AssetID, _ weapon: WeaponDefinition, in session: EditorSession) {
        let record = session.assets?.record(id)
        self.init(asset: id, path: record?.path ?? "", name: weapon.name, summary: weapon.summaryLine,
                  warnings: session.weaponWarnings(weapon) + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

// MARK: .weapon tools

public enum WeaponNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default: the weapon's name without spaces, else "New Weapon" (the file gets ".weapon").
        public var name: String?
        /// The contents. Omitted: the example `example`, else the pistol.
        public var weapon: WeaponDefinition?
        /// An example's key or name (weapon.examples): pistol, assaultRifle, burstRifle, shotgun, sniperRifle, bow, rocketLauncher, railgun.
        public var example: String?
        public init(folder: String? = nil, name: String? = nil, weapon: WeaponDefinition? = nil, example: String? = nil) {
            self.folder = folder
            self.name = name
            self.weapon = weapon
            self.example = example
        }
    }

    public static let id: CommandID = "weapon.new"
    public static let title = "New Weapon"
    public static let doc = "Writes a .weapon file in `folder` (default: the Assets root) and imports it: `weapon` as given, else the example `example` (weapon.examples), else the pistol. Returns a summary and warnings. Change it with weapon.edit, see its recoil and spread with weapon.preview. " + EditorWeaponCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeaponResult {
        var weapon = arguments.weapon
        if weapon == nil {
            let key = arguments.example ?? "pistol"
            guard let example = WeaponExamples.named(key) else {
                throw CommandError.failed("\(title): no example '\(key)' (\(WeaponExamples.all.map(\.key).joined(separator: ", ")))")
            }
            weapon = example
        }
        let name = arguments.name ?? (weapon!.name.isEmpty ? "New Weapon" : weapon!.name.replacingOccurrences(of: " ", with: ""))
        let id = try session.commands.require(session.createWeaponAsset(in: arguments.folder ?? "", name: name, weapon: weapon!), title)
        return WeaponResult(id, weapon!, in: session)
    }
}

public enum WeaponGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        /// The .weapon file.
        public var asset: AssetReference?
        /// Or its path relative to `Assets/`.
        public var path: String?
        /// Every key, defaults included (default false: as stored).
        public var full: Bool?
        public init(asset: AssetReference? = nil, path: String? = nil, full: Bool? = nil) {
            self.asset = asset
            self.path = path
            self.full = full
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var asset: AssetID
        public var path: String
        public var weapon: JSONValue
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "weapon.get"
    public static let title = "Get Weapon"
    public static let doc = "Reads a .weapon file as stored (defaults left out; `full` lists every key), a one-line summary and its warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, weapon) = try session.resolveWeapon(arguments, title)
        let summary = WeaponResult(id, weapon, in: session)
        let json = arguments.full == true ? try weapon.fullJSON() : try JSONDecoder().decode(JSONValue.self, from: weapon.fileData())
        return Result(asset: id, path: summary.path, weapon: json, summary: summary.summary, warnings: summary.warnings)
    }
}

public enum WeaponSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults, not the file's old values.
        public var weapon: WeaponDefinition
        public init(asset: AssetReference? = nil, path: String? = nil, weapon: WeaponDefinition) {
            self.asset = asset
            self.path = path
            self.weapon = weapon
        }
    }

    public static let id: CommandID = "weapon.set"
    public static let title = "Set Weapon"
    public static let doc = "Replaces a .weapon file's whole contents and reimports it (running games pick it up). Undoable. For a few changes, weapon.edit is shorter."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeaponResult {
        let (id, _) = try session.resolveWeapon(arguments, title)
        _ = try session.commands.require(session.applyWeapon(arguments.weapon, to: id, label: title), title)
        return WeaponResult(id, arguments.weapon, in: session)
    }
}

public enum WeaponEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Keys to change, merged deeply: {"fireRate": 700, "damage": {"amount": 30}, "recoil": {"pattern": [[1, 0], [1.2, 0.2]]}}
        /// changes only those keys (arrays are replaced whole; null resets a key to its default).
        public var fields: JSONValue
        public init(asset: AssetReference? = nil, path: String? = nil, fields: JSONValue) {
            self.asset = asset
            self.path = path
            self.fields = fields
        }
    }

    public static let id: CommandID = "weapon.edit"
    public static let title = "Edit Weapon"
    public static let doc = "Changes part of a .weapon file in one undoable step: `fields` is merged into the file key by key, into sections too ({\"damage\": {\"amount\": 30}} keeps the other damage keys; arrays such as recoil.pattern are replaced whole; null resets a key to its default). Returns the summary and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WeaponResult {
        let (id, original) = try session.resolveWeapon(arguments, title)
        let weapon = try edited(original, arguments.fields)
        _ = try session.commands.require(session.applyWeapon(weapon, to: id, label: title), title)
        return WeaponResult(id, weapon, in: session)
    }

    /// `changes` merged into `original` (pure, for tests and the tab).
    static func edited(_ original: WeaponDefinition, _ changes: JSONValue) throws -> WeaponDefinition {
        guard case .object = changes else { throw CommandError.failed("\(title): fields must be an object of keys") }
        let current = try JSONDecoder().decode(JSONValue.self, from: original.fileData())
        let merged = merge(current, changes)
        do { return try WeaponDefinition.decode(JSONEncoder().encode(merged)) } catch {
            throw CommandError.failed("\(title): \(AbilityDefinition.describe(error))")
        }
    }

    /// `changes` over `base`: objects merge key by key, null removes a key, anything else replaces.
    static func merge(_ base: JSONValue, _ changes: JSONValue) -> JSONValue {
        guard case .object(let fields) = changes else { return changes }
        guard case .object(var current) = base else {
            return .object(fields.filter { $0.value != .null }.mapValues { merge(.null, $0) })
        }
        for (key, value) in fields {
            if value == .null { current[key] = nil } else { current[key] = merge(current[key] ?? .null, value) }
        }
        return .object(current)
    }
}

public enum WeaponOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "weapon.open"
    public static let title = "Open in Weapon Builder"
    public static let doc = "Opens a .weapon file in the editor's Weapon tab (a form for its firing, damage, recoil, spread, projectile, ammo, effects and aim, its warnings, and a plot of a magazine's recoil path and spread) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"weaponBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveWeapon(arguments, title)
        session.openWeapon = id
        session.onOpenWeapon?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum WeaponExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One example by key or name (all when omitted).
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var key: String
        public var name: String
        public var summary: String
        public var weapon: WeaponDefinition
    }

    public struct Result: Codable, Equatable, Sendable {
        public var examples: [Example]
    }

    public static let id: CommandID = "weapon.examples"
    public static let title = "Weapon Examples"
    public static let doc = "Returns warning-free .weapon files to copy or adapt, one per fire mode and delivery: pistol (semi), assaultRifle (auto, a climbing recoil pattern that loops), burstRifle (3-round bursts), shotgun (8 pellets in a fixed pattern, shells loaded one at a time), sniperRifle (pinpoint when aiming down sights), bow (charge, an arrow that drops), rocketLauncher (slow projectile that explodes) and railgun (charge-up hitscan beam). Pass `name` for one; weapon.new {example} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let all = WeaponExamples.all.map { Example(key: $0.key, name: $0.definition.name, summary: $0.definition.summaryLine, weapon: $0.definition) }
        guard let name = arguments.name else { return Result(examples: all) }
        guard let found = all.first(where: { $0.key.lowercased() == name.lowercased() || $0.name.lowercased() == name.lowercased() }) else {
            throw CommandError.failed("\(title): no example '\(name)' (\(all.map(\.key).joined(separator: ", ")))")
        }
        return Result(examples: [found])
    }
}

// MARK: Preview

/// A string of shots simulated with the weapon's own runtime (`WeaponRuntime`): what
/// `weapon.preview` and the Weapon tab plot.
public struct WeaponPreviewSimulation: Equatable, Sendable {
    public var shots: [WeaponShotPlan]
    /// Seconds from the first trigger pull to each shot.
    public var times: [Float]
    /// The aim offset recoil had built up after the last shot.
    public var finalRecoil: Vec2

    /// Fires `shots` shots as fast as the weapon allows (auto: the trigger held; semi and burst:
    /// pulled again as soon as it can fire; charge: released at `charge`), without reloading.
    public static func run(_ weapon: WeaponDefinition, shots: Int, aiming: Bool = false, moving: Bool = false, charge: Float = 1,
                           seed: UInt64 = 1) -> WeaponPreviewSimulation {
        let count = max(shots, 1), perShot = max(weapon.ammo.perShot, 1)
        var runtime = WeaponRuntime(key: "preview", definition: weapon, loaded: weapon.ammo.magazine > 0 ? count * perShot : 0, seed: seed)
        runtime.aiming = aiming
        runtime.moving = moving
        var reserve = weapon.ammo.magazine > 0 ? 0 : count * perShot
        let dt: Float = 1.0 / 240
        let target = min(max(charge, weapon.charge.minimum), 1)
        var plans: [WeaponShotPlan] = [], times: [Float] = []
        var t: Float = 0
        // At most a minute of simulated time.
        while plans.count < count, t < 60 {
            switch weapon.fireMode {
            case .auto:
                runtime.setTrigger(true)
            case .semi:
                if runtime.cooldown <= 0 { runtime.setTrigger(false); runtime.setTrigger(true) }
            case .burst:
                if runtime.cooldown <= 0, runtime.burstLeft == 0 { runtime.setTrigger(false); runtime.setTrigger(true) }
            case .charge:
                if runtime.charging {
                    if runtime.charge >= target - 1e-4 { runtime.setTrigger(false) }
                } else if runtime.cooldown <= 0 {
                    runtime.setTrigger(true)
                }
            }
            for event in runtime.step(weapon, dt: dt, reserve: &reserve) {
                if case .shot(let plan) = event {
                    plans.append(plan)
                    times.append(t)
                }
            }
            if weapon.fireMode != .auto && weapon.fireMode != .charge && runtime.burstLeft == 0 { runtime.setTrigger(false) }
            t += dt
        }
        if plans.count > count { plans.removeLast(plans.count - count); times.removeLast(times.count - count) }
        return WeaponPreviewSimulation(shots: plans, times: times, finalRecoil: runtime.recoil)
    }

    /// Every pellet's offset from the unrecoiled aim (degrees: x up, y right).
    public var pelletPoints: [[Vec2]] { shots.map { shot in shot.pellets.map { shot.recoil + $0 } } }

    /// The plot's half extent (degrees) that fits the recoil path, the pellets and the cones.
    public var extent: Float {
        var e: Float = 1
        for (shot, points) in zip(shots, pelletPoints) {
            e = max(e, abs(shot.recoil.x) + shot.cone, abs(shot.recoil.y) + shot.cone)
            for p in points { e = max(e, abs(p.x), abs(p.y)) }
        }
        e = max(e, abs(finalRecoil.x), abs(finalRecoil.y))
        return e * 1.1
    }

    /// The first shot's pellets and the widest cone: the spread plot.
    public var spreadExtent: Float {
        var e: Float = 0.5
        for shot in shots { e = max(e, shot.cone) }
        for p in shots.first?.pellets ?? [] { e = max(e, abs(p.x), abs(p.y)) }
        return e * 1.15
    }
}

public enum WeaponPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, AbilityTarget {
        public var asset: AssetReference?
        public var path: String?
        /// How many shots (default: a full magazine, or 30 without one; at most 120).
        public var shots: Int?
        /// Aiming down sights (spread × spread.aiming).
        public var aiming: Bool?
        /// Moving (spread × spread.moving).
        public var moving: Bool?
        /// Charge weapons: the charge each shot is released at (default 1).
        public var charge: Float?
        /// The seed of the random kicks and pellets (default 1).
        public var seed: UInt64?
        /// Pixels per plot (default 360, 160…1024).
        public var size: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, shots: Int? = nil, aiming: Bool? = nil, moving: Bool? = nil, charge: Float? = nil,
                    seed: UInt64? = nil, size: Int? = nil) {
            self.asset = asset
            self.path = path
            self.shots = shots
            self.aiming = aiming
            self.moving = moving
            self.charge = charge
            self.seed = seed
            self.size = size
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        public var summary: String
        public var shots: Int
        /// Seconds from the first shot to the last.
        public var duration: Float
        /// The aim offset after each shot's kick ([up, right] degrees), in order: the recoil path.
        public var recoilPath: [Vec2]
        /// The cone (half angle, degrees) of the first and the last shot.
        public var firstCone: Float
        public var lastCone: Float
        /// Damage of every pellet of every shot at point-blank range, and that over `duration`.
        public var damage: Float
        public var damagePerSecond: Float
        public var warnings: [String]
    }

    public static let id: CommandID = "weapon.preview"
    public static let title = "Preview Weapon"
    public static let doc = "Simulates a .weapon with its own deterministic runtime (no game needed): `shots` shots (default a full magazine) fired as fast as it allows (auto held, semi and burst pulled again at once, charge released at `charge`), and returns a PNG with two plots in degrees (up is up, right is right): the recoil path (the aim after each shot, light to dark, with each shot's pellets and the first and last spread cones) and the spread (the first shot's pellets in its cone and the widest cone reached), plus the path's numbers, the cones, damage and DPS, and warnings. `aiming` / `moving` apply those spread multipliers. Works without the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (_, weapon) = try session.resolveWeapon(arguments, title)
        return preview(weapon, arguments, warnings: session.weaponWarnings(weapon))
    }

    /// How many shots a preview fires by default: a full magazine, or 30 without one.
    static func defaultShots(_ weapon: WeaponDefinition) -> Int {
        weapon.ammo.magazine > 0 ? max(weapon.ammo.magazine / max(weapon.ammo.perShot, 1), 1) : 30
    }

    /// The preview (pure apart from the bundled font; for tests).
    static func preview(_ weapon: WeaponDefinition, _ arguments: Arguments, warnings: [String] = []) -> Result {
        let count = min(max(arguments.shots ?? defaultShots(weapon), 1), 120)
        let simulation = WeaponPreviewSimulation.run(weapon, shots: count, aiming: arguments.aiming ?? false, moving: arguments.moving ?? false,
                                                     charge: arguments.charge ?? 1, seed: arguments.seed ?? 1)
        let numbers = summarize(weapon, simulation, requested: count, charge: arguments.charge ?? 1)
        let image = WeaponPreviewImage.render(weapon, simulation, size: min(max(arguments.size ?? 360, 160), 1024), summary: numbers.summary)
        return Result(image: CommandImage(png: image), summary: numbers.summary, shots: simulation.shots.count, duration: numbers.duration,
                      recoilPath: simulation.shots.map { $0.recoil + $0.kick }, firstCone: simulation.shots.first?.cone ?? 0,
                      lastCone: simulation.shots.last?.cone ?? 0, damage: numbers.damage, damagePerSecond: numbers.dps, warnings: warnings)
    }

    /// The numbers of a simulation: "30 shots in 2.90 s: recoil ends …; cone …; damage, DPS".
    static func summarize(_ weapon: WeaponDefinition, _ simulation: WeaponPreviewSimulation, requested: Int, charge: Float)
        -> (summary: String, duration: Float, damage: Float, dps: Float) {
        let duration = (simulation.times.last ?? 0) - (simulation.times.first ?? 0)
        let damageScale = weapon.fireMode == .charge ? 1 + (weapon.charge.damage - 1) * min(max(charge, 0), 1) : 1
        let damage = simulation.shots.reduce(Float(0)) { $0 + Float($1.pellets.count) * weapon.damage.amount * damageScale }
        // Over the time the string took plus one more interval (the cadence of a longer string).
        let dps = damage > 0 && (duration + weapon.shotInterval) > 0 ? damage / (duration + weapon.shotInterval) : 0
        let last = simulation.shots.last.map { $0.recoil + $0.kick } ?? .zero
        var summary = "\(simulation.shots.count) shot\(simulation.shots.count == 1 ? "" : "s") in \(String(format: "%.2f", duration)) s: "
            + "recoil ends \(String(format: "%.1f", last.x))° up, \(String(format: "%.1f", last.y))° right; "
            + "cone \(String(format: "%.2f", simulation.shots.first?.cone ?? 0))° → \(String(format: "%.2f", simulation.shots.last?.cone ?? 0))°"
        if damage > 0 { summary += "; \(AbilityFormat.number(damage.rounded())) damage" + (dps > 0 ? String(format: ", %.0f DPS", dps) : "") }
        if simulation.shots.count < requested { summary += " (only \(simulation.shots.count) of \(requested) fired in a minute)" }
        return (summary, duration, damage, dps)
    }
}

/// Draws a `WeaponPreviewSimulation` into an image (`weapon.preview`).
@MainActor
enum WeaponPreviewImage {
    static let headerHeight = 54

    static func render(_ weapon: WeaponDefinition, _ simulation: WeaponPreviewSimulation, size: Int, summary: String) -> Image {
        let gap = 8, width = size * 2 + gap * 3, height = headerHeight + size + gap
        var image = Image(width: width, height: height, pixels: [UInt8](repeating: 255, count: width * height * 4))
        TextImage.fill(&image, x: 0, y: 0, width: width, height: height, color: Vec4(0.09, 0.1, 0.12, 1))
        var canvas = Canvas(image: image)
        let left = (x: gap, y: headerHeight, size: size), right = (x: gap * 2 + size, y: headerHeight, size: size)
        // Recoil path.
        let extent = simulation.extent
        canvas.panel(left, extent: extent)
        let map = { (p: Vec2) -> (Float, Float) in canvas.point(p, in: left, extent: extent) }
        let points = simulation.pelletPoints
        for (i, shot) in simulation.shots.enumerated() {
            let t = simulation.shots.count > 1 ? Float(i) / Float(simulation.shots.count - 1) : 0
            for p in points[i] { let (x, y) = map(p); canvas.dot(x, y, radius: 1.5, color: Vec4(0.95, 0.55, 0.25, 0.25 + 0.2 * (1 - t))) }
            _ = shot
        }
        if let first = simulation.shots.first {
            canvas.circle(center: map(first.recoil), radius: first.cone / extent * Float(size) / 2, color: Vec4(0.4, 0.8, 1, 0.8))
        }
        if let lastShot = simulation.shots.last, simulation.shots.count > 1 {
            canvas.circle(center: map(lastShot.recoil), radius: lastShot.cone / extent * Float(size) / 2, color: Vec4(1, 0.4, 0.4, 0.8))
        }
        var previous = map(.zero)
        for (i, shot) in simulation.shots.enumerated() {
            let t = simulation.shots.count > 1 ? Float(i) / Float(simulation.shots.count - 1) : 0
            let color = Vec4(1 - 0.6 * t, 1 - 0.3 * t, 0.3 + 0.5 * t, 1)
            let next = map(shot.recoil + shot.kick)
            canvas.line(previous, next, color: color)
            canvas.dot(next.0, next.1, radius: 2.5, color: color)
            previous = next
        }
        canvas.dot(map(.zero).0, map(.zero).1, radius: 3, color: Vec4(1, 1, 1, 1))
        // Spread: the first shot's pellets, the first and the widest cone.
        let spreadExtent = simulation.spreadExtent
        canvas.panel(right, extent: spreadExtent)
        let center = canvas.point(.zero, in: right, extent: spreadExtent)
        let scale = Float(size) / 2 / spreadExtent
        if let first = simulation.shots.first {
            let widest = simulation.shots.map(\.cone).max() ?? first.cone
            if widest > first.cone + 1e-3 { canvas.circle(center: center, radius: widest * scale, color: Vec4(1, 0.4, 0.4, 0.8)) }
            canvas.circle(center: center, radius: first.cone * scale, color: Vec4(0.4, 0.8, 1, 0.9))
            for p in first.pellets {
                let (x, y) = canvas.point(p, in: right, extent: spreadExtent)
                canvas.dot(x, y, radius: 3, color: Vec4(1, 0.8, 0.3, 1))
            }
        }
        canvas.dot(center.0, center.1, radius: 1.5, color: Vec4(1, 1, 1, 0.8))
        image = canvas.image
        // Text (skipped when the bundled font can't load).
        if let font = try? Font.bundledUI() {
            let atlas = GlyphAtlas(pageSize: 1024)
            let title = "\(weapon.displayName): \(weapon.summaryLine)"
            TextImage.draw(fit(title, width / 8), into: &image, x: Float(gap), y: 6, size: 15, color: Vec4(0.93, 0.93, 0.95, 1), font: font, atlas: atlas)
            TextImage.draw(fit(summary, width / 7), into: &image, x: Float(gap), y: 28, size: 13, color: Vec4(0.7, 0.75, 0.8, 1), font: font, atlas: atlas)
            TextImage.draw("Recoil path ±\(String(format: "%.1f", extent))°", into: &image, x: Float(left.x + 6), y: Float(left.y + 4), size: 12,
                           color: Vec4(0.7, 0.75, 0.8, 1), font: font, atlas: atlas)
            TextImage.draw("Spread ±\(String(format: "%.2f", spreadExtent))° (first shot)", into: &image, x: Float(right.x + 6), y: Float(right.y + 4),
                           size: 12, color: Vec4(0.7, 0.75, 0.8, 1), font: font, atlas: atlas)
        }
        return image
    }

    private static func fit(_ text: String, _ limit: Int) -> String {
        text.count > limit ? String(text.prefix(max(limit - 1, 1))) + "…" : text
    }

    /// A few drawing primitives over an RGBA image (alpha blended).
    @MainActor struct Canvas {
        var image: Image

        /// A plot's background, axes and a grid line every degree (or 5°, 10°).
        mutating func panel(_ rect: (x: Int, y: Int, size: Int), extent: Float) {
            TextImage.fill(&image, x: rect.x, y: rect.y, width: rect.size, height: rect.size, color: Vec4(0.13, 0.14, 0.17, 1))
            let step: Float = extent > 25 ? 10 : extent > 6 ? 5 : extent > 1.5 ? 1 : extent > 0.6 ? 0.25 : 0.1
            var d: Float = step
            while d < extent {
                for sign: Float in [-1, 1] {
                    let (x, y) = point(Vec2(sign * d, sign * d), in: rect, extent: extent)
                    TextImage.fill(&image, x: Int(x), y: rect.y, width: 1, height: rect.size, color: Vec4(1, 1, 1, 0.05))
                    TextImage.fill(&image, x: rect.x, y: Int(y), width: rect.size, height: 1, color: Vec4(1, 1, 1, 0.05))
                }
                d += step
            }
            let (cx, cy) = point(.zero, in: rect, extent: extent)
            TextImage.fill(&image, x: Int(cx), y: rect.y, width: 1, height: rect.size, color: Vec4(1, 1, 1, 0.18))
            TextImage.fill(&image, x: rect.x, y: Int(cy), width: rect.size, height: 1, color: Vec4(1, 1, 1, 0.18))
        }

        /// Pixel position of an offset ([up, right] degrees) in a plot `extent` degrees from center to edge.
        func point(_ offset: Vec2, in rect: (x: Int, y: Int, size: Int), extent: Float) -> (Float, Float) {
            let half = Float(rect.size) / 2, scale = half / max(extent, 1e-3)
            return (Float(rect.x) + half + offset.y * scale, Float(rect.y) + half - offset.x * scale)
        }

        mutating func dot(_ x: Float, _ y: Float, radius: Float, color: Vec4) {
            let r = Int(radius.rounded(.up))
            for dy in -r...r {
                for dx in -r...r where Float(dx * dx + dy * dy) <= radius * radius + 0.5 {
                    TextImage.fill(&image, x: Int(x) + dx, y: Int(y) + dy, width: 1, height: 1, color: color)
                }
            }
        }

        mutating func line(_ a: (Float, Float), _ b: (Float, Float), color: Vec4) {
            let steps = max(Int(max(abs(b.0 - a.0), abs(b.1 - a.1)).rounded(.up)), 1)
            for i in 0...steps {
                let t = Float(i) / Float(steps)
                TextImage.fill(&image, x: Int(a.0 + (b.0 - a.0) * t), y: Int(a.1 + (b.1 - a.1) * t), width: 2, height: 2, color: color)
            }
        }

        mutating func circle(center: (Float, Float), radius: Float, color: Vec4) {
            guard radius > 0.5 else { return }
            let steps = max(Int(radius * 6), 24)
            for i in 0..<steps {
                let a = Float(i) / Float(steps) * 2 * Float.pi
                TextImage.fill(&image, x: Int(center.0 + cos(a) * radius), y: Int(center.1 + sin(a) * radius), width: 1, height: 1, color: color)
            }
        }
    }
}

// MARK: Play mode

/// A weapon event as the tools report it.
public struct WeaponEventInfo: Codable, Equatable, Sendable {
    public var sequence: Int
    public var kind: String
    public var time: Double
    public var shooter: EntityID?
    public var weapon: String
    public var shot: UInt64
    public var pellet: Int
    public var victim: EntityID?
    public var damage: Float
    public var distance: Float
    public var region: String
    public var killed: Bool
    public var point: Vec3
    public var rounds: Int

    @MainActor init(_ event: WeaponEvent, in world: World) {
        func id(_ e: Entity?) -> EntityID? { e.flatMap { world.isAlive($0) ? world.id(of: $0) : nil } }
        self.init(sequence: event.sequence, kind: event.kind.rawValue, time: event.time, shooter: id(event.shooter), weapon: event.weapon,
                  shot: event.shot, pellet: event.pellet, victim: id(event.victim), damage: event.damage, distance: event.distance,
                  region: event.region, killed: event.killed, point: event.point, rounds: event.rounds)
    }

    init(sequence: Int, kind: String, time: Double, shooter: EntityID?, weapon: String, shot: UInt64, pellet: Int, victim: EntityID?, damage: Float,
         distance: Float, region: String, killed: Bool, point: Vec3, rounds: Int) {
        self.sequence = sequence
        self.kind = kind
        self.time = time
        self.shooter = shooter
        self.weapon = weapon
        self.shot = shot
        self.pellet = pellet
        self.victim = victim
        self.damage = damage
        self.distance = distance
        self.region = region
        self.killed = killed
        self.point = point
        self.rounds = rounds
    }
}

/// A wielder's weapon now (`World.weaponStatus`).
public struct WeaponStatusInfo: Codable, Equatable, Sendable {
    public var weapon: String
    public var name: String
    public var fireMode: WeaponFireMode
    public var loaded: Int
    public var magazine: Int
    /// Spare rounds (-1: endless).
    public var reserve: Int
    public var reloading: Bool
    public var reloadProgress: Float
    public var charging: Bool
    public var charge: Float
    /// The cone shots go in now (degrees).
    public var spread: Float
    public var recoil: Vec2
    public var cooldown: Float
    public var shots: UInt64

    init(_ s: WeaponStatus) {
        weapon = s.weapon
        name = s.name
        fireMode = s.fireMode
        loaded = s.loaded
        magazine = s.magazine
        reserve = s.reserve
        reloading = s.reloading
        reloadProgress = s.reloadProgress
        charging = s.charging
        charge = s.charge
        spread = s.spread
        recoil = s.recoil
        cooldown = s.cooldown
        shots = s.shots
    }
}

public enum WeaponFireCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The wielder.
        public var entity: EntityID
        /// A .weapon path to arm it with first (sets or adds its Weapon component).
        public var weapon: String?
        /// Where the shot starts (default: the wielder's aim, `Weapon.aimHeight` above it).
        public var origin: Vec3?
        /// The direction (default: its aim plus the recoil built up); the spread is added.
        public var direction: Vec3?
        /// Charge weapons: the charge it fires at (0…1, default 1).
        public var charge: Float?
        public init(entity: EntityID, weapon: String? = nil, origin: Vec3? = nil, direction: Vec3? = nil, charge: Float? = nil) {
            self.entity = entity
            self.weapon = weapon
            self.origin = origin
            self.direction = direction
            self.charge = charge
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var succeeded: Bool
        /// Why not: noWeapon, cooldown, reloading, empty, badAim.
        public var failure: String?
        public var shot: UInt64?
        /// Each pellet's direction.
        public var directions: [Vec3]
        /// Hits on units and on geometry (hitscan); projectiles hit later (weapon.state's events).
        public var hits: [WeaponEventInfo]
        public var status: WeaponStatusInfo?
    }

    public static let id: CommandID = "weapon.fire"
    public static let title = "Fire Weapon"
    public static let doc = "While playing: fires one shot from `entity`'s weapon now (World.fireWeapon), through the same cooldown, ammo and spread as game code, along `direction` from `origin` (default its aim). `weapon` arms it with a .weapon first. Hitscan hits come back at once (victim, damage, region such as head, killed); projectiles fly in later frames (play.step, then weapon.state). Returns why it didn't fire (cooldown, reloading, empty, noWeapon)."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Weapons fire in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let entity = try world.require(arguments.entity)
        if let path = arguments.weapon {
            if world.has(Weapon.self, for: entity) {
                world.modify(Weapon.self, for: entity) { $0.weapon = path }
            } else {
                world.add(Weapon(weapon: path), to: entity)
            }
            guard world.equippedWeapon(of: entity) != nil else { throw CommandError.failed("\(title): no weapon '\(path)'") }
        }
        let result = world.fireWeapon(entity, origin: arguments.origin, direction: arguments.direction, charge: arguments.charge ?? 1)
        return Result(succeeded: result.succeeded, failure: result.failure?.rawValue, shot: result.shot?.number, directions: result.directions,
                      hits: result.hits.map { WeaponEventInfo($0, in: world) }, status: world.weaponStatus(of: entity).map(WeaponStatusInfo.init))
    }
}

public enum WeaponStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The wielder (omit for the events of every wielder).
        public var entity: EntityID?
        /// Events after this sequence number (default: the last `limit`).
        public var after: Int?
        /// The most events (default 30).
        public var limit: Int?
        public init(entity: EntityID? = nil, after: Int? = nil, limit: Int? = nil) {
            self.entity = entity
            self.after = after
            self.limit = limit
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var status: WeaponStatusInfo?
        public var events: [WeaponEventInfo]
        /// The newest sequence number (pass it as `after` next time).
        public var last: Int
        public var projectilesInFlight: Int
    }

    public static let id: CommandID = "weapon.state"
    public static let title = "Weapon State"
    public static let doc = "A wielder's weapon now (weapon, rounds loaded and magazine, reserve, reloading and its progress, charge, spread cone, recoil, cooldown, shots fired) and the weapon events (fired, hit with damage and region, impact, projectileLaunched, empty, reloadStarted, reloaded, chargeStarted, equipped). `after` continues from a previous call."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let state = world.weapons
        var entity: Entity?
        if let id = arguments.entity { entity = try world.require(id) }
        var events = Array(arguments.after.map { state.events(after: $0) } ?? state.events[...])
        if let entity { events = events.filter { $0.shooter == entity || $0.victim == entity } }
        let limit = max(arguments.limit ?? 30, 1)
        if events.count > limit { events = arguments.after == nil ? Array(events.suffix(limit)) : Array(events.prefix(limit)) }
        return Result(status: entity.flatMap { world.weaponStatus(of: $0) }.map(WeaponStatusInfo.init),
                      events: events.map { WeaponEventInfo($0, in: world) }, last: state.lastSequence,
                      projectilesInFlight: state.projectilesInFlight.count)
    }
}
