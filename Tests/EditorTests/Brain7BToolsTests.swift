import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersLogic
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineGameplay
@testable import EngineRendering

// Roadmap 7B in the behavior tools suite: brains as an agent uses them (brain.* tools, JSON in
// and out) and as a user does (the Brain tab and its live debugger), with perception.

@MainActor private func makeBrainSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func callBrain(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

extension BehaviorToolsTests {
    @MainActor private func brainProject() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Brain7BToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session = makeBrainSession()
        try callBrain(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    @Test func brain7BNewEditPreviewAndUndo() throws {
        let (session, folder) = try brainProject()
        defer { try? FileManager.default.removeItem(at: folder) }

        let created = try callBrain(session, "brain.new", ["preset": "guard", "folder": "AI"])
        #expect(created["path"] as? String == "AI/Guard.brain")
        #expect(created["warnings"] as? [String] == [])
        #expect((created["actions"] as? [String])?.map { $0.split(separator: ":")[0] } == ["patrol", "investigate", "search", "attack"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(session.isBrainFile(id))
        #expect(EditorBuilderRegistry.module(forFile: id, in: session)?.panelID == EditorLayout.brainBuilder)
        #expect(EditorBuilderRegistry.modules.contains { $0.asset?.newTitle == "New Brain" })

        let edited = try callBrain(session, "brain.edit", [
            "path": "AI/Guard.brain",
            "addActions": [["id": "flee", "considerations": [["input": "@health", "curve": "polynomial", "invert": true]],
                            "nodes": [["id": "run", "type": "flee", "target": "perceivedTarget"]]],
                           ["id": "bad", "weight": 0.1, "tree": "AI/Missing.behavior"]],
            "updateActions": ["attack": ["weight": 1.5]],
            "momentum": 0.3,
        ])
        #expect((edited["warnings"] as? [String])?.contains("'bad': no behavior tree 'AI/Missing.behavior'") == true)
        let brain = try #require(session.assets?.brainContents(of: id))
        #expect(brain.action("attack")?.weight == 1.5 && brain.momentum == 0.3 && brain.actions.count == 6)
        #expect(throws: (any Error).self) { try callBrain(session, "brain.edit", ["asset": id.description, "removeActions": ["ghost"]]) }

        let preview = try callBrain(session, "brain.preview", ["asset": id.description, "inputs": ["@health": 0.1]])
        #expect((preview["evaluation"] as? [String: Any])?["action"] as? String == "flee")
        #expect((preview["lines"] as? [String])?.contains { $0.hasPrefix("flee 0.") && $0.contains("@health") } == true)

        #expect(session.performUndo())
        #expect(session.assets?.brainContents(of: id) == Brain.preset(.guardian))
        let got = try callBrain(session, "brain.get", ["path": "AI/Guard.brain"])
        #expect((got["brain"] as? [String: Any])?["kind"] as? String == "utility")

        let goap = try callBrain(session, "brain.new", ["preset": "goapGuard", "folder": "AI"])
        let plan = try callBrain(session, "brain.preview", ["path": goap["path"] as? String ?? "", "facts": ["seesTarget": true], "inputs": ["@awareness": 1]])
        #expect((plan["evaluation"] as? [String: Any])?["plan"] as? [String] == ["chase", "attack"])
        let examples = try callBrain(session, "brain.examples", [:])
        #expect((examples["examples"] as? [[String: Any]])?.count == 3)
    }

    @Test func brain7BAssignPlayAndDebugLive() throws {
        let (session, folder) = try brainProject()
        defer { try? FileManager.default.removeItem(at: folder) }
        let created = try callBrain(session, "brain.new", ["preset": "guard"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        let npc = try #require(session.create(.empty, name: "Guard"))
        let thief = try #require(session.create(.empty, name: "Thief"))
        try callBrain(session, "brain.assign", ["entity": npc.description, "asset": id.description, "seed": 7])
        let entity = try session.world.require(npc)
        #expect(session.world.get(BrainRunner.self, for: entity)?.seed == 7)
        #expect(session.world.has(Perception.self, for: entity), "a Perception comes with it")
        #expect(session.performUndo())
        #expect(!session.world.has(BrainRunner.self, for: entity) && !session.world.has(Perception.self, for: entity), "one undo step")
        #expect(session.performRedo())
        try callBrain(session, "component.add", ["entity": thief.description, "component": "PerceptionTarget"])
        session.world.setWorldPosition(try session.world.require(thief), Vec3(0, 0, -5))

        let workspace = BrainWorkspace(session: session)
        session.onOpenBrain = { workspace.open($0) }
        try callBrain(session, "brain.open", ["asset": id.description])
        #expect(workspace.asset == id && session.openBrain == id)
        workspace.update()
        #expect(workspace.shownText.contains { $0.hasPrefix("Picks: patrol") }, "the preview from its own blackboard")

        session.play()
        for _ in 0..<60 { session.tick(dt: 1.0 / 30) }
        let state = try callBrain(session, "brain.state", [:])
        #expect(state["entity"] as? String == npc.description)
        #expect(state["action"] as? String == "attack", "\(state)")
        #expect((state["perceived"] as? [[String: Any]])?.first?["source"] as? String == "Thief")
        #expect((state["lines"] as? [String])?.count == 4)
        #expect((state["blackboard"] as? [String: String])?["seesTarget"] == "true")
        workspace.update()
        #expect(workspace.debugged == (try session.world.require(npc)))
        #expect(workspace.shownText.contains { $0.hasPrefix("Live: Guard") })
        #expect(workspace.shownText.contains { $0.hasPrefix("▶ attack") })
        session.stop()
        workspace.update()
        #expect(workspace.debugged == nil)

        // Form edits are one undo step each.
        workspace.addAction()
        workspace.update()
        #expect(session.assets?.brainContents(of: id)?.actions.count == 5)
        workspace.applyPreset(.worker)
        workspace.update()
        #expect(workspace.brain == Brain.preset(.worker))
        #expect(session.performUndo())
        workspace.update()
        #expect(workspace.brain?.actions.count == 5)
        workspace.close()
        #expect(workspace.asset == nil)
    }
}
