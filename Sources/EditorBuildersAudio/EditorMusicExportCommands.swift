import EditorCore
import Engine
import Foundation

/// Songs to and from other formats: `music.exportMidi`, `music.importMidi`, `music.exportWav`.
@MainActor
public enum EditorMusicExportCommands {
    public static let all: [any EditorCommand.Type] = [
        MusicExportMIDICommand.self,
        MusicImportMIDICommand.self,
        MusicExportWAVCommand.self,
    ]
}

// MARK: - Session helpers

extension EditorSession {
    /// Where an export goes: `file` (absolute, "~/…", or relative to `Assets/`), else next to
    /// the song with the song's name (and " - section") and `fileExtension`.
    public func musicExportURL(for id: AssetID, file: String?, section: String? = nil, fileExtension: String) -> URL? {
        if let file, !file.isEmpty {
            let expanded = (file as NSString).expandingTildeInPath
            if expanded.hasPrefix("/") { return URL(fileURLWithPath: expanded) }
            return assets?.project.url(forAssetPath: file)
        }
        guard let assets, let path = assets.path(of: id) else { return nil }
        var base = (path as NSString).deletingPathExtension
        if let section { base += " - " + section }
        return assets.project.url(forAssetPath: base + "." + fileExtension)
    }

    /// The path under `Assets/` of a file URL inside the project, else nil.
    func assetPath(ofFile url: URL) -> String? {
        guard let root = assets?.project.url(forAssetPath: "").standardizedFileURL.path else { return nil }
        let path = url.standardizedFileURL.path
        let prefix = root.hasSuffix("/") ? root : root + "/"
        return path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : nil
    }

    /// Writes `data` to `url` (making folders) and rescans the assets when it is inside the project.
    func writeMusicExport(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        if assetPath(ofFile: url) != nil { _ = assets?.refresh() }
    }

    /// Converts the MIDI file at `url` into a new `.music` file "`name`.music" (default the MIDI
    /// file's name) in `folder`. Returns its id, the song and what couldn't be read exactly.
    public func importMIDIAsMusic(_ url: URL, folder: String, name: String? = nil,
                                  options: MusicMIDIImportOptions = MusicMIDIImportOptions()) throws -> (AssetID, MusicBuild, [String]) {
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw CommandError.failed("Import MIDI: can't read \(url.path): \(error)") }
        let (build, warnings) = try MusicMIDIImport.song(from: data, options: options)
        let name = name ?? url.deletingPathExtension().lastPathComponent
        guard let id = createMusicBuildAsset(in: folder, name: name, build: build) else {
            throw CommandError.failed("Import MIDI: couldn't create the .music file (see the log)")
        }
        log.info("Imported MIDI \(url.lastPathComponent) as \(assets?.path(of: id) ?? name): \(build.tracks.count) tracks, "
                 + "\(build.playOrder.count) parts" + (warnings.isEmpty ? "" : ", \(warnings.count) warnings"))
        for warning in warnings.prefix(8) { log.warning("Import MIDI: \(warning)") }
        return (id, build, warnings)
    }
}

// MARK: - Commands

