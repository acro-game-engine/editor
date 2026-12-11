import EditorCore
import Engine
import Foundation

// The built-in sampled instruments: a CC0 / public-domain pack of keys, strings, brass, winds,
// guitars and basses, a choir, pitched percussion, world instruments and drum kits, from the
// Versilian Community Sample Library, VSCO 2 Community Edition, Karoryfer Samples, Virtuosity
// Drums, FreePats and jSteelDrum, shipped in this module's resources (Instruments/<Id>/
// instrument.json and Ogg Vorbis files; sources and credits in Instruments/LICENSE.md). Each has
// a category (Keys, Strings, Brass, Woodwinds, Guitars & Bass, Choir, Percussion, Drums,
// World/FX) and a General MIDI program. Using one copies its samples into the project
// (Assets/Instruments/<Name>/), so a project stays self-contained and packs as usual.

/// One built-in instrument.
public struct MusicBuiltInInstrument: Codable, Equatable, Sendable {
    /// The folder name ("GrandPiano").
    public var id: String
    /// "Grand Piano".
    public var name: String
    /// The library ("VCSL", "VSCO 2 CE", "Karoryfer Swagbass"…).
    public var source: String
    /// Where it is listed: one of `MusicBuiltInInstruments.categories`.
    public var category: String
    /// How it sounds: keys, strings, brass, woodwind, plucked, mallets, percussion, bass, choir or drums.
    public var kind: String
    /// The synth preset (or drum kit) a track using it is set to; it plays if a sample is missing.
    public var instrument: String
    /// Where the recordings came from (repository folders at a fixed commit).
    public var sources: [String]
    /// The instrument, with sample paths relative to its folder.
    public var samples: MusicSampler

    /// "Grand Piano (VCSL)".
    public var title: String { "\(name) (\(source))" }
    public var isDrums: Bool { samples.drums != nil }
    /// Where `use` copies the samples: "Instruments/Grand Piano".
    public var assetFolder: String { "Instruments/" + name }

    private enum CodingKeys: String, CodingKey { case name, source, category, kind, instrument, sources, samples }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = ""
        name = try c.decode(String.self, forKey: .name)
        source = try c.decode(String.self, forKey: .source)
        kind = try c.decode(String.self, forKey: .kind)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? (kind == "drums" ? "Drums" : "World/FX")
        instrument = try c.decode(String.self, forKey: .instrument)
        sources = try c.decodeIfPresent([String].self, forKey: .sources) ?? []
        samples = try c.decode(MusicSampler.self, forKey: .samples)
    }

    /// The sampler with its paths under `Assets/` (in `assetFolder`) and its title as the preset name.
    public var projectSampler: MusicSampler {
        var s = samples
        let folder = assetFolder
        s.zones = s.zones?.map { $0.mappingSamples { folder + "/" + $0 } }
        s.drums = s.drums?.mapValues { $0.mappingSamples { folder + "/" + $0 } }
        s.soundFont = nil
        s.preset = title
        return s
    }
}

/// The built-in instruments and where their files are.
public enum MusicBuiltInInstruments {
    /// The folder holding one folder per instrument (in this module's resource bundle).
    public static var directory: URL? {
        if let path = ProcessInfo.processInfo.environment["ACRO_INSTRUMENTS"], !path.isEmpty { return URL(fileURLWithPath: path) }
        return Bundle.module.url(forResource: "Instruments", withExtension: nil)
    }

    nonisolated(unsafe) private static var cache: [MusicBuiltInInstrument]?
    private static let lock = NSLock()

    /// The categories the instruments are listed under, in order.
    public static let categories = ["Keys", "Strings", "Brass", "Woodwinds", "Guitars & Bass", "Choir", "Percussion", "Drums", "World/FX"]

