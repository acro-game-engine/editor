import Engine
import Foundation

// The GPU profiler and memory budget commands (`profiler.*`, `memory.*`): per-pass GPU times
// from the engine's recorder (`Engine.gpuProfiler`, GPUProfile.swift), captures kept by name
// and saved to the project's Library/Profiles so a later editor run can compare against them,
// memory reports checked against the project's budgets (MemoryBudgets.swift), and the staged
// system scheduler's levels (`profiler.systems`, Roadmap 7A).

@MainActor
public enum EditorProfilerCommands {
    public static let all: [any EditorCommand.Type] = [
        ProfilerCaptureCommand.self, ProfilerTopCommand.self, ProfilerCompareCommand.self, ProfilerListCommand.self,
        ProfilerSystemsCommand.self, MemoryGetCommand.self, MemoryCheckCommand.self, MemorySetBudgetCommand.self,
    ]

    /// Where captures are saved: `<project>/Library/Profiles`.
    static func profilesFolder(_ session: EditorSession) -> URL? {
        session.assets?.project.libraryURL.appendingPathComponent("Profiles", isDirectory: true)
    }

    static func savedURL(_ name: String, in session: EditorSession) -> URL? {
        profilesFolder(session)?.appendingPathComponent(fileName(name))
    }

    /// `name` as a file name ("/" and ":" replaced).
    static func fileName(_ name: String) -> String {
        String(name.map { "/\\:".contains($0) ? "-" : $0 }) + ".json"
    }

    /// A capture by name (this session's, else saved in Library/Profiles) or by a `.json` path.
    static func capture(_ reference: String, in session: EditorSession) throws -> GPUProfileCapture {
        if let capture = session.host?.gpuProfiler?.captures[reference] { return capture }
        if let url = savedURL(reference, in: session), FileManager.default.fileExists(atPath: url.path) {
            return try GPUProfileCapture.load(from: url)
        }
        if reference.lowercased().hasSuffix(".json") {
            guard let url = session.fileURL(forPath: reference, "profiler") else { throw CommandError.failed("\(reference) is outside the project") }
            guard FileManager.default.fileExists(atPath: url.path) else { throw CommandError.failed("No capture file at \(url.path)") }
            do { return try GPUProfileCapture.load(from: url) } catch {
                throw CommandError.failed("\(url.lastPathComponent) isn't a GPU profile capture: \(error)")
            }
        }
        let known = ProfilerListCommand.names(in: session)
        throw CommandError.failed("No capture named '\(reference)'" + (known.isEmpty ? " (none yet: run profiler.capture)" : "; captures: \(known.joined(separator: ", "))"))
    }

    static func recorder(_ session: EditorSession) throws -> GPUProfileRecorder {
        guard let recorder = session.host?.gpuProfiler else {
            throw CommandError.failed("The GPU profiler needs the editor window (the editor is running headless)")
        }
        return recorder
    }

    static let maxFrames = 3600

    static func frameCount(_ frames: Int?) throws -> Int {
        let frames = frames ?? 120
        guard (1...maxFrames).contains(frames) else { throw CommandError.failed("frames must be 1...\(maxFrames) (got \(frames))") }
        return frames
    }

    /// Keeps `capture` and saves it to Library/Profiles when a project is open; returns the path (relative to the project).
    static func keep(_ capture: GPUProfileCapture, in session: EditorSession) -> String? {
        guard let url = savedURL(capture.name, in: session) else { return nil }
        do {
            try capture.save(to: url)
            return "Library/Profiles/" + url.lastPathComponent
        } catch {
            session.log.warning("Couldn't save the GPU profile \(capture.name): \(error)")
            return nil
        }
    }
}

/// `profiler.capture`'s and `profiler.compare`'s capture, with where it was saved.
public struct ProfilerCaptureResult: Codable, Equatable, Sendable {
    public var capture: GPUProfileCapture
    /// Relative to the project (nil without a project: kept for this session only).
    public var path: String?
}