public enum MusicExportMIDICommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Where to write: an absolute path, or relative to Assets/ (default next to the song, "<name>.mid").
        public var file: String?
        /// Only this section, once.
        public var section: String?
        /// Write swung notes where they play (default true) or straight.
        public var swing: Bool?
        public init(asset: AssetReference? = nil, path: String? = nil, file: String? = nil, section: String? = nil, swing: Bool? = nil) {
            self.asset = asset
            self.path = path
            self.file = file
            self.section = section
            self.swing = swing
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The absolute path written, and its path under Assets/ when it is inside the project.
        public var file: String
        public var path: String?
        /// MIDI tracks (the conductor track plus one per music track) and notes written.
        public var tracks: Int
        public var notes: Int
        public var bytes: Int
        public var warnings: [String]
    }

    public static let id: CommandID = "music.exportMidi"
    public static let title = "Export MIDI"
    public static let doc = "Writes a .music song as a Standard MIDI File (type 1, 480 ticks per quarter) for a DAW or notation program: a conductor track with tempo, time signature, key signature and a marker naming each section where it starts, then one track per music track with every note the song plays (pattern notes and explicit notes, the whole arrangement, swing applied unless swing: false), a General MIDI program chosen from the synth preset (lead 82 saw lead, softLead 74 flute, pad 89, bass 39, subBass 40, pluck 25 nylon guitar, bell 10 glockenspiel, keys 5 electric piano, strings 49, organ 17, chip leads 81 / 80), drum kits on channel 10 with General MIDI drum notes (drums808 as kit 26, the GS TR-808), velocities, and volume / pan / reverb as controllers 7 / 10 / 91. `section` writes one section once. Default file: next to the song with .mid. Synth sounds, effects and the mix beyond volume and pan don't carry over."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, build) = try session.resolveMusicBuild(arguments, title)
        if let section = arguments.section, build.section(named: section) == nil {
            throw CommandError.failed("\(title): no section named \"\(section)\"")
        }
        guard let url = session.musicExportURL(for: id, file: arguments.file, section: arguments.section, fileExtension: "mid") else {
            throw CommandError.failed("\(title): no project is open")
        }
        let (file, warnings) = build.midiFile(MusicMIDIExportOptions(section: arguments.section, swing: arguments.swing))
        let data = file.data()
        do { try session.writeMusicExport(data, to: url) } catch { throw CommandError.failed("\(title): can't write \(url.path): \(error)") }
        let notes = file.tracks.reduce(0) { total, track in
            total + track.filter { if case .noteOn = $0.kind { return true } else { return false } }.count
        }
        return Result(file: url.path, path: session.assetPath(ofFile: url), tracks: file.tracks.count, notes: notes, bytes: data.count, warnings: warnings)
    }
}

public enum MusicImportMIDICommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The .mid file: an absolute path, or relative to Assets/.
        public var file: String
        /// Where the new .music goes (default the Assets root) and its name (default the MIDI file's).
        public var folder: String?
        public var name: String?
        /// Snap notes to this note value: 4, 8, 16 (default), 32, 12 or 24 (triplets); 0 keeps the played timing.
        public var quantize: Int?
        /// Bars per section when the file has no markers (default 8).
        public var barsPerSection: Int?
        /// Cut sections at the file's markers (default true).
        public var useMarkers: Bool?
        /// Reuse a section when its notes repeat an earlier one exactly (default true).
        public var mergeRepeats: Bool?
        /// Guess each section's chords as Roman numerals (default true; best effort).
        public var detectChords: Bool?
        /// Find swung eighths and store them straight with the song's swing (default true).
        public var detectSwing: Bool?
        /// Open the new song in the Music Builder (default false).
        public var open: Bool?
        public init(file: String, folder: String? = nil, name: String? = nil, quantize: Int? = nil, barsPerSection: Int? = nil,
                    useMarkers: Bool? = nil, mergeRepeats: Bool? = nil, detectChords: Bool? = nil, detectSwing: Bool? = nil, open: Bool? = nil) {
            self.file = file
            self.folder = folder
            self.name = name
            self.quantize = quantize
            self.barsPerSection = barsPerSection
            self.useMarkers = useMarkers
            self.mergeRepeats = mergeRepeats
            self.detectChords = detectChords
            self.detectSwing = detectSwing
            self.open = open
        }

        var options: MusicMIDIImportOptions {
            MusicMIDIImportOptions(quantize: quantize, barsPerSection: barsPerSection, useMarkers: useMarkers, mergeRepeats: mergeRepeats,
                                   detectChords: detectChords, detectSwing: detectSwing)
        }
    }

    public static let id: CommandID = "music.importMidi"
    public static let title = "Import MIDI"
    public static let doc = "Converts a Standard MIDI File (type 0 or 1) into a new .music song in `folder` and returns it with warnings for what couldn't be carried over. The first tempo, time signature and key signature become the song's (no key signature: the key is found from the notes; later tempo or meter changes are reported, not followed). Every track (and every channel of a type 0 file) with notes becomes a track of explicit notes with pattern none: General MIDI program -> the closest synth preset, channel 10 -> a drum track with drum names (kick, snare, closedHat…), controllers 7 / 10 / 91 -> volume / pan / reverb, the sustain pedal lengthens notes. Notes snap to `quantize` (default 16ths); steady swing is found and stored as the song's swing. Sections are cut at the file's markers, else every `barsPerSection` bars, and a section whose notes repeat an earlier one is reused in the arrangement. Each section gets a Roman-numeral progression guessed from its notes (best effort, informational: the tracks play notes, not patterns). Files written by music.exportMidi read back with their sections, progressions, instruments and key. Pitch bends, aftertouch, system exclusive and other controllers are skipped."
    public static let isUndoable = false
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        let expanded = (arguments.file as NSString).expandingTildeInPath
        let url = expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : session.assets?.project.url(forAssetPath: arguments.file)
        guard let url, FileManager.default.fileExists(atPath: url.path) else { throw CommandError.failed("\(title): no file at \(arguments.file)") }
        let (id, build, warnings) = try session.importMIDIAsMusic(url, folder: arguments.folder ?? "", name: arguments.name, options: arguments.options)
        if arguments.open == true { session.run(MusicOpenCommand.self, .init(asset: AssetReference(id))) }
        return MusicBuildResult(id, build, warnings: warnings, in: session)
    }
}

