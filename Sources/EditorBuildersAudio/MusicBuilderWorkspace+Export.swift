import EditorCore
import Engine
import Foundation

// The Music Builder's exports: Export MIDI… writes the song as a .mid at once (music.exportMidi);
// Export WAV… opens a row of options (whole song or one section, loops, tail, 16-bit or float,
// sample rate) and renders on a background thread with progress and Cancel, then writes the
// file. Paths come from the save dialog where there is one (macOS, a person at the editor),
// else the file goes next to the song.

/// A WAV render running on a background thread; the main thread polls it.
final class MusicWAVExportJob: @unchecked Sendable {
    enum Outcome {
        case written(bytes: Int, seconds: Double)
        case cancelled
        case failed(String)
    }

    let url: URL
    private let lock = NSLock()
    private var progressValue = 0.0
    private var cancelRequested = false
    private var outcomeValue: Outcome?
    private let done = DispatchSemaphore(value: 0)

    init(url: URL) { self.url = url }

    var progress: Double { lock.withLock { progressValue } }
    var outcome: Outcome? { lock.withLock { outcomeValue } }
    var isCancelled: Bool { lock.withLock { cancelRequested } }
    func cancel() { lock.withLock { cancelRequested = true } }

    func start(_ build: MusicBuild, options: MusicWAVExportOptions) {
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let outcome: Outcome
            do {
                let song = try MusicWAVExport.song(build, options)
                if let data = try MusicWAVExport.wavData(build, options, progress: { [self] p in
                    lock.withLock { progressValue = p; return !cancelRequested }
                }) {
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try data.write(to: url, options: .atomic)
                    outcome = .written(bytes: data.count, seconds: Double(MusicWAVExport.frameCount(build, options)) / Double(song.clampedSampleRate))
                } else {
                    outcome = .cancelled
                }
            } catch {
                outcome = .failed("\(error)")
            }
            lock.withLock { outcomeValue = outcome }
            done.signal()
        }
    }

    /// Blocks until the render ends (tests). False on timeout.
    @discardableResult
    func wait(timeout seconds: Double) -> Bool {
        guard done.wait(timeout: .now() + seconds) == .success else { return false }
        done.signal()
        return true
    }
}

/// The export buttons and the WAV options row of a `MusicBuilderWorkspace`.
@MainActor
public final class MusicExportPanel {
    /// The WAV options row (hidden until Export WAV… is pressed).
    public let view = HStack(spacing: 6, name: "musicExportBar")
    public let exportMIDIButton = Button("Export MIDI…", name: "musicExportMidi")
    public let exportWAVButton = Button("Export WAV…", name: "musicExportWav")
    /// What Export renders.
    public var options = MusicWAVExportOptions(loops: 1, tail: 2, format: .pcm16)
    /// The last export's outcome, for the status line.
    public private(set) var message = ""
    weak var workspace: MusicBuilderWorkspace?
    private(set) var job: MusicWAVExportJob?

    private let sectionPicker = Dropdown(options: ["Whole song"], name: "musicExportWhat")
    private let loopsField = NumberField(value: 1, isInteger: true, range: 1...64, step: 1, name: "musicExportLoops")
    private let tailField = NumberField(value: 2, range: 0...30, step: 0.5, name: "musicExportTail")
    private let formatPicker = Dropdown(options: ["16-bit", "32-bit float"], name: "musicExportFormat")
    private static let rates = [0, 22050, 32000, 44100, 48000, 96000]
    private let ratePicker = Dropdown(options: rates.map { $0 == 0 ? "Song's rate" : "\($0) Hz" }, name: "musicExportRate")
    private let startButton = Button("Export", role: .primary, name: "musicExportStart")
    private let cancelButton = Button("Cancel", name: "musicExportCancel")
    private let progressLabel = Label("", role: .caption, name: "musicExportProgress")
    private var shownSections: [String] = []

    init() {
        view.wraps = true
        view.isHidden = true
        exportMIDIButton.command = MusicExportMIDICommand.id.rawValue
        exportMIDIButton.tooltip = "Write the song as a .mid file for a DAW (every note, tempo, key, section markers)"
        exportWAVButton.command = MusicExportWAVCommand.id.rawValue
        exportWAVButton.tooltip = "Render the song (or a section) to a .wav file"
        exportMIDIButton.action = { [unowned self] in exportMIDI() }
        exportWAVButton.action = { [unowned self] in view.isHidden.toggle() }
        sectionPicker.onChange = { [unowned self] i in options.section = i == 0 ? nil : shownSections[i - 1] }
        sectionPicker.tooltip = "Render the whole song or one section"
        loopsField.preferredWidth = 40
        loopsField.tooltip = "Times it plays; repeats join seamlessly, like the looping music"
        loopsField.onEditEnded = { [unowned self] _, end in options.loops = Int(end) }
        tailField.preferredWidth = 48
        tailField.precision = 1
        tailField.tooltip = "Seconds after the end for the last notes and the reverb to die away"
        tailField.onEditEnded = { [unowned self] _, end in options.tail = end }
        formatPicker.onChange = { [unowned self] i in options.format = i == 0 ? .pcm16 : .float32 }
        formatPicker.tooltip = "16-bit integer samples, or 32-bit float (no rounding, for further mixing)"
        ratePicker.onChange = { [unowned self] i in options.sampleRate = Self.rates[i] == 0 ? nil : Self.rates[i] }
        ratePicker.tooltip = "Samples per second of the file"
        startButton.action = { [unowned self] in _ = startWAVExport() }
        startButton.command = MusicExportWAVCommand.id.rawValue
        startButton.tooltip = "Pick where to save, then render in the background"
        cancelButton.action = { [unowned self] in cancelWAVExport() }
        cancelButton.tooltip = "Stop rendering (nothing is written)"
        cancelButton.isEnabled = false
        let close = Button("x", name: "musicExportClose") { [unowned self] in view.isHidden = true }
        close.tooltip = "Hide the export options"
        view.addChildren([Label("WAV:", role: .secondary), sectionPicker, Label("Loops"), loopsField, Label("Tail (s)"), tailField,
                          formatPicker, ratePicker, startButton, cancelButton, progressLabel, close])
    }

