import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersLogic
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineUI

// The ability builder as an agent uses it (ability.* and aura.* tools, JSON in and out), as a
// user does (the Ability tab's form) and in play mode (ability.cast / .state / .log, the Visual
// Script nodes). ACRO_NEEDS 8.

@MainActor @Suite(.serialized) struct AbilityToolsTests {
    private func makeSession() -> EditorSession {
        EditorComponentCatalog.registerBuiltins()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        return session
    }

    private func project() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("AbilityToolsTests-\(UUID().uuidString)")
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

    @Test func examplesAreWarningFreeAndPreview() throws {
        for example in AbilityExamples.all {
            #expect(example.ability.problems().isEmpty, "\(example.name): \(example.ability.problems())")
            let preview = AbilityPreviewCommand.simulate(example.ability, key: "Spells/\(example.name).ability", arguments: .init(), assets: { nil })
            #expect(preview.casts == 1, "\(example.name) casts: \(preview.failures)")
            #expect(preview.failures.isEmpty, "\(example.name): \(preview.failures)")
        }
        let bolt = try #require(AbilityExamples.named("Frost Bolt"))
        let preview = AbilityPreviewCommand.simulate(bolt.ability, key: "Spells/FrostBolt.ability",
                                                     arguments: .init(casterStats: ["spellPower": 50], casts: 3), assets: { nil })
        #expect(preview.casts == 3)
        #expect(preview.totalDamage == 3 * (30 + 50 * 0.8))
        #expect(preview.aurasApplied == ["Chilled"])
        #expect(abs((preview.firstEffectAt ?? 0) - 2.0) < 0.05, "1.5 s cast + 0.5 s travel: \(preview.firstEffectAt ?? 0)")
        #expect(preview.spent["mana"] == 60)
        #expect(preview.timeline.first?.contains("Caster begins casting Frost Bolt (1.5 s).") == true, "\(preview.timeline)")
        #expect(preview.timeline.contains { $0.contains("Frost Bolt hits Target for 70 frost") })
        #expect(preview.timeline.contains { $0.contains("Target gains Chilled") })
    }

    @Test func newGetEditSetUndoAndPreviewThroughTools() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        var result = try call(session, "ability.new", ["folder": "Spells"])
        #expect(result["path"] as? String == "Spells/FrostBolt.ability")
        #expect((result["warnings"] as? [String]) == [], "\(result["warnings"] ?? "")")
        #expect((result["summary"] as? String)?.hasPrefix("1.5 s cast · 20 mana · 30 m · unit · global GCD") == true, "\(result["summary"] ?? "")")
        let id = try #require(result["asset"] as? String)

        // Edit: faster cast, a bigger hit, a longer chill, a stun aura and a requirement.
        result = try call(session, "ability.edit", [
            "asset": id, "fields": ["castTime": 1.2, "targeting": ["type": "unit", "radius": 3]],
            "updateEffects": ["0": ["amount": 40]], "updateAuras": ["chilled": ["duration": 10]],
            "addEffects": [["type": "applyAura", "aura": "frozen", "chance": 50]],
            "addAuras": [["id": "frozen", "name": "Frozen", "duration": 2, "crowdControl": "stun"]],
            "addRequirements": [["stat": "level", "min": 5]],
        ])
        #expect((result["warnings"] as? [String]) == [], "\(result["warnings"] ?? "")")
        #expect((result["effects"] as? [String])?.last == "2: applyAura frozen (50%)")
        let edited = try #require(session.assets?.abilityContents(of: AssetID(id)!))
        #expect(edited.castTime == 1.2 && edited.effects[0].amount == 40 && edited.auras[0].duration == 10)
        #expect(edited.targeting.radius == 3 && edited.requirements.count == 1 && edited.auras.count == 2)
        // The file lists only what differs from the defaults.
        let text = try String(contentsOf: session.assets!.project.url(forAssetPath: "Spells/FrostBolt.ability"), encoding: .utf8)
        #expect(!text.contains("\"lockout\"") && text.contains("\"crowdControl\" : \"stun\""), "\(text)")

        // Warnings come back; get reads the file; undo restores it.
        result = try call(session, "ability.edit", ["asset": id, "addEffects": [["type": "applyAura", "aura": "nope"]]])
        #expect((result["warnings"] as? [String])?.contains { $0.contains("no aura 'nope'") } == true)
        #expect(session.performUndo())
        let got = try call(session, "ability.get", ["path": "Spells/FrostBolt.ability"])
        #expect(((got["ability"] as? [String: Any])?["effects"] as? [Any])?.count == 3)

