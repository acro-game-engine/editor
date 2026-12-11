import EditorCore
import Engine
import Foundation

// The Music Builder: the editor tab for a `.music` file. The main area has the arrangement
// timeline (click a block to pick its section, double-click to play from it) above the piano
// roll of the chosen track in the chosen section (click to add or remove notes). The sidebar
// has the song (key, scale, tempo, beats per bar, swing), Generate with a mood and genre (and
// optionally the built-in sampled instruments), the sections (bars and progression;
// suggestions for the next chord), the arrangement order, and the tracks (instrument, pattern kind and style, volume, mute; Randomize, Mutate, Fill melody).
// Every change is written to the file as one undo step (`EditorSession.applyMusicBuild`).

/// The Music Builder tab for one `.music` file.
@MainActor
public final class MusicBuilderWorkspace {
    public let session: EditorSession
    /// The panel's content.
    public let view: VStack
    /// The song being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    public private(set) var build: MusicBuild?
    /// The section and track the piano roll shows.
    public private(set) var selectedSection: String?
    public private(set) var selectedTrack: String?
    public let timeline = MusicTimelineView()
    public let pianoRoll = MusicPianoRollView()
    /// Whether Play loops.
    public var loop = true
    /// What Generate makes.
    public var mood: MusicMood = .happy
    public var genre: MusicGenre = .pop
    /// Whether Generate plays the tracks that suit them with built-in sampled instruments.
    public var sampled = false
    /// Export MIDI… / Export WAV… (MusicBuilderWorkspace+Export.swift).
    public let exporter = MusicExportPanel()