public enum ProfilerCaptureCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Frames to record from now (1-3600, default 120).
        public var frames: Int?
        /// The capture's name (default capture-N); a capture of the same name is replaced.
        public var name: String?
        public init(frames: Int? = nil, name: String? = nil) {
            self.frames = frames
            self.name = name
        }
    }
    public typealias Result = ProfilerCaptureResult

    public static let id: CommandID = "profiler.capture"
    public static let title = "Capture GPU Profile"
    public static let doc = """
        Records the next `frames` frames (default 120) and returns per-pass GPU statistics: `passes` slowest first, each \
        with `ms` (median GPU milliseconds), `mean`, `p95`, `share` of the frame's GPU time and the `frames` it ran in; \
        totals `gpu` (sum of the passes), CPU `update` and `render`, `frame` (wall time, capped by presentation on macOS: \
        not GPU cost), `draws`, `triangles` (median, mean, p95, max) and the most `gpuMemoryMB`. Pass times are the \
        backends' per-pass GPU timestamps (Metal, Vulkan, WebGPU, WebGL 2 with the timer extension; `timed` false when the \
        backend reported none); repeated pass names are numbered (shadow, shadow#2). Kept by `name` (default capture-N) and \
        saved to the project's Library/Profiles/<name>.json, so profiler.compare can use it after the editor restarts. \
        Needs the editor window; the editor's own UI passes are part of the frame.
        """
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.host?.gpuProfiler != nil }
    public static func unavailableReason(in session: EditorSession) -> String? {
        "the GPU profiler needs the editor window (the editor is running headless)"
    }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let recorder = try EditorProfilerCommands.recorder(session)
        let frames = try EditorProfilerCommands.frameCount(arguments.frames)
        let future = CommandFuture<Result>()
        recorder.capture(frames: frames, name: arguments.name?.trimmingCharacters(in: .whitespaces).nilIfEmpty) { [weak session] capture in
            guard let session else { return }
            future.resolve(Result(capture: capture, path: EditorProfilerCommands.keep(capture, in: session)))
        }
        return future
    }
}