    /// Every built-in instrument, in a fixed order: by category (`categories`), then by name.
    public static var all: [MusicBuiltInInstrument] {
        lock.withLock {
            if let cache { return cache }
            var list: [MusicBuiltInInstrument] = []
            if let dir = directory, let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
                for name in names.sorted() {
                    let url = dir.appendingPathComponent(name).appendingPathComponent("instrument.json")
                    guard let data = try? Data(contentsOf: url), var inst = try? JSONDecoder().decode(MusicBuiltInInstrument.self, from: data) else { continue }
                    inst.id = name
                    list.append(inst)
                }
            }
            list.sort { (categories.firstIndex(of: $0.category) ?? 99, $0.name) < (categories.firstIndex(of: $1.category) ?? 99, $1.name) }
            cache = list
            return list
        }
    }

    /// An instrument by id ("GrandPiano"), name ("Grand Piano") or title ("Grand Piano (VCSL)"), ignoring case and spaces.
    public static func named(_ text: String) -> MusicBuiltInInstrument? {
        func key(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
        let wanted = key(text)
        return all.first { key($0.id) == wanted || key($0.name) == wanted || key($0.title) == wanted }
    }

    /// The sample files of `instrument` (on disk, in the resource bundle).
    public static func files(of instrument: MusicBuiltInInstrument) -> [URL] {
        guard let dir = directory?.appendingPathComponent(instrument.id) else { return [] }
        return instrument.samples.samplePaths.map { dir.appendingPathComponent($0) }
    }

    /// The built-in that suits a generated track of `genre` and `mood` (nil: keep the synth).
    /// Rock and pop get the rock kit, electric bass and guitars; lofi piano, electric bass and a
    /// soft rock kit; dungeon and mysterious songs a choir, low strings and bells; battle and epic
    /// ones the brass section, choir and epic percussion (timpani); calm ones acoustic guitar,
    /// flute, harp and vibraphone. Electronic and chip voices stay synthesized.
    public static func pick(for track: MusicTrack, genre: MusicGenre, mood: MusicMood? = nil) -> MusicBuiltInInstrument? {
        pickID(for: track, genre: genre, mood: mood).flatMap { id in all.first { $0.id == id } }
    }

    static func pickID(for track: MusicTrack, genre: MusicGenre, mood: MusicMood?) -> String? {
        let role = track.pattern.kind
        let epic = mood == .epic, calm = mood == .calm, mysterious = mood == .mysterious
        if track.isDrums {
            guard track.instrument == "drums" else { return nil }  // 808 and chip kits stay synthesized
            switch genre {
            case .rock, .pop, .lofi: return calm && genre != .rock ? "HandPercussion" : "RockKit"
            case .battle: return "EpicPercussion"
            case .orchestral: return epic ? "EpicPercussion" : "DrumKit"
            case .ambient: return calm ? "HandPercussion" : "DrumKit"
            default: return "DrumKit"
            }
        }
        let inst = track.instrument
        switch genre {
        case .chiptune: return nil
        case .electronic: return inst == "pluck" ? "Marimba" : nil
        default: break
        }
        // The mood first.
        if calm {
            switch inst {
            case "pluck" where role == "arpeggio": return "Harp"
            case "pluck", "keys": return "AcousticGuitar"
            case "softLead", "lead": return "Flute"
            case "bell": return "Vibraphone"
            default: break
            }
        }
        if mysterious || genre == .dungeon {
            switch inst {
            case "pad", "organ": return "ChoirAahs"
            case "bass", "subBass": return "Cello"
            case "bell": return "Glockenspiel"
            case "pluck": return "Harp"
            case "softLead": return "Clarinet"
            default: break
            }
        }
        if epic && (genre == .orchestral || genre == .battle) {
            switch (inst, role) {
            case (_, "chords"): return "ChoirAahs"
            case (_, "melody"): return "BrassSection"
            default: break
            }
        }
        // Then the genre.
        switch (genre, inst) {
        case (.rock, "bass"), (.rock, "subBass"), (.pop, "bass"), (.pop, "subBass"), (.lofi, "bass"), (.lofi, "subBass"): return "ElectricBass"
        case (.rock, "organ"), (.rock, "pluck"): return "OverdriveGuitar"
        case (.rock, "lead"), (.pop, "pluck"), (.pop, "lead"): return "CleanGuitar"
        case (.pop, "bell"), (.lofi, "bell"): return "Vibraphone"
        case (.lofi, "keys"): return "GrandPiano"
        case (.orchestral, "strings") where role == "melody": return "SoloViolin"
        case (.battle, "strings"): return "BrassSection"
        case (.battle, "lead"): return "FrenchHorn"
        case (.battle, "pluck"): return "PizzicatoStrings"
        case (.orchestral, "bass"), (.ambient, "bass"), (.orchestral, "subBass"), (.ambient, "subBass"): return "Strings"
        case (_, "bass"), (_, "subBass"): return "UprightBass"
        case (_, "softLead"): return "Flute"
        case (_, "strings"), (_, "pad"): return "Strings"
        case (_, "keys"): return "GrandPiano"
        case (_, "organ"): return "ChurchOrgan"
        case (_, "bell"): return "Glockenspiel"
        case (_, "pluck"): return "Harp"
        default: return nil
        }
    }
}

