import EditorCore
import Engine
import Foundation

// The Music Builder's sample controls, under the selected track in the sidebar: Sound (Synth
// preset or Samples); Built-in (a built-in CC0 instrument, MusicBuiltInInstruments.swift); for
// samples, one row per zone (the audio file, its root note, loop on or off, remove), Add Sample,
// and an import row (pick an .sf2 and a preset, or an .sfz, in the project; Import); on a drum
// track, a sample per drum (or the synth drum). Every change is one undo step.

@MainActor
private enum SampleUIState {
    /// The `.sf2` picked in each workspace's SoundFont row.
    static var soundFont: [ObjectIdentifier: AssetID] = [:]
    /// Preset lists by SoundFont asset and its revision (reading a big file every layout is slow).
    static var presets: [AssetID: (revision: Int, presets: [SoundFont.Preset])] = [:]
}

extension MusicBuilderWorkspace {
    /// The controls for `track`'s sound source.
    func sampleControls(for track: MusicTrack, in build: MusicBuild) -> [Widget] {
        var rows: [Widget] = []
        let usesSamples = track.samples != nil
        let modes = ["Synth preset", "Samples"]
        let mode = Dropdown(options: modes, selectedIndex: usesSamples ? 1 : 0, name: "musicSoundSource") { [unowned self] index in
            guard (index == 1) != usesSamples else { return }
            setSamples(index == 1 ? MusicSampler(zones: track.isDrums ? nil : [], drums: track.isDrums ? [:] : nil) : nil,
                       track: track.name, label: index == 1 ? "Use Samples" : "Use Synth Preset")
        }
        rows.append(labeled("Sound", mode, tooltip: "Play the synth preset, or recorded samples (the preset still plays when a sample is missing)"))
        rows.append(builtInControl(for: track))
        guard let sampler = track.samples else { return rows }
        let audio = audioAssetPaths()
        if track.isDrums {
            for drum in MusicDrum.allCases {
                let current = sampler.drums?[drum.rawValue]?.sample
                var options = ["(synth)"] + audio
                if let current, !audio.contains(current) { options.append(current) }
                let picker = Dropdown(options: options, selectedIndex: current.flatMap { options.firstIndex(of: $0) } ?? 0,
                                      name: "musicDrumSample.\(drum.rawValue)") { [unowned self] index in
                    var s = sampler
                    var drums = s.drums ?? [:]
                    if index == 0 { drums[drum.rawValue] = nil } else {
                        var zone = drums[drum.rawValue] ?? MusicSampleZone(sample: options[index])
                        zone.sample = options[index]
                        drums[drum.rawValue] = zone
                    }
                    s.drums = drums
                    setSamples(s, track: track.name, label: "Drum Sample")
                }
                rows.append(labeled(drum.rawValue, picker, tooltip: "The sample this drum plays ((synth): the synthesized drum)"))
            }
            if audio.isEmpty { rows.append(note("Add WAV, Ogg or MP3 files (or .sfx sounds) to the project to pick them here.")) }
            return rows
        }
        let zones = sampler.zones ?? []
        for (i, zone) in zones.enumerated() {
            var options = audio
            if !options.contains(zone.sample) { options.append(zone.sample) }
            let picker = Dropdown(options: options, selectedIndex: options.firstIndex(of: zone.sample) ?? 0, name: "musicZoneSample.\(i)") { [unowned self] index in
                editZone(i, of: track, label: "Sample File") { $0.sample = options[index] }
            }
            picker.style.grow = 1
            picker.style.shrink = 1
            picker.tooltip = "The recording (WAV, Ogg, MP3 or .sfx)"
            let root = TextField(text: zone.root ?? "C4", placeholder: "C4", name: "musicZoneRoot.\(i)")
            root.preferredWidth = 44
            root.tooltip = "The note the recording plays at its own speed; other notes are pitched from it"
            let commitRoot: (String) -> Void = { [unowned self] text in
                let text = text.trimmingCharacters(in: .whitespaces)
                guard text != (zone.root ?? "C4"), MusicPitch.midi(text) != nil else { return }
                editZone(i, of: track, label: "Sample Root") { $0.root = text }
            }
            root.onSubmit = commitRoot
            root.onEndEditing = commitRoot
            let loop = Checkbox("Loop", isOn: zone.loops, name: "musicZoneLoop.\(i)") { [unowned self] on in
                editZone(i, of: track, label: on ? "Loop Sample" : "One-Shot Sample") { $0.loop = on }
            }
            loop.tooltip = "Loop the sample while the note is held (off: it plays once)"
            let remove = Button("x", name: "musicZoneRemove.\(i)") { [unowned self] in
                var s = sampler
                s.zones?.remove(at: i)
                setSamples(s, track: track.name, label: "Remove Sample")
            }
            remove.tooltip = "Remove this sample"
            rows.append(HStack(spacing: 4, [picker, root, loop, remove]))
            if zone.low != nil || zone.high != nil || zone.velocityLow != nil || zone.velocityHigh != nil {
                rows.append(note("  keys \(zone.low ?? "C-1")–\(zone.high ?? "G9")"
                                 + (zone.velocityLow != nil || zone.velocityHigh != nil ? ", velocity \(zone.velocityLow ?? 0)–\(zone.velocityHigh ?? 127)" : "")))
            }
        }
        let add = Button("Add Sample", name: "musicAddSample") { [unowned self] in
            guard let first = audio.first else { return }
            var s = sampler
            s.zones = (s.zones ?? []) + [MusicSampleZone(sample: first, root: "C4")]
            setSamples(s, track: track.name, label: "Add Sample")
        }
        add.isEnabled = !audio.isEmpty
        add.tooltip = audio.isEmpty ? "Add WAV, Ogg or MP3 files (or .sfx sounds) to the project first" : "Add a sample zone (pick its file and root note)"
        rows.append(HStack(spacing: 6, [add, Spacer()]))
        if let soundFont = sampler.soundFont {
            rows.append(note("From \(soundFont)" + (sampler.preset.map { " › \($0)" } ?? "")))
        }
        rows += soundFontControls(for: track)
        return rows
    }