    public var isExporting: Bool { job != nil }

    /// 0...1 while a WAV renders.
    public var progress: Double? { job?.progress }

    private func defaultName(_ ext: String, section: String?) -> (name: String, folder: URL?) {
        guard let workspace, let asset = workspace.asset, let url = workspace.session.musicExportURL(for: asset, file: nil, section: section, fileExtension: ext)
        else { return ("Song.\(ext)", nil) }
        return (url.lastPathComponent, url.deletingLastPathComponent())
    }

    /// Writes the song as MIDI to `url`, or where the save dialog says (next to the song without one).
    @discardableResult
    public func exportMIDI(to url: URL? = nil) -> Bool {
        guard let workspace, let asset = workspace.asset else { return false }
        var target = url
        if target == nil, FilePicker.isAvailable {
            let (name, folder) = defaultName("mid", section: nil)
            guard let picked = FilePicker.chooseSaveFile(title: "Export MIDI", prompt: "Export", name: name, directory: folder, fileExtension: "mid") else { return false }
            target = picked
        }
        guard let result = workspace.session.run(MusicExportMIDICommand.self, .init(asset: AssetReference(asset), file: target?.path)) else {
            message = "MIDI export failed (see the log)."
            workspace.showExportStatus(message)
            return false
        }
        message = "Wrote \(result.path ?? result.file): \(result.notes) notes on \(result.tracks - 1) tracks."
            + (result.warnings.first.map { " Warning: \($0)" } ?? "")
        workspace.showExportStatus(message)
        return true
    }

    /// Starts rendering a WAV with `options` to `url`, or where the save dialog says (next to
    /// the song without one). False if nothing is open, a render is running or the dialog was cancelled.
    @discardableResult
    public func startWAVExport(to url: URL? = nil) -> Bool {
        guard job == nil, let workspace, let asset = workspace.asset, let build = workspace.build else { return false }
        if let section = options.section, build.section(named: section) == nil { options.section = nil }
        var target = url
        if target == nil {
            let (name, folder) = defaultName("wav", section: options.section)
            if FilePicker.isAvailable {
                guard let picked = FilePicker.chooseSaveFile(title: "Export WAV", prompt: "Export", name: name, directory: folder, fileExtension: "wav")
                else { return false }
                target = picked
            } else {
                target = workspace.session.musicExportURL(for: asset, file: nil, section: options.section, fileExtension: "wav")
            }
        }
        guard let target else { return false }
        let job = MusicWAVExportJob(url: target)
        self.job = job
        job.start(build, options: options)
        workspace.session.log.info("Export WAV: rendering \(options.section ?? "the song") to \(target.path)")
        refreshControls()
        return true
    }

    public func cancelWAVExport() { job?.cancel() }

    /// Blocks until the running render ends (tests), then finishes it. False on timeout.
    @discardableResult
    public func waitForWAVExport(timeout: Double = 60) -> Bool {
        guard let job else { return true }
        guard job.wait(timeout: timeout) else { return false }
        update()
        return true
    }

    /// Follows the render and the song's sections. Called every frame by the workspace.
    public func update() {
        let build = workspace?.build
        if exportMIDIButton.isEnabled != (build != nil) {
            exportMIDIButton.isEnabled = build != nil
            exportWAVButton.isEnabled = build != nil
        }
        let names = build?.sections.map(\.name) ?? []
        if names != shownSections {
            shownSections = names
            sectionPicker.options = ["Whole song"] + names
            let index = options.section.flatMap { names.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
            if index == 0 { options.section = nil }
            sectionPicker.select(index)
        }
        guard let job else { return }
        if let outcome = job.outcome {
            self.job = nil
            let session = workspace?.session
            let shown = session?.assetPath(ofFile: job.url) ?? job.url.path
            switch outcome {
            case .written(let bytes, let seconds):
                if session?.assetPath(ofFile: job.url) != nil { _ = session?.assets?.refresh() }
                message = "Wrote \(shown) (\(String(format: "%.1f", seconds)) s, \(String(format: "%.1f", Double(bytes) / 1_048_576)) MB)."
                session?.log.info("Export WAV: \(message)")
            case .cancelled:
                message = "WAV export cancelled."
            case .failed(let error):
                message = "WAV export failed: \(error)"
                session?.log.error("Export WAV: \(error)")
            }
            progressLabel.text = ""
            workspace?.showExportStatus(message)
            refreshControls()
        } else {
            progressLabel.text = "Rendering \(Int(job.progress * 100))%…"
        }
    }

    private func refreshControls() {
        let running = job != nil
        startButton.isEnabled = !running
        cancelButton.isEnabled = running
        [sectionPicker, formatPicker, ratePicker].forEach { $0.isEnabled = !running }
        [loopsField, tailField].forEach { $0.isEnabled = !running }
        if running { progressLabel.text = "Rendering 0%…" }
    }
}

extension MusicBuilderWorkspace {
    /// The export toolbar buttons (Export MIDI…, Export WAV…), wired to this workspace.
    func exportToolbarButtons() -> [Widget] {
        exporter.workspace = self
        return [exporter.exportMIDIButton, exporter.exportWAVButton]
    }
}
