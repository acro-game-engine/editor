import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets

// Roadmap 7C over MCP: achievements.new / get / unlock / setStat / reset (play mode, with the
// unlock toast), the Steam settings in settings.setProject, and steam.depots from exported builds.
// IDs are placeholders.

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
@Suite struct Achievements7CToolsTests {
    @Test func steam7CAgentsMakeAndTryAchievements() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Achievements7CTools-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        #expect(throws: (any Error).self) { try call(session, "achievements.get") }

        let made = try call(session, "achievements.new")
        #expect(made["path"] as? String == "Data/achievements.table")
        let ids = (made["achievements"] as? [[String: Any]])?.compactMap { ($0["definition"] as? [String: Any])?["id"] as? String }
        #expect(ids == ["firstSteps", "collector", "secretRoom"])
        #expect((made["warnings"] as? [String])?.isEmpty == true)
        #expect(made["playing"] as? Bool == false)
        #expect(throws: (any Error).self) { try call(session, "achievements.new") }  // exists
        #expect(throws: (any Error).self) { try call(session, "achievements.unlock", ["id": "firstSteps"]) }  // not playing

        // Play mode: unlocks toast, stats unlock at their threshold, reset locks again.
        try call(session, "play.start")
        defer { _ = try? call(session, "play.stop") }
        let unlocked = try call(session, "achievements.unlock", ["id": "firstSteps"])
        #expect(unlocked["playing"] as? Bool == true)
        _ = session.step(frames: 1)
        #expect(session.world.gameUI?.achievementToasts.current?.id == "firstSteps")
        #expect(throws: (any Error).self) { try call(session, "achievements.unlock", ["id": "nope"]) }
        try call(session, "achievements.setStat", ["stat": "coins", "value": 60])
        let stats = try call(session, "achievements.setStat", ["stat": "coins", "add": 40])
        #expect((stats["statValues"] as? [String: Double])?["coins"] == 100)
        let collector = (stats["achievements"] as? [[String: Any]])?.first { ($0["definition"] as? [String: Any])?["id"] as? String == "collector" }
        #expect((collector?["progress"] as? [String: Any])?["unlocked"] as? Bool == true)
        #expect(throws: (any Error).self) { try call(session, "achievements.setStat", ["stat": "coins"]) }
        let reset = try call(session, "achievements.reset", ["stats": true])
        #expect((reset["statValues"] as? [String: Double])?["coins"] == 0)
        #expect(session.world.achievements?.unlockedIDs.isEmpty == true)
        try call(session, "play.stop")
        #expect(session.world.achievements == nil)
    }

    @Test func steam7CDepotsFromExportedBuilds() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SteamDepots7CTools-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        #expect(throws: (any Error).self) { try call(session, "steam.depots") }  // no build.steam

        try call(session, "settings.setProject", ["build": ["steam": ["appID": 1000, "depots": ["linux": 1001], "branch": "beta"]],
                                                  "runtime": ["steam": ["enabled": true, "appID": 1000]]])
        #expect(session.project?.settings.runtime?.steam?.isEnabled == true)
        #expect(throws: (any Error).self) { try call(session, "steam.depots", ["platforms": ["linux"]]) }  // not exported yet

        // A stand-in for game.build's Linux export.
        let root = try #require(session.project?.root)
        let build = root.appendingPathComponent("Build/linux-x86_64", isDirectory: true)
        try FileManager.default.createDirectory(at: build, withIntermediateDirectories: true)
        try Data("bin".utf8).write(to: build.appendingPathComponent("Game"))
        try SteamDepots.writeAppIDFile(1000, into: build)
        let report = try call(session, "steam.depots")
        let script = try #require(report["appBuildScript"] as? String)
        #expect(script.hasSuffix("Build/steam/scripts/app_build_1000.vdf"))
        #expect(try String(contentsOfFile: script, encoding: .utf8).contains("\"SetLive\" \"beta\""))
        #expect((report["fileCounts"] as? [String: Int])?["linux"] == 1)  // steam_appid.txt left out
        #expect((report["command"] as? String)?.contains("+run_app_build") == true)
    }
}
