import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersAudio
@testable import Engine
@testable import EngineAudio
@testable import EngineAssets

// MIDI and WAV exports of songs and sounds, and MIDI imports, as an agent (music.exportMidi,
// music.importMidi, music.exportWav, sfx.exportWav) and a user (the Music Builder's export row,
// the Assets panel's import) use them.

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
@Suite struct MusicExportToolsTests {
    private func project() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MusicExportToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    /// A two-bar song, quick to render in a debug build.
    private static let short: [String: Any] = [
        "tempo": 240, "sampleRate": 16000,
        "sections": [["name": "a", "bars": 1, "progression": "I"], ["name": "b", "bars": 1, "progression": "IV"]],
        "tracks": [["name": "MusicExportToolsTestsKeys", "instrument": "keys", "pattern": ["kind": "chords", "style": "block", "rate": 4]],
                   ["name": "MusicExportToolsTestsDrums", "instrument": "drums", "pattern": ["kind": "drums", "style": "rock"]]],
    ]

    @Test func midiExportAndImportRoundTrip() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "music.new", ["name": "Theme", "folder": "Music", "mood": "epic", "genre": "orchestral", "seed": 4])
        let exported = try call(session, "music.exportMidi", ["path": "Music/Theme.music"])
        #expect(exported["path"] as? String == "Music/Theme.mid")
        #expect((exported["notes"] as? Int ?? 0) > 100)
        let file = try #require(exported["file"] as? String)
        #expect(FileManager.default.fileExists(atPath: file))
        // An absolute path and one section.
        let outside = folder.appendingPathComponent("chorus.mid").path
        let one = try call(session, "music.exportMidi", ["path": "Music/Theme.music", "file": outside, "section": "chorus"])
        #expect(one["path"] == nil && (one["notes"] as? Int ?? 0) < (exported["notes"] as? Int ?? 0))
        #expect(throws: (any Error).self) { try call(session, "music.exportMidi", ["path": "Music/Theme.music", "section": "nope"]) }

        // Back into a new song: same key, tempo, tracks and instruments.
        let imported = try call(session, "music.importMidi", ["file": "Music/Theme.mid", "folder": "Imported", "name": "Theme Copy"])
        #expect(imported["path"] as? String == "Imported/Theme Copy.music")
        let originalID = try #require(session.assets?.id(forPath: "Music/Theme.music"))
        let copyID = try #require(session.assets?.id(forPath: "Imported/Theme Copy.music"))
        let original = try #require(session.assets?.musicBuild(of: originalID))
        let copy = try #require(session.assets?.musicBuild(of: copyID))
        #expect(copy.key == original.key && copy.scale == original.scale && copy.tempo == original.tempo)
        #expect(copy.tracks.map(\.instrument) == original.tracks.map(\.instrument))
        #expect(copy.songNotes().count <= original.songNotes().count && copy.songNotes().count > original.songNotes().count * 9 / 10)
        #expect(copy.duration == original.duration)
        #expect(throws: (any Error).self) { try call(session, "music.importMidi", ["file": "Music/missing.mid"]) }

        // The Assets panel's Import… turns a .mid into a .music instead of copying it.
        let model = AssetBrowserModel(session: session)
        let paths = model.importFiles([URL(fileURLWithPath: outside)])
        #expect(paths == ["chorus.music"])
        #expect(session.assets?.id(forPath: "chorus.mid") == nil)
        let asset = EditorBuildersAudio.musicAsset
        #expect(asset.importTitle == "Import MIDI…" && asset.importExtensions.contains("mid"))
    }

    @Test func wavExportFromToolAndWorkspace() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let created = try call(session, "music.new", ["name": "Short", "build": Self.short])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        let result = try call(session, "music.exportWav", ["path": "Short.music", "section": "b", "loops": 2, "tail": 0.25, "format": "float32"])
        #expect(result["path"] as? String == "Short - b.wav")
        #expect(result["sampleRate"] as? Int == 16000)
        #expect(abs((result["seconds"] as? Double ?? 0) - 2.25) < 0.01)
        #expect((result["peak"] as? Double ?? 0) > 0.01)
        // The WAV is now an audio asset.
        let wav = try #require(session.assets?.id(forPath: "Short - b.wav"))
        #expect(session.isSoundAsset(wav))
        #expect(throws: (any Error).self) { try call(session, "music.exportWav", ["path": "Short.music", "sampleRate": 5]) }

        // The Music Builder renders in the background, with progress and Cancel.
        let workspace = MusicBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.update()
        #expect(workspace.exporter.exportWAVButton.isEnabled)
        let target = folder.appendingPathComponent("song.wav")
        workspace.exporter.options = MusicWAVExportOptions(loops: 1, tail: 0, format: .pcm16, sampleRate: 8000)
        #expect(workspace.exporter.startWAVExport(to: target))
        #expect(workspace.exporter.isExporting)
        #expect(!workspace.exporter.startWAVExport(to: target), "one render at a time")
        #expect(workspace.exporter.waitForWAVExport(timeout: 60))
        #expect(!workspace.exporter.isExporting)
        #expect(workspace.exporter.message.hasPrefix("Wrote"))
        let decoded = try WAVDecoder(contentsOf: target)
        #expect(decoded.sampleRate == 8000 && decoded.frameCount == 2 * 8000)
        // Cancelled at once: nothing is written.
        let cancelled = folder.appendingPathComponent("cancelled.wav")
        workspace.exporter.options.loops = 64
        #expect(workspace.exporter.startWAVExport(to: cancelled))
        workspace.exporter.cancelWAVExport()
        #expect(workspace.exporter.waitForWAVExport(timeout: 60))
        #expect(workspace.exporter.message.contains("cancelled"))
        #expect(!FileManager.default.fileExists(atPath: cancelled.path))
        // Export MIDI… without a save dialog: next to the song.
        let suppressed = FilePicker.isSuppressed
        FilePicker.isSuppressed = true
        defer { FilePicker.isSuppressed = suppressed }
        #expect(workspace.exporter.exportMIDI())
        #expect(session.assets?.id(forPath: "Short.mid") != nil)
    }

    @Test func soundBuilderExportsWAV() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "sfx.new", ["name": "Coin", "folder": "Sounds", "preset": "coin", "seed": 7])
        let result = try call(session, "sfx.exportWav", ["path": "Sounds/Coin.sfx"])
        #expect(result["path"] as? String == "Sounds/Coin.wav")
        let decoded = try WAVDecoder(contentsOf: URL(fileURLWithPath: try #require(result["file"] as? String)))
        #expect(decoded.channelCount == 1 && (decoded.frameCount ?? 0) > 0)
        let id = try #require(session.assets?.id(forPath: "Sounds/Coin.sfx"))
        let workspace = SoundBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        let out = folder.appendingPathComponent("coin-float.wav")
        #expect(workspace.exportWAV(to: out) == out.path)
    }
}
