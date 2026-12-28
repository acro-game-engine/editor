import Engine
import Foundation

// The editor's side of self-updating (EngineUpdater.swift has the mechanics; docs/Updating.md
// the user's view). The session owns one `EditorUpdater`; its network and disk work runs on a
// background queue and `poll()` (every frame, from `EditorSession.tick`) hands the outcome back.
//
// ```text
// update.check                  → current, latest, updateAvailable, installable, notes…
// update.install {confirm: true} → downloads, checks SHA256SUMS.txt, unpacks next to the install;
//                                   the new version goes in when the editor quits
// update.restart {confirm: true} → quits now and starts the new version
// ```

/// What `update.*` report.
public struct EngineUpdateStatus: Codable, Equatable, Sendable {
    /// This editor's version.
    public var current: String
    /// The latest published release (nil before a check, or when it failed).
    public var latest: String?
    /// `latest` is newer than `current`.
    public var updateAvailable: Bool
    public var releaseTitle: String?
    /// The release's page (notes, every platform's download).
    public var releaseURL: String?
    /// The release notes (Markdown).
    public var notes: String?
    public var publishedAt: String?
    /// This editor can install it (`update.install`): it was installed from a release archive the
    /// new release also has, and its folder is writable.
    public var installable: Bool
    /// Why not, when it can't (built from source: `git pull`; no archive for this platform…).
    public var cannotInstallReason: String?
    /// The archive `update.install` downloads, and its size in bytes.
    public var asset: String?
    public var assetSize: Int?
    /// idle, checking, downloading (download, check and unpack), staged (installs when the editor
    /// quits; `update.restart`) or failed (`error`).
    public var state: String
    /// The version waiting for the editor to quit.
    public var stagedVersion: String?
    public var error: String?
    /// One line for people.
    public var message: String
    /// While `update.install` runs: its step and the download's bytes, speed and time left.
    public var progress: EngineUpdateProgress? = nil
    /// When the last check finished (ISO 8601; nil before one).
    public var checkedAt: String? = nil
}

/// How far `update.install` is (the Updates page in Settings draws it).
public struct EngineUpdateProgress: Codable, Equatable, Sendable {
    public enum Step: String, Codable, Sendable, CaseIterable {
        /// Looking up the release.
        case checking
        /// Fetching the archive: `received` of `expected` bytes.
        case downloading
        /// Checking the archive against the release's SHA256SUMS.txt.
        case verifying
        /// Unpacking it next to the install and starting the helper that puts it in place.
        case unpacking
    }

    public var step: Step
    /// The archive's bytes received so far, and its size when known.
    public var received: Int
    public var expected: Int?
    /// The download's speed over the last few seconds (nil until measured).
    public var bytesPerSecond: Double?

    public init(step: Step, received: Int = 0, expected: Int? = nil, bytesPerSecond: Double? = nil) {
        (self.step, self.received, self.expected, self.bytesPerSecond) = (step, received, expected, bytesPerSecond)
    }

    /// 0…1 of the download, when its size is known.
    public var fraction: Double? {
        guard let expected, expected > 0 else { return nil }
        return min(max(Double(received) / Double(expected), 0), 1)
    }

    /// Seconds until the download finishes at the current speed.
    public var secondsLeft: Double? {
        guard let expected, let speed = bytesPerSecond, speed > 0 else { return nil }
        return Double(max(expected - received, 0)) / speed
    }
}

@MainActor
public final class EditorUpdater {
    enum Phase: Equatable { case idle, checking, downloading, failed(String) }

    private unowned let session: EditorSession
    /// This editor's install (nil: built from source). Tests set it.
    public var install: EngineInstall? = EngineInstall.current()
    /// The release server. Tests set it.
    public var client = EngineUpdateClient()
    public private(set) var release: EngineRelease?
    public private(set) var staged: StagedEngineUpdate?
    private(set) var phase: Phase = .idle
    /// Whether the last check was the once-a-day one at startup (the app offers what it found).
    public private(set) var lastCheckWasAutomatic = false
    /// Called when the status changes (the app refreshes what it shows).
    public var onChange: (() -> Void)?
    /// Starts the helper (tests replace it: they don't want a process waiting for theirs to exit).
    var startHelper: @Sendable (StagedEngineUpdate) throws -> Void = { try EngineUpdateInstaller.startHelper($0) }

    final class Job: @unchecked Sendable {
        private let lock = NSLock()
        private var outcome: Result<(EngineRelease, StagedEngineUpdate?), any Error>?
        private var progress: EngineUpdateProgress?
        /// Recent (seconds, bytes) of the download, for its speed.
        private var samples: [(time: Double, bytes: Int)] = []
        var futures: [CommandFuture<EngineUpdateStatus>] = []
        let installs: Bool
        let start = Date()
        init(installs: Bool) { self.installs = installs }
        func finish(_ value: Result<(EngineRelease, StagedEngineUpdate?), any Error>) { lock.lock(); outcome = value; lock.unlock() }
        func take() -> Result<(EngineRelease, StagedEngineUpdate?), any Error>? { lock.lock(); defer { lock.unlock() }; return outcome }