public enum ProfilerTopCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// How many passes (default 5).
        public var count: Int?
        /// The newest frames to summarize (1-3600, default 120), already recorded: no waiting.
        public var frames: Int?
        /// A capture's name or .json path to read instead of the recent frames.
        public var capture: String?
        public init(count: Int? = nil, frames: Int? = nil, capture: String? = nil) {
            self.count = count
            self.frames = frames
            self.capture = capture
        }
    }
    public typealias Result = GPUProfileCapture

    public static let id: CommandID = "profiler.top"
    public static let title = "Slowest GPU Passes"
    public static let doc = """
        The `count` slowest GPU passes (default 5) over the newest `frames` frames already recorded (default 120; answers \
        at once), or of a capture (`capture`: a name from profiler.capture or a .json path). Same fields as \
        profiler.capture with `passes` cut to the slowest; `name` is "recent" for the recent frames.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        var capture: GPUProfileCapture
        if let name = arguments.capture {
            capture = try EditorProfilerCommands.capture(name, in: session)
        } else {
            let recorder = try EditorProfilerCommands.recorder(session)
            let frames = try EditorProfilerCommands.frameCount(arguments.frames)
            capture = GPUProfileCapture(name: "recent", frames: recorder.recent(frames), backend: recorder.backend, device: recorder.device)
        }
        capture.passes = capture.top(max(arguments.count ?? 5, 1))
        return capture
    }
}

public enum ProfilerCompareCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The capture to compare against: a name (this session's or saved in Library/Profiles) or a .json path.
        public var before: String
        /// The capture to compare: a name or .json path. Omitted: captures `frames` frames now (named `name`).
        public var after: String?
        /// Frames to capture when `after` is omitted (1-3600, default 120).
        public var frames: Int?
        /// The new capture's name when `after` is omitted (default capture-N).
        public var name: String?
        /// A pass counts as changed when its median moved by more than this many ms (default 0.05)…
        public var thresholdMs: Double?
        /// …and by more than this percentage of before (default 5).
        public var thresholdPercent: Double?
        public init(before: String, after: String? = nil, frames: Int? = nil, name: String? = nil,
                    thresholdMs: Double? = nil, thresholdPercent: Double? = nil) {
            self.before = before
            self.after = after
            self.frames = frames
            self.name = name
            self.thresholdMs = thresholdMs
            self.thresholdPercent = thresholdPercent
        }
    }
    public typealias Result = GPUProfileComparison

    public static let id: CommandID = "profiler.compare"
    public static let title = "Compare GPU Profiles"
    public static let doc = """
        Which pass got slower: compares capture `before` with `after` (names from profiler.capture, saved ones in \
        Library/Profiles, or .json paths such as ENGINE_GPU_PROFILE writes), or with `frames` frames captured now when \
        `after` is omitted (saved as `name`). Returns `summary` (one line naming the pass that got slower the most, with \
        before -> after median ms and the change), `slower` and `faster` (passes whose median moved more than \
        `thresholdMs` (0.05) and `thresholdPercent` (5), biggest first, new and removed passes included), `unchanged` \
        (count), `gpu` (sum of passes), `draws`, `triangles` and `gpuMemoryMB` as [before, after], and `warnings` when the \
        captures came from different backends or GPUs or have no pass times.
        """
    public static let isReadOnly = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let before = try EditorProfilerCommands.capture(arguments.before, in: session)
        let compare = { (after: GPUProfileCapture) in
            GPUProfileComparison(before, after, thresholdMs: arguments.thresholdMs ?? 0.05, thresholdPercent: arguments.thresholdPercent ?? 5)
        }
        if let after = arguments.after { return CommandFuture(compare(try EditorProfilerCommands.capture(after, in: session))) }
        let recorder = try EditorProfilerCommands.recorder(session)
        let frames = try EditorProfilerCommands.frameCount(arguments.frames)
        let future = CommandFuture<Result>()
        recorder.capture(frames: frames, name: arguments.name?.trimmingCharacters(in: .whitespaces).nilIfEmpty) { [weak session] capture in
            if let session { _ = EditorProfilerCommands.keep(capture, in: session) }
            future.resolve(compare(capture))
        }
        return future
    }
}

public enum ProfilerListCommand: EditorCommand {
    public struct Result: Codable, Equatable, Sendable {
        /// Capture names: this session's (oldest first), then saved ones not among them.
        public var captures: [String]
        /// Frames the recorder holds now, and the backend measuring them.
        public var recordedFrames: Int
        public var backend: String?
    }

    public static let id: CommandID = "profiler.list"
    public static let title = "List GPU Profiles"
    public static let doc = "The GPU profile captures profiler.compare and profiler.top can name: this session's, then those saved in the project's Library/Profiles. Also how many frames the recorder holds and the backend."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> Result {
        let recorder = session.host?.gpuProfiler
        return Result(captures: names(in: session), recordedFrames: recorder?.frames.count ?? 0,
                      backend: recorder.flatMap { $0.backend.isEmpty ? nil : $0.backend })
    }

    static func names(in session: EditorSession) -> [String] {
        var names = session.host?.gpuProfiler?.captureOrder ?? []
        if let folder = EditorProfilerCommands.profilesFolder(session),
           let files = try? FileManager.default.contentsOfDirectory(atPath: folder.path) {
            for file in files.sorted() where file.hasSuffix(".json") {
                let name = String(file.dropLast(5))
                if !names.contains(name) { names.append(name) }
            }
        }
        return names
    }
}

// MARK: - Systems

/// One system in `profiler.systems`: its name and what it declared it reads and writes.
public struct ProfilerSystemLine: Codable, Equatable, Sendable {
    public var name: String
    /// Nil: undeclared (runs alone, in order).
    public var reads: [String]?
    public var writes: [String]?
}

/// One stage's levels in `profiler.systems`: a level's systems run in parallel, levels in order.
public struct ProfilerStageLine: Codable, Equatable, Sendable {
    public var stage: String
    public var levels: [[ProfilerSystemLine]]
}

public enum ProfilerSystemsCommand: EditorCommand {
    public struct Result: Codable, Equatable, Sendable {
        public var stages: [ProfilerStageLine]
        /// Systems that declared their access, of all systems.
        public var declared: Int
        public var systems: Int
        /// Threads the world's job system runs systems on.
        public var threads: Int
        public var parallel: Bool
    }

    public static let id: CommandID = "profiler.systems"
    public static let title = "Show System Schedule"
    public static let doc = "The staged scheduler's plan for the open world (the play world while playing): each stage's levels in run order, each level's systems (run in parallel when a level has several), and what each declared it reads and writes (null: undeclared, so it runs alone in registration order). Per-system times are in the CPU profiler and server.profile."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> Result {
        let world = session.world
        var declared = 0, total = 0
        let stages = SystemStage.allCases.map { stage in
            ProfilerStageLine(stage: "\(stage)", levels: world.systemLevels(in: stage).map { level in
                level.map { name in
                    total += 1
                    guard let access = world.systemAccess(named: name) else { return ProfilerSystemLine(name: name) }
                    declared += 1
                    return ProfilerSystemLine(name: name, reads: access.reads.map(\.description).sorted(), writes: access.writes.map(\.description).sorted())
                }
            })
        }
        return Result(stages: stages, declared: declared, systems: total, threads: world.jobs.threadCount, parallel: world.parallelSystems)
    }
}

// MARK: - Memory

/// One line of a memory report in megabytes.
public struct MemoryLine: Codable, Equatable, Sendable {
    public var id: String
    public var cpuMB: Double
    public var gpuMB: Double
    public var count: Int?

    public init(_ entry: MemoryEntry) {
        id = entry.id
        cpuMB = MemoryBudgetCheck.megabytes(entry.cpuBytes)
        gpuMB = MemoryBudgetCheck.megabytes(entry.gpuBytes)
        count = entry.count
    }
}

/// A memory report checked against one platform's budget.
public struct MemoryReportResult: Codable, Equatable, Sendable {
    /// The platform whose budget was checked.
    public var platform: String
    /// GPU and CPU totals (see MemoryBudgets.swift: measured gpu.* and cpu.process when running).
    public var gpuMB: Double
    public var cpuMB: Double
    /// Whether GPU numbers were measured on the running device (false: estimates from the assets).
    public var measured: Bool
    public var entries: [MemoryLine]
    /// The platform's budget in MB by key (its own keys over `default`).
    public var budget: MemoryBudget
    /// Budgets gone over, with messages.
    public var overBudget: [MemoryBudgetViolation]
    /// What the driver says the device allocated (Metal), MB.
    public var driverGPUMB: Double?

    init(report: MemoryReport, platform: String, settings: MemoryBudgetSettings, extraViolations: [MemoryBudgetViolation] = [], driverBytes: Int? = nil) {
        self.platform = platform
        gpuMB = MemoryBudgetCheck.megabytes(report.gpuBytes)
        cpuMB = MemoryBudgetCheck.megabytes(report.cpuBytes)
        measured = report.measured
        entries = report.entries.map(MemoryLine.init)
        budget = settings.budget(for: platform)
        overBudget = MemoryBudgetCheck.violations(report, budget: budget, platform: platform) + extraViolations
        driverGPUMB = driverBytes.map(MemoryBudgetCheck.megabytes)
    }
}

extension EditorSession {
    /// The platform a memory command checks: `platform`, else this machine's (validated).
    func memoryPlatform(_ platform: String?) throws -> String {
        let name = platform?.lowercased() ?? CookPlatform.current.rawValue
        guard name == MemoryBudgetSettings.defaultKey || CookPlatform(rawValue: name) != nil else {
            throw CommandError.failed("platform must be one of \(CookPlatform.allCases.map(\.rawValue).joined(separator: ", ")) or default (got \(name))")
        }
        return name
    }
}

public enum MemoryGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The budget to check against: macos, windows, linux, web or default (default: this machine's).
        public var platform: String?
        public init(platform: String? = nil) { self.platform = platform }
    }
    public typealias Result = MemoryReportResult

    public static let id: CommandID = "memory.get"
    public static let title = "Memory"
    public static let doc = """
        Memory now, by entry in MB (`cpuMB`, `gpuMB`, `count`): `gpu.buffer`, `gpu.texture`, `gpu.renderTarget`, \
        `gpu.transient` (what the backends allocated, measured; the editor's own UI included), `cpu.process` (resident \
        memory; macOS and Linux), `asset.<kind>` (the loaded assets by kind: texture, mesh, animation, prefab, material, \
        audio file sizes; estimated) and systems that register (`cpu.<name>`). `gpuMB` / `cpuMB` are the totals; \
        `overBudget` lists the budgets of `platform` (default this machine's; Project.json memory.budgets, see \
        memory.setBudget) gone over, `budget` the limits in MB. `driverGPUMB`: what Metal says the device allocated.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let platform = try session.memoryPlatform(arguments.platform)
        let settings = session.assets?.memoryBudgets ?? MemoryBudgetSettings()
        var report = MemoryTracker.report(assets: session.assets)
        // Out-of-process play: the game's own process (its resident memory).
        if let mb = session.playHost?.profile?.residentMB {
            report.entries.append(MemoryEntry(id: "cpu.gameProcess", cpuBytes: Int(mb * 1_048_576)))
        }
        return Result(report: report, platform: platform, settings: settings, driverBytes: session.host?.driverAllocatedBytes)
    }
}

