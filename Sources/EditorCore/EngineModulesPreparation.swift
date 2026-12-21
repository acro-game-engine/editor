import Engine
import Foundation

// The engine modules game code is compiled against, made ready for this machine's Swift
// toolchain (GameModuleHost.swift and GameModuleRebuild.swift in the engine).
//
// An installed editor ships the engine's compiled modules, which only the compiler and SDK that
// built them can read. At launch the editor checks them against the local `swiftc` and SDK in the
// background; when they differ it rebuilds them once from the engine's source it ships, into
// ~/Library/Caches/Acro/engine-modules/<key> (Linux: ~/.cache/acro/engine-modules), which takes
// a few minutes and is never repeated for the same toolchain. Meanwhile the status bar says so,
// game builds (game.reload, game.load, a project's first build) wait for it, and Play waits for
// the game code. When the modules can't be used (no toolchain, a failed rebuild) the console says
// why and what to do, and Play says it runs without game code. `game.modules` reports the state.
// `Editor --prepare-engine-modules` does the same in a terminal.

/// What `EngineModulesPreparation` found or did, for the console, the status bar and
/// `game.modules`.
public struct EngineModulesStatus: Codable, Equatable, Sendable {
    public enum State: String, Codable, Sendable {
        /// Not looked at yet.
        case idle
        /// Comparing the shipped modules with the local toolchain.
        case checking
        /// Rebuilding them for the local toolchain (one time).
        case preparing
        /// Usable modules (`source` says which).
        case ready
        /// The rebuild failed.
        case failed
        /// The shipped modules can't be used and can't be rebuilt (no toolchain, no source...).
        case unavailable
        /// No engine modules at all (an editor built without them): game code is built with SwiftPM.
        case none
    }

    public var state: State
    /// Where the modules in use come from: "bundle" (shipped, built with this toolchain), "cache"
    /// (rebuilt for it), "buildProducts" (a development build's) or "environment" (ACRO_HOST_MODULES).
    public var source: String?
    /// The modules game code is compiled against now.
    public var modules: String?
    /// The editor's shipped modules, and the toolchain that built them.
    public var bundle: String?
    public var bundleToolchain: String?
    /// The local `swiftc` and SDK.
    public var localToolchain: String?
    /// The cache folder for the local toolchain, and its key (engine version, compiler, SDK,
    /// configuration, architecture).
    public var cache: String?
    public var key: String?
    /// While preparing: modules emitted so far, of how many, and the one being compiled.
    public var done: Int?
    public var total: Int?
    public var module: String?
    /// Seconds the rebuild took (or has taken so far).
    public var seconds: Double?
    /// Why the shipped modules needed a rebuild, or why they can't be used (with what to do).
    public var message: String?

    public init(state: State) {
        self.state = state
    }

    /// Whether game builds should wait for it.
    public var isPending: Bool { state == .checking || state == .preparing }
    /// Whether game code can't be compiled directly (a failure to report).
    public var isProblem: Bool { state == .failed || state == .unavailable }

    /// "Preparing engine modules for your Swift toolchain… (one time, 3/20)".
    public var statusText: String? {
        switch state {
        case .preparing:
            let count = total.map { " \(done ?? 0)/\($0)" } ?? ""
            return "Preparing engine modules for your Swift toolchain… (one time\(count.isEmpty ? "" : ",\(count)"))"
        case .checking: return nil
        default: return nil
        }
    }

    /// The console's line for a problem: what happened and what to do.
    public var problemText: String {
        "Game code can't be compiled: \(message ?? "the editor's engine modules can't be used")"
    }
}

/// Makes the engine modules ready for this machine's toolchain, once per process, in the
/// background (see the notes at the top of the file).
public final class EngineModulesPreparation: @unchecked Sendable {
    /// The process's (the editor's windows share it).
    public static let shared = EngineModulesPreparation()

    public typealias Resolve = @Sendable () -> GameModuleHost.Resolution
    public typealias Build = @Sendable (GameModuleHost.RebuildPlan, @escaping @Sendable (GameModuleRebuild.Progress) -> Void) throws
        -> GameModuleRebuild.Outcome

    private let lock = NSLock()
    private var current = EngineModulesStatus(state: .idle)
    private var started = false
    private var startDate: Date?
    private let finished = DispatchGroup()
    private let resolveModules: Resolve
    private let buildModules: Build

    public init(resolve: @escaping Resolve = { GameModuleHost.resolve() },
                build: @escaping Build = { plan, progress in
                    try GameModuleRebuild.build(bundle: plan.bundle, bundleFolder: plan.bundleFolder, sourceFolder: plan.sourceFolder,
                                                toolchain: plan.toolchain, root: plan.cacheFolder.deletingLastPathComponent(),
                                                progress: progress)
                }) {
        resolveModules = resolve
        buildModules = build
    }

    /// The state now.
    public var status: EngineModulesStatus {
        lock.lock()
        defer { lock.unlock() }
        var status = current
        if status.state == .preparing, let startDate { status.seconds = Date().timeIntervalSince(startDate) }
        return status
    }

    /// Whether game builds should wait: started and not finished.
    public var isPending: Bool { status.isPending }

    /// Starts checking (and rebuilding when needed) in the background; once per instance.
    public func start() {
        lock.lock()
        guard !started else { lock.unlock(); return }
        started = true
        current = EngineModulesStatus(state: .checking)
        finished.enter()
        lock.unlock()
        DispatchQueue.global(qos: .utility).async { [self] in
            run()
            finished.leave()
        }
    }

