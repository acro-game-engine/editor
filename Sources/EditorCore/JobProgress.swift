import Engine
import Foundation

// Progress of the editor's slow jobs (building game code, exporting, preparing the engine modules,
// updating, importing), for the status bar and AI clients: what it is doing, how far it is, how
// long it has run and about how long is left.
//
// The estimate is how long the same kind of job took the last times (`JobDurations`). The first
// time there is only what `swift build` prints while it runs (BuildOutput.swift in the engine).
// Its count is of small steps: a build of the engine is at "1300 of 1390" after a tenth of its
// time, when the C files are done and the big Swift modules start. So such a build goes by the
// engine modules it has reached, weighted by their size, and only a small one by the count. While neither tells anything
// the bar just moves, beside the time it has run.

/// A running job, as shown now.
public struct JobProgress: Codable, Equatable, Sendable {
    /// "Building game code", "Exporting the game".
    public var title: String
    /// What it is doing: "Compiling EngineRendering", "Writing MyGame.app".
    public var step: String?
    /// 0 to 1; nil when it can't be told yet.
    public var fraction: Double?
    /// Seconds since it started.
    public var elapsed: Double
    /// About how many seconds are left; nil when it can't be told.
    public var remaining: Double?
    /// What a job that takes unusually long has to say: "longer than usual", "no output for 3 min".
    public var note: String?

    public init(title: String, step: String? = nil, fraction: Double? = nil, elapsed: Double = 0, remaining: Double? = nil, note: String? = nil) {
        self.title = title
        self.step = step
        self.fraction = fraction
        self.elapsed = elapsed
        self.remaining = remaining
        self.note = note
    }

    /// "Exporting the game: Compiling EngineRendering".
    public var text: String { step.map { "\(title): \($0)" } ?? "\(title)…" }

    /// "38% · 1:12 · about 2 min left".
    public var numbers: String {
        var parts: [String] = []
        if let fraction { parts.append("\(Int((fraction * 100).rounded(.down)))%") }
        parts.append(Self.clock(elapsed))
        if let remaining { parts.append(Self.left(remaining)) }
        if let note { parts.append(note) }
        return parts.joined(separator: " · ")
    }

    /// "0:42", "12:05", "1:02:05".
    static func clock(_ seconds: Double) -> String {
        let s = Int(max(seconds, 0))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    /// An estimate, no more exact than it is: "a few seconds left", "about 40 s left", "about 3 min left".
    static func left(_ seconds: Double) -> String {
        if seconds < 5 { return "a few seconds left" }
        if seconds < 55 { return "about \(Int((seconds / 5).rounded()) * 5) s left" }
        return "about \(max(Int((seconds / 60).rounded()), 1)) min left"
    }
}

/// How long jobs took, by kind ("export macos release /path/to/Game"), kept beside the editor's prefs.
/// Without a file (tests, screenshots) they are remembered until the editor quits.
@MainActor
public final class JobDurations {
    static let kept = 5
    private let url: URL?
    private var seconds: [String: [Double]] = [:]

    public init(url: URL? = nil) {
        self.url = url
        // Only estimates: an unreadable file starts over.
        if let url, let data = try? Data(contentsOf: url) { seconds = (try? JSONDecoder().decode([String: [Double]].self, from: data)) ?? [:] }
    }

    /// The usual time of `key`: the median of the last ones; of only two, the last (the first
    /// build of a project does more than the next ones).
    public func usual(_ key: String) -> Double? {
        guard let all = seconds[key], let last = all.last else { return nil }
        return all.count < 3 ? last : all.sorted()[all.count / 2]
    }

    /// How many times of `key` are kept.
    func count(_ key: String) -> Int { seconds[key]?.count ?? 0 }

    /// Adds a finished job's time.
    public func add(_ duration: Double, for key: String) {
        // Another editor process may have added to the file since.
        if let url, let data = try? Data(contentsOf: url), let stored = try? JSONDecoder().decode([String: [Double]].self, from: data) { seconds = stored }
        seconds[key] = Array(((seconds[key] ?? []) + [duration]).suffix(Self.kept))
        guard let url else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? encoder.encode(seconds).write(to: url, options: .atomic)
    }
}

/// Follows one build or export: fed from its worker thread, read by the main thread every frame.
final class JobTracker: @unchecked Sendable {
    /// Silence after which a job that is late says so. Compiling one big module prints nothing for minutes.
    static let quietAfter = 60.0, quietAfterInBigBuild = 180.0
    /// Steps from which a build is one of the engine too, whose count says little about time.
    static let bigBuild = 300
    /// The engine's modules, with how much of its source each one is (thousandths, 2026-12). Only
    /// for the first build of the engine; later ones go by the time that took.
    static let engineModules: [String: Double] = [
        "EngineCore": 26, "EngineScene": 32, "EngineGameplay": 101, "EngineGraphics": 15, "EngineBackends": 58, "EngineText": 9,
        "EnginePhysics": 39, "EngineAudio": 36, "EngineAssets": 221, "EngineMeshBuild": 89, "EngineNet": 71, "EngineUI": 41,
        "EngineRendering": 85, "EngineViewport": 3, "EngineKit": 31, "EngineGameUI": 42, "EngineSteam": 8, "Engine": 92,
    ]
    private static let engineSize = engineModules.values.reduce(0, +)