        /// Called from the work as it goes (any thread). The speed is measured over the last 3 seconds.
        func report(_ step: EngineUpdateProgress.Step, received: Int = 0, expected: Int? = nil,
                    now: Double = ProcessInfo.processInfo.systemUptime) {
            lock.lock()
            defer { lock.unlock() }
            var speed = progress?.bytesPerSecond
            if step == .downloading {
                samples.append((now, received))
                samples.removeAll { now - $0.time > 3 }
                if let first = samples.first, let last = samples.last, last.time - first.time >= 0.25 {
                    speed = Double(last.bytes - first.bytes) / (last.time - first.time)
                }
            }
            progress = EngineUpdateProgress(step: step, received: step == .downloading ? received : progress?.received ?? received,
                                            expected: expected ?? progress?.expected, bytesPerSecond: speed)
        }

        var currentProgress: EngineUpdateProgress? { lock.lock(); defer { lock.unlock() }; return progress }
    }
    private var job: Job?

    init(session: EditorSession) { self.session = session }

    public var isBusy: Bool { job != nil }

    /// While an install runs: its step and the download's progress (read it every frame to animate).
    public var progress: EngineUpdateProgress? {
        guard let job, job.installs else { return nil }
        return job.currentProgress ?? EngineUpdateProgress(step: .checking)
    }

    /// How long the running install has taken.
    var installSeconds: Double { job.map { Date().timeIntervalSince($0.start) } ?? 0 }

    /// When the last check or install finished looking up the release.
    public private(set) var lastChecked: Date?

    public var status: EngineUpdateStatus {
        let latest = release?.version
        let available = latest.map { EngineUpdate.isNewer($0, than: EngineVersion.current) } ?? false
        let reason = cannotInstallReason
        let asset = release.flatMap { r in install.flatMap { r.asset(for: $0.info) } }
        let state: String, error: String?
        switch phase {
        case .idle: (state, error) = (staged != nil ? "staged" : "idle", nil)
        case .checking: (state, error) = ("checking", nil)
        case .downloading: (state, error) = ("downloading", nil)
        case .failed(let message): (state, error) = ("failed", message)
        }
        let message: String
        if let staged {
            message = "Acro \(staged.version) is ready: it installs when the editor quits (update.restart restarts now)"
        } else if let error {
            message = "Update failed: \(error)"
        } else if phase == .checking {
            message = "Checking for updates…"
        } else if phase == .downloading {
            let progress = progress
            switch progress?.step {
            case .downloading?:
                let percent = progress?.fraction.map { " \(Int(($0 * 100).rounded(.down)))%" } ?? ""
                message = "Downloading Acro \(latest ?? "")…\(percent)"
            case .verifying?: message = "Checking the download…"
            case .unpacking?: message = "Unpacking Acro \(latest ?? "")…"
            default: message = "Looking up the latest release…"
            }
        } else if let latest, available {
            message = "Acro \(latest) is available (this is \(EngineVersion.current))" + (reason.map { ": \($0)" } ?? "")
        } else if latest != nil {
            message = "Acro \(EngineVersion.current) is up to date"
        } else {
            message = "Not checked yet (update.check)"
        }
        return EngineUpdateStatus(current: EngineVersion.current, latest: latest, updateAvailable: available, releaseTitle: release?.title,
                                  releaseURL: release?.pageURL, notes: release?.notes, publishedAt: release?.publishedAt,
                                  installable: available && reason == nil && staged == nil, cannotInstallReason: available ? reason : nil,
                                  asset: asset?.name, assetSize: asset?.size, state: state, stagedVersion: staged?.version, error: error,
                                  message: message, progress: progress,
                                  checkedAt: lastChecked.map { ISO8601DateFormatter().string(from: $0) })
    }

    /// Why `update.install` can't install the release found (nil: it can, or nothing was found).
    var cannotInstallReason: String? {
        guard let install else {
            return "this editor was built from source: update the checkout (git pull) and rebuild, or download a release"
        }
        if let release, release.asset(for: install.info) == nil {
            return "the release has no \(install.info.assetName(version: release.version))"
        }
        return EngineUpdateInstaller.cannotInstallReason(install)
    }

    /// Looks up the latest release. `automatic`: the startup check (the app offers what it finds).
    @discardableResult
    public func check(automatic: Bool = false) -> CommandFuture<EngineUpdateStatus> {
        let future = CommandFuture<EngineUpdateStatus>()
        if let job {
            if job.installs { future.fail(CommandError.failed("an update is being installed")) } else { job.futures.append(future) }
            return future
        }
        lastCheckWasAutomatic = automatic
        let client = client
        start(Job(installs: false), phase: .checking, future: future) { (try client.latestRelease(), nil) }
        return future
    }

