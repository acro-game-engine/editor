import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersAudio
@testable import Engine
@testable import EngineCore
@testable import EngineAudio
@testable import EngineAssets

// A listening check of the built-in instruments, by measurement: every sample (round robins and
// drum layers too) decodes, peaks at -1 dBFS or lower and isn't silent, and its loop (if any)
// joins without a jump; each pitched instrument plays the notes asked for across its range (in
// cents) at a level close to the others; drum kits have every drum, and the rock kit has round
// robins. Set MUSIC_DEMO_WAV to a path to also render a generated song with them there
// (MUSIC_DEMO_GENRE / MOOD / SEED pick it), and MUSIC_TOUR_WAV to render a short phrase on every
// built-in instrument in catalog order (about 2 s each, 0.5 s apart).

/// Reads the built-in instruments' files (paths relative to their folder) for a renderer.
private struct BuiltInListenSource: MusicSampleSource {
    let folder: URL
    func data(forPath path: String) -> Data? { try? Data(contentsOf: folder.appendingPathComponent(path)) }
}

/// The frequency of `x` (mono) near `expected` Hz, scanned in 2-cent steps within a major
/// third either side (Hann-windowed DFT). `harmonics` > 1 sums the magnitudes at the first few
/// multiples, for low notes whose fundamental is weak; struck bars (whose partials aren't
/// harmonic) use their fundamental alone.
private func builtInListenPitch(_ x: [Float], rate: Double, seconds: Double, expected: Double, harmonics: Int) -> Double {
    let n = min(x.count, Int(rate * seconds))
    guard n > 1024 else { return 0 }
    var windowed = [Double](repeating: 0, count: n)
    for i in 0..<n { windowed[i] = Double(x[i]) * (0.5 - 0.5 * cos(2 * Double.pi * Double(i) / Double(n - 1))) }
    func magnitude(_ hz: Double) -> Double {
        // Goertzel.
        let coeff = 2 * cos(2 * Double.pi * hz / rate)
        var s1 = 0.0, s2 = 0.0
        for v in windowed {
            let s0 = v + coeff * s1 - s2
            s2 = s1
            s1 = s0
        }
        return max(s1 * s1 + s2 * s2 - coeff * s1 * s2, 0).squareRoot()
    }
    func score(_ cents: Double) -> Double {
        let hz = expected * pow(2, cents / 1200)
        var sum = 0.0
        for h in 1...harmonics where hz * Double(h) < rate * 0.45 { sum += magnitude(hz * Double(h)) }
        return sum
    }
    // Coarse (half the window's resolution, at most 10 cents), then fine (1 cent) around the best.
    let resolution = 1200 * log2(1 + 2 / (Double(n) / rate * expected))
    let coarseStep = min(max((resolution / 2).rounded(.down), 1), 10)
    var best = -1.0, bestCents = 0.0
    for step in stride(from: -400.0, through: 400, by: coarseStep) {
        let s = score(step)
        if s > best { best = s; bestCents = step }
    }
    let coarse = bestCents
    for step in stride(from: coarse - coarseStep + 1, through: coarse + coarseStep - 1, by: 1) {
        let s = score(step)
        if s > best { best = s; bestCents = step }
    }
    let bestHz = expected * pow(2, bestCents / 1200)
    return bestHz
}