        let preview = try call(session, "ability.preview", ["asset": id, "casterStats": ["spellPower": 0]])
        #expect(preview["totalDamage"] as? Double == 40)
        #expect((preview["timeline"] as? [String])?.isEmpty == false)

        // ability.set replaces the file; examples list; a .aura file used by path.
        result = try call(session, "ability.examples", ["name": "Counterspell"])
        let counterspell = try #require((result["examples"] as? [[String: Any]])?.first?["ability"])
        result = try call(session, "ability.new", ["folder": "Spells", "name": "Counterspell", "ability": counterspell])
        #expect(result["path"] as? String == "Spells/Counterspell.ability")
        let aura = try call(session, "aura.new", ["folder": "Spells", "name": "Frailty",
                                                  "aura": ["name": "Frailty", "duration": 6, "modifiers": [["stat": "armor", "kind": "percent", "value": -20]]]])
        #expect((aura["warnings"] as? [String]) == [])
        _ = try call(session, "aura.edit", ["path": "Spells/Frailty.aura", "fields": ["duration": 9]])
        #expect(session.assets?.aura(path: "Spells/Frailty.aura")?.duration == 9)
        result = try call(session, "ability.set", ["path": "Spells/Counterspell.ability",
                                                   "ability": ["name": "Curse", "school": "shadow", "effects": [["type": "applyAura", "aura": "Spells/Frailty.aura"]]]])
        #expect((result["warnings"] as? [String]) == [], "\(result["warnings"] ?? "")")
        result = try call(session, "ability.set", ["path": "Spells/Counterspell.ability",
                                                   "ability": ["effects": [["type": "applyAura", "aura": "Spells/Missing.aura"]]]])
        #expect((result["warnings"] as? [String])?.contains { $0.contains("isn't in the project") } == true)
        #expect(session.performUndo())
        #expect(session.assets?.ability(path: "Spells/Counterspell.ability")?.name == "Curse")
    }

    @Test func theTabsFormEditsTheFileAndPreviews() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let created = try call(session, "ability.new", ["folder": "Spells"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(EditorBuilderRegistry.module(forFile: id, in: session)?.panelID == EditorLayout.abilityBuilder)
        let workspace = AbilityWorkspace(session: session)
        #expect(workspace.open(id))
        #expect(workspace.preview?.totalDamage == 30, "spell power 0: \(workspace.preview?.summary ?? "")")
        #expect(EditorBuilderTab.findSidebar(in: workspace.view) != nil, "the sidebar moves to the Inspector")
        // The settings grid shows every field, defaults included, with dropdowns for enums.
        func all(_ root: Widget) -> [Widget] { [root] + root.children.flatMap(all) }
        let grids = all(workspace.view).compactMap { $0 as? PropertyGrid }
        #expect(grids.count >= 5, "settings, projectile, a cost, two effects, an aura, its modifier: \(grids.count)")
        #expect(AbilityWorkspace.choices(for: "targeting.type") == AbilityTargetType.allCases.map(\.rawValue))
        #expect(AbilityWorkspace.choices(for: "crowdControl")?.first == "")
        // Add Effect appends a damage effect as one undo step.
        let add = try #require(workspace.view.descendant(named: "abilityBuilderAddEffect") as? Button)
        add.action?()
        workspace.update()
        #expect(session.assets?.abilityContents(of: id)?.effects.count == 3)
        #expect(workspace.preview?.totalDamage == 40, "the new 10 damage effect")
        #expect(session.performUndo())
        workspace.update()
        #expect(workspace.ability?.effects.count == 2, "the tab follows undo")
    }

    @Test func castStateAndLogInPlayModeAndVisualScriptNodes() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "ability.new", ["folder": "Spells"])
        let world = session.world
        let mage = world.spawn(Transform(), Name("Mage"), Health(max: 100, team: "players"), Caster(),
                               Attributes(pools: [ResourcePool(name: "mana", current: 100, max: 100)]))
        let mob = world.spawn(Transform(position: Vec3(0, 0, 10)), Name("Mob"), Health(max: 200, team: "mobs"),
                              Attributes(stats: [StatDefinition(name: "moveSpeed", base: 7)]))
        let mageID = try #require(world.ensureID(of: mage)).description, mobID = try #require(world.ensureID(of: mob)).description
        #expect(!session.commands.isAvailable("ability.cast"), "play mode only")
        session.play()
        defer { session.stop() }
        let live = session.world
        let cast = try call(session, "ability.cast", ["caster": mageID, "ability": "Spells/FrostBolt.ability", "target": mobID])
        #expect(cast["succeeded"] as? Bool == true, "\(cast)")
        var state = try call(session, "ability.state", ["entity": mageID])
        #expect((state["cast"] as? [String: Any])?["name"] as? String == "Frost Bolt")
        #expect((state["globalCooldowns"] as? [String: Any])?["global"] as? Double == 1.5)
        for _ in 0..<140 { session.tick(dt: 1.0 / 60) }
        state = try call(session, "ability.state", ["entity": mobID])
        #expect((state["auras"] as? [[String: Any]])?.first?["name"] as? String == "Chilled")
        #expect(state["movementMultiplier"] as? Double == 0.5)
        let log = try call(session, "ability.log", ["entity": mobID])
        let texts = (log["lines"] as? [[String: Any]])?.compactMap { $0["text"] as? String } ?? []
        #expect(texts.contains("Mage's Frost Bolt hits Mob for 30 frost."), "\(texts)")
        #expect(live.get(Health.self, for: live.entity(for: EntityID(mobID)!)!)?.current == 170)

        // The visual script nodes are registered with docs.
        VisualScriptNodes.registerEngineNodes()
        for id in ["ability.cast", "ability.castBar", "ability.cooldown", "ability.hasAura", "ability.applyAura", "ability.interrupt",
                   "ability.crowdControl", "event.castStart", "event.castEnd", "event.auraApplied", "event.auraRemoved", "event.combatLog"] {
            #expect(VisualScriptNodes.definition(id) != nil, "\(id)")
        }
    }

    /// An agent playtest: a visual script casts Frost Bolt at the Mob when the "cast" action is
    /// pressed; the agent presses it, steps frames and asserts the damage and the slow, saves
    /// the playtest and replays it.
    @Test func agentPlaytestCastsFrostBoltThroughAVisualScript() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "ability.new", ["folder": "Spells"])
        let world = session.world
        let mage = world.spawn(Transform(), Name("Mage"), Health(max: 100, team: "players"), Caster(),
                               Attributes(pools: [ResourcePool(name: "mana", current: 100, max: 100)]))
        world.spawn(Transform(position: Vec3(0, 0, 10)), Name("Mob"), Health(max: 200, team: "mobs"),
                    Attributes(stats: [StatDefinition(name: "moveSpeed", base: 7)]))
        let mageID = try #require(world.ensureID(of: mage)).description
        try call(session, "vscript.new", ["folder": "Scripts", "name": "Mage"])
        let graph: [String: Any] = [
            "actions": ["cast": ["key.q"]],
            "nodes": [["id": "press", "type": "event.actionPressed", "config": ["action": "cast"]],
                      ["id": "mob", "type": "world.findByName", "inputs": ["name": "Mob"]],
                      ["id": "cast", "type": "ability.cast", "inputs": ["ability": "Spells/FrostBolt.ability"]]],
            "links": [["press.out", "cast.in"], ["mob.entity", "cast.target"]],
        ]
        try call(session, "vscript.set", ["path": "Scripts/Mage.vscript", "graph": graph])
        try call(session, "vscript.attach", ["path": "Scripts/Mage.vscript", "entity": mageID])
        try call(session, "scene.saveAs", ["path": "Scenes/Arena.scene"])

        try call(session, "playtest.start", ["name": "frost bolt"])
        try call(session, "play.step", ["frames": 1])
        try call(session, "input.action", ["action": "cast"])
        try call(session, "play.step", ["frames": 150])
        let hit = try call(session, "playtest.assert", ["label": "Frost Bolt hit", "entity": "Mob", "component": "Health", "field": "current", "equals": 170])
        #expect(hit["passed"] as? Bool == true, "\(hit)")
        let slowed = try call(session, "playtest.assert", ["label": "Chilled", "entity": "Mob", "component": "Attributes", "field": "values.moveSpeed",
                                                           "equals": 3.5])
        #expect(slowed["passed"] as? Bool == true, "\(slowed)")
        try call(session, "playtest.save", ["path": "Playtests/FrostBolt"])
        try call(session, "playtest.stop")
        let replay = try call(session, "playtest.run", ["path": "Playtests/FrostBolt.playtest.json"])
        #expect(replay["passedCount"] as? Int == 2 && replay["failedCount"] as? Int == 0, "\(replay)")
    }
}