    /// Checks, downloads, verifies and unpacks the latest release and starts the helper that
    /// installs it when the editor quits.
    @discardableResult
    public func installLatest() -> CommandFuture<EngineUpdateStatus> {
        let future = CommandFuture<EngineUpdateStatus>()
        if staged != nil { future.resolve(status); return future }
        guard job == nil else { future.fail(CommandError.failed("an update check is already running")); return future }
        guard let install else { future.fail(CommandError.failed("Update: \(cannotInstallReason ?? "")")); return future }
        if let reason = EngineUpdateInstaller.cannotInstallReason(install) {
            future.fail(CommandError.failed("Update: \(reason)"))
            return future
        }
        let client = client
        let helper = startHelper
        let job = Job(installs: true)
        start(job, phase: .downloading, future: future) {
            job.report(.checking)
            let release = try client.latestRelease()
            guard EngineUpdate.isNewer(release.version, than: EngineVersion.current) else {
                throw EngineUpdateError.install("Acro \(EngineVersion.current) is up to date (latest: \(release.version))")
            }
            guard let asset = release.asset(for: install.info) else {
                throw EngineUpdateError.noAsset("the release has no \(install.info.assetName(version: release.version))")
            }
            guard let sumsAsset = release.asset(named: "SHA256SUMS.txt") else {
                throw EngineUpdateError.checksum("the release has no SHA256SUMS.txt, so its files can't be checked")
            }
            let sums = EngineUpdate.parseChecksums(String(decoding: try client.download(sumsAsset.url, timeout: 60), as: UTF8.self))
            let size = asset.size > 0 ? asset.size : nil
            job.report(.downloading, received: 0, expected: size)
            let archive = try client.download(asset.url) { received, expected in
                job.report(.downloading, received: received, expected: expected ?? size)
            }
            job.report(.verifying, expected: archive.count)
            try EngineUpdate.verify(archive, name: asset.name, sums: sums)
            job.report(.unpacking)
            let staged = try EngineUpdateInstaller.stage(archive, release: release, install: install)
            try helper(staged)
            return (release, staged)
        }
        return future
    }

    private func start(_ job: Job, phase: Phase, future: CommandFuture<EngineUpdateStatus>,
                       _ work: @escaping @Sendable () throws -> (EngineRelease, StagedEngineUpdate?)) {
        job.futures.append(future)
        self.job = job
        self.phase = phase
        onChange?()
        DispatchQueue.global(qos: .utility).async { job.finish(Result { try work() }) }
    }

    /// Called every frame: finishes a check or install whose work is done.
    func poll() {
        guard let job, let outcome = job.take() else { return }
        self.job = nil
        switch outcome {
        case .success(let (release, staged)):
            self.release = release
            lastChecked = Date()
            if let staged { self.staged = staged }
            phase = .idle
            let status = status
            session.log.info("Update: \(status.message)")
            for future in job.futures { future.resolve(status) }
        case .failure(let error):
            phase = .failed("\(error)")
            let message = "Update: \(error)"
            // The quiet startup check only notes a failure (offline is normal).
            if lastCheckWasAutomatic && !job.installs { session.log.info(message) } else { session.log.error(message) }
            for future in job.futures { future.fail(CommandError.failed(message)) }
        }
        onChange?()
    }

    /// Asks the helper to start the new editor after it installs, then quits.
    public func restart() throws {
        guard let staged else { throw CommandError.failed("Update: nothing is waiting to be installed (update.install)") }
        guard let engine = session.uiApp?.engine else { throw CommandError.failed("Update: restarting needs the editor's window") }
        FileManager.default.createFile(atPath: staged.relaunchFlag, contents: Data())
        engine.quit(reason: "restarting to install Acro \(staged.version)")
    }
}

@MainActor
public enum EditorUpdateCommands {
    public static let all: [any EditorCommand.Type] = [UpdateCheckCommand.self, UpdateInstallCommand.self, UpdateRestartCommand.self]
}

public enum UpdateCheckCommand: EditorDeferredCommand {
    public typealias Result = EngineUpdateStatus
    public static let id: CommandID = "update.check"
    public static let title = "Check for Updates"
    public static let doc = """
        Looks up the latest published Acro release (GitHub Releases) and reports whether it is newer than this \
        editor, its notes, and whether `update.install` can install it here (an editor built from source is \
        told to update its checkout instead). Changes nothing. See docs/Updating.md.
        """
    public static let isReadOnly = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func start(_ arguments: NoArguments, in session: EditorSession) throws -> CommandFuture<EngineUpdateStatus> {
        session.updater.check()
    }
}