@MainActor
@Suite struct MusicBuiltInListenTests {
    @Test func samplesDecodeCleanlyAndLoopWithoutJumps() throws {
        var lines: [String] = []
        for inst in MusicBuiltInInstruments.all {
            let folder = try #require(MusicBuiltInInstruments.directory?.appendingPathComponent(inst.id))
            var worstLoop = 0.0, peakMax: Float = 0
            #expect(MusicBuiltInInstruments.categories.contains(inst.category), "\(inst.name): category \(inst.category)")
            #expect(inst.samples.program != nil, "\(inst.name) has a General MIDI program")
            let drumZones = (inst.samples.drums ?? [:]).values.sorted { $0.sample < $1.sample }.flatMap { [$0] + ($0.layers ?? []) }
            let zones = ((inst.samples.zones ?? []) + drumZones).flatMap { [$0] + $0.takes }
            var seen = Set<String>()
            for zone in zones where seen.insert(zone.sample).inserted {
                let sound = try MusicSampleData(decoding: Data(contentsOf: folder.appendingPathComponent(zone.sample)))
                #expect(sound.sampleRate == 44100, "\(zone.sample)")
                let peak = max(sound.left.map(abs).max() ?? 0, sound.right.map(abs).max() ?? 0)
                peakMax = max(peakMax, peak)
                #expect(peak <= 0.892, "\(zone.sample) peaks above -1 dBFS (\(peak))")
                #expect(peak > 0.05, "\(zone.sample) is nearly silent (peak \(peak))")
                guard zone.loops, let start = zone.loopStart, let end = zone.loopEnd else { continue }
                #expect(end <= sound.frameCount && start > 0 && end - start > 4410, "\(zone.sample) loop \(start)..<\(end) of \(sound.frameCount)")
                // The jump from the loop's last frame to its first, against the usual step near the loop end.
                for channel in sound.isStereo ? [sound.left, sound.right] : [sound.left] {
                    let jump = Double(abs(channel[start] - channel[end - 1]))
                    var steps: [Double] = []
                    for i in (end - 2048)..<(end - 1) { steps.append(Double(abs(channel[i + 1] - channel[i]))) }
                    steps.sort()
                    let typical = steps[Int(Double(steps.count) * 0.95)]
                    let ratio = jump / max(typical, 1e-6)
                    worstLoop = max(worstLoop, ratio)
                    #expect(ratio < 2.5, "\(zone.sample): the loop jumps \(jump) where steps are usually under \(typical)")
                }
            }
            lines.append("\(inst.name): \(seen.count) files, peak \(String(Int((20 * log10(Double(peakMax))).rounded()))) dBFS"
                         + (worstLoop > 0 ? ", worst loop jump \((worstLoop * 100).rounded() / 100)x a normal step" : ""))
        }
        print("Built-in instruments:\n" + lines.joined(separator: "\n"))
    }

