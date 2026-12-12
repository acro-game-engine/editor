import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene

// Roadmap 10C over MCP: rollback.report classifies the world's systems for rollback, and
// rollback.syncTest runs the playing scene in deterministic mode, rolling back every tick, to
// catch nondeterminism.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
@Suite struct Rollback10CToolsTests {
    @Test func rollback10CToolsCheckAPlayingScene() throws {
        let session = makeSession()
        session.world.spawn(Transform(position: Vec3(0, -0.5, 0)), Collider(.box(Vec3(5, 0.5, 5))))
        let box = session.world.spawn(Transform(position: Vec3(0, 2, 0)), Collider(.box(Vec3(0.4, 0.4, 0.4))), RigidBody(.dynamic))
        #expect(throws: (any Error).self) { try call(session, "rollback.syncTest") }
        session.play()
        defer { session.stop() }

        // The new scene's spinning prop turns its Transform every frame in `.update` (`builtin.spin`):
        // presentation writing what the simulation hashes, which the sync test reports.
        var spinning: [Entity] = []
        session.world.query(Spin.self) { entity, _ in spinning.append(entity) }
        #expect(!spinning.isEmpty)
        let spun = try call(session, "rollback.syncTest", ["ticks": 30])
        #expect(spun["passed"] as? Bool == false)
        let spinDifferences = (spun["desync"] as? [String: Any])?["differences"] as? [[String: Any]] ?? []
        #expect(spinDifferences.contains { $0["component"] as? String == "Transform" }, "\(spinDifferences)")
        for entity in spinning { session.world.remove(Spin.self, from: entity) }

        let clean = try call(session, "rollback.syncTest", ["ticks": 90, "distance": 2])
        #expect(clean["passed"] as? Bool == true, "\(clean["summary"] ?? "")")
        #expect((clean["checks"] as? Int ?? 0) > 80)
        #expect(session.world.isDeterministic == false, "the scene goes back to normal mode")

        // A system with a counter outside the world: different on every resimulation.
        var counter: Float = 0
        session.world.addSystem("rollback10c.drift", stage: .fixedUpdate) { world in
            counter += 1
            world.modify(Transform.self, for: box) { $0.position.x = counter * 0.001 }
        }
        let report = try call(session, "rollback.report")
        let systems = report["systems"] as? [[String: Any]] ?? []
        #expect(systems.contains { $0["name"] as? String == "rollback10c.drift" && $0["safety"] as? String == "unknown" })
        #expect(systems.contains { $0["name"] as? String == "physics" && $0["safety"] as? String == "safe" })
        #expect((report["rollbackStates"] as? [String])?.contains("physics") == true)

        let dirty = try call(session, "rollback.syncTest", ["ticks": 30])
        #expect(dirty["passed"] as? Bool == false)
        let desync = dirty["desync"] as? [String: Any]
        let differences = desync?["differences"] as? [[String: Any]] ?? []
        #expect(differences.contains { $0["component"] as? String == "Transform" }, "\(differences)")
        #expect((dirty["unknown"] as? [String])?.contains("rollback10c.drift") == true)
    }
}
