import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The sky tools as an agent uses them (sky.* tools, JSON in and out), including undo, nested
// edits, assignment to the scene and the time of day (ACRO_NEEDS 23).

@MainActor private func makeSkySession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func skyCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> Any {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
}

@MainActor
@Suite struct SkyToolsTests {
    @Test func newEditAssignTimeAndUndo() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SkyToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSkySession()
        try skyCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])

        let created = try #require(try skyCall(session, "sky.new", ["name": "Pale Reaches", "folder": "Skies", "preset": "pale",
                                                                    "settings": ["clouds": ["coverage": 0.7]]]) as? [String: Any])
        #expect(created["path"] as? String == "Skies/Pale Reaches.sky")
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        let profile = try #require(session.assets?.skyProfile(of: id))
        #expect(profile.clouds.coverage == 0.7)
        #expect(profile.atmosphere == SkyPreset.pale.profile.atmosphere, "the preset's other keys")

        // Nested edits merge; unknown keys are refused.
        try skyCall(session, "sky.edit", ["path": "Skies/Pale Reaches.sky", "changes": ["atmosphere": ["mieScattering": 40]]])
        #expect(session.assets?.skyProfile(of: id)?.atmosphere.mieScattering == 40)
        #expect(session.assets?.skyProfile(of: id)?.clouds.coverage == 0.7)
        #expect(throws: (any Error).self) { try skyCall(session, "sky.edit", ["path": "Skies/Pale Reaches.sky", "changes": ["clouds": ["nope": 1]]]) }
        // Warnings come back.
        let warned = try #require(try skyCall(session, "sky.edit", ["path": "Skies/Pale Reaches.sky", "changes": ["clouds": ["coverage": 3]]]) as? [String: Any])
        #expect((warned["warnings"] as? [String])?.contains { $0.contains("coverage") } == true)
        #expect(session.performUndo())
        #expect(session.assets?.skyProfile(of: id)?.clouds.coverage == 0.7)

        // Assign: the scene's environment draws it.
        try skyCall(session, "sky.assign", ["path": "Skies/Pale Reaches.sky"])
        var environment: SceneEnvironment?
        session.world.query(SceneEnvironment.self) { _, e in environment = e }
        #expect(environment?.sky == .atmosphere)
        #expect(environment?.skyProfile == AssetReference(id).description)

        // Time of day.
        let time = try #require(try skyCall(session, "sky.time", ["time": 6.5, "latitude": 50]) as? [String: Any])
        #expect(((time["clock"] as? [String: Any])?["time"] as? Double).map { abs($0 - 6.5) < 1e-4 } == true)
        #expect(session.world.timeOfDay()?.clock.latitude == 50)
        let examples = try #require(try skyCall(session, "sky.examples") as? [[String: Any]])
        #expect(examples.count == SkyPreset.allCases.count)
    }
}