    let title: String
    let start: Date
    /// The kind of job, and the project it is for.
    private let key: String, project: String
    /// Usual times, by `BuildOutput.Event.kind` ("" before one is reported).
    private let usual: [String: Double]
    private let lock = NSLock()
    private var kind = ""
    private var step: String?
    private var count: BuildCount?
    /// When the count started, and where it was then.
    private var countStart: (date: Date, fraction: Double)?
    /// The total while it settles (SwiftPM starts at "1 / 4" and finds the rest), and since when it has.
    private var settled: (total: Int, since: Date)?
    private var lastSign: Date
    /// SwiftPM waits for another build of the package: silence is expected, and no time can be told.
    private var isWaiting = false
    private var shownFraction = 0.0
    /// The engine's modules reached so far, and when the first was.
    private var modules: [String] = []
    private var modulesStart: Date?

    @MainActor
    init(title: String, key: String, project: String, durations: JobDurations, start: Date = Date()) {
        self.title = title
        self.key = key
        self.project = project
        self.start = start
        lastSign = start
        var usual: [String: Double] = [:]
        for kind in ["", "swiftBuild", "engine"] { 
            // This project's; until it has two (its first build did more than the next ones will),
            // what the same took in other projects.
            let shared = Self.key(key, kind), own = shared + " " + project
            usual[kind] = switch durations.count(own) {
            case 0: durations.usual(shared + Self.first) ?? durations.usual(shared)
            case 1: durations.usual(shared) ?? durations.usual(own)
            default: durations.usual(own)
            }
        }
        self.usual = usual
    }

    /// Marks the times of projects' first builds.
    private static let first = " (first)"

    private static func key(_ key: String, _ kind: String) -> String { kind.isEmpty ? key : "\(key) [\(kind)]" }

    /// Runs `work` with the output of the builds in it reported here.
    func observing<T>(_ work: () throws -> T) rethrows -> T {
        try BuildOutput.$observer.withValue({ [self] in receive($0) }, operation: work)
    }

    func receive(_ event: BuildOutput.Event, at now: Date = Date()) {
        lock.lock()
        defer { lock.unlock() }
        lastSign = now
        switch event {
        case .kind(let name):
            kind = name
        case .line(let line):
            isWaiting = line.contains("Another instance of SwiftPM is already running")
            if isWaiting { step = "Waiting for another build to finish" }
            guard let new = BuildCount(line: line) else { return }
            switch new.phase {
            case .fetching: step = "Fetching packages"
            case .planning: step = "Planning the build"
            case .building:
                if !new.step.hasPrefix("Write ") { step = new.step }  // (its small files between the compiles)
                // "Compiling EngineAudio AVAudioEngineDevice.swift": the file is only one of many compiled at once.
                let words = new.step.split(separator: " ")
                if words.count >= 2, words[0] == "Compiling", Self.engineModules[String(words[1])] != nil {
                    if modulesStart == nil { modulesStart = now }
                    if !modules.contains(String(words[1])) { modules.append(String(words[1])) }
                    step = "Compiling \(words[1])" + (kind == "engine" || new.total >= Self.bigBuild
                        ? " (\(modules.count) of \(Self.engineModules.count) modules)" : "")
                }
                let fraction = Double(new.done) / Double(new.total)
                if settled.map({ Double(abs(new.total - $0.total)) > 0.1 * Double($0.total) }) ?? true {
                    settled = (new.total, now)
                    countStart = nil
                }
                // A lower share of the work is a second build (another architecture, a retry).
                if countStart == nil || count.map({ fraction < Double($0.done) / Double($0.total) - 0.5 }) == true { countStart = (now, fraction) }
                count = new
            }
        }
    }

    /// The job says what it does now (an export's progress lines).
    func setStep(_ text: String, at now: Date = Date()) {
        // The first clause: the rest is detail for the console.
        guard !text.hasPrefix("Warning:"), !text.hasPrefix("Note:") else { return }
        lock.lock()
        defer { lock.unlock() }
        lastSign = now
        isWaiting = false
        step = Self.shortened(text)
        // The build is behind it, or didn't start.
        count = nil
        countStart = nil
        modulesStart = nil
    }

    /// `text` without what is in parentheses, folders cut to their last name.
    static func shortened(_ text: String) -> String {
        let clause = text.prefix { $0 != "(" }.trimmingCharacters(in: CharacterSet(charactersIn: " :"))
        return clause.split(separator: " ").map { $0.hasPrefix("/") ? $0.split(separator: "/").last.map(String.init) ?? "/" : String($0) }
            .joined(separator: " ")
    }