    @Test func pitchedInstrumentsPlayTheNotesAsked() throws {
        var report: [String] = []
        var levels: [(String, Double)] = []
        for inst in MusicBuiltInInstruments.all where !inst.isDrums {
            let folder = try #require(MusicBuiltInInstruments.directory?.appendingPathComponent(inst.id))
            let roots = (inst.samples.zones ?? []).map(\.rootMIDI)
            let low = roots.min()!, high = roots.max()!
            // Low, middle and high, between sampled roots so the repitching is measured too.
            let notes = [low + 1, (low + high) / 2 + 1, high - 1]
            var cents: [String] = []
            for midi in notes {
                let track = MusicTrack(name: "BuiltInListen", instrument: inst.instrument, pattern: MusicPattern(kind: "none"), reverb: 0, delay: 0,
                                       samples: inst.samples)
                let section = MusicSection(name: "a", bars: 1, progression: "I",
                                           tracks: ["BuiltInListen": MusicSectionTrack(notes: [MusicNote(pitch: MusicPitch.name(midi), start: 0, length: 1.5,
                                                                                                         velocity: 0.8)], replace: true)])
                let build = MusicBuild(tempo: 120, sections: [section], tracks: [track], master: MusicMaster(reverbMix: 0, delayMix: 0), sampleRate: 44100)
                let renderer = MusicRenderer(build: build, samples: BuiltInListenSource(folder: folder))
                #expect(renderer.sampleWarnings.isEmpty, "\(renderer.sampleWarnings)")
                var out = [Float](repeating: 0, count: 2 * 44100)
                _ = out.withUnsafeMutableBufferPointer { renderer.render(into: $0.baseAddress!, frames: 44100) }
                let mono = (0..<44100).map { (out[2 * $0] + out[2 * $0 + 1]) * 0.5 }
                let peak = mono.map(abs).max() ?? 0
                #expect(peak > 0.02 && peak < 1, "\(inst.name) \(MusicPitch.name(midi)) peak \(peak)")
                if midi == notes[1] {
                    // Loudness of the middle note over its first second (RMS, dBFS).
                    let rms = (mono[0..<44100].reduce(0) { $0 + Double($1 * $1) } / 44100).squareRoot()
                    levels.append((inst.name, 20 * log10(max(rms, 1e-9))))
                }
                // Measure after the attack (percussive sounds early, while they ring).
                let from = inst.kind == "mallets" || inst.kind == "plucked" || inst.kind == "percussion" || inst.kind == "bass" ? 2205 : 13230
                let expected = Double(MusicPitch.frequency(Float(midi)))
                let seconds = expected < 80 ? 0.6 : (from > 2205 ? 0.5 : 0.3)
                let hz = builtInListenPitch(Array(mono[from...]), rate: 44100, seconds: seconds, expected: expected,
                                            harmonics: inst.kind == "mallets" || inst.kind == "percussion" ? 1 : 8)
                let off = 1200 * log2(hz / expected)
                cents.append("\(MusicPitch.name(midi)) \(off >= 0 ? "+" : "")\(Int(off.rounded()))c")
                // Timpani pitch is a matter of taste (its partials aren't harmonic); the rest must be in tune.
                if inst.kind != "percussion" {
                    #expect(abs(off) < (inst.id == "SoloViolin" ? 40 : 25), "\(inst.name) \(MusicPitch.name(midi)) plays \(hz) Hz, \(off) cents from \(expected)")
                }
            }
            report.append("\(inst.name): " + cents.joined(separator: ", "))
        }
        print("Pitch (cents from the note asked):\n" + report.joined(separator: "\n"))
        // Levels matched: every instrument within 12 dB of the middle of the pack.
        let sorted = levels.map(\.1).sorted()
        let median = sorted[sorted.count / 2]
        for (name, db) in levels {
            #expect(abs(db - median) < 12, "\(name) plays at \(db) dBFS, the pack's middle is \(median)")
        }
        print("Levels (middle note, RMS of its first second):\n" + levels.map { "\($0.0): \(Int($0.1.rounded())) dBFS" }.joined(separator: "\n"))
    }

    @Test func drumKitsHaveEveryDrumAndTheRockKitHasRoundRobins() throws {
        let kits = MusicBuiltInInstruments.all.filter(\.isDrums)
        #expect(kits.count >= 4)
        for kit in kits {
            #expect(Set(kit.samples.drums?.keys.map { $0 } ?? []) == Set(MusicDrum.allCases.map(\.rawValue)), "\(kit.name) has every drum")
        }
        let rock = try #require(MusicBuiltInInstruments.named("Rock Kit"))
        for drum in ["kick", "snare", "closedHat", "openHat", "pedalHat", "lowTom", "midTom", "highTom", "crash", "ride", "rim"] {
            let zone = try #require(rock.samples.drums?[drum])
            #expect(zone.takes.count >= 1, "\(drum) has round robins")
        }
        for drum in ["kick", "snare", "closedHat"] {
            let layers = rock.samples.drums?[drum]?.layers ?? []
            #expect(layers.count == 1 && layers[0].takes.count >= 2, "\(drum) has a soft layer with its own round robins")
        }
    }