    /// Starts if needed and blocks until done (the command line, tests).
    @discardableResult
    public func waitUntilFinished(timeout: Double? = nil) -> EngineModulesStatus {
        start()
        if let timeout { _ = finished.wait(timeout: .now() + timeout) } else { finished.wait() }
        return status
    }

    private func update(_ body: (inout EngineModulesStatus) -> Void) {
        lock.lock()
        body(&current)
        lock.unlock()
    }

    private func run() {
        let resolution = resolveModules()
        switch resolution {
        case .ready(let host, let source):
            update {
                $0 = EngineModulesStatus(state: .ready)
                $0.source = source.rawValue
                $0.modules = host.modules
            }
        case .none:
            update { $0 = EngineModulesStatus(state: .none) }
        case .unusable(let reason):
            update {
                $0 = EngineModulesStatus(state: .unavailable)
                $0.message = reason
            }
        case .needsRebuild(let plan):
            var status = EngineModulesStatus(state: .preparing)
            status.bundle = plan.bundleFolder.path
            status.bundleToolchain = GameModuleToolchain(compiler: plan.bundle.compiler, sdk: plan.bundle.sdk ?? "",
                                                         sdkVersion: plan.bundle.sdkVersion ?? "").summary
            status.localToolchain = plan.toolchain.summary
            status.cache = plan.cacheFolder.path
            status.key = plan.key
            status.message = "the editor's engine modules were \(plan.reason)"
            status.total = plan.bundle.recipes?.count
            status.done = 0
            lock.lock()
            current = status
            startDate = Date()
            lock.unlock()
            do {
                let outcome = try buildModules(plan) { [weak self] progress in
                    self?.update {
                        $0.done = progress.done
                        $0.total = progress.total
                        $0.module = progress.module.isEmpty ? nil : progress.module
                    }
                }
                let seconds = startDate.map { Date().timeIntervalSince($0) } ?? outcome.seconds
                update {
                    $0.state = .ready
                    $0.source = GameModuleHost.Source.cache.rawValue
                    $0.modules = outcome.folder.path
                    $0.seconds = seconds
                    $0.module = nil
                    $0.done = $0.total
                }
            } catch {
                let detail = (error as? GameModuleError)?.description ?? "\(error)"
                let seconds = startDate.map { Date().timeIntervalSince($0) }
                update {
                    $0.state = .failed
                    $0.seconds = seconds
                    $0.module = nil
                    $0.message = "the editor's engine modules were \(plan.reason), and rebuilding them for this toolchain failed: \(detail)\n"
                        + Self.hint(plan.bundle)
                }
            }
        }
    }

    static func hint(_ bundle: GameModuleBundle) -> String {
        #if os(macOS)
        let toolchain = "Check that Xcode (or the Command Line Tools: xcode-select --install) is installed and selected (xcode-select -p)"
        #else
        let toolchain = "Check that the Swift toolchain (swift.org) is installed and on PATH"
        #endif
        return "\(toolchain) and restart the editor, or set ACRO_ENGINE to a checkout of the engine \(bundle.engineVersion) so game code is built with SwiftPM."
    }

    // MARK: Command line

    /// `Editor --prepare-engine-modules [--modules <folder>] [--force]` (main.swift): prints what
    /// it did; exit code 0 when the modules are usable.
    public static func runCommandLine(_ arguments: [String]) -> Int32 {
        var resolve: Resolve = { GameModuleHost.resolve() }
        let force = arguments.contains("--force")
        var folder: URL?
        if let index = arguments.firstIndex(of: "--modules"), index + 1 < arguments.count {
            folder = URL(fileURLWithPath: arguments[index + 1], isDirectory: true).standardizedFileURL
        }
        if folder != nil || force {
            let folder = folder
            resolve = {
                let candidates = folder.map { [$0] } ?? (Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent())
                    .map(GameModuleHost.bundleCandidates(executableFolder:)) ?? []
                for candidate in candidates {
                    guard let host = GameModuleHost.bundled(at: candidate), var bundle = GameModuleBundle.read(at: candidate) else { continue }
                    if force {
                        // Rebuild even when readable: pretend another SDK built it.
                        bundle.sdk = (bundle.sdk ?? "") + "-forced"
                        let key = GameModuleRebuild.key(bundle: bundle, toolchain: GameModuleToolchain.local ?? GameModuleToolchain(compiler: ""),
                                                        fingerprint: GameModuleBundle.fingerprint(at: candidate))
                        try? FileManager.default.removeItem(at: GameModuleRebuild.folder(forKey: key))
                    }
                    return GameModuleHost.resolve(bundle: bundle, host: host, folder: candidate, toolchain: GameModuleToolchain.local)
                }
                return .none
            }
        }
        let preparation = EngineModulesPreparation(resolve: resolve)
        preparation.start()
        var lastLine = ""
        while preparation.isPending {
            let status = preparation.status
            let line = status.state == .preparing ? "preparing \(status.done ?? 0)/\(status.total ?? 0) \(status.module ?? "")" : "checking"
            if line != lastLine { FileHandle.standardOutput.write(Data((line + "\n").utf8)); lastLine = line }
            Thread.sleep(forTimeInterval: 0.2)
        }
        let status = preparation.waitUntilFinished()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(status) { FileHandle.standardOutput.write(data + Data("\n".utf8)) }
        return status.state == .ready || status.state == .none ? 0 : 1
    }
}
