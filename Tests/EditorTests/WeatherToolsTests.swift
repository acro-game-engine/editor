import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The weather tools as an agent uses them (weather.* tools, JSON in and out), including undo,
// per-type edits, assignment to the scene, the state, GM overrides and the schedule (ACRO_NEEDS 25).

@MainActor private func makeWeatherSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func weatherCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> Any {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
}

@MainActor
@Suite struct WeatherToolsTests {
    @Test func newEditAssignStateForceAndUndo() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WeatherToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeWeatherSession()
        try weatherCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        let created = try #require(try weatherCall(session, "weather.new", ["name": "Greyhollow", "folder": "Weather", "preset": "greyhollow",
                                                                            "settings": ["transitionTime": 90]]) as? [String: Any])
        #expect(created["path"] as? String == "Weather/Greyhollow.weather")
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        let profile = try #require(session.assets?.weatherProfile(of: id))
        #expect(profile.transitionTime == 90)
        #expect(profile.types == WeatherPreset.greyhollow.profile.types)

        // Per-type edits; a new type comes from its built-in one; unknown keys are refused.
        try weatherCall(session, "weather.edit", ["path": "Weather/Greyhollow.weather",
                                                  "types": ["storm": ["lightning": 9], "snow": ["next": ["overcast": 1]]]])
        let edited = try #require(session.assets?.weatherProfile(of: id))
        #expect(edited.type(named: "storm")?.lightning == 9)
        #expect(edited.type(named: "snow")?.precipitation == .snow)
        #expect(throws: (any Error).self) {
            try weatherCall(session, "weather.edit", ["path": "Weather/Greyhollow.weather", "types": ["storm": ["nope": 1]]])
        }
        // Warnings come back; undo restores.
        let warned = try #require(try weatherCall(session, "weather.edit", ["path": "Weather/Greyhollow.weather",
                                                                            "types": ["storm": ["intensity": 4]]]) as? [String: Any])
        #expect((warned["warnings"] as? [String])?.contains { $0.contains("intensity") } == true)
        #expect(session.performUndo())
        #expect(session.assets?.weatherProfile(of: id)?.type(named: "storm")?.intensity == 1)

        // Assign: a global WeatherVolume is made.
        try weatherCall(session, "weather.assign", ["path": "Weather/Greyhollow.weather", "zone": "greyhollow"])
        var volume: WeatherVolume?
        session.world.query(WeatherVolume.self) { _, v in volume = v }
        #expect(volume?.profile == AssetReference(id).description)
        #expect(volume?.zone == "greyhollow")
        #expect(volume?.isGlobal == true)

        // State reads the file through the project; force overrides the schedule.
        let state = try #require(try weatherCall(session, "weather.state") as? [String: Any])
        let zones = try #require(state["zones"] as? [[String: Any]])
        #expect(zones.first?["zone"] as? String == "greyhollow")
        let forced = try #require(try weatherCall(session, "weather.force", ["type": "storm", "transition": 0]) as? [String: Any])
        #expect(forced["type"] as? String == "storm")
        #expect((forced["rain"] as? Double).map { $0 > 0.9 } == true)
        #expect(throws: (any Error).self) { try weatherCall(session, "weather.force", ["type": "hail"]) }

        // The schedule: the same list every time, shares summing to one.
        let schedule = try #require(try weatherCall(session, "weather.schedule", ["preset": "saltpanFlats", "zone": "saltpan",
                                                                                  "from": 1_800_000_000, "hours": 48]) as? [String: Any])
        let again = try #require(try weatherCall(session, "weather.schedule", ["preset": "saltpanFlats", "zone": "saltpan",
                                                                               "from": 1_800_000_000, "hours": 48]) as? [String: Any])
        #expect(NSDictionary(dictionary: schedule) == NSDictionary(dictionary: again))
        let shares = try #require(schedule["shares"] as? [String: Double])
        #expect(abs(shares.values.reduce(0, +) - 1) < 0.01)
        let examples = try #require(try weatherCall(session, "weather.examples") as? [[String: Any]])
        #expect(examples.count == WeatherPreset.allCases.count)
    }
}
