import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene

// Roadmap 8B over MCP: lobby.start / act / state / stop simulate a session game's lobby with
// local players on a loopback lobby service: joining by code, ready states, chat, host-only
// actions, the match start and host migration.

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
@Suite struct Lobby8BToolsTests {
    @Test func lobby8BAgentsSimulateALobby() throws {
        let session = makeSession()
        #expect(try call(session, "lobby.state")["active"] as? Bool == false)
        #expect(throws: (any Error).self) { try call(session, "lobby.act", ["player": 1, "action": "ready"]) }

        let started = try call(session, "lobby.start", ["players": 3, "names": ["Ana", "Ben", "Cy"], "name": "Tools", "maxMembers": 4])
        #expect(started["active"] as? Bool == true)
        #expect((started["code"] as? String)?.count == 6)
        #expect(started["members"] as? [String] == ["Ana (host)", "Ben", "Cy"])

        try call(session, "lobby.act", ["player": 2, "action": "ready"])
        try call(session, "lobby.act", ["player": 3, "action": "chat", "value": "hello"])
        let failed = try call(session, "lobby.act", ["player": 2, "action": "start"])
        let ben = (failed["players"] as? [[String: Any]])?[1]
        #expect((ben?["events"] as? [String])?.contains("failed: notHost") == true)
        #expect(failed["members"] as? [String] == ["Ana (host)", "Ben ready", "Cy"])
        #expect(failed["chat"] as? [String] == ["Cy: hello"])

        try call(session, "lobby.act", ["player": 1, "action": "sessionData", "key": "round", "value": "2"])
        let match = try call(session, "lobby.act", ["player": 1, "action": "start", "value": "10.0.0.1:7777"])
        #expect((match["match"] as? [String: Any])?["address"] as? String == "10.0.0.1:7777")
        #expect(match["phase"] as? String == "inGame")

        // The host leaves: Ben (the earliest joiner) hosts and keeps the session data.
        let migrated = try call(session, "lobby.act", ["player": 1, "action": "leave"])
        #expect(migrated["host"] as? String == "Ben")
        #expect(migrated["hostMigrations"] as? Int == 1)
        #expect((migrated["sessionData"] as? [String: String])?["round"] == "2")
        #expect(migrated["match"] == nil)

        try call(session, "lobby.act", ["player": 2, "action": "kick", "target": 3])
        let state = try call(session, "lobby.state")
        #expect(state["members"] as? [String] == ["Ben (host) ready"])
        #expect(try call(session, "lobby.stop")["active"] as? Bool == false)
        #expect(try call(session, "lobby.state")["active"] as? Bool == false)
    }
}
