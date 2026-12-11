import EditorCore
import Engine
import Foundation

/// The music builder tools: `music.new`, `.get`, `.set`, `.edit`, `.generate`, `.suggestChords`, `.play`, `.open`.
@MainActor
public enum EditorMusicBuildCommands {
    public static let all: [any EditorCommand.Type] = [
        MusicNewCommand.self,
        MusicGetCommand.self,
        MusicSetCommand.self,
        MusicEditCommand.self,
        MusicGenerateCommand.self,
        MusicSuggestChordsCommand.self,
        MusicPlayCommand.self,
        MusicOpenCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .music file is a song (every key optional): key (root note name: C, F#, Bb), scale (major, naturalMinor, \
        harmonicMinor, melodicMinor, dorian, phrygian, lydian, mixolydian, locrian, pentatonicMajor, pentatonicMinor, blues), \
        tempo (BPM), timeSignature [beats per bar, beat unit], swing 0-1, seed, sections (each: name (intro, verse, preChorus, \
        chorus, bridge, outro or any), bars, progression in Roman numerals, chordBeats (beats per chord without a length, default \
        one bar), optional key/scale change, tracks {trackName: {pattern, notes, replace, mute}}), arrangement (section names in \
        play order; empty plays each once), tracks (each: name, instrument, synth (tweaks: wave, wave2, mix2, semitones2, detune, \
        unison, spread, pulseWidth, fm, fmRatio, fmDecay, attack, decay, sustain, release, cutoff, resonance, filterEnv, \
        filterAttack, filterDecay, filterSustain, keyTrack, vibrato, vibratoRate, vibratoDelay, volume, reverb, octave), pattern \
        {kind, style, rate (beats per note), octave, velocity, fill, density, seed}, volume 0-1, pan -1..1, reverb 0-1, delay 0-1, \
        octave, snapToScale, mute, samples (recorded sounds instead of the synth: see music.importSoundFont)), master {volume, reverbSize, reverbMix, delayBeats, delayFeedback, delayMix}. \
        Progressions: case sets the triad (I major, i minor), ° or dim, + or aug, ø half-diminished; 7 (dominant on a major \
        numeral), maj7, 9, sus2, sus4, add9; inversions 6, 64, 65, 43, 42 or /3 /5 /7; borrowed chords with b or # count from \
        the major scale (bVII, bVI, bIII, iv); secondary chords V/V, V7/ii, vii°/V; a length in beats after a colon (IV:2); % \
        repeats. Pattern kinds and styles: bass (root, rootFifth, walking, octave, pulse, sustained), chords (block, strum, stabs, \
        offbeat, pad), arpeggio (up, down, upDown, random), melody (lyrical, busy, sparse), drums (rock, fourOnFloor, halfTime, \
        shuffle, breakbeat, march, waltz, sparse, chip; with fills at section ends), none. Notes (a section track's \
        explicit notes): pitch ("C4", "F#3"; on drum tracks a drum: kick, snare, clap, closedHat, openHat, pedalHat, lowTom, \
        midTom, highTom, crash, ride, rim) or degree (1 = the key's root) with octave, start (beats from the section's start), length \
        (beats), velocity 0-1. Instruments: lead, softLead, pad, bass, subBass, pluck, bell, keys, strings, organ, chipSquare, \
        chipPulse, chipTriangle; drum kits drums, drums808, chipDrums. The file plays anywhere an audio file does (looped on \
        the music bus by AssetDatabase.play, or an AudioEmitter's clip); it is rendered by a built-in synth as it streams.
        """
}

// MARK: - Session helpers

extension EditorSession {
    /// Writes a song to "`name`.music" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createMusicBuildAsset(in folder: String, name: String = "New Music", build: MusicBuild? = nil) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New Music") else {
            log.error("New Music: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".music"))
        do {
            let id = try assets.createMusicBuild(build ?? MusicGenerator.song(MusicGenerateOptions()), at: path)
            log.info("Created music \(path)")
            return id
        } catch {
            log.error("New Music failed: \(error)")
            return nil
        }
    }

    /// Whether `id` is a `.music` file.
    public func isMusicBuildFile(_ id: AssetID) -> Bool {
        assets?.record(id)?.importer == MusicBuildImporter().name
    }

    /// Replaces the contents of the song `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyMusicBuild(_ build: MusicBuild, to id: AssetID, label: String = "Edit Music") -> [String]? {
        guard let assets, let old = assets.musicBuild(of: id) else {
            log.error("\(label): \(id) isn't a readable .music file")
            return nil
        }
        guard old != build else { return [] }
        let command = MusicBuildFileEditCommand(asset: id, old: old, new: build, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    /// The song named by `target` and its contents.
    func resolveMusicBuild(_ target: some MusicBuildTarget, _ title: String) throws -> (AssetID, MusicBuild) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isMusicBuildFile(id), let build = assets?.musicBuild(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .music file")
        }
        return (id, build)
    }
}

/// Makes song edits undoable: performing writes `new` to the file, reverting writes `old` back.
public struct MusicBuildFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: MusicBuild
    public let new: MusicBuild
    /// The last write's import warnings.
    let warnings = Box([String]())
    private weak var database: AssetDatabase?

    final class Box<T> {
        var value: T
        init(_ value: T) { self.value = value }
    }

    public init(asset: AssetID, old: MusicBuild, new: MusicBuild, in database: AssetDatabase, label: String = "Edit Music") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ build: MusicBuild) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeMusicBuild(build, to: asset)
    }
}

/// Arguments naming a `.music` file.
public protocol MusicBuildTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

// MARK: - Results

/// A section as the tools report it: its chords spelled out and where it plays.
public struct MusicSectionSummary: Codable, Equatable, Sendable {
    public struct Chord: Codable, Equatable, Sendable {
        public var symbol: String
        /// "G B D".
        public var notes: String
        /// Beats from the section's start, and length.
        public var start: Float
        public var beats: Float
    }
    public var name: String
    public var bars: Int
    public var beats: Float
    public var key: String
    /// The progression's chords, once through (the section repeats them to fill its bars).
    public var chords: [Chord]
    /// Notes each track plays in the section (patterns and explicit notes).
    public var notes: [String: Int]
    /// Seconds into the song where each arrangement entry of this section starts.
    public var startsAt: [Double]
}

/// What the music tools return.
public struct MusicBuildResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// Set an AudioEmitter's `clip` to this ("asset:<id>"), or play it with AssetDatabase.play.
    public var clip: AssetReference
    public var build: MusicBuild
    /// Length in seconds and bars.
    public var duration: Double
    public var bars: Int
    public var sections: [MusicSectionSummary]
    public var warnings: [String]
    /// Whether the song was played in the editor (`music.play`).
    public var played: Bool?
}

extension MusicBuildResult {
    @MainActor init(_ id: AssetID, _ build: MusicBuild, warnings: [String], played: Bool? = nil, in session: EditorSession) {
        let record = session.assets?.record(id)
        let timeline = build.timeline
        let sections = build.sections.map { section -> MusicSectionSummary in
            let key = build.key(of: section)
            let parsed = MusicChord.progression(section.progression, in: key).chords
            var chords: [MusicSectionSummary.Chord] = []
            for span in build.chords(of: section).prefix(max(parsed.count, 1)) {
                chords.append(.init(symbol: span.chord.symbol, notes: span.chord.noteNames(flats: key.prefersFlats).joined(separator: " "),
                                    start: span.start, beats: span.beats))
            }
            var notes: [String: Int] = [:]
            for track in build.tracks { notes[track.name] = build.notes(of: track, in: section).count }
            return MusicSectionSummary(name: section.name, bars: section.bars, beats: build.beats(of: section), key: key.name, chords: chords,
                                       notes: notes, startsAt: timeline.filter { $0.section.name == section.name }
                                           .map { (Double($0.start) * build.secondsPerBeat * 1000).rounded() / 1000 })
        }
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", clip: AssetReference(id), build: build,
                  duration: (build.duration * 1000).rounded() / 1000, bars: build.playOrder.reduce(0) { $0 + $1.bars }, sections: sections,
                  warnings: Array(Set(build.problems() + warnings)).sorted() + (record?.importError.map { ["import failed: \($0)"] } ?? []),
                  played: played)
    }
}

// MARK: - Commands

public enum MusicNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Music" (the file gets ".music").
        public var name: String?
        /// Generate the song: mood (happy, sad, tense, epic, calm, mysterious), genre (chiptune, rock, pop, electronic,
        /// ambient, orchestral, lofi, dungeon, battle), seed, and optional key / scale / tempo.
        public var mood: MusicMood?
        public var genre: MusicGenre?
        public var seed: Int?
        public var key: String?
        public var scale: MusicScale?
        public var tempo: Float?
        /// Play the tracks that suit them with built-in sampled instruments (music.instruments).
        public var sampled: Bool?
        /// Or the whole contents (overrides generation).
        public var build: MusicBuild?
        public init(folder: String? = nil, name: String? = nil, mood: MusicMood? = nil, genre: MusicGenre? = nil, seed: Int? = nil,
                    key: String? = nil, scale: MusicScale? = nil, tempo: Float? = nil, sampled: Bool? = nil, build: MusicBuild? = nil) {
            self.folder = folder
            self.name = name
            self.mood = mood
            self.genre = genre
            self.seed = seed
            self.key = key
            self.scale = scale
            self.tempo = tempo
            self.sampled = sampled
            self.build = build
        }
    }

    public static let id: CommandID = "music.new"
    public static let title = "New Music"
    public static let doc = "Writes a .music file in `folder` (default: the Assets root): a whole generated song (key, tempo, sections with chord progressions, arrangement, bass, chords, arpeggio, a melody written as notes, drums) from `mood`, `genre` and `seed` (defaults happy, pop, 1; the same seed gives the same song), with optional key / scale / tempo overrides; or `build`. With `sampled: true` the tracks that suit them play built-in sampled instruments chosen for the genre and mood (rock / pop: rock kit, electric bass, guitars; lofi: piano, electric bass, a soft rock kit; dungeon / mysterious: choir, cello, bells, harp; battle / epic: brass section, choir, epic percussion with timpani; calm: acoustic guitar, flute, harp, vibraphone; orchestral: strings, piano, horn…; see music.instruments), whose samples are copied into Assets/Instruments/. It imports as an audio file, so AssetDatabase.play loops it on the music bus and an AudioEmitter's `clip` can point at it. Returns the song, its sections with their chords spelled out, duration and warnings. Change it with music.edit, hear it with music.play. " + EditorMusicBuildCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        var build = arguments.build ?? MusicGenerator.song(MusicGenerateOptions(mood: arguments.mood, genre: arguments.genre, seed: arguments.seed,
                                                                                 key: arguments.key, scale: arguments.scale, tempo: arguments.tempo))
        if arguments.sampled == true, arguments.build == nil {
            try session.applyBuiltInInstruments(to: &build, genre: arguments.genre ?? .pop)
        }
        let id = try session.commands.require(session.createMusicBuildAsset(in: arguments.folder ?? "", name: arguments.name ?? "New Music",
                                                                            build: build), title)
        return MusicBuildResult(id, build, warnings: [], in: session)
    }
}

public enum MusicGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        /// Or its path relative to `Assets/`.
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "music.get"
    public static let title = "Get Music"
    public static let doc = "Reads a .music file: the whole song, each section's chords spelled out (\"V7/ii\" -> \"A C# E G\"), notes per track per section, where each section plays, the duration and warnings (bad Roman numerals, notes out of range, unknown instruments or styles)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        let (id, build) = try session.resolveMusicBuild(arguments, title)
        return MusicBuildResult(id, build, warnings: [], in: session)
    }
}

public enum MusicSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults, not the file's old values.
        public var build: MusicBuild
        public init(asset: AssetReference? = nil, path: String? = nil, build: MusicBuild) {
            self.asset = asset
            self.path = path
            self.build = build
        }
    }

    public static let id: CommandID = "music.set"
    public static let title = "Set Music"
    public static let doc = "Replaces a .music file's whole contents and reimports it. Undoable. For targeted changes music.edit is shorter."
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        let (id, _) = try session.resolveMusicBuild(arguments, title)
        let warnings = try session.commands.require(session.applyMusicBuild(arguments.build, to: id, label: title), title)
        return MusicBuildResult(id, arguments.build, warnings: warnings, in: session)
    }
}

/// One section to change, add (a new name) or remove.
public struct MusicSectionEdit: Codable, Equatable, Sendable {
    public var name: String
    public var rename: String?
    public var bars: Int?
    public var progression: String?
    public var chordBeats: Float?
    public var key: String?
    public var scale: MusicScale?
    /// Where a new section goes in the list (default the end).
    public var index: Int?
    public var remove: Bool?
    public init(name: String, rename: String? = nil, bars: Int? = nil, progression: String? = nil, chordBeats: Float? = nil,
                key: String? = nil, scale: MusicScale? = nil, index: Int? = nil, remove: Bool? = nil) {
        self.name = name
        self.rename = rename
        self.bars = bars
        self.progression = progression
        self.chordBeats = chordBeats
        self.key = key
        self.scale = scale
        self.index = index
        self.remove = remove
    }
}

/// One track to change, add (a new name) or remove.
public struct MusicTrackEdit: Codable, Equatable, Sendable {
    public var name: String
    public var rename: String?
    public var instrument: String?
    /// Merged into the track's synth tweaks.
    public var synth: MusicSynthTweaks?
    /// Replaces the track's pattern.
    public var pattern: MusicPattern?
    public var volume: Float?
    public var pan: Float?
    public var reverb: Float?
    public var delay: Float?
    public var octave: Int?
    public var snapToScale: Bool?
    public var mute: Bool?
    public var remove: Bool?
    /// Replaces the track's sampled instrument (MusicSamples.swift); an empty object {} goes back to the synth preset.
    public var samples: MusicSampler?
    public init(name: String, rename: String? = nil, instrument: String? = nil, synth: MusicSynthTweaks? = nil, pattern: MusicPattern? = nil,
                volume: Float? = nil, pan: Float? = nil, reverb: Float? = nil, delay: Float? = nil, octave: Int? = nil, snapToScale: Bool? = nil,
                mute: Bool? = nil, remove: Bool? = nil, samples: MusicSampler? = nil) {
        self.name = name
        self.rename = rename
        self.instrument = instrument
        self.synth = synth
        self.pattern = pattern
        self.volume = volume
        self.pan = pan
        self.reverb = reverb
        self.delay = delay
        self.octave = octave
        self.snapToScale = snapToScale
        self.mute = mute
        self.remove = remove
        self.samples = samples
    }
}

/// Changes to one track in one section: its pattern there, muting, and explicit notes.
public struct MusicPartEdit: Codable, Equatable, Sendable {
    public var section: String
    public var track: String
    /// The track's pattern in this section; {"kind": "inherit"} goes back to the track's own.
    public var pattern: MusicPattern?
    public var mute: Bool?
    /// The notes replace the pattern in this section.
    public var replace: Bool?
    /// Remove every explicit note first.
    public var clear: Bool?
    /// Remove these notes (indices into the section's notes for the track, before `add`).
    public var remove: [Int]?
    /// Remove the notes starting at these beats (with `pitch`, only that pitch): [{"start": 2, "pitch": "E5"}].
    public var removeAt: [MusicNote]?
    public var add: [MusicNote]?
    public init(section: String, track: String, pattern: MusicPattern? = nil, mute: Bool? = nil, replace: Bool? = nil, clear: Bool? = nil,
                remove: [Int]? = nil, removeAt: [MusicNote]? = nil, add: [MusicNote]? = nil) {
        self.section = section
        self.track = track
        self.pattern = pattern
        self.mute = mute
        self.replace = replace
        self.clear = clear
        self.remove = remove
        self.removeAt = removeAt
        self.add = add
    }
}

/// A helper run on one track: randomize or mutate its sound and pattern, or write a melody.
public struct MusicTrackAction: Codable, Equatable, Sendable {
    public var track: String
    /// fillMelody: the section (default every section but intro and outro).
    public var section: String?
    /// mutate: how much, 0...1 (default 0.2); also nudges explicit notes when `notes` is true.
    public var amount: Float?
    public var notes: Bool?
    /// fillMelody: busy-ness 0...1 (default 0.5) and style (lyrical, busy, sparse).
    public var density: Float?
    public var style: String?
    /// Default: the track's pattern seed (or the song's) + 1, so repeating a call is predictable.
    public var seed: Int?
    public init(track: String, section: String? = nil, amount: Float? = nil, notes: Bool? = nil, density: Float? = nil, style: String? = nil,
                seed: Int? = nil) {
        self.track = track
        self.section = section
        self.amount = amount
        self.notes = notes
        self.density = density
        self.style = style
        self.seed = seed
    }
}

public enum MusicEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        public var key: String?
        public var scale: MusicScale?
        public var tempo: Float?
        public var timeSignature: [Int]?
        public var swing: Float?
        public var seed: Int?
        /// Section names in play order.
        public var arrangement: [String]?
        public var sections: [MusicSectionEdit]?
        public var tracks: [MusicTrackEdit]?
        public var parts: [MusicPartEdit]?
        public var randomize: MusicTrackAction?
        public var mutate: MusicTrackAction?
        public var fillMelody: MusicTrackAction?
        /// Top-level fields to set, applied last: e.g. {"master": {"reverbMix": 0.4}}.
        public var changes: JSONValue?
        public init(asset: AssetReference? = nil, path: String? = nil, key: String? = nil, scale: MusicScale? = nil, tempo: Float? = nil,
                    timeSignature: [Int]? = nil, swing: Float? = nil, seed: Int? = nil, arrangement: [String]? = nil,
                    sections: [MusicSectionEdit]? = nil, tracks: [MusicTrackEdit]? = nil, parts: [MusicPartEdit]? = nil,
                    randomize: MusicTrackAction? = nil, mutate: MusicTrackAction? = nil, fillMelody: MusicTrackAction? = nil,
                    changes: JSONValue? = nil) {
            self.asset = asset
            self.path = path
            self.key = key
            self.scale = scale
            self.tempo = tempo
            self.timeSignature = timeSignature
            self.swing = swing
            self.seed = seed
            self.arrangement = arrangement
            self.sections = sections
            self.tracks = tracks
            self.parts = parts
            self.randomize = randomize
            self.mutate = mutate
            self.fillMelody = fillMelody
            self.changes = changes
        }
    }

    public static let id: CommandID = "music.edit"
    public static let title = "Edit Music"
    public static let doc = "Changes a .music file in one undoable step, in this order: song settings (key, scale, tempo, timeSignature, swing, seed), `sections` (by name: change bars / progression / chordBeats / key / scale, `rename`, `remove`; a new name adds one at `index`), `arrangement`, `tracks` (by name: instrument, synth tweaks (merged), pattern, volume, pan, reverb, delay, octave, snapToScale, mute, `rename`, `remove`; a new name adds one), `parts` (one track in one section: pattern there ({\"kind\": \"inherit\"} restores the track's), mute, replace, and explicit notes: `clear`, `remove` indices, `removeAt` [{start, pitch?}], `add` [{pitch or degree, start, length, velocity}]), then `randomize` {track, seed} (new instrument and style for its role), `mutate` {track, amount, seed, notes} (nudge its sound, rate and style; with notes: true also move some melody notes a scale step), `fillMelody` {track, section?, density, style, seed} (write a melody that fits the chords as explicit notes), and last `changes` (top-level fields). Edits that name a missing section or track are skipped with a warning. Returns the song, its sections with chords spelled out, and warnings. " + "Progression syntax: see music.new."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        let (id, original) = try session.resolveMusicBuild(arguments, title)
        let (build, editWarnings) = try edited(original, with: arguments)
        let warnings = try session.commands.require(session.applyMusicBuild(build, to: id, label: title), title)
        return MusicBuildResult(id, build, warnings: warnings + editWarnings, in: session)
    }

    /// `build` with the edits of `arguments` applied, and warnings for edits that were skipped (pure, for tests and the UI).
    public static func edited(_ build: MusicBuild, with arguments: Arguments) throws -> (MusicBuild, [String]) {
        var build = build
        var warnings: [String] = []
        if let key = arguments.key { build.key = key }
        if let scale = arguments.scale { build.scale = scale }
        if let tempo = arguments.tempo { build.tempo = tempo }
        if let timeSignature = arguments.timeSignature { build.timeSignature = timeSignature }
        if let swing = arguments.swing { build.swing = swing == 0 ? nil : swing }
        if let seed = arguments.seed { build.seed = seed }
        for edit in arguments.sections ?? [] {
            guard let index = build.sections.firstIndex(where: { $0.name == edit.name }) else {
                if edit.remove == true { warnings.append("sections: no section named \"\(edit.name)\" to remove"); continue }
                var section = MusicSection(name: edit.rename ?? edit.name, bars: edit.bars ?? 4, progression: edit.progression ?? "I",
                                           chordBeats: edit.chordBeats, key: edit.key, scale: edit.scale)
                section.name = edit.rename ?? edit.name
                build.sections.insert(section, at: min(max(edit.index ?? build.sections.count, 0), build.sections.count))
                continue
            }
            if edit.remove == true {
                build.sections.remove(at: index)
                build.arrangement.removeAll { $0 == edit.name }
                continue
            }
            if let bars = edit.bars { build.sections[index].bars = bars }
            if let progression = edit.progression { build.sections[index].progression = progression }
            if let chordBeats = edit.chordBeats { build.sections[index].chordBeats = chordBeats <= 0 ? nil : chordBeats }
            if let key = edit.key { build.sections[index].key = key.isEmpty ? nil : key }
            if let scale = edit.scale { build.sections[index].scale = scale }
            if let rename = edit.rename, rename != edit.name {
                build.sections[index].name = rename
                build.arrangement = build.arrangement.map { $0 == edit.name ? rename : $0 }
            }
        }
        if let arrangement = arguments.arrangement { build.arrangement = arrangement }
        for edit in arguments.tracks ?? [] {
            guard let index = build.tracks.firstIndex(where: { $0.name == edit.name }) else {
                if edit.remove == true { warnings.append("tracks: no track named \"\(edit.name)\" to remove"); continue }
                var track = MusicTrack(name: edit.rename ?? edit.name, instrument: edit.instrument ?? "lead", synth: edit.synth,
                                       pattern: edit.pattern ?? MusicPattern(kind: "none"))
                apply(edit, to: &track)
                build.tracks.append(track)
                continue
            }
            if edit.remove == true {
                build.tracks.remove(at: index)
                for s in build.sections.indices { build.sections[s].tracks?[edit.name] = nil }
                continue
            }
            apply(edit, to: &build.tracks[index])
            if let rename = edit.rename, rename != edit.name {
                for s in build.sections.indices {
                    if let settings = build.sections[s].tracks?.removeValue(forKey: edit.name) { build.sections[s].tracks?[rename] = settings }
                }
            }
        }
        for part in arguments.parts ?? [] {
            guard let s = build.sections.firstIndex(where: { $0.name == part.section }) else {
                warnings.append("parts: no section named \"\(part.section)\""); continue
            }
            guard build.track(named: part.track) != nil else { warnings.append("parts: no track named \"\(part.track)\""); continue }
            var settings = build.sections[s].settings(for: part.track)
            if let pattern = part.pattern { settings.pattern = pattern.kind == "inherit" ? nil : pattern }
            if let mute = part.mute { settings.mute = mute ? true : nil }
            if let replace = part.replace { settings.replace = replace ? true : nil }
            var notes = settings.notes ?? []
            if part.clear == true { notes = [] }
            if let remove = part.remove {
                for i in Set(remove).sorted(by: >) {
                    if notes.indices.contains(i) { notes.remove(at: i) } else { warnings.append("parts: \(part.section)/\(part.track) has no note \(i)") }
                }
            }
            for target in part.removeAt ?? [] {
                let before = notes.count
                notes.removeAll { abs($0.start - target.start) < 0.001 && (target.pitch == nil || $0.pitch == target.pitch)
                    && (target.degree == nil || $0.degree == target.degree) }
                if notes.count == before { warnings.append("parts: no note at beat \(target.start) in \(part.section)/\(part.track)") }
            }
            notes += part.add ?? []
            notes.sort { ($0.start, $0.pitch ?? "") < ($1.start, $1.pitch ?? "") }
            settings.notes = notes.isEmpty ? nil : notes
            var tracks = build.sections[s].tracks ?? [:]
            tracks[part.track] = settings == MusicSectionTrack() ? nil : settings
            build.sections[s].tracks = tracks.isEmpty ? nil : tracks
        }
        if let action = arguments.randomize {
            if let index = build.tracks.firstIndex(where: { $0.name == action.track }) {
                let seed = action.seed ?? (build.tracks[index].pattern.seed ?? build.seed) &+ 1
                build.tracks[index] = MusicGenerator.randomized(build.tracks[index], seed: seed)
            } else { warnings.append("randomize: no track named \"\(action.track)\"") }
        }
        if let action = arguments.mutate {
            if let index = build.tracks.firstIndex(where: { $0.name == action.track }) {
                let seed = action.seed ?? (build.tracks[index].pattern.seed ?? build.seed) &+ 1
                build.tracks[index] = MusicGenerator.mutated(build.tracks[index], amount: action.amount ?? 0.2, seed: seed)
                if action.notes == true { build = MusicGenerator.mutatedNotes(build, track: action.track, amount: action.amount ?? 0.2, seed: seed) }
            } else { warnings.append("mutate: no track named \"\(action.track)\"") }
        }
        if let action = arguments.fillMelody {
            if build.track(named: action.track) == nil {
                warnings.append("fillMelody: no track named \"\(action.track)\"")
            } else {
                let names = action.section.map { [$0] } ?? build.sections.map(\.name).filter { !["intro", "outro"].contains($0) }
                for name in names {
                    guard let index = build.sections.firstIndex(where: { $0.name == name }) else {
                        warnings.append("fillMelody: no section named \"\(name)\""); continue
                    }
                    let seed = (action.seed ?? build.seed &+ 1) &+ index &* 101
                    build = MusicGenerator.fillMelody(build, section: name, track: action.track, style: action.style,
                                                      density: action.density ?? 0.5, seed: seed)
                }
            }
        }
        if let changes = arguments.changes {
            guard case .object(let fields) = changes else { throw CommandError.failed("changes must be an object of fields") }
            guard case .object(var current)? = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(build)) else { return (build, warnings) }
            for (key, value) in fields { current[key] = value }
            do { build = try JSONDecoder().decode(MusicBuild.self, from: JSONEncoder().encode(JSONValue.object(current))) } catch {
                throw CommandError.failed("changes: \(error)")
            }
        }
        return (build, warnings)
    }

    static func apply(_ edit: MusicTrackEdit, to track: inout MusicTrack) {
        if let rename = edit.rename { track.name = rename }
        if let instrument = edit.instrument { track.instrument = instrument }
        if let synth = edit.synth {
            var merged = track.synth ?? MusicSynthTweaks()
            // Merge field by field: encode both and overlay the edit's keys.
            if case .object(var base)? = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(merged)),
               case .object(let extra)? = try? JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(synth)) {
                for (k, v) in extra { base[k] = v }
                if let decoded = try? JSONDecoder().decode(MusicSynthTweaks.self, from: JSONEncoder().encode(JSONValue.object(base))) { merged = decoded }
            }
            track.synth = merged.isEmpty ? nil : merged
        }
        if let pattern = edit.pattern { track.pattern = pattern }
        if let volume = edit.volume { track.volume = volume }
        if let pan = edit.pan { track.pan = pan }
        if let reverb = edit.reverb { track.reverb = reverb }
        if let delay = edit.delay { track.delay = delay }
        if let octave = edit.octave { track.octave = octave }
        if let snap = edit.snapToScale { track.snapToScale = snap ? true : nil }
        if let mute = edit.mute { track.mute = mute ? true : nil }
        if let samples = edit.samples { track.samples = samples.isEmpty ? nil : samples }
    }
}

public enum MusicGenerateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        public var mood: MusicMood?
        public var genre: MusicGenre?
        /// Default: the file's seed + 1, so repeating the call gives a new song each time, predictably.
        public var seed: Int?
        public var key: String?
        public var scale: MusicScale?
        public var tempo: Float?
        /// Play the tracks that suit them with built-in sampled instruments (music.instruments).
        public var sampled: Bool?
        public init(asset: AssetReference? = nil, path: String? = nil, mood: MusicMood? = nil, genre: MusicGenre? = nil, seed: Int? = nil,
                    key: String? = nil, scale: MusicScale? = nil, tempo: Float? = nil, sampled: Bool? = nil) {
            self.asset = asset
            self.path = path
            self.mood = mood
            self.genre = genre
            self.seed = seed
            self.key = key
            self.scale = scale
            self.tempo = tempo
            self.sampled = sampled
        }
    }

    public static let id: CommandID = "music.generate"
    public static let title = "Generate Music"
    public static let doc = "Replaces a .music file with a newly generated song (one undoable step): mood (happy, sad, tense, epic, calm, mysterious; default the file's), genre (chiptune, rock, pop, electronic, ambient, orchestral, lofi, dungeon, battle; default the file's), seed (default the file's + 1) and optional key / scale / tempo; `sampled: true` plays the tracks that suit them with built-in sampled instruments chosen for the genre and mood (see music.new and music.instruments; their samples are copied into Assets/Instruments/). The result is ordinary editable JSON: key, tempo, sections with progressions, arrangement, instruments, a melody written as notes (chord tones on strong beats, stepwise motion, repeated phrases, cadences), bass and drums."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        let (id, old) = try session.resolveMusicBuild(arguments, title)
        let genre = arguments.genre ?? old.genre.flatMap(MusicGenre.init(rawValue:))
        var build = MusicGenerator.song(MusicGenerateOptions(mood: arguments.mood ?? old.mood.flatMap(MusicMood.init(rawValue:)),
                                                             genre: genre, seed: arguments.seed ?? old.seed &+ 1, key: arguments.key,
                                                             scale: arguments.scale, tempo: arguments.tempo))
        if arguments.sampled == true { try session.applyBuiltInInstruments(to: &build, genre: genre ?? .pop) }
        let warnings = try session.commands.require(session.applyMusicBuild(build, to: id, label: title), title)
        return MusicBuildResult(id, build, warnings: warnings, in: session)
    }
}

public enum MusicSuggestChordsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The section whose progression to continue (with a file).
        public var section: String?
        /// Or a progression to continue ("I vi IV"); empty suggests a first chord.
        public var after: String?
        /// Without a file: the key's root and scale (default C major).
        public var key: String?
        public var scale: MusicScale?
        /// How many suggestions (default 5).
        public var count: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, section: String? = nil, after: String? = nil, key: String? = nil,
                    scale: MusicScale? = nil, count: Int? = nil) {
            self.asset = asset
            self.path = path
            self.section = section
            self.after = after
            self.key = key
            self.scale = scale
            self.count = count
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var key: String
        public var after: String
        public var suggestions: [MusicChordSuggestion]
    }

    public static let id: CommandID = "music.suggestChords"
    public static let title = "Suggest Chords"
    public static let doc = "Suggests chords to follow a progression, best first, each with its notes and why (\"V to vi: the deceptive cadence\"): the progression of `section` in a .music file (asset or path), or `after` in `key` / `scale` (default C major). Append one to a section with music.edit {sections: [{name, progression}]}."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        var key = MusicKey(root: arguments.key.flatMap(MusicPitch.pitchClass) ?? 0, scale: arguments.scale ?? .major)
        var after = arguments.after ?? ""
        if arguments.asset != nil || arguments.path != nil {
            let (_, build) = try session.resolveMusicBuild(arguments, title)
            key = build.musicKey
            if let name = arguments.section {
                guard let section = build.section(named: name) else { throw CommandError.failed("\(title): no section named \"\(name)\"") }
                key = build.key(of: section)
                if arguments.after == nil { after = section.progression }
            }
        }
        return Result(key: key.name, after: after, suggestions: MusicGenerator.suggestChords(after: after, in: key, count: arguments.count ?? 5))
    }
}

public enum MusicPlayCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Play only this section.
        public var section: String?
        /// Or start at this arrangement entry (0-based).
        public var from: Int?
        public var loop: Bool?
        /// Stop the preview instead.
        public var stop: Bool?
        public init(asset: AssetReference? = nil, path: String? = nil, section: String? = nil, from: Int? = nil, loop: Bool? = nil, stop: Bool? = nil) {
            self.asset = asset
            self.path = path
            self.section = section
            self.from = from
            self.loop = loop
            self.stop = stop
        }
    }

    public static let id: CommandID = "music.play"
    public static let title = "Play Music"
    public static let doc = "Plays a .music file through the editor's audio output on the music bus (a new preview replaces the one playing): the whole song, one `section`, or `from` an arrangement entry on, once or with `loop`. It renders as it streams, so it starts at once. stop: true stops it. `played` is false when the editor has no audio device."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MusicBuildResult {
        let (id, build) = try session.resolveMusicBuild(arguments, title)
        if arguments.stop == true {
            session.stopSoundPreview()
            return MusicBuildResult(id, build, warnings: [], played: false, in: session)
        }
        var song = build
        if let name = arguments.section {
            guard let only = build.only(section: name) else { throw CommandError.failed("\(title): no section named \"\(name)\"") }
            song = only
        } else if let from = arguments.from {
            song = build.starting(at: from)
        }
        let played = session.previewMusic(song, asset: id, loop: arguments.loop ?? false)
        return MusicBuildResult(id, build, warnings: played ? [] : ["no audio device: nothing was played"], played: played, in: session)
    }
}

public enum MusicOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, MusicBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "music.open"
    public static let title = "Open in Music Builder"
    public static let doc = "Opens a .music file in the editor's Music Builder tab (arrangement timeline, piano roll, song and section forms, Play / Generate / Randomize / Mutate) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"musicBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveMusicBuild(arguments, title)
        session.openMusicBuild = id
        session.onOpenMusicBuild?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}