extension EditorSession {
    /// Copies `instrument`'s samples into the project (Assets/Instruments/<Name>/, files that are
    /// already there and the same are left alone) and returns the sampler playing them and the
    /// files written.
    public func installBuiltInInstrument(_ instrument: MusicBuiltInInstrument) throws -> (sampler: MusicSampler, files: [String]) {
        guard let assets else { throw CommandError.failed("no project is open") }
        guard let dir = MusicBuiltInInstruments.directory?.appendingPathComponent(instrument.id) else {
            throw CommandError.failed("the built-in instruments aren't installed with this editor")
        }
        let fm = FileManager.default
        var written: [String] = []
        for file in instrument.samples.samplePaths {
            let path = instrument.assetFolder + "/" + file
            let dest = assets.project.url(forAssetPath: path)
            guard let data = try? Data(contentsOf: dir.appendingPathComponent(file)) else {
                throw CommandError.failed("built-in instrument \(instrument.name): \(file) is missing")
            }
            if (try? Data(contentsOf: dest)) != data {
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: dest, options: .atomic)
                written.append(path)
            }
        }
        if !written.isEmpty { assets.refresh() }
        return (instrument.projectSampler, written)
    }

    /// Plays `instrument` on `track` of the song `song` (one undo step; the track is added if
    /// missing). Returns the files written and the song's warnings.
    @discardableResult
    public func useBuiltInInstrument(_ instrument: MusicBuiltInInstrument, into song: AssetID, track: String) throws -> (files: [String], warnings: [String]) {
        guard let assets, var build = assets.musicBuild(of: song) else {
            throw CommandError.failed("\(assets?.path(of: song) ?? song.description) isn't a readable .music file")
        }
        if let existing = build.track(named: track), existing.isDrums != instrument.isDrums {
            throw CommandError.failed("\(instrument.title) is a \(instrument.isDrums ? "drum kit" : "pitched instrument"), and track \"\(track)\" "
                                      + (existing.isDrums ? "is a drum track" : "isn't a drum track"))
        }
        let (sampler, files) = try installBuiltInInstrument(instrument)
        if let index = build.tracks.firstIndex(where: { $0.name == track }) {
            build.tracks[index].samples = sampler
        } else {
            build.tracks.append(MusicTrack(name: track, instrument: instrument.instrument,
                                           pattern: MusicPattern(kind: instrument.isDrums ? "drums" : "chords", style: instrument.isDrums ? "rock" : "block"),
                                           samples: sampler))
        }
        let warnings = applyMusicBuild(build, to: song, label: "Use \(instrument.name)") ?? []
        return (files, warnings)
    }

    /// Gives each track of `build` the built-in instrument that suits it (`MusicBuiltInInstruments.pick`),
    /// copying the samples into the project. Returns the names of the instruments used.
    @discardableResult
    func applyBuiltInInstruments(to build: inout MusicBuild, genre: MusicGenre) throws -> [String] {
        var used: [String] = []
        for i in build.tracks.indices {
            let mood = build.mood.flatMap(MusicMood.init(rawValue:))
            guard let instrument = MusicBuiltInInstruments.pick(for: build.tracks[i], genre: genre, mood: mood) else { continue }
            build.tracks[i].samples = try installBuiltInInstrument(instrument).sampler
            if genre == .lofi && instrument.isDrums {
                // Lofi drums: softer and duller.
                var tweaks = build.tracks[i].synth ?? MusicSynthTweaks()
                tweaks.cutoff = tweaks.cutoff ?? 3200
                build.tracks[i].synth = tweaks
                build.tracks[i].volume = (build.tracks[i].volume ?? 0.8) * 0.8
            }
            used.append("\(build.tracks[i].name): \(instrument.title)")
        }
        return used
    }
}