public enum UpdateInstallCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Required (MCP): it downloads and installs a new editor.
        public var confirm: Bool?
        public init(confirm: Bool? = nil) { self.confirm = confirm }
    }
    public typealias Result = EngineUpdateStatus
    public static let id: CommandID = "update.install"
    public static let title = "Install Update"
    public static let doc = """
        Downloads the latest Acro release's archive for this platform, checks it against the release's \
        SHA256SUMS.txt, unpacks it next to this install and arranges for it to replace this editor when the \
        editor quits (update.restart quits and starts the new one now). Only for editors installed from a \
        release archive (update.check says whether this one can). Projects are untouched. Needs `confirm: true`.
        """
    public static let isDestructive = true
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.updater.install == nil ? session.updater.cannotInstallReason : nil
    }
    public static func isAvailable(in session: EditorSession) -> Bool { session.updater.install != nil }
    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<EngineUpdateStatus> {
        session.updater.installLatest()
    }
}

public enum UpdateRestartCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Required (MCP): the editor quits.
        public var confirm: Bool?
        public init(confirm: Bool? = nil) { self.confirm = confirm }
    }
    public static let id: CommandID = "update.restart"
    public static let title = "Restart to Update"
    public static let doc = """
        Quits the editor and starts the version update.install downloaded once it is installed. Unsaved scene \
        changes are kept for recovery, as on any quit. Available once update.install has finished. Needs `confirm: true`.
        """
    public static let isDestructive = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.updater.staged != nil && session.uiApp?.engine != nil }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.updater.staged == nil ? "no update is waiting (update.install)" : session.uiApp?.engine == nil ? "it needs the editor's window" : nil
    }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> NoResult {
        try session.updater.restart()
        return NoResult()
    }
}

/// `Editor --update [--check]`: the same as update.check / update.install, without a window.
/// `--update` installs right after the command exits (no editor is waiting to quit); close any
/// open editor from this install first.
public enum EditorUpdateCLI {
    public static let usage = """
        Usage: Editor --update [--check]

        Looks up the latest published Acro release. --check only reports it (exit status 0 when this editor
        is up to date, 10 when a newer release exists). Without --check, downloads this platform's archive,
        checks it against the release's SHA256SUMS.txt and installs it over this editor as soon as the command
        exits (only for editors installed from a release archive; quit the editor first). See docs/Updating.md.
        """

    public static func handles(_ arguments: [String]) -> Bool { arguments.first == "--update" }

    public static func run(_ arguments: [String]) -> Int32 {
        let rest = Array(arguments.dropFirst())
        if rest.contains("--help") || rest.contains("-h") { print(usage); return 0 }
        guard rest.allSatisfy({ $0 == "--check" }) else {
            FileHandle.standardError.write(Data("Editor --update: unknown option \(rest.first { $0 != "--check" } ?? "")\n\n\(usage)\n".utf8))
            return 2
        }
        let checkOnly = rest.contains("--check")
        let client = EngineUpdateClient()
        let install = EngineInstall.current()
        func fail(_ message: String) -> Int32 {
            FileHandle.standardError.write(Data("Editor --update: \(message)\n".utf8))
            return 1
        }
        do {
            let release = try client.latestRelease()
            guard EngineUpdate.isNewer(release.version, than: EngineVersion.current) else {
                print("Acro \(EngineVersion.current) is up to date (latest release: \(release.version)).")
                return 0
            }
            print("Acro \(release.version) is available (this is \(EngineVersion.current)): \(release.pageURL)")
            if checkOnly { return 10 }
            guard let install else {
                return fail("this editor was built from source: update the checkout (git pull) and rebuild, or download a release")
            }
            if let reason = EngineUpdateInstaller.cannotInstallReason(install) { return fail(reason) }
            guard let asset = release.asset(for: install.info) else {
                return fail("the release has no \(install.info.assetName(version: release.version))")
            }
            guard let sumsAsset = release.asset(named: "SHA256SUMS.txt") else {
                return fail("the release has no SHA256SUMS.txt, so its files can't be checked")
            }
            let sums = EngineUpdate.parseChecksums(String(decoding: try client.download(sumsAsset.url, timeout: 60), as: UTF8.self))
            print("Downloading \(asset.name) (\(asset.size / 1_000_000) MB)…")
            let archive = try client.download(asset.url)
            try EngineUpdate.verify(archive, name: asset.name, sums: sums)
            print("Checksum OK. Unpacking…")
            let staged = try EngineUpdateInstaller.stage(archive, release: release, install: install)
            try EngineUpdateInstaller.startHelper(staged)
            print("Installing Acro \(release.version) into \(install.root.path) as this command exits (log: \(staged.log)).")
            return 0
        } catch {
            return fail("\(error)")
        }
    }
}
