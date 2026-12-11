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

// Sampled instruments in the music builder tools: music.edit setting a track's samples,
// music.importSoundFont listing and importing a preset, and the Music Builder sidebar's
// Synth preset / Samples controls, each change one undo step.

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

private func sine(_ hz: Double, frames: Int, rate: Int) -> [Float] {
    (0..<frames).map { Float(0.5 * sin(2 * Double.pi * hz * Double($0) / Double(rate))) }
}

@MainActor
@Suite struct MusicSampleToolsTests {
    private func project() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MusicSampleToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    private func write(_ data: Data, at path: String, in session: EditorSession) throws {
        let url = try #require(session.assets).project.url(forAssetPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        session.assets?.refresh()
    }

    private func song() -> MusicBuild {
        MusicBuild(tempo: 120, sections: [MusicSection(name: "a", bars: 1, progression: "I")],
                   tracks: [MusicTrack(name: "MusicSampleToolsKeys", instrument: "keys", pattern: MusicPattern(kind: "chords", style: "block")),
                            MusicTrack(name: "MusicSampleToolsDrums", instrument: "drums", pattern: MusicPattern(kind: "drums", style: "rock"))],
                   sampleRate: 22050)
    }

    @Test func editSetsAndClearsATracksSamples() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try write(WAVWriter.encode(sine(440, frames: 4400, rate: 22050), channelCount: 1, sampleRate: 22050), at: "Sounds/MusicSampleToolsA4.wav", in: session)
        let id = try #require(session.createMusicBuildAsset(in: "Music", name: "Song", build: song()))
        let result = try call(session, "music.edit", ["asset": "asset:\(id)", "tracks": [
            ["name": "MusicSampleToolsKeys", "samples": ["zones": [["sample": "Sounds/MusicSampleToolsA4.wav", "root": "A4", "loop": true]]]],
            ["name": "MusicSampleToolsDrums", "samples": ["drums": ["kick": "Sounds/MusicSampleToolsA4.wav", "snare": "Sounds/Missing.wav"]]],
        ]])
        let build = try #require(session.assets?.musicBuild(of: id))
        #expect(build.track(named: "MusicSampleToolsKeys")?.samples?.zones?.first?.rootMIDI == 69)
        #expect(build.track(named: "MusicSampleToolsDrums")?.samples?.drums?["kick"]?.sample == "Sounds/MusicSampleToolsA4.wav")
        let warnings = try #require(result["warnings"] as? [String])
        #expect(warnings.contains { $0.contains("Missing.wav") && $0.contains("not found") }, "\(warnings)")
        // {} goes back to the synth; undo brings the samples back.
        try call(session, "music.edit", ["asset": "asset:\(id)", "tracks": [["name": "MusicSampleToolsKeys", "samples": [String: Any]()]]])
        #expect(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys")?.samples == nil)
        #expect(session.performUndo())
        #expect(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys")?.samples != nil)
        // music.set takes samples as part of the whole song.
        var whole = song()
        whole.tracks[0].samples = MusicSampler(zones: ["Sounds/MusicSampleToolsA4.wav"])
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(whole))
        try call(session, "music.set", ["asset": "asset:\(id)", "build": encoded])
        #expect(session.assets?.musicBuild(of: id)?.tracks[0].samples == whole.tracks[0].samples)
    }

    @Test func importSoundFontListsAndImportsPresets() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let font = SoundFontWriter(samples: [SoundFontWriter.Sample(name: "Tone", frames: sine(261.63, frames: 4000, rate: 22050), sampleRate: 22050,
                                                                    rootKey: 60, loopStart: 100, loopEnd: 3900)],
                                   presets: [SoundFontWriter.Preset(name: "MSTT Organ", program: 19,
                                                                    zones: [SoundFontWriter.Zone(sample: 0, generators: [(54, 1)])])])
        try write(font.data(), at: "Fonts/Tiny.sf2", in: session)
        let listed = try call(session, "music.importSoundFont", ["soundFontPath": "Fonts/Tiny.sf2"])
        let presets = try #require(listed["presets"] as? [[String: Any]])
        #expect(presets.count == 1 && presets[0]["name"] as? String == "MSTT Organ" && presets[0]["program"] as? Int == 19)
        let id = try #require(session.createMusicBuildAsset(in: "Music", name: "Song", build: song()))
        let original = try #require(session.assets?.musicBuild(of: id))
        let imported = try call(session, "music.importSoundFont", ["soundFontPath": "Fonts/Tiny.sf2", "program": 19, "path": "Music/Song.music",
                                                                    "track": "MusicSampleToolsKeys"])
        #expect(imported["files"] as? [String] == ["Fonts/Tiny MSTT Organ/Tone.wav"])
        let track = try #require(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys"))
        let zone = try #require(track.samples?.zones?.first)
        #expect(zone.sample == "Fonts/Tiny MSTT Organ/Tone.wav" && zone.root == "C4" && zone.loop == true && zone.loopStart == 100)
        #expect(track.samples?.preset == "MSTT Organ")
        #expect(session.assets?.id(forPath: "Fonts/Tiny MSTT Organ/Tone.wav") != nil)
        let music = try #require(imported["music"] as? [String: Any])
        #expect((music["warnings"] as? [String])?.isEmpty == true)
        // One undo step restores the song.
        #expect(session.performUndo())
        #expect(session.assets?.musicBuild(of: id) == original)
        #expect(throws: (any Error).self) { try call(session, "music.importSoundFont", ["soundFontPath": "Music/Song.music"]) }
    }

    @Test func sidebarSwitchesBetweenSynthAndSamples() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try write(WAVWriter.encode(sine(440, frames: 2205, rate: 22050), channelCount: 1, sampleRate: 22050), at: "Sounds/MusicSampleToolsTone.wav", in: session)
        let id = try #require(session.createMusicBuildAsset(in: "", name: "Song", build: song()))
        let workspace = MusicBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.select(track: "MusicSampleToolsKeys")
        let mode = try #require(workspace.view.descendant(named: "musicSoundSource") as? Dropdown)
        #expect(mode.selectedIndex == 0)
        mode.onChange?(1)
        workspace.update()
        #expect(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys")?.samples == MusicSampler(zones: []))
        let add = try #require(workspace.view.descendant(named: "musicAddSample") as? Button)
        add.action?()
        workspace.update()
        #expect(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys")?.samples?.zones
                == [MusicSampleZone(sample: "Sounds/MusicSampleToolsTone.wav", root: "C4")])
        let root = try #require(workspace.view.descendant(named: "musicZoneRoot.0") as? TextField)
        root.onSubmit?("A4")
        workspace.update()
        let loop = try #require(workspace.view.descendant(named: "musicZoneLoop.0") as? Checkbox)
        loop.onChange?(true)
        workspace.update()
        let zone = try #require(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys")?.samples?.zones?.first)
        #expect(zone.root == "A4" && zone.loop == true)
        // Each change was one undo step: four undos go back to the synth.
        for _ in 0..<4 { #expect(session.performUndo()) }
        workspace.update()
        #expect(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsKeys")?.samples == nil)
        // Drum tracks pick a sample per drum.
        workspace.select(track: "MusicSampleToolsDrums")
        let mode2 = try #require(workspace.view.descendant(named: "musicSoundSource") as? Dropdown)
        mode2.onChange?(1)
        workspace.update()
        let kick = try #require(workspace.view.descendant(named: "musicDrumSample.kick") as? Dropdown)
        kick.onChange?(1)
        workspace.update()
        #expect(session.assets?.musicBuild(of: id)?.track(named: "MusicSampleToolsDrums")?.samples?.drums?["kick"]?.sample
                == "Sounds/MusicSampleToolsTone.wav")
    }
}