    @Test func renderATourWhenAsked() throws {
        guard let path = ProcessInfo.processInfo.environment["MUSIC_TOUR_WAV"], !path.isEmpty else { return }
        let rate = 44100
        var wav: [Float] = []
        var order: [String] = []
        for inst in MusicBuiltInInstruments.all {
            let folder = try #require(MusicBuiltInInstruments.directory?.appendingPathComponent(inst.id))
            // About 2 s at 120 BPM: a bar of the rock groove for kits; else four rising notes and a chord in the middle of the range.
            var notes: [MusicNote] = []
            if inst.isDrums {
                for (i, d) in ["kick", "closedHat", "snare", "closedHat", "kick", "kick", "snare", "openHat"].enumerated() {
                    notes.append(MusicNote(pitch: d, start: Float(i) * 0.5, length: 0.5, velocity: 0.85))
                }
                notes.append(MusicNote(pitch: "crash", start: 0, length: 1, velocity: 0.7))
            } else {
                let roots = (inst.samples.zones ?? []).map(\.rootMIDI)
                let low = roots.min()!, high = roots.max()!
                let base = max(low, min(high - 7, 12 * ((low + high) / 24)))
                for (i, step) in [0, 4, 7, 12].enumerated() {
                    notes.append(MusicNote(pitch: MusicPitch.name(base + step), start: Float(i) * 0.5, length: 0.5, velocity: 0.8))
                }
                for step in [0, 4, 7] { notes.append(MusicNote(pitch: MusicPitch.name(base + step), start: 2, length: 1.6, velocity: 0.75)) }
            }
            let track = MusicTrack(name: "Tour", instrument: inst.instrument, pattern: MusicPattern(kind: "none"), reverb: 0.15, samples: inst.samples)
            let section = MusicSection(name: "a", bars: 1, progression: "I", tracks: ["Tour": MusicSectionTrack(notes: notes, replace: true)])
            let build = MusicBuild(tempo: 120, sections: [section], tracks: [track], master: MusicMaster(reverbMix: 0.2, delayMix: 0), sampleRate: rate)
            let renderer = MusicRenderer(build: build, samples: BuiltInListenSource(folder: folder))
            #expect(renderer.sampleWarnings.isEmpty, "\(inst.name): \(renderer.sampleWarnings)")
            var out = [Float](repeating: 0, count: 2 * 2 * rate)
            _ = out.withUnsafeMutableBufferPointer { renderer.render(into: $0.baseAddress!, frames: 2 * rate) }
            // A short fade so a ringing tail doesn't click into the gap.
            let fade = rate / 20
            for i in 0..<fade { let g = Float(i) / Float(fade); out[2 * (2 * rate - 1 - i)] *= g; out[2 * (2 * rate - 1 - i) + 1] *= g }
            wav += out + [Float](repeating: 0, count: rate)
            order.append(inst.name)
        }
        try WAVWriter.encode(wav, channelCount: 2, sampleRate: rate).write(to: URL(fileURLWithPath: path))
        print("Tour (2 s each, 0.5 s apart): " + order.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: ", "))
    }

    @Test func renderADemoSongWhenAsked() throws {
        guard let path = ProcessInfo.processInfo.environment["MUSIC_DEMO_WAV"], !path.isEmpty else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MusicBuiltInListenTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        func call(_ id: CommandID, _ args: [String: Any]) throws -> [String: Any] {
            let data = try session.commands.run(id, json: JSONSerialization.data(withJSONObject: args))
            return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        }
        _ = try call("project.new", ["path": folder.appendingPathComponent("Game").path])
        let seed = Int(ProcessInfo.processInfo.environment["MUSIC_DEMO_SEED"] ?? "") ?? 7
        let made = try call("music.new", ["name": "Demo", "genre": ProcessInfo.processInfo.environment["MUSIC_DEMO_GENRE"] ?? "orchestral",
                                          "mood": ProcessInfo.processInfo.environment["MUSIC_DEMO_MOOD"] ?? "epic", "seed": seed,
                                          "sampled": ProcessInfo.processInfo.environment["MUSIC_DEMO_SAMPLED"] != "0"])
        let build = try #require(made["build"] as? [String: Any])
        print("Demo tracks: \((build["tracks"] as? [[String: Any]] ?? []).map { "\($0["name"] ?? ""): \(($0["samples"] as? [String: Any])?["preset"] ?? $0["instrument"] ?? "")" })")
        let exported = try call("music.exportWav", ["path": "Demo.music", "file": path])
        print("Demo WAV: \(exported)")
        #expect(FileManager.default.fileExists(atPath: path))
    }
}