public enum MusicExportWAVCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Where to write: an absolute path, or relative to Assets/ (default next to the song, "<name>.wav").
        public var file: String?
        /// Only this section.
        public var section: String?
        /// Times it plays (default 1, at most 64); repeats join seamlessly, like the looping music.
        public var loops: Int?
        /// Seconds after the end for ringing notes and the reverb (default 0, at most 30).
        public var tail: Double?
        /// pcm16 (default) or float32.
        public var format: MusicWAVExportOptions.Format?
        /// Default the song's (8000-96000).
        public var sampleRate: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, file: String? = nil, section: String? = nil, loops: Int? = nil,
                    tail: Double? = nil, format: MusicWAVExportOptions.Format? = nil, sampleRate: Int? = nil) {
            self.asset = asset
            self.path = path
            self.file = file
            self.section = section
            self.loops = loops
            self.tail = tail
            self.format = format
            self.sampleRate = sampleRate
        }

        var options: MusicWAVExportOptions {
            MusicWAVExportOptions(section: section, loops: loops, tail: tail, format: format, sampleRate: sampleRate)
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The absolute path written, and its path under Assets/ when it is inside the project.
        public var file: String
        public var path: String?
        public var seconds: Double
        public var frames: Int
        public var sampleRate: Int
        public var format: MusicWAVExportOptions.Format
        public var bytes: Int
        /// The loudest sample, 0...1.
        public var peak: Float
    }

    public static let id: CommandID = "music.exportWav"
    public static let title = "Export WAV"
    public static let doc = "Renders a .music song to a stereo WAV file: the whole song or one `section`, played `loops` times (repeats carry ringing notes and the reverb across the seam, like the looping music), then `tail` seconds for the last notes and the reverb to die away; 16-bit (pcm16, default) or 32-bit float (float32), at `sampleRate` (default the song's). Default file: next to the song with .wav (inside Assets/ it imports as an audio clip). The render runs before the call returns (a release build renders a 3-minute song in 1-2 s; debug builds are much slower); the Music Builder's Export WAV… renders in the background with progress instead."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, build) = try session.resolveMusicBuild(arguments, title)
        let options = arguments.options
        let song: MusicBuild
        do { song = try MusicWAVExport.song(build, options) } catch { throw CommandError.failed("\(title): \(error)") }
        guard let url = session.musicExportURL(for: id, file: arguments.file, section: arguments.section, fileExtension: "wav") else {
            throw CommandError.failed("\(title): no project is open")
        }
        guard let samples = try MusicWAVExport.render(build, options) else { throw CommandError.failed("\(title): cancelled") }
        let format = options.format ?? .pcm16
        let data = WAVWriter.encode(samples, channelCount: 2, sampleRate: song.clampedSampleRate, encoding: format == .float32 ? .float32 : .pcm16)
        do { try session.writeMusicExport(data, to: url) } catch { throw CommandError.failed("\(title): can't write \(url.path): \(error)") }
        let frames = samples.count / 2
        let peak = samples.reduce(Float(0)) { max($0, abs($1)) }
        return Result(file: url.path, path: session.assetPath(ofFile: url), seconds: (Double(frames) / Double(song.clampedSampleRate) * 1000).rounded() / 1000,
                      frames: frames, sampleRate: song.clampedSampleRate, format: format, bytes: data.count, peak: (peak * 1000).rounded() / 1000)
    }
}
