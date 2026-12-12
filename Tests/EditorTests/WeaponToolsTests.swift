import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersLogic
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineUI

// The weapon builder (Roadmap 6B) as an agent uses it (weapon.* tools, JSON in and out), as a
// user does (the Weapon tab's form and plot) and in play mode (weapon.fire / weapon.state).

@MainActor @Suite(.serialized) struct Weapons6BToolsTests {
    private func makeSession() -> EditorSession {
        EditorComponentCatalog.registerBuiltins()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        return session
    }

    private func project() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WeaponToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    @discardableResult
    private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
        let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    @Test func examplesAreWarningFreeAndSimulate() throws {
        for (key, weapon) in WeaponExamples.all {
            #expect(weapon.problems().isEmpty, "\(key): \(weapon.problems())")
            let shots = WeaponPreviewCommand.defaultShots(weapon)
            let simulation = WeaponPreviewSimulation.run(weapon, shots: shots)
            #expect(simulation.shots.count == shots, "\(key) fired \(simulation.shots.count) of \(shots)")
            #expect(simulation.shots.allSatisfy { $0.pellets.count == weapon.pellets }, "\(key)")
        }
        // The assault rifle climbs: its pattern kicks up every shot, and auto fire is 600 rpm.
        let rifle = WeaponPreviewSimulation.run(WeaponExamples.assaultRifle, shots: 30)
        #expect(abs((rifle.times.last ?? 0) - 29 * 0.1) < 0.02, "30 shots at 600 rpm: \(rifle.times.last ?? 0)")
        #expect(rifle.shots.last!.recoil.x > rifle.shots[1].recoil.x)
        // Spread blooms when shots come faster than it recovers.
        var bloomy = WeaponExamples.assaultRifle
        bloomy.spread.recovery = 1
        let bloom = WeaponPreviewSimulation.run(bloomy, shots: 30)
        #expect(bloom.shots.last!.cone > bloom.shots.first!.cone + 1, "\(bloom.shots.map(\.cone))")
        // Deterministic: the same seed gives the same shots; another seed moves the random parts.
        #expect(WeaponPreviewSimulation.run(WeaponExamples.assaultRifle, shots: 30) == rifle)
        #expect(WeaponPreviewSimulation.run(WeaponExamples.assaultRifle, shots: 30, seed: 7) != rifle)
        // The shotgun's pellets follow its fixed pattern; aiming narrows the sniper's cone.
        let shotgun = WeaponPreviewSimulation.run(WeaponExamples.shotgun, shots: 1)
        #expect(shotgun.shots[0].pellets.count == 8 && shotgun.shots[0].pellets[0] == .zero)
        let sniper = WeaponPreviewSimulation.run(WeaponExamples.sniperRifle, shots: 1, aiming: true)
        #expect(sniper.shots[0].cone < 0.05)
        // Burst fire: bursts of three, the rounds 0.065 s apart.
        let burst = WeaponPreviewSimulation.run(WeaponExamples.burstRifle, shots: 6)
        #expect(abs(burst.times[1] - burst.times[0] - 0.065) < 0.01 && burst.times[3] - burst.times[2] > 0.15, "\(burst.times)")
        // Charge: released at full charge after charge.time.
        let bow = WeaponPreviewSimulation.run(WeaponExamples.bow, shots: 2)
        #expect(bow.shots.allSatisfy { $0.charge >= 0.999 } && bow.times[0] >= 0.85, "\(bow.times)")
    }

    @Test func newGetEditSetUndoPreviewAndExamplesThroughTools() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        var result = try call(session, "weapon.new", ["folder": "Weapons"])
        #expect(result["path"] as? String == "Weapons/Pistol.weapon")
        #expect((result["warnings"] as? [String]) == [], "\(result["warnings"] ?? "")")
        #expect((result["summary"] as? String)?.hasPrefix("semi 400 rpm · hitscan · 25 physical · 12 rounds") == true, "\(result["summary"] ?? "")")
        let id = try #require(result["asset"] as? String)
        let asset = try #require(AssetID(id))
        #expect(session.isWeaponFile(asset))

        // Edit merges into sections: the damage amount changes, its falloff stays.
        result = try call(session, "weapon.edit", ["asset": id, "fields": ["fireRate": 450, "damage": ["amount": 30], "recoil": ["pattern": [[2, 0], [1.5, 0.3]]]]])
        #expect((result["warnings"] as? [String]) == [], "\(result["warnings"] ?? "")")
        var weapon = try #require(session.assets?.weaponContents(of: asset))
        #expect(weapon.fireRate == 450 && weapon.damage.amount == 30 && weapon.damage.falloffEnd == 50)
        #expect(weapon.recoil.pattern == [Vec2(2, 0), Vec2(1.5, 0.3)] && weapon.ammo.magazine == 12)
        // The file lists only what differs from the defaults.
        let text = try String(contentsOf: session.assets!.project.url(forAssetPath: "Weapons/Pistol.weapon"), encoding: .utf8)
        #expect(!text.contains("\"muzzleBone\"") && text.contains("\"fireRate\" : 450"), "\(text)")

