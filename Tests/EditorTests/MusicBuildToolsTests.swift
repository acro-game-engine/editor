import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersAudio
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAudio
@testable import EngineAssets
@testable import EngineUI

// The music builder as an agent uses it (music.* tools) and as a user does (MusicBuilderWorkspace), with undo.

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
@Suite struct MusicBuildToolsTests {
    private func project() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MusicBuildToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    @Test func newGetEditGenerateAndUndo() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let created = try call(session, "music.new", ["name": "Theme", "folder": "Music", "mood": "happy", "genre": "chiptune", "seed": 3])
        #expect(created["path"] as? String == "Music/Theme.music")
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(session.isMusicBuildFile(id))
        #expect(session.assets?.musicBuild(of: id) == MusicGenerator.song(MusicGenerateOptions(mood: .happy, genre: .chiptune, seed: 3)))
        #expect((created["warnings"] as? [String])?.isEmpty == true)
        let sections = try #require(created["sections"] as? [[String: Any]])
        #expect(sections.contains { ($0["chords"] as? [[String: Any]])?.isEmpty == false })

        // Targeted edits: a progression, a new track with notes, a muted part, warnings for bad input.
        let edited = try call(session, "music.edit", [
            "path": "Music/Theme.music", "tempo": 150,
            "sections": [["name": "verse", "progression": "ii7 V7 Imaj7 Xyz"]],
            "tracks": [["name": "MusicBuildToolsTestsBells", "instrument": "bell"]],
            "parts": [["section": "verse", "track": "MusicBuildToolsTestsBells", "add": [["pitch": "E5", "start": 0, "length": 2], ["degree": 5, "start": 2]]],
                      ["section": "nowhere", "track": "Lead", "mute": true]],
        ])
        var build = try #require(session.assets?.musicBuild(of: id))
        #expect(build.tempo == 150)
        #expect(build.section(named: "verse")?.progression == "ii7 V7 Imaj7 Xyz")
        #expect(build.section(named: "verse")?.tracks?["MusicBuildToolsTestsBells"]?.notes?.count == 2)
        let warnings = try #require(edited["warnings"] as? [String])
        #expect(warnings.contains { $0.contains("Xyz") })
        #expect(warnings.contains { $0.contains("nowhere") })
        let verse = try #require((edited["sections"] as? [[String: Any]])?.first { $0["name"] as? String == "verse" })
        let chordNotes = (verse["chords"] as? [[String: Any]])?.compactMap { $0["notes"] as? String } ?? []
        #expect(chordNotes.count == 3)

        // Remove a note at a beat, randomize / mutate / fill a melody.
        try call(session, "music.edit", ["path": "Music/Theme.music",
                                         "parts": [["section": "verse", "track": "MusicBuildToolsTestsBells", "removeAt": [["start": 2]]]]])
        #expect(session.assets?.musicBuild(of: id)?.section(named: "verse")?.tracks?["MusicBuildToolsTestsBells"]?.notes?.count == 1)
        try call(session, "music.edit", ["path": "Music/Theme.music", "randomize": ["track": "Chords", "seed": 4],
                                         "fillMelody": ["track": "Lead", "section": "chorus", "seed": 9]])
        build = try #require(session.assets?.musicBuild(of: id))
        #expect(build.section(named: "chorus")?.tracks?["Lead"]?.notes?.isEmpty == false)

        // Generate a different song; undo brings the edited one back.
        let before = try #require(session.assets?.musicBuild(of: id))
        try call(session, "music.generate", ["path": "Music/Theme.music", "mood": "calm", "genre": "ambient", "seed": 5])
        #expect(session.assets?.musicBuild(of: id)?.genre == "ambient")
        #expect(session.performUndo())
        #expect(session.assets?.musicBuild(of: id) == before)

        // Suggestions, play (no audio device in tests), set.
        let suggested = try call(session, "music.suggestChords", ["after": "I IV V"])
        #expect((suggested["suggestions"] as? [[String: Any]])?.first?["chord"] as? String == "I")
        let fromFile = try call(session, "music.suggestChords", ["path": "Music/Theme.music", "section": "chorus"])
        #expect((fromFile["suggestions"] as? [[String: Any]])?.isEmpty == false)
        let played = try call(session, "music.play", ["path": "Music/Theme.music", "section": "chorus"])
        #expect(played["played"] as? Bool == false)
        try call(session, "music.set", ["path": "Music/Theme.music", "build": ["tempo": 90, "sections": [["name": "a", "bars": 2, "progression": "I IV"]]]])
        #expect(session.assets?.musicBuild(of: id)?.sections.count == 1)
        #expect(session.performUndo())
        #expect(session.assets?.musicBuild(of: id) == before)
        #expect(throws: (any Error).self) { try call(session, "music.play", ["path": "Music/Theme.music", "section": "nope"]) }
    }

    @Test func workspaceEditsAreUndoable() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let id = try #require(session.createMusicBuildAsset(in: "", name: "Song",
                                                             build: MusicGenerator.song(MusicGenerateOptions(mood: .sad, genre: .lofi, seed: 2))))
        let workspace = MusicBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        let original = try #require(workspace.build)
        workspace.select(section: "verse", track: "Lead")
        #expect(!workspace.pianoRoll.notes.isEmpty)
        #expect(workspace.pianoRoll.notes.contains { $0.explicitIndex != nil })
        let count = original.section(named: "verse")?.tracks?["Lead"]?.notes?.count ?? 0
        workspace.addNote(midi: 72, drum: nil, start: 0.5)
        #expect(workspace.hasPendingEdit)
        workspace.update()
        #expect(session.assets?.musicBuild(of: id)?.section(named: "verse")?.tracks?["Lead"]?.notes?.count == count + 1)
        workspace.removeNote(0)
        workspace.update()
        #expect(session.assets?.musicBuild(of: id)?.section(named: "verse")?.tracks?["Lead"]?.notes?.count == count)
        workspace.generate()
        workspace.update()
        #expect(session.assets?.musicBuild(of: id) != original)
        #expect(session.performUndo())
        #expect(session.performUndo())
        #expect(session.performUndo())
        workspace.update()
        #expect(session.assets?.musicBuild(of: id) == original)
        #expect(workspace.build == original)
        // Drum rows on a drum track.
        workspace.select(track: "Drums")
        #expect(workspace.pianoRoll.rows.allSatisfy { $0.drum != nil })
        #expect(!workspace.play(), "no audio device in tests")
    }

    @Test func musicFilesAreSoundsAndHaveTheirTab() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let id = try #require(session.createMusicBuildAsset(in: "Music", name: "Loop"))
        #expect(session.isSoundAsset(id))
        #expect(EditorIcons.assetKind(forFile: "Music/Loop.music") == .audio)
        #expect(EditorIcons.panelIconNames[EditorLayout.musicBuilder] != nil)
        #expect(EditorLayout.panelIDs.contains(EditorLayout.musicBuilder))
        #expect(EditorBuilderRegistry.module(forFile: id, in: session)?.panelID == EditorLayout.musicBuilder)
        #expect(EditorBuilderRegistry.modules.contains { $0.asset?.newTitle == "New Music" })
    }
}