    // MARK: Built-in instruments

    /// The Built-in row: the built-in instruments that fit this track (drum kits on drum tracks),
    /// grouped under their categories (headings that can't be picked).
    private func builtInControl(for track: MusicTrack) -> Widget {
        let list = MusicBuiltInInstruments.all.filter { $0.isDrums == track.isDrums }
        var options = ["(choose)"]
        var rows: [MusicBuiltInInstrument?] = [nil]
        var headings = Set<Int>()
        for category in MusicBuiltInInstruments.categories {
            let members = list.filter { $0.category == category }
            guard !members.isEmpty else { continue }
            headings.insert(options.count)
            options.append(category)
            rows.append(nil)
            for inst in members {
                options.append("   " + inst.title)
                rows.append(inst)
            }
        }
        let current = track.samples?.preset.flatMap { preset in rows.firstIndex { $0?.title == preset } }
        let picker = Dropdown(options: options, selectedIndex: current ?? 0, name: "musicBuiltInInstrument") { [unowned self] index in
            guard rows.indices.contains(index), let instrument = rows[index], let song = asset else { return }
            do {
                let (files, _) = try session.useBuiltInInstrument(instrument, into: song, track: track.name)
                session.log.info("\(track.name) plays \(instrument.title)" + (files.isEmpty ? "" : ": \(files.count) samples copied to Assets/\(instrument.assetFolder)"))
            } catch {
                session.log.error("Use \(instrument.name): \(error)")
            }
        }
        picker.command = MusicUseInstrumentCommand.id.rawValue
        picker.disabledIndices = headings
        picker.separatorsBefore = headings.filter { $0 > 1 }
        picker.isEnabled = !list.isEmpty
        return labeled("Built-in", picker, tooltip: list.isEmpty ? "The built-in instruments aren't installed with this editor"
                       : "Free (CC0 / public domain) sampled instruments, by category: picking one copies its samples into Assets/Instruments/ and plays them on this track (Ctrl+Z restores the track)")
    }

    // MARK: SoundFont and SFZ

