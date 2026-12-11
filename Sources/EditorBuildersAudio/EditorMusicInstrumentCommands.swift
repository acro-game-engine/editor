import EditorCore
import Engine
import Foundation

// `music.importSfz` (an SFZ instrument onto a track), `music.instruments` (the built-in
// instruments) and `music.useInstrument` (a built-in onto a track).

extension EditorSession {
    /// Imports the `.sfz` file at `url` as `track`'s samples in the song `song` (one undo step;
    /// the track is added if missing). The samples are copied to `folder` (default the song's
    /// folder + the SFZ's name). `drums` (default: whether the track is a drum track) maps
    /// regions to drums by General MIDI drum note. Returns the import and the song's warnings.
    @discardableResult
    public func importSFZ(at url: URL, into song: AssetID, track: String, folder: String? = nil, drums: Bool? = nil)
        throws -> (AssetDatabase.SFZImport, [String]) {
        guard let assets, var build = assets.musicBuild(of: song) else {
            throw CommandError.failed("\(assets?.path(of: song) ?? song.description) isn't a readable .music file")
        }
        let existing = build.track(named: track)
        let isDrums = drums ?? existing?.isDrums ?? false
        let songFolder = (assets.path(of: song) ?? "").split(separator: "/").dropLast().joined(separator: "/")
        let name = SoundFont.fileName(url.deletingPathExtension().lastPathComponent)
        let target = folder ?? ((songFolder.isEmpty ? "" : songFolder + "/") + name)
        let made: AssetDatabase.SFZImport
        do { made = try assets.importSFZ(at: url, folder: target, drums: isDrums) } catch {
            throw CommandError.failed("Import SFZ: \(error)")
        }
        if let index = build.tracks.firstIndex(where: { $0.name == track }) {
            if build.tracks[index].isDrums != isDrums {
                throw CommandError.failed("Import SFZ: track \"\(track)\" " + (isDrums ? "isn't a drum track" : "is a drum track (pass drums: true)"))
            }
            build.tracks[index].samples = made.sampler
        } else {
            build.tracks.append(MusicTrack(name: track, instrument: isDrums ? "drums" : "keys",
                                           pattern: MusicPattern(kind: isDrums ? "drums" : "chords", style: isDrums ? "rock" : "block"),
                                           samples: made.sampler))
        }
        let warnings = applyMusicBuild(build, to: song, label: "Import SFZ") ?? []
        return (made, warnings)
    }

    /// The file an `.sfz` argument names: a path under `Assets/` or an absolute path on disk.
    func sfzURL(asset: AssetReference?, path: String?, _ title: String) throws -> URL {
        guard let assets else { throw CommandError.failed(noProjectReason) }
        if asset == nil, let path, path.hasPrefix("/") || path.hasPrefix("~") {
            let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
            guard FileManager.default.fileExists(atPath: url.path) else { throw CommandError.failed("\(title): no file at \(path)") }
            return url
        }
        let id = try resolveAsset(asset, path: path, title)
        guard let p = assets.path(of: id) else { throw CommandError.failed("\(title): no asset \(id)") }
        return assets.project.url(forAssetPath: p)
    }
}

public enum MusicImportSfzCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The `.sfz` file: an asset reference, a path under `Assets/`, or an absolute path on disk.
        public var sfz: AssetReference?
        public var sfzPath: String?
        /// The song and track to give the instrument to (the track is added if missing).
        public var asset: AssetReference?
        public var path: String?
        public var track: String?
        /// Where the samples are copied (default the song's folder + the SFZ's name).
        public var folder: String?
        /// Map regions to drums by General MIDI drum note (default: whether the track is a drum track).
        public var drums: Bool?
        public init(sfz: AssetReference? = nil, sfzPath: String? = nil, asset: AssetReference? = nil, path: String? = nil, track: String? = nil,
                    folder: String? = nil, drums: Bool? = nil) {
            self.sfz = sfz
            self.sfzPath = sfzPath
            self.asset = asset
            self.path = path
            self.track = track
            self.folder = folder
            self.drums = drums
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The sample files written (paths under `Assets/`).
        public var files: [String]
        /// How many zones (or drums) the track got.
        public var zones: Int
        /// Opcodes the instrument uses that don't play.
        public var unsupported: [String]
        /// Skipped regions (release triggers, round robins past the first), missing or unplayable samples, parse problems.
        public var warnings: [String]
        public var music: MusicBuildResult
    }

    public static let id: CommandID = "music.importSfz"
    public static let title = "Import SFZ"
    public static let doc = "Imports an SFZ instrument (`sfz` / `sfzPath`: an .sfz under Assets/ or an absolute path on disk) as a track's sampled instrument in a song (`asset` or `path`, `track`; the track is added if missing) in one undoable step. The samples it plays are copied into `folder` (default the song's folder + the SFZ's name; cut ones are written as WAV), so the project stays self-contained. Read: <control> (default_path, note_offset, octave_offset), <global> / <master> / <group> / <region> inheritance, #define $VARS, #include; opcodes sample, lokey / hikey / key (numbers or names like c4, f#3), lovel / hivel, pitch_keycenter, pitch_keytrack, tune, transpose, volume, pan, loop_mode / loop_start / loop_end (and loopmode / loopstart / loopend; a WAV's own loop is used otherwise), offset / end, ampeg_attack / hold / decay / sustain / release. Round robins (seq_length / seq_position) become a zone's `roundRobin` takes, played in turn; random layers (lorand / hirand) do too (played in turn, not at random: a warning). On a drum track each velocity range of a drum becomes one of its `layers`. Release-trigger regions are skipped (a warning); other opcodes are listed in `unsupported`. Samples: WAV, Ogg Vorbis or MP3 (FLAC isn't decoded: a warning). `drums` (default when the track is a drum track) maps regions to drums by General MIDI drum note (36 kick, 38 snare, 42 closed hat, 44 pedal hat, 46 open hat, 49 crash, 51 ride…). Undo restores the song; the copied files stay. " + EditorMusicSampleCommands.samplesDoc
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let url = try session.sfzURL(asset: arguments.sfz, path: arguments.sfzPath, title)
        let (song, build) = try session.resolveMusicBuild(SongTarget(asset: arguments.asset, path: arguments.path), title)
        let track = arguments.track ?? build.tracks.first { !$0.isDrums }?.name ?? "Samples"
        let (made, warnings) = try session.importSFZ(at: url, into: song, track: track, folder: arguments.folder, drums: arguments.drums)
        let after = assets.musicBuild(of: song) ?? build
        return Result(files: made.files, zones: (made.sampler.zones?.count ?? 0) + (made.sampler.drums?.count ?? 0), unsupported: made.unsupported,
                      warnings: made.warnings, music: MusicBuildResult(song, after, warnings: warnings, in: session))
    }

    private struct SongTarget: MusicBuildTarget {
        var asset: AssetReference?
        var path: String?
    }
}