        // Problems come back as warnings; undo restores the file; null resets a key.
        result = try call(session, "weapon.edit", ["asset": id, "fields": ["fireMode": "burst", "burst": ["count": 1], "effects": ["fire": "Sounds/Missing.sfx"]]])
        let warnings = result["warnings"] as? [String] ?? []
        #expect(warnings.contains { $0.contains("a burst of 1 round") }, "\(warnings)")
        #expect(warnings.contains { $0.contains("effects.fire: no asset 'Sounds/Missing.sfx'") }, "\(warnings)")
        #expect(session.performUndo())
        #expect(session.assets?.weaponContents(of: asset)?.fireMode == .semi)
        result = try call(session, "weapon.edit", ["path": "Weapons/Pistol.weapon", "fields": ["damage": ["falloffEnd": NSNull(), "falloffStart": NSNull()]]])
        #expect(session.assets?.weaponContents(of: asset)?.damage.falloffEnd == 0)
        #expect(throws: (any Error).self) { try call(session, "weapon.edit", ["asset": id, "fields": ["fireMode": "laser"]]) }

        // Get: as stored, or every key.
        var got = try call(session, "weapon.get", ["path": "Weapons/Pistol.weapon"])
        #expect((got["weapon"] as? [String: Any])?["seed"] == nil)
        got = try call(session, "weapon.get", ["asset": id, "full": true])
        #expect(((got["weapon"] as? [String: Any])?["effects"] as? [String: Any])?["muzzleBone"] as? String == "Muzzle")

        // Set replaces the whole file (omitted keys take their defaults); undoable.
        result = try call(session, "weapon.set", ["asset": id, "weapon": ["name": "Blaster", "fireMode": "auto", "fireRate": 900, "ammo": ["magazine": 40]]])
        #expect(result["name"] as? String == "Blaster" && (result["warnings"] as? [String]) == [])
        weapon = try #require(session.assets?.weaponContents(of: asset))
        #expect(weapon.fireMode == .auto && weapon.damage.amount == 20 && weapon.recoil.pattern.isEmpty)
        result = try call(session, "weapon.set", ["asset": id, "weapon": ["pellets": 0, "spread": ["base": 2, "max": 1]]])
        #expect((result["warnings"] as? [String])?.contains { $0.contains("pellets 0") } == true)
        #expect((result["warnings"] as? [String])?.contains { $0.contains("spread.max") } == true)
        #expect(session.performUndo())
        #expect(session.assets?.weaponContents(of: asset)?.name == "Blaster")

        // Preview: a PNG and the recoil path of a full magazine.
        let preview = try call(session, "weapon.preview", ["asset": id, "size": 200])
        #expect(preview["shots"] as? Int == 40)
        #expect((preview["recoilPath"] as? [Any])?.count == 40)
        let image = try #require(preview["image"] as? [String: Any])
        #expect(image["mimeType"] as? String == "image/png" && image["width"] as? Int == 2 * 200 + 24)
        let png = try #require((image["data"] as? String).flatMap { Data(base64Encoded: $0) })
        #expect(png.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        #expect((preview["damage"] as? NSNumber)?.doubleValue == 800, "\(preview["damage"] ?? "")")
        #expect((preview["summary"] as? String)?.hasPrefix("40 shots in ") == true, "\(preview["summary"] ?? "")")