    func progress(at now: Date = Date()) -> JobProgress {
        lock.lock()
        defer { lock.unlock() }
        let elapsed = max(now.timeIntervalSince(start), 0)
        if isWaiting { return JobProgress(title: title, step: step, elapsed: elapsed) }
        let expected = usual[kind]
        let isBig = kind == "engine" || (count?.total ?? 0) >= Self.bigBuild
        var remaining: Double?, fraction: Double?
        if let expected {
            remaining = expected > elapsed ? expected - elapsed : nil
            fraction = elapsed / max(expected, elapsed, 0.001)
        } else if let modulesStart, isBig {
            // The last one reached is still being compiled. (The first ones are small and go by too fast to tell.)
            let share = modules.dropLast().reduce(0) { $0 + Self.engineModules[$1]! } / Self.engineSize, run = now.timeIntervalSince(modulesStart)
            if share >= 0.25 { remaining = run * (1 - share) / share }
            fraction = share
        } else if !isBig, let count, let countStart, let settled, now.timeIntervalSince(settled.since) >= 2 {
            let share = Double(count.done) / Double(count.total), run = now.timeIntervalSince(countStart.date)
            // (Near the end of its count a build still has its longest steps to finish.)
            if share <= 0.9 {
                if run >= 3, share - countStart.fraction >= 0.05 { remaining = run * (1 - share) / (share - countStart.fraction) }
                fraction = share
            }
        }
        if let value = fraction {
            // It never goes back, and is full only once the job is done.
            shownFraction = min(max(value, shownFraction), 0.99)
            fraction = shownFraction
        }
        let quiet = now.timeIntervalSince(lastSign)
        var note: String?
        let isLate = expected.map { elapsed > $0 * 1.25 + 5 } ?? true
        if isLate, quiet >= (isBig ? Self.quietAfterInBigBuild : Self.quietAfter) {
            note = "no output for \(Int(quiet / 60)) min"
            if expected == nil || elapsed > expected! { remaining = nil }
        } else if expected != nil, isLate {
            note = "longer than usual"
        }
        return JobProgress(title: title, step: step, fraction: fraction, elapsed: elapsed, remaining: remaining, note: note)
    }

    /// The job succeeded: its time helps to estimate the next one.
    @MainActor
    func finish(_ durations: JobDurations, at now: Date = Date()) {
        let kind = lock.withLock { self.kind }, seconds = now.timeIntervalSince(start)
        let shared = Self.key(key, kind), own = shared + " " + project
        // (The engine takes as long whatever the project.)
        if kind == "engine" { return durations.add(seconds, for: shared) }
        durations.add(seconds, for: durations.count(own) == 0 ? shared + Self.first : shared)
        durations.add(seconds, for: own)
    }
}

extension EditorSession {
    /// The slow jobs running now, the one to show first.
    public var jobs: [JobProgress] {
        var jobs: [JobProgress] = []
        let modules = engineModules.status
        if modules.state == .preparing {
            var job = JobProgress(title: "Preparing engine modules for your Swift toolchain (one time)", step: modules.module, elapsed: modules.seconds ?? 0)
            if let done = modules.done, let total = modules.total, total > 0 {
                let share = Double(done) / Double(total)
                job.fraction = share
                if share >= 0.1, share < 1 { job.remaining = job.elapsed * (1 - share) / share }
            }
            jobs.append(job)
        }
        if let job = gameModule.progress { jobs.append(job) }
        if let job = gameExport.progress { jobs.append(job) }
        if let update = updater.progress {
            jobs.append(JobProgress(title: "Updating Acro", step: update.step == .downloading ? "Downloading" : update.step == .verifying ? "Checking the download"
                                        : update.step == .unpacking ? "Unpacking" : nil,
                                    fraction: update.step == .downloading ? update.fraction : nil, elapsed: updater.installSeconds,
                                    remaining: update.step == .downloading ? update.secondsLeft : nil))
        }
        if let job = importProgress { jobs.append(job) }
        return jobs
    }

    /// Called every frame: how many assets are left to import of how many since it was idle.
    func trackImports(at now: Date = Date()) {
        let left = assets?.pendingLoadCount ?? 0
        guard left > 0 else { importRun = nil; return }
        importRun = (importRun?.start ?? now, max(importRun?.total ?? 0, left), left)
    }

    /// Imports that take more than a moment.
    private var importProgress: JobProgress? {
        guard let run = importRun else { return nil }
        let elapsed = Date().timeIntervalSince(run.start), share = Double(run.total - run.left) / Double(run.total)
        guard elapsed >= 1 else { return nil }
        return JobProgress(title: "Importing assets", step: "\(run.left) left", fraction: share, elapsed: elapsed,
                           remaining: share >= 0.1 && elapsed >= 3 ? elapsed * (1 - share) / share : nil)
    }
}