    private let title = Label("Music Builder", role: .heading, name: "musicBuilderTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "musicBuilderSidebar")
    private let status = Label("", role: .caption, name: "musicBuilderStatus")
    private let playButton = Button("Play", role: .primary, name: "musicBuilderPlay")
    private let playSectionButton = Button("Play Section", name: "musicBuilderPlaySection")
    private let stopButton = Button("Stop", name: "musicBuilderStop")
    private let loopToggle = Checkbox("Loop", kind: .toggleSwitch, name: "musicBuilderLoop")
    private var pending: (build: MusicBuild, label: String)?
    private var shownRevision = -1
    /// What the preview plays: beats into the song where it started, or one section.
    private var playing: (startBeat: Float, section: String?)?

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 0, name: "musicBuilderWorkspace")
        layOutChrome()
        showEmpty()
    }

    // MARK: Opening

    /// Shows `id` (a `.music` file); false if it isn't one.
    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isMusicBuildFile(id), let build = session.assets?.musicBuild(of: id) else { return false }
        if asset != id {
            asset = id
            self.build = build
            selectedSection = build.playOrder.first(where: { $0.name == "chorus" })?.name ?? build.sections.first?.name
            selectedTrack = build.tracks.first(where: { $0.pattern.kind == "melody" })?.name ?? build.tracks.first?.name
            mood = build.mood.flatMap(MusicMood.init(rawValue:)) ?? mood
            genre = build.genre.flatMap(MusicGenre.init(rawValue:)) ?? genre
            shownRevision = session.assets?.revision(of: id) ?? -1
            pending = nil
        }
        title.text = session.assets?.record(id)?.fileName ?? "Music Builder"
        title.icon = EditorIcons.asset(.audio)
        refreshAll()
        return true
    }

    /// Closes the file (the panel shows how to open one).
    public func close() {
        stop()
        asset = nil
        build = nil
        showEmpty()
    }

    // MARK: Playback

    /// Plays the song (from arrangement entry `index`), or with `section` just that section. False with no audio device.
    @discardableResult
    public func play(from index: Int = 0, section: String? = nil) -> Bool {
        guard let build, let asset else { return false }
        let song: MusicBuild
        if let section, let only = build.only(section: section) {
            song = only
            playing = (0, section)
        } else {
            song = build.starting(at: index)
            let start = index > 0 && index < build.timeline.count ? build.timeline[index].start : 0
            playing = (start, nil)
        }
        let played = session.previewMusic(song, asset: asset, loop: loop)
        if !played {
            playing = nil
            status.text = "No audio device: nothing plays."
        }
        return played
    }

    public func stop() {
        if playing != nil { session.stopSoundPreview() }
        playing = nil
    }

    // MARK: Edits

    /// Queues `edited` to be written as one undo step on the next `update`.
    public func apply(_ edited: MusicBuild, label: String) {
        guard edited != build else { return }
        pending = (edited, label)
        build = edited
        refreshCanvases()
    }

    public var hasPendingEdit: Bool { pending != nil }

    /// Shows an export's outcome in the status line.
    func showExportStatus(_ text: String) { status.text = text }

    /// Applies the pending edit and follows changes to the file (undo, MCP). Call every frame.
    public func update() {
        exporter.update()
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let pending {
            self.pending = nil
            if let warnings = session.applyMusicBuild(pending.build, to: asset, label: pending.label) {
                status.text = warnings.first.map { "Warning: \($0)" + (warnings.count > 1 ? " (+\(warnings.count - 1) more)" : "") } ?? ""
            }
            build = assets.musicBuild(of: asset) ?? pending.build
            shownRevision = assets.revision(of: asset)
            refreshAll()
        }
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            let before = build
            build = assets.musicBuild(of: asset)
            refreshAll()
            // Same song, new revision: a sample file changed (the song reimported). Play again with the new sound.
            if build == before, before?.samplePaths.isEmpty == false, let playing { _ = play(section: playing.section) }
        }
        updatePlayhead()
    }

    private func updatePlayhead() {
        guard let playing, let build else {
            timeline.playheadBeat = nil
            pianoRoll.playheadBeat = nil
            return
        }
        guard let seconds = session.soundPreviewPlayhead, session.soundPreviewAsset == asset else {
            self.playing = nil
            timeline.playheadBeat = nil
            pianoRoll.playheadBeat = nil
            return
        }
        let beat = Float(seconds / build.secondsPerBeat)
        if let section = playing.section {
            pianoRoll.playheadBeat = section == selectedSection ? beat : nil
            timeline.playheadBeat = nil
        } else {
            let songBeat = playing.startBeat + beat
            timeline.playheadBeat = songBeat
            let entry = build.timeline.last { $0.start <= songBeat }
            pianoRoll.playheadBeat = entry?.section.name == selectedSection ? songBeat - (entry?.start ?? 0) : nil
        }
    }

    /// Selects the section and track the piano roll shows.
    public func select(section: String? = nil, track: String? = nil) {
        if let section { selectedSection = section }
        if let track { selectedTrack = track }
        refreshAll()
    }

    /// Adds an explicit note to the selected track in the selected section (the piano roll's click).
    public func addNote(midi: Int, drum: MusicDrum?, start: Float) {
        guard var build, let s = build.sections.firstIndex(where: { $0.name == selectedSection }), let trackName = selectedTrack,
              let track = build.track(named: trackName) else { return }
        let key = build.key(of: build.sections[s])
        let pitch = drum?.rawValue ?? MusicPitch.name(midi, flats: key.prefersFlats)
        let length = track.isDrums ? 0.25 : pianoRoll.grid
        var tracks = build.sections[s].tracks ?? [:]
        var settings = tracks[trackName] ?? MusicSectionTrack()
        settings.notes = ((settings.notes ?? []) + [MusicNote(pitch: pitch, start: start, length: length, velocity: 0.8)]).sorted { $0.start < $1.start }
        tracks[trackName] = settings
        build.sections[s].tracks = tracks
        apply(build, label: "Add Note")
    }

    /// Removes explicit note `index` of the selected track in the selected section.
    public func removeNote(_ index: Int) {
        guard var build, let s = build.sections.firstIndex(where: { $0.name == selectedSection }), let trackName = selectedTrack,
              var settings = build.sections[s].tracks?[trackName], var notes = settings.notes, notes.indices.contains(index) else { return }
        notes.remove(at: index)
        settings.notes = notes.isEmpty ? nil : notes
        build.sections[s].tracks?[trackName] = settings == MusicSectionTrack() ? nil : settings
        if build.sections[s].tracks?.isEmpty == true { build.sections[s].tracks = nil }
        apply(build, label: "Remove Note")
    }

    /// Replaces the song with a generated one (Generate).
    public func generate() {
        guard let build else { return }
        var song = MusicGenerator.song(MusicGenerateOptions(mood: mood, genre: genre, seed: build.seed &+ 1))
        song.sampleRate = build.sampleRate
        if sampled {
            do { try session.applyBuiltInInstruments(to: &song, genre: genre) } catch { session.log.error("Generate: \(error)") }
        }
        selectedSection = song.sections.first { $0.name == "chorus" }?.name ?? song.sections.first?.name
        selectedTrack = song.tracks.first { $0.pattern.kind == "melody" }?.name ?? song.tracks.first?.name
        apply(song, label: "Generate Music")
    }

    private func runEdit(_ arguments: MusicEditCommand.Arguments, label: String) {
        guard let build else { return }
        do {
            let (edited, warnings) = try MusicEditCommand.edited(build, with: arguments)
            if let first = warnings.first { status.text = "Warning: \(first)" }
            apply(edited, label: label)
        } catch {
            session.log.error("\(label): \(error)")
        }
    }

    // MARK: Layout

    private func layOutChrome() {
        let bar = HStack(spacing: 6, padding: EdgeInsets(top: 6, left: 10, bottom: 6, right: 10), name: "musicBuilderToolbar")
        title.style.shrink = 1
        bar.addChild(title)
        bar.addChild(Spacer())
        playButton.action = { [unowned self] in _ = play() }
        playButton.command = MusicPlayCommand.id.rawValue
        playButton.tooltip = "Play the whole song"
        playSectionButton.action = { [unowned self] in _ = play(section: selectedSection) }
        playSectionButton.command = MusicPlayCommand.id.rawValue
        playSectionButton.tooltip = "Play only the selected section"
        stopButton.action = { [unowned self] in stop() }
        stopButton.tooltip = "Stop playing"
        loopToggle.isOn = loop
        loopToggle.onChange = { [unowned self] on in loop = on }
        loopToggle.tooltip = "Loop what plays"
        let closeButton = Button("Close", name: "musicBuilderClose") { [unowned self] in self.close() }
        closeButton.tooltip = "Stop editing this song"
        bar.addChildren([playButton, playSectionButton, stopButton, loopToggle] + exportToolbarButtons() + [closeButton])

        timeline.onSelect = { [unowned self] name in select(section: name) }
        timeline.onPlayFrom = { [unowned self] index in _ = play(from: index) }
        pianoRoll.onAdd = { [unowned self] midi, drum, start in addNote(midi: midi, drum: drum, start: start) }
        pianoRoll.onRemove = { [unowned self] index in removeNote(index) }
        let rollScroll = ScrollView(pianoRoll, name: "musicPianoRollScroll")
        rollScroll.style.grow = 1
        rollScroll.style.shrink = 1
        status.wraps = true
        let main = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "musicBuilderMain",
                          [timeline, rollScroll, exporter.view, status])
        main.style.grow = 1
        main.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "musicBuilderSidebarScroll")
        scroll.style.width = 360
        let body = HStack(spacing: 0, alignment: .stretch, name: "musicBuilderBody", [main, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
    }

    private func showEmpty() {
        title.text = "Music Builder"
        title.icon = EditorIcons.asset(.audio)
        [playButton, playSectionButton, stopButton].forEach { $0.isEnabled = false }
        timeline.build = nil
        pianoRoll.build = nil
        status.text = ""
        sidebar.removeAllChildren()
        let note = Label("Double-click a .music file in the Assets panel to edit it here, or make one with the Assets panel's "
                         + "New Music (right-click).", role: .caption)
        note.wraps = true
        let new = Button("New Music", role: .primary, name: "musicBuilderNew") { [unowned self] in
            if let id = session.run(MusicNewCommand.self, .init())?.asset { session.run(MusicOpenCommand.self, .init(asset: AssetReference(id))) }
        }
        new.command = MusicNewCommand.id.rawValue
        sidebar.addChildren([note, HStack(spacing: 6, [new, Spacer()])])
    }

    private func refreshCanvases() {
        timeline.build = build
        timeline.selected = selectedSection
        pianoRoll.build = build
        pianoRoll.sectionName = selectedSection
        pianoRoll.trackName = selectedTrack
    }

    private func refreshAll() {
        guard let build else { return showEmpty() }
        if selectedSection.flatMap(build.section(named:)) == nil { selectedSection = build.sections.first?.name }
        if selectedTrack.flatMap(build.track(named:)) == nil { selectedTrack = build.tracks.first?.name }
        [playButton, playSectionButton, stopButton].forEach { $0.isEnabled = true }
        refreshCanvases()
        layOutSidebar(build)
    }

    private func caption(_ text: String) -> Label {
        let label = Label(text, role: .secondary)
        return label
    }

    private func row(_ label: String, _ widget: Widget, tooltip: String? = nil) -> HStack {
        let l = Label(label)
        l.style.width = 92
        widget.style.grow = 1
        widget.style.shrink = 1
        if let tooltip { widget.tooltip = tooltip }
        return HStack(spacing: 6, [l, widget])
    }

    private func number(_ value: Double, integer: Bool = false, range: ClosedRange<Double>, step: Double, name: String,
                        _ set: @escaping (inout MusicBuild, Double) -> Void, label: String) -> NumberField {
        let field = NumberField(value: value, isInteger: integer, range: range, step: step, name: name)
        field.precision = integer ? 0 : (step >= 1 ? 0 : (step >= 0.05 ? 2 : 3))
        field.onEditEnded = { [unowned self] _, end in
            guard var build else { return }
            set(&build, end)
            apply(build, label: label)
        }
        return field
    }

    private func layOutSidebar(_ build: MusicBuild) {
        sidebar.removeAllChildren()
        // Song.
        sidebar.addChild(caption("Song"))
        let roots = (0..<12).map { MusicPitch.className($0, flats: [1, 3, 6, 8, 10].contains($0) && build.musicKey.prefersFlats) }
        let keyPicker = Dropdown(options: roots, selectedIndex: build.musicKey.root, name: "musicKey") { [unowned self] i in
            guard var b = self.build else { return }
            b.key = roots[i]
            apply(b, label: "Key")
        }
        sidebar.addChild(row("Key", keyPicker, tooltip: "The key's root note"))
        let scales = MusicScale.allCases
        let scalePicker = Dropdown(options: scales.map(\.rawValue), selectedIndex: scales.firstIndex(of: build.scale) ?? 0, name: "musicScale") { [unowned self] i in
            guard var b = self.build else { return }
            b.scale = scales[i]
            apply(b, label: "Scale")
        }
        sidebar.addChild(row("Scale", scalePicker, tooltip: "The scale or mode: Roman numerals and melodies follow it"))
        sidebar.addChild(row("Tempo", number(Double(build.tempo), range: 30...300, step: 1, name: "musicTempo", { $0.tempo = Float($1) }, label: "Tempo"),
                             tooltip: "Beats per minute"))
        sidebar.addChild(row("Beats per bar", number(Double(build.beatsPerBar), integer: true, range: 1...16, step: 1, name: "musicBeats",
                                                     { $0.timeSignature = [Int($1), $0.beatUnit] }, label: "Time Signature"),
                             tooltip: "The time signature's top number"))
        sidebar.addChild(row("Swing", number(Double(build.swing ?? 0), range: 0...1, step: 0.05, name: "musicSwing",
                                             { $0.swing = $1 == 0 ? nil : Float($1) }, label: "Swing"),
                             tooltip: "Delays off-beat eighth notes: 0 straight, 1 a full triplet shuffle"))
        // Generate.
        sidebar.addChild(Separator())
        sidebar.addChild(caption("Generate"))
        let moods = MusicMood.allCases, genres = MusicGenre.allCases
        let moodPicker = Dropdown(options: moods.map(\.rawValue), selectedIndex: moods.firstIndex(of: mood) ?? 0, name: "musicMood") { [unowned self] i in
            mood = moods[i]
        }
        let genrePicker = Dropdown(options: genres.map(\.rawValue), selectedIndex: genres.firstIndex(of: genre) ?? 0, name: "musicGenre") { [unowned self] i in
            genre = genres[i]
        }
        sidebar.addChild(row("Mood", moodPicker))
        sidebar.addChild(row("Genre", genrePicker))
        let useSamples = Checkbox("Built-in instruments", isOn: sampled, name: "musicGenerateSampled") { [unowned self] on in sampled = on }
        useSamples.tooltip = "Play the tracks that suit them with the built-in sampled instruments (piano, strings, harp, flute, drum kit…); their samples are copied into Assets/Instruments/"
        sidebar.addChild(useSamples)
        let generate = Button("Generate Song", role: .primary, name: "musicGenerate") { [unowned self] in generate() }
        generate.command = MusicGenerateCommand.id.rawValue
        generate.tooltip = "Replace the song with a new one in this mood and genre (seed \(build.seed &+ 1)); Ctrl+Z brings it back"
        sidebar.addChild(HStack(spacing: 6, [generate, Spacer()]))
        // Sections.
        sidebar.addChild(Separator())
        sidebar.addChild(caption("Sections"))
        for (i, section) in build.sections.enumerated() {
            let selected = section.name == selectedSection
            let name = Button(section.name, role: selected ? .primary : .normal, name: "musicSection.\(i)") { [unowned self] in
                select(section: section.name)
            }
            name.style.width = 92
            name.tooltip = "Show this section in the piano roll"
            let bars = NumberField(value: Double(section.bars), isInteger: true, range: 1...64, step: 1, name: "musicSectionBars.\(i)")
            bars.preferredWidth = 40
            bars.tooltip = "Bars"
            bars.onEditEnded = { [unowned self] _, end in
                runEdit(.init(sections: [MusicSectionEdit(name: section.name, bars: Int(end))]), label: "Section Bars")
            }
            let remove = Button("x", name: "musicSectionRemove.\(i)") { [unowned self] in
                runEdit(.init(sections: [MusicSectionEdit(name: section.name, remove: true)]), label: "Remove Section")
            }
            remove.tooltip = "Remove this section (and its places in the arrangement)"
            let progression = TextField(text: section.progression, placeholder: "I V vi IV", name: "musicProgression.\(i)")
            progression.style.grow = 1
            progression.tooltip = "Roman numerals: I ii iii IV V vi vii°, 7 maj7 9 sus4, inversions 6 64, bVII, V/V, a length after ':' (IV:2)"
            let commit: (String) -> Void = { [unowned self] text in
                guard text != section.progression else { return }
                runEdit(.init(sections: [MusicSectionEdit(name: section.name, progression: text)]), label: "Progression")
            }
            progression.onSubmit = commit
            progression.onEndEditing = commit
            sidebar.addChild(HStack(spacing: 4, [name, bars, remove]))
            sidebar.addChild(progression)
            if selected {
                let key = build.key(of: section)
                let suggestions = MusicGenerator.suggestChords(after: section.progression, in: key, count: 4)
                let chips = HStack(spacing: 4, name: "musicSuggestions")
                chips.wraps = true
                chips.addChild(Label("Next:", role: .caption))
                for suggestion in suggestions {
                    let chip = Button(suggestion.chord, name: "musicSuggest.\(suggestion.chord)") { [unowned self] in
                        runEdit(.init(sections: [MusicSectionEdit(name: section.name, progression: section.progression + " " + suggestion.chord)]),
                                label: "Add Chord")
                    }
                    chip.tooltip = "\(suggestion.notes): \(suggestion.reason)"
                    chip.command = MusicSuggestChordsCommand.id.rawValue
                    chips.addChild(chip)
                }
                sidebar.addChild(chips)
            }
        }
        let addSection = Button("Add Section", name: "musicAddSection") { [unowned self] in
            guard let b = self.build else { return }
            var n = b.sections.count + 1
            while b.section(named: "part\(n)") != nil { n += 1 }
            runEdit(.init(sections: [MusicSectionEdit(name: "part\(n)", bars: 4, progression: b.scale.isMinor ? "i VI III VII" : "I V vi IV")]),
                    label: "Add Section")
        }
        sidebar.addChild(HStack(spacing: 6, [addSection, Spacer()]))
        // Arrangement.
        sidebar.addChild(caption("Arrangement"))
        let arrangement = TextField(text: build.playOrder.map(\.name).joined(separator: ", "), placeholder: "intro, verse, chorus",
                                    name: "musicArrangement")
        arrangement.tooltip = "Section names in play order, separated by commas"
        let commitArrangement: (String) -> Void = { [unowned self] text in
            let names = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard let b = self.build, names != b.playOrder.map(\.name) else { return }
            runEdit(.init(arrangement: names), label: "Arrangement")
        }
        arrangement.onSubmit = commitArrangement
        arrangement.onEndEditing = commitArrangement
        sidebar.addChild(arrangement)
        // Tracks.
        sidebar.addChild(Separator())
        sidebar.addChild(caption("Tracks"))
        for (i, track) in build.tracks.enumerated() {
            let selected = track.name == selectedTrack
            let name = Button(track.name, role: selected ? .primary : .normal, name: "musicTrack.\(i)") { [unowned self] in
                select(track: track.name)
            }
            name.style.width = 92
            name.tooltip = "Show this track in the piano roll"
            let instruments = MusicInstruments.names
            let instrument = Dropdown(options: instruments, selectedIndex: instruments.firstIndex(of: track.instrument) ?? 0,
                                      name: "musicInstrument.\(i)") { [unowned self] index in
                runEdit(.init(tracks: [MusicTrackEdit(name: track.name, instrument: instruments[index])]), label: "Instrument")
            }
            instrument.style.grow = 1
            let mute = Checkbox("Mute", isOn: track.mute == true, name: "musicMute.\(i)") { [unowned self] on in
                runEdit(.init(tracks: [MusicTrackEdit(name: track.name, mute: on)]), label: on ? "Mute Track" : "Unmute Track")
            }
            sidebar.addChild(HStack(spacing: 4, [name, instrument, mute]))
            guard selected else { continue }
            sidebar.addChildren(sampleControls(for: track, in: build))
            let kinds = MusicPattern.kinds
            let kind = Dropdown(options: kinds, selectedIndex: kinds.firstIndex(of: track.pattern.kind) ?? 0, name: "musicPatternKind") { [unowned self] index in
                var pattern = track.pattern
                pattern.kind = kinds[index]
                pattern.style = MusicPattern.styles[kinds[index]]?.first
                runEdit(.init(tracks: [MusicTrackEdit(name: track.name, pattern: pattern)]), label: "Pattern")
            }
            sidebar.addChild(row("Pattern", kind, tooltip: "What the track plays from the chords in every section"))
            let styles = MusicPattern.styles[track.pattern.kind] ?? []
            if !styles.isEmpty {
                let style = Dropdown(options: styles, selectedIndex: styles.firstIndex(of: track.pattern.style ?? "") ?? 0,
                                     name: "musicPatternStyle") { [unowned self] index in
                    var pattern = track.pattern
                    pattern.style = styles[index]
                    runEdit(.init(tracks: [MusicTrackEdit(name: track.name, pattern: pattern)]), label: "Pattern Style")
                }
                sidebar.addChild(row("Style", style))
            }
            if ["bass", "chords", "arpeggio"].contains(track.pattern.kind) {
                sidebar.addChild(row("Rate (beats)", number(Double(track.pattern.rate ?? 0), range: 0...8, step: 0.125, name: "musicPatternRate", { b, v in
                    guard let t = b.tracks.firstIndex(where: { $0.name == track.name }) else { return }
                    b.tracks[t].pattern.rate = v <= 0 ? nil : Float(v)
                }, label: "Pattern Rate"), tooltip: "Beats between notes (0: the style's default)"))
            }
            sidebar.addChild(row("Volume", number(Double(track.volume ?? 0.8), range: 0...1, step: 0.05, name: "musicVolume", { b, v in
                guard let t = b.tracks.firstIndex(where: { $0.name == track.name }) else { return }
                b.tracks[t].volume = Float(v)
            }, label: "Track Volume")))
            sidebar.addChild(row("Pan", number(Double(track.pan ?? 0), range: -1...1, step: 0.05, name: "musicPan", { b, v in
                guard let t = b.tracks.firstIndex(where: { $0.name == track.name }) else { return }
                b.tracks[t].pan = v == 0 ? nil : Float(v)
            }, label: "Track Pan")))
            let snap = Checkbox("Snap notes to the scale", isOn: track.snapToScale == true, name: "musicSnap") { [unowned self] on in
                runEdit(.init(tracks: [MusicTrackEdit(name: track.name, snapToScale: on)]), label: "Snap to Scale")
            }
            sidebar.addChild(snap)
            let seed = (track.pattern.seed ?? build.seed) &+ 1
            let randomize = Button("Randomize", name: "musicRandomize") { [unowned self] in
                runEdit(.init(randomize: MusicTrackAction(track: track.name, seed: Int.random(in: 1...999_999))), label: "Randomize Track")
            }
            randomize.command = MusicEditCommand.id.rawValue
            randomize.tooltip = "A new instrument and style for this track's role"
            let mutate = Button("Mutate", name: "musicMutate") { [unowned self] in
                runEdit(.init(mutate: MusicTrackAction(track: track.name, amount: 0.2, notes: true, seed: Int.random(in: 1...999_999))),
                        label: "Mutate Track")
            }
            mutate.command = MusicEditCommand.id.rawValue
            mutate.tooltip = "Nudge the sound, the pattern and some melody notes a little"
            sidebar.addChild(HStack(spacing: 6, [randomize, mutate, Spacer()]))
            if !track.isDrums, let section = selectedSection {
                let fill = Button("Fill Melody", name: "musicFillMelody") { [unowned self] in
                    runEdit(.init(fillMelody: MusicTrackAction(track: track.name, section: section, seed: seed &+ Int.random(in: 1...999_999))),
                            label: "Fill Melody")
                }
                fill.command = MusicEditCommand.id.rawValue
                fill.tooltip = "Write a melody for \(section) that fits its chords (replaces this track's notes there)"
                let clear = Button("Clear Notes", name: "musicClearNotes") { [unowned self] in
                    runEdit(.init(parts: [MusicPartEdit(section: section, track: track.name, replace: false, clear: true)]), label: "Clear Notes")
                }
                clear.tooltip = "Remove this track's notes in \(section) (its pattern plays again)"
                sidebar.addChild(HStack(spacing: 6, [fill, clear, Spacer()]))
            }
        }
        let note = Label("Click the piano roll to add a note, click a bright note to remove it. Dim notes come from the pattern. "
                         + "Every change is saved to the file; play the song in the game with AssetDatabase.play (it loops on the music bus).",
                         role: .caption, name: "musicBuildNote")
        note.wraps = true
        sidebar.addChild(note)
    }
}