        // Examples, and weapon.new from one.
        result = try call(session, "weapon.examples")
        #expect((result["examples"] as? [[String: Any]])?.map { $0["key"] as? String ?? "" }
                == ["pistol", "assaultRifle", "burstRifle", "shotgun", "sniperRifle", "bow", "rocketLauncher", "railgun"])
        result = try call(session, "weapon.examples", ["name": "Pump Shotgun"])
        #expect((result["examples"] as? [[String: Any]])?.first?["key"] as? String == "shotgun")
        #expect(throws: (any Error).self) { try call(session, "weapon.examples", ["name": "laser"]) }
        result = try call(session, "weapon.new", ["folder": "Weapons", "example": "bow"])
        #expect(result["path"] as? String == "Weapons/Longbow.weapon" && (result["warnings"] as? [String]) == [])
        let bowPreview = try call(session, "weapon.preview", ["path": "Weapons/Longbow.weapon", "shots": 3, "charge": 0.5])
        #expect(bowPreview["shots"] as? Int == 3)
        #expect(abs((bowPreview["damage"] as? Double ?? 0) - 3 * 35 * 1.5) < 0.01, "half charge: 1.5 × damage")
        #expect(throws: (any Error).self) { try call(session, "weapon.new", ["example": "laser"]) }
        #expect(throws: (any Error).self) { try call(session, "weapon.get", ["path": "Weapons/Missing.weapon"]) }
    }

    @Test func theTabsFormEditsTheFileAndPlots() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let created = try call(session, "weapon.new", ["folder": "Weapons", "example": "assaultRifle"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(EditorBuilderRegistry.module(forFile: id, in: session)?.panelID == EditorLayout.weaponBuilder)
        #expect(EditorBuilderRegistry.panelOrder.contains(EditorLayout.weaponBuilder) && EditorLayout.panelIDs.contains(EditorLayout.weaponBuilder))
        let workspace = WeaponWorkspace(session: session)
        #expect(workspace.open(id))
        #expect(workspace.simulation?.shots.count == 30, "a full magazine")
        #expect(EditorBuilderTab.findSidebar(in: workspace.view) != nil, "the sidebar moves to the Inspector")
        func all(_ root: Widget) -> [Widget] { [root] + root.children.flatMap(all) }
        let grids = all(workspace.view).compactMap { $0 as? PropertyGrid }
        #expect(grids.count == 7, "firing, damage, recoil, spread, ammo, effects, aim: \(grids.count)")
        #expect(WeaponWorkspace.choices(for: "fireMode") == WeaponFireMode.allCases.map(\.rawValue))
        #expect(WeaponWorkspace.choices(for: "reloadStyle") == ["magazine", "single"])
        #expect(workspace.view.descendant(named: "weaponBuilderPlot") is WeaponPlotView)
        // Aiming narrows the plotted cone.
        let cone = workspace.simulation?.shots.first?.cone ?? 0
        let aiming = try #require(workspace.view.descendant(named: "weaponBuilderAiming") as? Checkbox)
        aiming.onChange?(true)
        #expect((workspace.simulation?.shots.first?.cone ?? 1) < cone)

        // Clear Recoil Pattern is one undo step; the tab follows undo.
        let clear = try #require(workspace.view.descendant(named: "weaponBuilderClearRecoilpattern") as? Button)
        clear.action?()
        workspace.update()
        #expect(session.assets?.weaponContents(of: id)?.recoil.pattern.isEmpty == true)
        #expect(workspace.weapon?.recoil.pattern.isEmpty == true)
        #expect(session.performUndo())
        workspace.update()
        #expect(workspace.weapon?.recoil.pattern.count == 8, "the tab follows undo")

        // A projectile weapon in burst mode shows those sections; MCP edits show up in the tab.
        try call(session, "weapon.edit", ["asset": id.description, "fields": ["fireMode": "burst", "delivery": "projectile"]])
        workspace.update()
        #expect(all(workspace.view).compactMap { $0 as? PropertyGrid }.count == 9, "+ burst and projectile")
        // weapon.open shows it through the session hook.
        var opened: AssetID?
        session.onOpenWeapon = { opened = $0 }
        try call(session, "weapon.open", ["path": "Weapons/AssaultRifle.weapon"])
        #expect(opened == id && session.openWeapon == id)
    }

    @Test func fireAndStateInPlayMode() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "weapon.new", ["folder": "Weapons", "example": "pistol"])
        let world = session.world
        let shooter = world.spawn(Transform(), Name("Shooter"), Health(max: 100, team: "players"))
        let dummy = world.spawn(Transform(position: Vec3(0, 0, 10)), Name("Dummy"), Health(max: 100, team: "dummies"),
                                Hurtbox(shape: .capsule(from: Vec3(0, 0.3, 0), to: Vec3(0, 1.8, 0), radius: 0.4), region: "body"))
        let shooterID = try #require(world.ensureID(of: shooter)).description, dummyID = try #require(world.ensureID(of: dummy)).description
        #expect(!session.commands.isAvailable("weapon.fire"), "play mode only")
        session.play()
        defer { session.stop() }
        var fired = try call(session, "weapon.fire", ["entity": shooterID, "weapon": "Weapons/Pistol.weapon",
                                                       "origin": [0, 1.2, 0], "direction": [0, 0, 1]])
        #expect(fired["succeeded"] as? Bool == true, "\(fired)")
        let hits = fired["hits"] as? [[String: Any]] ?? []
        #expect(hits.first?["victim"] as? String == dummyID && hits.first?["damage"] as? Double == 25, "\(hits)")
        #expect((fired["status"] as? [String: Any])?["loaded"] as? Int == 11)
        // Right away again: the cooldown (400 rpm) refuses it.
        fired = try call(session, "weapon.fire", ["entity": shooterID, "origin": [0, 1.2, 0], "direction": [0, 0, 1]])
        #expect(fired["failure"] as? String == "cooldown", "\(fired)")
        let state = try call(session, "weapon.state", ["entity": shooterID])
        #expect((state["status"] as? [String: Any])?["name"] as? String == "Pistol")
        let kinds = (state["events"] as? [[String: Any]])?.compactMap { $0["kind"] as? String } ?? []
        #expect(kinds.contains("fired") && kinds.contains("hit"), "\(kinds)")
        let live = session.world
        #expect(live.get(Health.self, for: live.entity(for: EntityID(dummyID)!)!)?.current == 75)
    }
}