public enum MemoryCheckCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The platform whose budget to check (default: every platform with a budget, else this machine's).
        public var platform: String?
        public init(platform: String? = nil) { self.platform = platform }
    }
    public struct Result: Codable, Equatable, Sendable {
        /// One report per platform checked: the project's assets estimated (every asset loaded).
        public var platforms: [MemoryReportResult]
        /// Whether every budget holds.
        public var ok: Bool
    }

    public static let id: CommandID = "memory.check"
    public static let title = "Check Memory Budgets"
    public static let doc = """
        Estimates what the whole project's assets take (every asset loaded, imported first if needed; textures as the \
        cook compresses them) and checks it against the memory budgets of `platform` (default: every platform in \
        Project.json memory.budgets). Per platform: entries `asset.<kind>`, `gpuMB` / `cpuMB` estimates and `overBudget` \
        (type budgets like asset.texture and per-asset maxAsset.<kind> limits, each with the asset). `ok` false when any is \
        over. The same check as `Editor --memory-check <project>` (exit code 3 when over), for CI.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.assets != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { "no project is open" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed("No project is open") }
        let platforms = try arguments.platform.map { [try session.memoryPlatform($0)] } ?? MemoryBudgetCheckRun.platforms(assets.memoryBudgets)
        let results = MemoryBudgetCheckRun.check(assets, platforms: platforms)
        return Result(platforms: results, ok: results.allSatisfy(\.overBudget.isEmpty))
    }
}

/// The project-wide check `memory.check` and `Editor --memory-check` run.
@MainActor
public enum MemoryBudgetCheckRun {
    /// Every platform with a budget of its own, or this machine's when only `default` (or nothing) is set.
    public static func platforms(_ settings: MemoryBudgetSettings) -> [String] {
        let own = settings.platforms.filter { $0 != MemoryBudgetSettings.defaultKey }
        return own.isEmpty ? [CookPlatform.current.rawValue] : own
    }

    /// Reports of every asset of `assets` estimated, one per platform.
    public static func check(_ assets: AssetDatabase, platforms: [String]) -> [MemoryReportResult] {
        let settings = assets.memoryBudgets
        let report = MemoryReport(entries: assets.memoryEntries(loadAll: true), measured: false)
        let compressed = (assets.project.settings.build?.textures ?? .compress) == .compress
        let budgets = platforms.map { settings.budget(for: $0) }
        let checksAssets = budgets.contains { $0.keys.contains { $0.hasPrefix(MemoryBudgetCheck.maxAssetPrefix) } }
        let estimates: [(path: String, estimate: AssetMemoryEstimate)] = checksAssets ? assets.allRecords.compactMap { record in
            assets.asset(record.id).map { (record.path, AssetMemoryEstimate.of($0, compressedTextures: compressed)) }
        } : []
        return zip(platforms, budgets).map { platform, budget in
            let perAsset = estimates.flatMap { MemoryBudgetCheck.assetViolations($0.estimate, path: $0.path, budget: budget, platform: platform) }
            return MemoryReportResult(report: report, platform: platform, settings: settings, extraViolations: perAsset)
        }
    }
}

public enum MemorySetBudgetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// macos, windows, linux, web, or default (what every platform starts from).
        public var platform: String
        /// Limits to set in MB by key: gpu, cpu, an entry id (asset.texture, gpu.renderTarget…) or maxAsset.<kind>.
        public var set: [String: Double]?
        /// Keys to remove from this platform's budget.
        public var remove: [String]?
        /// Remove this platform's whole budget first.
        public var clear: Bool?
        public init(platform: String, set: [String: Double]? = nil, remove: [String]? = nil, clear: Bool? = nil) {
            self.platform = platform
            self.set = set
            self.remove = remove
            self.clear = clear
        }
    }
    public typealias Result = MemoryBudgetSettings

    public static let id: CommandID = "memory.setBudget"
    public static let title = "Set Memory Budget"
    public static let doc = """
        Changes the project's memory budgets (Project.json memory.budgets) for `platform` (macos, windows, linux, web, or \
        default, which every platform starts from): `set` limits in MB by key (`gpu`: all GPU memory; `cpu`: the process; \
        an entry id like `asset.texture`, `asset.mesh`, `gpu.renderTarget`; `maxAsset.<kind>`: one asset of that kind, \
        warned at import), `remove` keys, `clear` the platform first. Returns every platform's budget. Imports warn when an \
        asset goes over; memory.check and `Editor --memory-check` check the whole project.
        """
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.assets != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { "no project is open" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed("No project is open") }
        let platform = try session.memoryPlatform(arguments.platform)
        var settings = assets.project.settings
        var memory = settings.memory ?? MemoryBudgetSettings()
        var budget = arguments.clear == true ? MemoryBudget() : memory.budgets[platform] ?? [:]
        for key in arguments.remove ?? [] { budget[key] = nil }
        for (key, value) in arguments.set ?? [:] {
            guard key == "gpu" || key == "cpu" || key.contains(".") else {
                throw CommandError.failed("'\(key)' isn't a budget key: gpu, cpu, an entry id (asset.texture, gpu.renderTarget) or maxAsset.<kind>")
            }
            budget[key] = value
        }
        memory.budgets[platform] = budget.isEmpty ? nil : budget
        if let problem = memory.validationError() { throw CommandError.failed(problem) }
        settings.memory = memory.budgets.isEmpty ? nil : memory
        try session.saveProjectSettings(settings)
        return memory
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
