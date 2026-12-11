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

// Built-in instruments and SFZ import in the music builder tools: music.instruments,
// music.useInstrument (samples copied into Assets/Instruments/, one undo step), music.new /
// music.generate with `sampled`, music.importSfz, and the sidebar's Built-in row.

@MainActor private func instrumentToolsSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func instrumentToolsCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
@Suite struct MusicInstrumentToolsTests {
    private func project() throws -> (EditorSession, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MusicInstrumentToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session = instrumentToolsSession()
        try instrumentToolsCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    private func song() -> MusicBuild {
        MusicBuild(tempo: 120, sections: [MusicSection(name: "a", bars: 1, progression: "I")],
                   tracks: [MusicTrack(name: "MusicInstrumentToolsKeys", instrument: "keys", pattern: MusicPattern(kind: "chords", style: "block")),
                            MusicTrack(name: "MusicInstrumentToolsDrums", instrument: "drums", pattern: MusicPattern(kind: "drums", style: "rock"))],
                   sampleRate: 22050)
    }

    @Test func theBuiltInsAreCompleteAndConsistent() throws {
        let all = MusicBuiltInInstruments.all
        #expect(all.count >= 30 && all.count <= 45, "\(all.map(\.id))")
        let dir = try #require(MusicBuiltInInstruments.directory)
        var total = 0
        for inst in all {
            #expect(!inst.source.isEmpty && MusicBuiltInInstruments.categories.contains(inst.category))
            let pinned = ["https://github.com/sgossner/", "https://github.com/sfzinstruments/", "https://github.com/freepats/"]
            #expect(!inst.sources.isEmpty && inst.sources.allSatisfy { url in pinned.contains { url.hasPrefix($0) } }, "\(inst.sources)")
            for url in MusicBuiltInInstruments.files(of: inst) {
                let data = try Data(contentsOf: url)
                #expect(AudioFile.format(of: data) == .vorbis, "\(url.lastPathComponent)")
                total += data.count
            }
            if inst.isDrums {
                #expect(Set(inst.samples.drums?.keys.map { $0 } ?? []) == Set(MusicDrum.allCases.map(\.rawValue)), "every drum has a sample")
                continue
            }
            #expect(inst.samples.program != nil, "\(inst.name) has a General MIDI program")
            // Every key is covered exactly once per velocity layer.
            let zones = inst.samples.zones ?? []
            let layers = Set(zones.map { $0.velocityLow ?? 0 })
            for layer in layers {
                let layerZones = zones.filter { ($0.velocityLow ?? 0) == layer }
                for key in 0...127 {
                    let n = layerZones.filter { key >= $0.lowMIDI && key <= $0.highMIDI }.count
                    #expect(n == 1, "\(inst.name) key \(key) is in \(n) zones of the layer from velocity \(layer)")
                }
            }
        }
        #expect(total < 22_000_000, "the pack is \(total) bytes")
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("LICENSE.md").path))
        #expect(MusicBuiltInInstruments.named("grand piano")?.id == "GrandPiano")
        #expect(MusicBuiltInInstruments.named("Strings (VSCO 2 CE)")?.id == "Strings")
    }

    @Test func listAndUseABuiltInInstrument() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let list = try #require(try instrumentToolsCall(session, "music.instruments")["instruments"] as? [[String: Any]])
        #expect(list.count == MusicBuiltInInstruments.all.count)
        let piano = try #require(list.first { $0["id"] as? String == "GrandPiano" })
        #expect(piano["program"] as? Int == 0 && piano["drums"] as? Bool == false && piano["title"] as? String == "Grand Piano (VCSL)")
        let assets = try #require(session.assets)
        let id = try assets.createMusicBuild(song(), at: "MusicInstrumentTools.music")
        let result = try instrumentToolsCall(session, "music.useInstrument", ["path": "MusicInstrumentTools.music", "track": "MusicInstrumentToolsKeys",
                                                                              "instrument": "Grand Piano"])
        let files = try #require(result["files"] as? [String])
        #expect(files.count == MusicBuiltInInstruments.named("GrandPiano")!.samples.samplePaths.count)
        #expect(files.allSatisfy { $0.hasPrefix("Instruments/Grand Piano/") })
        for file in files { #expect(assets.id(forPath: file) != nil, "\(file) is an asset") }
        let track = try #require(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsKeys"))
        #expect(track.samples?.preset == "Grand Piano (VCSL)" && track.samples?.program == 0)
        #expect(track.samples?.zones?.allSatisfy { $0.sample.hasPrefix("Instruments/Grand Piano/") } == true)
        // Using it again copies nothing.
        let again = try instrumentToolsCall(session, "music.useInstrument", ["path": "MusicInstrumentTools.music", "track": "MusicInstrumentToolsKeys",
                                                                             "instrument": "GrandPiano"])
        #expect((again["files"] as? [String])?.isEmpty == true)
        // A drum kit on the drum track; not on a pitched one.
        try instrumentToolsCall(session, "music.useInstrument", ["path": "MusicInstrumentTools.music", "track": "MusicInstrumentToolsDrums",
                                                                 "instrument": "Drum Kit"])
        #expect(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsDrums")?.samples?.drums?["snare"] != nil)
        #expect(throws: (any Error).self) {
            try instrumentToolsCall(session, "music.useInstrument", ["path": "MusicInstrumentTools.music", "track": "MusicInstrumentToolsKeys",
                                                                     "instrument": "DrumKit"])
        }
        #expect(throws: (any Error).self) {
            try instrumentToolsCall(session, "music.useInstrument", ["path": "MusicInstrumentTools.music", "track": "x", "instrument": "Bagpipes"])
        }
        // One undo step each.
        #expect(session.performUndo())
        #expect(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsDrums")?.samples == nil)
        #expect(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsKeys")?.samples != nil)
        // The MIDI export writes the instrument's program.
        let midi = try instrumentToolsCall(session, "music.exportMidi", ["path": "MusicInstrumentTools.music"])
        #expect(midi["tracks"] as? Int ?? 0 >= 2)
    }

    @Test func generateWithBuiltIns() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)
        let made = try instrumentToolsCall(session, "music.new", ["name": "MusicInstrumentToolsOrchestra", "genre": "orchestral", "mood": "epic",
                                                                  "seed": 3, "sampled": true])
        let id = try #require(assets.id(forPath: "MusicInstrumentToolsOrchestra.music"))
        _ = made
        let build = try #require(assets.musicBuild(of: id))
        let sampled = build.tracks.filter { $0.usesSamples }
        #expect(sampled.count == build.tracks.count, "\(build.tracks.map { "\($0.name): \($0.instrument) \($0.samples?.preset ?? "-")" })")
        #expect(build.track(named: "Chords")?.samples?.preset == "Choir Aahs (Karoryfer Hadzi-Fia vowel)", "epic: a choir")
        #expect(build.track(named: "Drums")?.samples?.preset == "Epic Percussion (VCSL + VSCO 2 CE)", "epic: timpani")
        for path in build.samplePaths { #expect(assets.id(forPath: path) != nil, "\(path) was copied") }
        // Rock: the rock kit, electric bass and guitars.
        try instrumentToolsCall(session, "music.new", ["name": "MusicInstrumentToolsRock", "genre": "rock", "mood": "happy", "seed": 2, "sampled": true])
        let rockID = try #require(assets.id(forPath: "MusicInstrumentToolsRock.music"))
        let rock = try #require(assets.musicBuild(of: rockID))
        #expect(rock.track(named: "Drums")?.samples?.preset == "Rock Kit (Virtuosity Drums)")
        #expect(rock.track(named: "Bass")?.samples?.preset == "Electric Bass (Karoryfer Swagbass)")
        #expect(rock.track(named: "Chords")?.samples?.preset?.contains("Guitar") == true)
        // A chiptune song keeps its synths; music.generate can switch to sampled.
        try instrumentToolsCall(session, "music.new", ["name": "MusicInstrumentToolsChip", "genre": "chiptune", "sampled": true])
        let chip = try #require(assets.id(forPath: "MusicInstrumentToolsChip.music"))
        #expect(assets.musicBuild(of: chip)?.tracks.contains { $0.usesSamples } == false)
        try instrumentToolsCall(session, "music.generate", ["path": "MusicInstrumentToolsChip.music", "genre": "lofi", "sampled": true])
        let lofi = try #require(assets.musicBuild(of: chip))
        #expect(lofi.track(named: "Chords")?.samples?.preset == "Grand Piano (VCSL)")
        #expect(lofi.track(named: "Bass")?.samples?.preset == "Electric Bass (Karoryfer Swagbass)")
        #expect(lofi.track(named: "Drums")?.samples?.preset == "Rock Kit (Virtuosity Drums)" && lofi.track(named: "Drums")?.synth?.cutoff != nil,
                "lofi: a soft, darker rock kit")
    }

    @Test func importSfzOntoATrack() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)
        let id = try assets.createMusicBuild(song(), at: "Songs/MusicInstrumentToolsSfz.music")
        // An SFZ outside the project, its samples beside it.
        let library = folder.appendingPathComponent("Library")
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        let sine = (0..<4410).map { Float(0.5 * sin(2 * Double.pi * 440 * Double($0) / 44100)) }
        for name in ["a4", "kick", "snare"] {
            try WAVWriter.encode(sine, channelCount: 1, sampleRate: 44100).write(to: library.appendingPathComponent("\(name).wav"))
        }
        try Data("<region> sample=a4.wav pitch_keycenter=a4 loop_mode=loop_continuous fil_type=lpf_1p\n<region> sample=a4.wav key=90 trigger=release\n".utf8)
            .write(to: library.appendingPathComponent("Keys.sfz"))
        try Data("<group> pitch_keytrack=0\n<region> sample=kick.wav key=36\n<region> sample=snare.wav key=38\n".utf8)
            .write(to: library.appendingPathComponent("Kit.sfz"))
        let result = try instrumentToolsCall(session, "music.importSfz", ["sfzPath": library.appendingPathComponent("Keys.sfz").path,
                                                                          "path": "Songs/MusicInstrumentToolsSfz.music", "track": "MusicInstrumentToolsKeys"])
        #expect(result["files"] as? [String] == ["Songs/Keys/a4.wav"])
        #expect(result["zones"] as? Int == 1)
        #expect(result["unsupported"] as? [String] == ["fil_type"])
        #expect((result["warnings"] as? [String])?.contains { $0.contains("release-trigger") } == true)
        let keys = try #require(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsKeys")?.samples)
        #expect(keys.zones?.first?.root == "A4" && keys.zones?.first?.loop == true)
        // Drums: mapped by General MIDI note onto the drum track.
        let kit = try instrumentToolsCall(session, "music.importSfz", ["sfzPath": library.appendingPathComponent("Kit.sfz").path,
                                                                       "path": "Songs/MusicInstrumentToolsSfz.music", "track": "MusicInstrumentToolsDrums"])
        #expect(kit["zones"] as? Int == 2)
        let drums = try #require(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsDrums")?.samples?.drums)
        #expect(drums["kick"]?.sample == "Songs/Kit/kick.wav" && drums["snare"]?.sample == "Songs/Kit/snare.wav")
        // An .sfz inside the project is an asset and can be named by its path.
        try FileManager.default.createDirectory(at: assets.project.url(forAssetPath: "Sfz"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: library.appendingPathComponent("Keys.sfz"), to: assets.project.url(forAssetPath: "Sfz/Keys.sfz"))
        try FileManager.default.copyItem(at: library.appendingPathComponent("a4.wav"), to: assets.project.url(forAssetPath: "Sfz/a4.wav"))
        assets.refresh()
        #expect(assets.record(try #require(assets.id(forPath: "Sfz/Keys.sfz")))?.importer == "sfz")
        try instrumentToolsCall(session, "music.importSfz", ["sfzPath": "Sfz/Keys.sfz", "path": "Songs/MusicInstrumentToolsSfz.music",
                                                             "track": "New Keys", "folder": "Sfz/Copied"])
        #expect(assets.musicBuild(of: id)?.track(named: "New Keys")?.samples?.zones?.first?.sample == "Sfz/Copied/a4.wav")
        // Undo takes back one import.
        #expect(session.performUndo())
        #expect(assets.musicBuild(of: id)?.track(named: "New Keys") == nil)
    }

    @Test func sidebarBuiltInRowUsesAnInstrument() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)
        let id = try assets.createMusicBuild(song(), at: "MusicInstrumentToolsUI.music")
        let workspace = MusicBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.select(track: "MusicInstrumentToolsKeys")
        let picker = try #require(workspace.view.descendant(named: "musicBuiltInInstrument") as? Dropdown)
        let harp = try #require(picker.options.firstIndex(of: "   Harp (VSCO 2 CE)"))
        #expect(!picker.options.contains { $0.contains("Drum Kit") }, "a pitched track lists pitched instruments")
        // Grouped by category: headings that can't be picked, with a line above all but the first.
        let strings = try #require(picker.options.firstIndex(of: "Strings"))
        let keys = try #require(picker.options.firstIndex(of: "Keys"))
        #expect(keys == 1 && strings > keys && harp > strings && picker.disabledIndices.contains(strings))
        #expect(picker.separatorsBefore.contains(strings) && !picker.separatorsBefore.contains(keys))
        picker.onChange?(harp)
        workspace.update()
        #expect(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsKeys")?.samples?.preset == "Harp (VSCO 2 CE)")
        let shown = try #require(workspace.view.descendant(named: "musicBuiltInInstrument") as? Dropdown)
        #expect(shown.selectedIndex == harp, "the row shows the instrument in use")
        #expect(session.performUndo())
        #expect(assets.musicBuild(of: id)?.track(named: "MusicInstrumentToolsKeys")?.samples == nil)
    }
}