public enum MusicInstrumentsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public struct Instrument: Codable, Equatable, Sendable {
        /// Use any of these to name it in music.useInstrument.
        public var id: String
        public var name: String
        public var title: String
        /// The library (VCSL, VSCO 2 CE, Karoryfer…; all CC0 or public domain).
        public var source: String
        /// Keys, Strings, Brass, Woodwinds, Guitars & Bass, Choir, Percussion, Drums or World/FX.
        public var category: String
        public var kind: String
        /// Drum kits go on drum tracks; the others on pitched tracks.
        public var drums: Bool
        /// The General MIDI program written in MIDI exports.
        public var program: Int?
        /// Its lowest and highest sampled notes (pitched instruments).
        public var range: String?
        public var samples: Int
    }

    public struct Result: Codable, Equatable, Sendable {
        public var instruments: [Instrument]
    }

    public static let id: CommandID = "music.instruments"
    public static let title = "Built-in Instruments"
    public static let doc = "Lists the built-in sampled instruments (CC0 / public domain; sources in the editor's Instruments/LICENSE.md), by category: Keys (grand piano, electric piano, harpsichord, church organ), Strings (strings, pizzicato strings, solo violin, cello, contrabass, upright bass, harp), Brass (trumpet, trombone, French horn, tuba, brass section), Woodwinds (flute, clarinet, oboe, bassoon, tenor sax, recorder, harmonica), Guitars & Bass (acoustic, nylon, clean electric and overdrive guitars, electric bass), Choir (choir aahs), Percussion (glockenspiel, marimba, vibraphone, xylophone, tubular bells, timpani, a hand percussion kit), Drums (rock kit with round robins, epic percussion with timpani, orchestral drum kit) and World/FX (kalimba, steel drum, ukulele, accordion). Put one on a track with music.useInstrument (it copies the samples into Assets/Instruments/<name>/), or generate a song that uses them with music.new / music.generate `sampled: true`."
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        Result(instruments: MusicBuiltInInstruments.all.map { inst in
            let roots = (inst.samples.zones ?? []).map(\.rootMIDI)
            return Instrument(id: inst.id, name: inst.name, title: inst.title, source: inst.source, category: inst.category, kind: inst.kind,
                              drums: inst.isDrums,
                              program: inst.isDrums ? nil : inst.samples.program,
                              range: roots.isEmpty ? nil : MusicPitch.name(roots.min()!) + "–" + MusicPitch.name(roots.max()!),
                              samples: inst.samples.samplePaths.count)
        })
    }
}

public enum MusicUseInstrumentCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The track (added if missing).
        public var track: String
        /// The built-in instrument: its id, name or title (see music.instruments).
        public var instrument: String
        public init(asset: AssetReference? = nil, path: String? = nil, track: String, instrument: String) {
            self.asset = asset
            self.path = path
            self.track = track
            self.instrument = instrument
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The sample files copied into the project (empty when they were already there).
        public var files: [String]
        public var music: MusicBuildResult
    }

    public static let id: CommandID = "music.useInstrument"
    public static let title = "Use Built-in Instrument"
    public static let doc = "Plays a built-in sampled instrument (see music.instruments) on a track of a song (`asset` or `path`, `track`; the track is added if missing) in one undoable step. Its samples are copied into Assets/Instruments/<name>/ (once), so the project stays self-contained and packs as usual; the track's `samples` points at them, with the instrument's General MIDI program for MIDI export. A drum kit needs a drum track and a pitched instrument a pitched one. Undo restores the song; the copied files stay."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        guard let instrument = MusicBuiltInInstruments.named(arguments.instrument) else {
            throw CommandError.failed("\(title): no built-in instrument \"\(arguments.instrument)\" (there are: "
                                      + MusicBuiltInInstruments.all.map(\.name).joined(separator: ", ") + ")")
        }
        let (song, build) = try session.resolveMusicBuild(arguments, title)
        let (files, warnings) = try session.useBuiltInInstrument(instrument, into: song, track: arguments.track)
        return Result(files: files, music: MusicBuildResult(song, assets.musicBuild(of: song) ?? build, warnings: warnings, in: session))
    }
}
