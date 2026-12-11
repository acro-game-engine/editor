import EditorCore
import Engine
import Foundation

/// The sampled-instrument tools of the music builder: `music.importSoundFont`, `music.importSfz`,
/// `music.instruments` and `music.useInstrument`. (Setting a track's samples by hand is
/// `music.edit` {tracks: [{name, samples}]}.)
@MainActor
public enum EditorMusicSampleCommands {
    public static let all: [any EditorCommand.Type] = [MusicImportSoundFontCommand.self, MusicImportSfzCommand.self, MusicInstrumentsCommand.self,
                                                        MusicUseInstrumentCommand.self]

    static let samplesDoc = """
        A track's `samples` plays recorded sounds instead of its synth preset (the preset still plays when a sample is \
        missing): {zones: [{sample (a WAV, Ogg, MP3 or .sfx path under Assets/), root (note the recording plays, default \
        C4), low / high (note range, default all), velocityLow / velocityHigh (0-127), loop (default on when loopStart or \
        loopEnd is set), loopStart / loopEnd (frames), loopUntilRelease, tune (cents), gain (dB), pan, attack, hold, decay, \
        sustain, release, roundRobin}]} (a zone can be just its path; one sample with a root plays across the whole keyboard; \
        roundRobin: more takes of the zone, as paths or zones, played in turn so repeated notes don't sound identical: \
        unset settings come from the zone); on a drum track {drums: {kick: "Sounds/kick.wav", snare: {sample, gain, tune, \
        roundRobin, layers}, …}} (drums: kick, snare, clap, closedHat, openHat, pedalHat, lowTom, midTom, highTom, crash, ride, \
        rim; layers: more zones for the drum with their own velocityLow / velocityHigh, a hit plays the one its velocity falls \
        in; drums without a sample use the synth kit). The \
        track's `synth` tweaks (attack, decay, sustain, release, cutoff, resonance, filter envelope, vibrato, volume, octave) \
        play on top.
        """
}

extension EditorSession {
    /// Imports a preset of the `.sf2` asset `soundFont` as WAV files and makes it `track`'s
    /// samples in the song `song` (one undo step; the track is added if missing). Returns the
    /// import and the warnings of the song's reimport.
    @discardableResult
    public func importSoundFontPreset(_ soundFont: AssetID, name: String? = nil, bank: Int? = nil, program: Int? = nil,
                                      folder: String? = nil, into song: AssetID, track: String) throws -> (AssetDatabase.SoundFontImport, [String]) {
        guard let assets, var build = assets.musicBuild(of: song) else {
            throw CommandError.failed("\(assets?.path(of: song) ?? song.description) isn't a readable .music file")
        }
        let made: AssetDatabase.SoundFontImport
        do { made = try assets.importSoundFontPreset(soundFont, name: name, bank: bank, program: program, folder: folder) } catch {
            throw CommandError.failed("Import SoundFont: \(error)")
        }
        if let index = build.tracks.firstIndex(where: { $0.name == track }) {
            build.tracks[index].samples = made.sampler
        } else {
            build.tracks.append(MusicTrack(name: track, instrument: "keys", pattern: MusicPattern(kind: "chords", style: "block"),
                                           samples: made.sampler))
        }
        let warnings = applyMusicBuild(build, to: song, label: "Import SoundFont") ?? []
        return (made, warnings)
    }
}

public enum MusicImportSoundFontCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The `.sf2` file (an asset reference or a path under `Assets/`).
        public var soundFont: AssetReference?
        public var soundFontPath: String?
        /// The preset by name (exact, else case-insensitive, else the first containing it), or by bank and program.
        public var preset: String?
        public var bank: Int?
        public var program: Int?
        /// The song and track to give the preset to (the track is added if missing). Without a song, only the presets are listed.
        public var asset: AssetReference?
        public var path: String?
        public var track: String?
        /// Where the WAV files go (default "<sf2 folder>/<sf2 name> <preset>").
        public var folder: String?
        public init(soundFont: AssetReference? = nil, soundFontPath: String? = nil, preset: String? = nil, bank: Int? = nil, program: Int? = nil,
                    asset: AssetReference? = nil, path: String? = nil, track: String? = nil, folder: String? = nil) {
            self.soundFont = soundFont
            self.soundFontPath = soundFontPath
            self.preset = preset
            self.bank = bank
            self.program = program
            self.asset = asset
            self.path = path
            self.track = track
            self.folder = folder
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// Every preset in the file (bank, program, name, zone count).
        public var presets: [SoundFont.Preset]
        /// The preset imported, the WAV files written and the SoundFont features it uses that don't play.
        public var imported: SoundFont.Preset?
        public var files: [String]?
        public var unsupported: [String]?
        /// The song after the import.
        public var music: MusicBuildResult?
    }

    public static let id: CommandID = "music.importSoundFont"
    public static let title = "Import SoundFont"
    public static let doc = "Lists the presets of a SoundFont 2 (.sf2) file in the project (`soundFont` or `soundFontPath`), or, with a song (`asset` or `path`) and `track`, imports one preset (`preset` name, or `bank` + `program`; default the first) as that track's sampled instrument in one undoable step: each sample is written as a WAV file (stereo pairs as one stereo file) in `folder` and the track's `samples` gets a zone per key zone with root key, key and velocity ranges, loop points and mode, tuning, attenuation as gain, pan and the volume envelope. Not imported: modulators, the filter, LFOs, the modulation envelope, exclusive classes, key-scaled envelopes and scale tuning (listed in `unsupported`). Undo restores the song; the WAV files stay. " + EditorMusicSampleCommands.samplesDoc
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let fontID = try session.resolveAsset(arguments.soundFont, path: arguments.soundFontPath, title)
        guard let font = assets.soundFont(of: fontID) else {
            throw CommandError.failed("\(title): \(assets.path(of: fontID) ?? fontID.description) isn't a readable SoundFont 2 (.sf2) file")
        }
        let presets = font.presetList
        guard arguments.asset != nil || arguments.path != nil else { return Result(presets: presets) }
        let songTarget = SongTarget(asset: arguments.asset, path: arguments.path)
        let (song, build) = try session.resolveMusicBuild(songTarget, title)
        let track = arguments.track ?? build.tracks.first { !$0.isDrums }?.name ?? "Samples"
        let (made, warnings) = try session.importSoundFontPreset(fontID, name: arguments.preset, bank: arguments.bank, program: arguments.program,
                                                                 folder: arguments.folder, into: song, track: track)
        let after = assets.musicBuild(of: song) ?? build
        return Result(presets: presets, imported: made.preset, files: made.files, unsupported: made.unsupported,
                      music: MusicBuildResult(song, after, warnings: warnings, in: session))
    }

    private struct SongTarget: MusicBuildTarget {
        var asset: AssetReference?
        var path: String?
    }
}