    private func soundFontControls(for track: MusicTrack) -> [Widget] {
        guard let assets = session.assets else { return [] }
        let fonts = assets.allRecords.filter { $0.importer == SoundFontImporter().name || $0.importer == SFZImporter().name }
        guard !fonts.isEmpty else { return [note("Put a SoundFont (.sf2) or an SFZ instrument (.sfz with its samples) in the project to import it.")] }
        let key = ObjectIdentifier(self)
        let chosen = SampleUIState.soundFont[key].flatMap { id in fonts.first { $0.id == id } } ?? fonts[0]
        let fontPicker = Dropdown(options: fonts.map(\.path), selectedIndex: fonts.firstIndex { $0.id == chosen.id } ?? 0,
                                  name: "musicSoundFont") { [unowned self] index in
            SampleUIState.soundFont[ObjectIdentifier(self)] = fonts[index].id
            select(track: track.name)   // lays the sidebar out again with this file's presets
        }
        if chosen.importer == SFZImporter().name {
            let importButton = Button("Import", name: "musicImportSfz") { [unowned self] in
                guard let song = asset else { return }
                do {
                    let (made, _) = try session.importSFZ(at: assets.project.url(forAssetPath: chosen.path), into: song, track: track.name)
                    session.log.info("Imported \(chosen.path): \(made.files.count) samples"
                                     + (made.unsupported.isEmpty ? "" : "; not played: \(made.unsupported.joined(separator: ", "))"))
                    for warning in made.warnings.prefix(6) { session.log.warning("Import SFZ: \(warning)") }
                } catch {
                    session.log.error("Import SFZ: \(error)")
                }
            }
            importButton.command = MusicImportSfzCommand.id.rawValue
            importButton.tooltip = "Copy the instrument's samples next to the song and play them on this track"
                + (track.isDrums ? " (regions are matched to drums by General MIDI note)" : "") + " (Ctrl+Z restores the track)"
            return [labeled("SoundFont", fontPicker, tooltip: "A SoundFont 2 (.sf2) or SFZ (.sfz) file in the project"),
                    HStack(spacing: 4, [note("The whole SFZ instrument"), Spacer(), importButton])]
        }
        let presets = presetList(of: chosen.id)
        let labels = presets.map { "\($0.bank):\($0.program) \($0.name)" }
        let presetPicker = Dropdown(options: labels.isEmpty ? ["(no presets)"] : labels, name: "musicSoundFontPreset")
        let importButton = Button("Import", name: "musicImportSoundFont") { [unowned self] in
            guard let song = asset, presets.indices.contains(presetPicker.selectedIndex) else { return }
            let preset = presets[presetPicker.selectedIndex]
            do {
                let (made, _) = try session.importSoundFontPreset(chosen.id, bank: preset.bank, program: preset.program, into: song, track: track.name)
                session.log.info("Imported \(made.preset.name): \(made.files.count) samples"
                                 + (made.unsupported.isEmpty ? "" : "; not played: \(made.unsupported.joined(separator: ", "))"))
            } catch {
                session.log.error("Import SoundFont: \(error)")
            }
        }
        importButton.command = MusicImportSoundFontCommand.id.rawValue
        importButton.isEnabled = !presets.isEmpty
        importButton.tooltip = "Write the preset's samples as WAV files and play them on this track (Ctrl+Z restores the track)"
        presetPicker.style.grow = 1
        presetPicker.style.shrink = 1
        return [labeled("SoundFont", fontPicker, tooltip: "A SoundFont 2 file in the project"),
                HStack(spacing: 4, [presetPicker, importButton])]
    }

    private func presetList(of id: AssetID) -> [SoundFont.Preset] {
        let revision = session.assets?.revision(of: id) ?? -1
        if let cached = SampleUIState.presets[id], cached.revision == revision { return cached.presets }
        let presets = session.assets?.soundFont(of: id)?.presetList ?? []
        SampleUIState.presets[id] = (revision, presets)
        return presets
    }

    // MARK: Helpers

    private func audioAssetPaths() -> [String] {
        (session.assets?.allRecords ?? []).filter { $0.importer == AudioImporter().name || $0.importer == SoundBuildImporter().name }.map(\.path)
    }

    private func setSamples(_ samples: MusicSampler?, track: String, label: String) {
        guard var b = build, let t = b.tracks.firstIndex(where: { $0.name == track }) else { return }
        b.tracks[t].samples = samples
        apply(b, label: label)
    }

    private func editZone(_ index: Int, of track: MusicTrack, label: String, _ change: (inout MusicSampleZone) -> Void) {
        guard var sampler = build?.track(named: track.name)?.samples, var zones = sampler.zones, zones.indices.contains(index) else { return }
        change(&zones[index])
        sampler.zones = zones
        setSamples(sampler, track: track.name, label: label)
    }

    private func labeled(_ text: String, _ widget: Widget, tooltip: String) -> HStack {
        let l = Label(text)
        l.style.width = 92
        widget.style.grow = 1
        widget.style.shrink = 1
        widget.tooltip = tooltip
        return HStack(spacing: 6, [l, widget])
    }

    private func note(_ text: String) -> Label {
        let label = Label(text, role: .caption)
        label.wraps = true
        return label
    }
}
