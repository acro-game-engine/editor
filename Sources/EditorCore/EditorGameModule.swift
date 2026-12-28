import Engine
import Foundation

// The editor's game module: game code loaded from a dynamic library (see
// Sources/Engine/GameModule/GameModule.swift) and reloaded with the scene kept.
//
// Where it comes from: `--game <target | module.dylib>` or the open project's `Project.json`
// (`"game": {"target": "MyGame", "package": ".."}`), `--game` winning. A target is built with
// `swift build --target` (after the first build, usually one direct `swiftc` call instead: see
// GameModuleFastBuild.swift) and its objects, with its library targets', linked into a module
// (`GameModuleBuilder`); a library is loaded as it is (after its `buildCommand`, if any).
//
// Loading registers the module's components with `ComponentRegistry` and the Add Component
// catalog and turns any of the scene's `UnresolvedComponents` with those names into real
// components. Its systems are added to the world when play starts and removed on stop.
//
// Reloading ("Reload Game Code", `game.reload`):
// 1. Build (in the background; the editor keeps running) and link the new module, then load it
//    under a unique name. A failure stops here: the old module keeps running, the build's errors
//    go to the console.
// 2. Take the old module out: its `willUnload` hook saves its non-ECS state; its systems leave
//    the world, and every component of its types, in the live world, (while playing) in the
//    play-mode snapshot and in the undo history, is serialized through the registry into JSON
//    (`World.detachComponents(named:)`, `UndoStack.detachComponents(named:)`); its types are
//    unregistered. Entities, handles, ids, hierarchy, other components and the play state stay
//    as they are.
// 3. Register the new module's types and decode the JSON back
//    (`World.resolveUnresolvedComponents(defaults:)`, `UndoStack.resolveDetachedComponents`):
//    fields that are new take the default component's values, removed fields are dropped, a
//    field whose type changed is reset. Components whose type is gone stay JSON (saved
//    unchanged, shown in the inspector) and are reported. The new module's `didLoad` gets the
//    saved state. While playing, the new systems are added and the game goes on.
// 4. The undo history is kept: its steps now hold values of the new types (or JSON for types
//    that are gone; undoing those puts the JSON back as unresolved components).
//
// The old library stays mapped but unused (see `LoadedGameModule`).

/// What loading or reloading a game module did (`game.reload`, `game.load`).
public struct GameReloadReport: Codable, Equatable, Sendable {
    /// The module's name.
    public var module: String
    /// Its component types and systems.
    public var components: [String]
    public var systems: [String]
    /// Component types this version added, and the ones it dropped (their data is kept as
    /// JSON: name → entities holding it).
    public var added: [String]
    public var removed: [String: Int]
    /// Components decoded back into the new types (scene and play snapshot).
    public var restored: Int
    /// Per component: fields reset to the default because the saved value no longer decodes.
    public var resetFields: [String: [String]]
    /// Per component: why it couldn't be decoded (kept as JSON).
    public var failed: [String: String]
    public var warnings: [String]
    /// Whether it was built first; build and link times (nil when not done); load (map and
    /// register) and swap (snapshot, unload, restore) times; all in seconds.
    public var built: Bool
    public var buildSeconds: Double?
    public var linkSeconds: Double?
    public var loadSeconds: Double
    public var swapSeconds: Double
    public var totalSeconds: Double
    /// Whether the game was playing (it kept playing).
    public var playing: Bool
    /// How it was built: "swiftc" (one direct compile and link of the game target) or
    /// "swift build" (then a link); nil when not built.
    public var buildMode: String?
    /// Why a build didn't take the direct `swiftc` path (no plan yet, Package.swift changed…).
    public var fastBuildSkipped: String?
    /// Library targets linked into the module with the game target.
    public var libraryTargets: [String]?
    /// Bytes of state the old module's `willUnload` handed to the new one's `didLoad` (nil: none).
    public var carriedStateBytes: Int?
    /// Component values in undo steps converted to the new types (the history is kept).
    public var undoValuesRestored: Int?
}

/// One compiler error from a failed game build: where it is and what it says.
public struct GameBuildDiagnostic: Codable, Equatable, Sendable {
    /// The source file's path, as the compiler gave it (absolute for SwiftPM builds).
    public var file: String
    /// 1-based line and column.
    public var line: Int
    public var column: Int
    public var message: String
    public var severity: Severity

    public enum Severity: String, Codable, Sendable {
        case error, warning
    }

    public init(file: String, line: Int, column: Int, message: String, severity: Severity = .error) {
        self.file = file
        self.line = line
        self.column = column
        self.message = message
        self.severity = severity
    }

    /// "Player.swift:12:5: cannot find 'speeed' in scope".
    public var summary: String {
        "\(URL(fileURLWithPath: file).lastPathComponent):\(line):\(column): \(message)"
    }

    /// Parses one "path/File.swift:12:5: error: message" line (or "warning:", when
    /// `severities` has it); nil for anything else.
    public init?(compilerLine line: String, severities: Set<Severity> = [.error]) {
        guard let match = line.firstMatch(of: /^(\S.*?):(\d+):(\d+): (error|warning): (.*)$/),
              let number = Int(match.2), let column = Int(match.3),
              let severity = Severity(rawValue: String(match.4)), severities.contains(severity) else { return nil }
        self.init(file: String(match.1), line: number, column: column, message: String(match.5), severity: severity)
    }

    private enum CodingKeys: String, CodingKey { case file, line, column, message, severity }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(file: try container.decode(String.self, forKey: .file), line: try container.decode(Int.self, forKey: .line),
                  column: try container.decode(Int.self, forKey: .column), message: try container.decode(String.self, forKey: .message),
                  severity: try container.decodeIfPresent(Severity.self, forKey: .severity) ?? .error)
    }
}

/// The game module the editor has loaded, and its reloading (see the notes above).
@MainActor
public final class EditorGameModule {
    unowned let session: EditorSession
    /// Where the module comes from; nil: no game.
    public private(set) var settings: GameModuleSettings?
    /// The folder relative paths in `settings` resolve against.
    public private(set) var baseURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    /// From `--game`: wins over a project's setting.
    public var commandLineSettings: GameModuleSettings?
    /// The loaded module, if any.
    public private(set) var loaded: LoadedGameModule?
    /// The last load or reload's report.
    public private(set) var lastReport: GameReloadReport?
    /// The last failure, cleared by a successful load.
    public private(set) var lastError: String?
    /// The last failed build's compiler errors with their locations (empty when the last
    /// failure wasn't a compile error), cleared by a successful load.
    public private(set) var lastDiagnostics: [GameBuildDiagnostic] = []
    /// Called when the module, the settings or the busy state change.
    public var onChange: (() -> Void)?

    /// The component names the loaded module registered (some may have been refused).
    private var registeredNames: [String] = []
    private var systemsInWorld = false
    private var job: ReloadJob?
    /// A reload asked for while the engine modules were being prepared for this toolchain
    /// (EngineModulesPreparation.swift): it starts when they are ready.
    private var pendingReload: (future: CommandFuture<GameReloadReport>, allowFullBuild: Bool)?
    /// The engine modules' state last seen (`observeEngineModules`).
    private var seenModulesState: EngineModulesStatus.State?
    private var watchers: [FileWatcher] = []
    /// The folders to watch while `isWatching`: the game target's, then its library targets'.
    private var watchedFolders: [URL] = []
    private var saves = GameSourceSaves()
    /// When the last build started (saves older than that are in it).
    private var lastBuildStart: Date?
    /// What the last module's `willUnload` saved, for the next module's `didLoad`.
    private var carriedState: Data?
    /// The project folder `loaded` came from: a module of another project isn't an older version
    /// of this one (`swap` unloads it whole instead of reporting its types as removed).
    private var loadedBase: URL?
    /// `--game-watch` (true) / `--no-game-watch` (false): wins over the project's `game.watch`
    /// and the editor setting.
    public var watchOverride: Bool? {
        didSet { syncWatchers() }
    }
    /// What the module's systems get; its scene requests (`loadScene`) are applied by the session.
    private(set) lazy var context = GameContext(input: session.gameInput) { [unowned self] message in session.log.info(message) }

    init(session: EditorSession) {
        self.session = session
    }

    /// Whether a module source is configured.
    public var isConfigured: Bool { settings != nil }
    /// Whether a build or reload is running (or waiting for the engine modules).
    public var isBusy: Bool { job != nil || pendingReload != nil }
    /// How far the running build is (nil: none, or it waits for the engine modules, whose own progress shows).
    public var progress: JobProgress? { job?.tracker.progress() }
    /// Whether a reload waits for the engine modules to be prepared.
    public var isWaitingForEngineModules: Bool { pendingReload != nil }
    /// Whether saving the game's sources reloads it (GameSourceWatch.swift): a target is
    /// configured and `watchOverride`, else the project's `game.watch`, else the editor setting
    /// `reloadGameOnSave` (on by default) says so.
    public var isWatching: Bool {
        settings?.target != nil && (watchOverride ?? settings?.watch ?? session.editorSettings.reloadGameOnSave)
    }

    // MARK: Configuration

    /// Sets where the module comes from (relative paths against `base`), without loading it.
    public func configure(_ settings: GameModuleSettings?, base: URL) {
        self.settings = settings
        // As a directory: `package: "."` relative to a URL without a trailing slash is its parent.
        baseURL = URL(fileURLWithPath: base.standardizedFileURL.path, isDirectory: true)
        for watcher in watchers { watcher.stop() }
        watchers = []
        watchedFolders = []
        saves.reset()
        if let target = settings?.target, let package = try? packageURL() {
            // The game target now; its library targets once a build has found them.
            watch([package.appendingPathComponent("Sources", isDirectory: true).appendingPathComponent(target, isDirectory: true)])
        }
        onChange?()
    }

    /// Watches `folders` too (while `isWatching`).
    private func watch(_ folders: [URL]) {
        let known = Set(watchedFolders.map { $0.standardizedFileURL.path })
        watchedFolders += folders.filter { !known.contains($0.standardizedFileURL.path) }
        syncWatchers()
    }

    /// Starts or stops the watchers to match `isWatching` (the settings can change any time).
    private func syncWatchers() {
        guard isWatching else {
            if !watchers.isEmpty {
                for watcher in watchers { watcher.stop() }
                watchers = []
                saves.reset()
                session.log.info("Game: no longer reloading when sources are saved")
            }
            return
        }
        guard watchers.count < watchedFolders.count else { return }  // every frame: usually nothing to do
        let watched = Set(watchers.map { $0.directory.standardizedFileURL.path })
        for folder in watchedFolders where !watched.contains(folder.standardizedFileURL.path) {
            let watcher = FileWatcher(directory: folder)
            watcher.startCollecting(interval: GameSourceSaves.pollInterval)
            watchers.append(watcher)
            session.log.info("Game: reloading when sources in \(folder.path) are saved")
        }
    }

    /// A project was opened: load its game, unless `--game` named one.
    func projectOpened(_ project: Project) {
        guard commandLineSettings == nil else { return }
        let base = project.root.standardizedFileURL
        guard let game = project.settings.game else {
            // No game in this project: don't keep the previous project's (its scripts would show
            // in the Files panel and New Script would write into its folder).
            guard settings != nil else { return }
            // While a build runs, forget the settings now; `poll` discards the build and unloads.
            if job != nil { configure(nil, base: base) } else { try? unload() }
            // Its willUnload state belongs to that project's game, not the next one.
            carriedState = nil
            return
        }
        // Same settings and same folder: already configured. Two projects can have equal settings
        // (`package: "."` and the same target name) yet be different games, so compare the folder too.
        guard game != settings || base.path != baseURL.standardizedFileURL.path else { return }
        // A build for the previous project is discarded when it finishes (`poll`), then this one's starts.
        configure(game, base: base)
        // Not built with SwiftPM (a new project, or one only ever compiled directly): compile it
        // directly against the editor's modules in the background, which takes seconds; when
        // that isn't possible stay configured (Reload Game Code builds it with SwiftPM).
        if let target = game.target, let package = try? packageURL() {
            var builder = GameModuleBuilder(packageURL: package, target: target, buildCommand: game.buildCommand)
            if (try? builder.objectFiles()) == nil {
                _ = try? reload(build: true, allowFullBuild: false)
                return
            }
            // Built before, but the sources changed since (edited while the editor was closed, or
            // in another window): linking the old objects would load old components, whose fields
            // don't match the scene. Build first (a direct compile when it can, else SwiftPM).
            builder.libraryTargets = (try? builder.describeTargets())?.libraryTargets ?? []
            if builder.sourcesChangedSinceObjects() {
                session.log.info("Game: \(target)'s sources changed since it was last built: building it")
                _ = try? reload(build: true)
                return
            }
        }
        _ = try? reload(build: false)
    }

    /// The package holding the target.
    func packageURL() throws -> URL {
        if let package = settings?.package {
            return URL(fileURLWithPath: package, relativeTo: baseURL).standardizedFileURL
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        guard let found = GameModuleBuilder.findPackage(from: baseURL) ?? GameModuleBuilder.findPackage(from: cwd) else {
            throw CommandError.failed("No Package.swift at or above \(baseURL.path): set the game's \"package\"")
        }
        return found
    }

    // MARK: Load / reload / unload

    /// Builds (with `build`, in the background), links and loads the configured module, then
    /// swaps it in (see the notes at the top of the file). Without `build` it finishes at once.
    /// A failure leaves the current module loaded.
    /// With `allowFullBuild` false only a direct compile is tried (no `swift build`); when
    /// that isn't possible the future fails, logged as a note rather than an error.
    public func reload(build: Bool = true, allowFullBuild: Bool = true) throws -> CommandFuture<GameReloadReport> {
        guard let settings else {
            throw CommandError.failed("No game module: start the editor with --game <target | library>, or set \"game\" in Project.json")
        }
        guard job == nil, pendingReload == nil else { throw CommandError.failed("The game is already being rebuilt") }
        let start = Date()
        let future = CommandFuture<GameReloadReport>()
        if build, settings.target != nil, settings.buildCommand == nil, session.engineModules.isPending {
            // Compiled against the engine modules, which are being made ready for this
            // toolchain: build once they are (`poll`).
            pendingReload = (future, allowFullBuild)
            session.log.info("Game: waiting for the engine modules to be prepared for your Swift toolchain (one time) before building")
            onChange?()
            return future
        }
        if let target = settings.target {
            var builder = GameModuleBuilder(packageURL: try packageURL(), target: target, buildCommand: settings.buildCommand)
            let output = try GameModuleLoader.uniqueCopyURL(for: URL(fileURLWithPath: "\(target).\(GameModuleLoader.libraryExtension)"))
            if build {
                session.log.info("Game: building \(target)")
                lastBuildStart = start
                updateScriptRegistry(builder)
                let builder = builder
                startJob(future: future, start: start, output: output) { job in
                    let result = builder.buildModule(to: output, allowFull: allowFullBuild)
                    if !allowFullBuild, case .unsupported? = result.error {
                        job.skipped = result.fallbackReason
                        return
                    }
                    job.build = result.build
                    job.link = result.link
                    job.mode = result.mode
                    job.fastBuildSkipped = result.fallbackReason
                    job.libraryTargets = (try? builder.describeTargets())?.libraryTargets
                    job.folders = (try? builder.describeTargets())?.folders.values.sorted()
                    if let error = result.error {
                        if case .buildFailed = error { return }  // reported from `build`
                        job.error = error.description
                        return
                    }
                    if builder.engineChangedSinceHostBuilt() { job.error = GameModuleError.engineChanged.description }
                }
                return future
            }
            let link: GameModuleBuilder.StepResult
            let targets = try? builder.describeTargets()
            builder.libraryTargets = targets?.libraryTargets ?? []
            do { link = try builder.link(to: output) } catch { throw fail(error) }
            let outcome = ReloadJob.Outcome(output: output, link: link)
            outcome.libraryTargets = targets?.libraryTargets
            outcome.folders = targets?.folders.values.sorted()
            finish(future, outcome: outcome, start: start)
            return future
        }
        guard let library = settings.library else { throw CommandError.failed("The game setting names neither a target nor a library") }
        let url = URL(fileURLWithPath: library, relativeTo: baseURL).standardizedFileURL
        if build, let command = settings.buildCommand {
            session.log.info("Game: building (\(command.joined(separator: " ")))")
            let folder = baseURL
            startJob(future: future, start: start, output: url, copy: true) { job in
                job.build = GameModuleBuilder.run(command, in: folder)
            }
            return future
        }
        finish(future, outcome: .init(output: url, copy: true), start: start)
        return future
    }

    /// Regenerates the target's `ScriptRegistry.generated.swift` (its `Script` types, registered
    /// without the entry point: ScriptRegistry.swift) and logs the scripts it had to leave out.
    /// Returns the update, nil when it failed (logged; the build goes on with the old file).
    @discardableResult
    func updateScriptRegistry(_ builder: GameModuleBuilder) -> ScriptRegistry.Update? {
        do {
            let update = try builder.updateScriptRegistry()
            if update.changed, let file = update.file {
                session.log.info("Game: \(file.lastPathComponent) registers \(update.scan.scripts.isEmpty ? "no scripts" : update.scan.scripts.joined(separator: ", "))")
            }
            for skipped in update.scan.skipped { session.log.warning("Game: script not registered: \(skipped)") }
            return update
        } catch {
            session.log.warning("Game: couldn't write \(ScriptRegistry.fileName): \(error.localizedDescription)")
            return nil
        }
    }

    /// Takes the module out (its components stay in the scene as JSON) and forgets the settings.
    public func unload() throws {
        guard job == nil else { throw CommandError.failed("The game is being rebuilt") }
        if let loaded {
            session.onWillReplaceWorld?()
            carriedState = saveState(of: loaded) ?? carriedState
            try detach(loaded)
            self.loaded = nil
            loadedBase = nil
            session.log.info("Game: unloaded \(loaded.module.name)")
        }
        configure(nil, base: baseURL)
        session.changed()
    }

    /// The editor's play host (EditorPlayHostChild.swift): maps the library the editor has
    /// loaded (`url`, the editor's own copy: no second copy, so backtraces name the same file)
    /// and registers it, as a prebuilt module that never rebuilds or watches.
    func loadForPlayHost(_ url: URL) throws -> GameReloadReport {
        let settings = GameModuleSettings(library: url.path)
        commandLineSettings = settings
        // A reload keeps the base: the same game (its willUnload state carries over).
        configure(settings, base: loaded == nil ? url.deletingLastPathComponent() : baseURL)
        let new = try GameModuleLoader.load(url, copy: false)
        let report = try swap(to: new)
        lastReport = report
        return report
    }

    /// Called every frame: finishes a background build, and starts one for watched changes.
    func poll() {
        observeEngineModules()
        if let pending = pendingReload, !session.engineModules.isPending {
            pendingReload = nil
            do {
                try reload(build: true, allowFullBuild: pending.allowFullBuild).onFinish { result in
                    switch result {
                    case .success(let report): pending.future.resolve(report)
                    case .failure(let error): pending.future.fail(error)
                    }
                }
            } catch {
                pending.future.fail(error)
            }
            onChange?()
        }
        if let job, job.isDone {
            self.job = nil
            if job.outcome.build?.succeeded == true, job.outcome.error == nil { job.tracker.finish(session.jobDurations) }
            if job.settings != settings || job.base.path != baseURL.path {
                // Built for the project that was open when it started: don't load it into this one.
                session.log.info("Game: discarded a build for the previously open project")
                job.future.fail(CommandError.failed("Another project was opened while the game was building"))
                if settings == nil, loaded != nil { try? unload() }
                else if settings != nil { _ = try? reload(build: true, allowFullBuild: false) }
            } else {
                finish(job.future, outcome: job.outcome, start: job.start)
            }
            onChange?()
        }
        syncWatchers()
        let now = Date()
        // (The generated script registry, written by the reload itself, isn't a game source.)
        for watcher in watchers { saves.note(watcher.takeChanges(), in: watcher.directory, at: now) }
        if saves.shouldReload(at: now, busy: job != nil || session.batch != nil, lastBuildStart: lastBuildStart) {
            session.log.info("Game: sources saved, reloading")
            _ = try? session.commands.start(GameReloadCommand.self, .init())
        }
    }

    /// Logs the engine modules' preparation as it changes (each window's console).
    private func observeEngineModules() {
        let status = session.engineModules.status
        guard status.state != seenModulesState else { return }
        let previous = seenModulesState
        seenModulesState = status.state
        switch status.state {
        case .preparing:
            session.log.info("Engine modules: \(status.message ?? "built with another toolchain"). Preparing them for your Swift toolchain (\(status.localToolchain ?? "")), one time, in the background: a few minutes")
        case .ready where previous == .preparing:
            let seconds = status.seconds.map { String(format: " in %.0f s", $0) } ?? ""
            session.log.info("Engine modules: ready for your Swift toolchain (built\(seconds), \(status.modules ?? ""))")
        case .failed, .unavailable:
            session.log.error("Engine modules: \(status.problemText)")
        default:
            break
        }
        onChange?()
    }

    private func startJob(future: CommandFuture<GameReloadReport>, start: Date, output: URL, copy: Bool = false,
                          _ work: @escaping @Sendable (ReloadJob.Outcome) -> Void) {
        let job = ReloadJob(future: future, start: start, outcome: ReloadJob.Outcome(output: output, copy: copy),
                            settings: settings, base: baseURL,
                            tracker: JobTracker(title: "Building game code", key: "game", project: baseURL.path, durations: session.jobDurations, start: start))
        self.job = job
        onChange?()
        let outcome = job.outcome
        DispatchQueue.global(qos: .userInitiated).async {
            job.tracker.observing { work(outcome) }
            job.markDone()
        }
    }

    /// After building and linking: load, swap, report.
    private func finish(_ future: CommandFuture<GameReloadReport>, outcome: ReloadJob.Outcome, start: Date) {
        if let skipped = outcome.skipped {
            let modules = session.engineModules.status
            if modules.isProblem {
                // Not a "build it later": game code can't be compiled until the toolchain is fixed.
                lastError = modules.problemText
                lastDiagnostics = []
                onChange?()
                future.fail(CommandError.failed(modules.problemText))
                return
            }
            let reason = skipped.split(separator: "\n").first.map(String.init) ?? skipped
            session.log.info("Game: not built yet; Reload Game Code builds it (\(reason))")
            future.fail(CommandError.failed("Not built: \(reason)"))
            return
        }
        if let build = outcome.build, !build.succeeded {
            future.fail(fail(GameModuleError.buildFailed(build.output), buildOutput: build.output))
            return
        }
        if let error = outcome.error {
            future.fail(fail(CommandError.failed(error)))
            return
        }
        do {
            let loadStart = Date()
            let new = try GameModuleLoader.load(outcome.output, copy: outcome.copy)
            let loadSeconds = Date().timeIntervalSince(loadStart)
            var report = try swap(to: new)
            report.built = outcome.build != nil
            report.buildSeconds = outcome.build?.seconds
            report.linkSeconds = outcome.link?.seconds
            report.loadSeconds = loadSeconds
            report.totalSeconds = Date().timeIntervalSince(start)
            report.buildMode = outcome.build == nil ? nil : outcome.mode == .swiftc ? "swiftc" : "swift build"
            report.fastBuildSkipped = outcome.fastBuildSkipped
            report.libraryTargets = outcome.libraryTargets
            if let folders = outcome.folders { watch(folders.map { URL(fileURLWithPath: $0, isDirectory: true) }) }
            lastReport = report
            lastError = nil
            lastDiagnostics = []
            log(report)
            // A scene that failed to open (its components didn't match the code then) may open now.
            session.retryFailedSceneOpen()
            future.resolve(report)
        } catch {
            future.fail(fail(error))
        }
    }

    /// Logs a failure (build errors line by line) and returns the error to fail with.
    private func fail(_ error: any Error, buildOutput: String? = nil) -> any Error {
        if let buildOutput {
            let errors = Self.compilerErrors(in: buildOutput)
            let lines = buildOutput.split(separator: "\n").map { Self.strippingEscapes(String($0)) }
            for line in errors.isEmpty ? Array(lines.suffix(30)) : errors { session.log.error(line) }
            let diagnostics = errors.compactMap { GameBuildDiagnostic(compilerLine: $0) }
            let summary = Self.buildFailureMessage(errors: errors, diagnostics: diagnostics, oldCodeRunning: loaded != nil)
            lastError = summary
            lastDiagnostics = diagnostics
            onChange?()
            return CommandError.failed(summary)
        }
        let message = (error as? GameModuleError)?.description ?? (error as? CommandError)?.description ?? "\(error)"
        lastError = message
        lastDiagnostics = []
        onChange?()
        return CommandError.failed(loaded == nil ? message : message + " (the old game code keeps running)")
    }

    /// A failed build, for the console, the script editor and `game.reload`'s caller: the count
    /// and the first errors with their file and line, so the fix doesn't need the full log.
    static func buildFailureMessage(errors: [String], diagnostics: [GameBuildDiagnostic], oldCodeRunning: Bool,
                                    limit: Int = 5) -> String {
        let count = max(errors.count, 1)
        var message = "Build failed with \(count) error\(count == 1 ? "" : "s")"
        if oldCodeRunning { message += "; the old game code keeps running" }
        let shown = diagnostics.isEmpty ? errors.map { $0.replacingOccurrences(of: "error: ", with: "") } : diagnostics.map(\.summary)
        if shown.isEmpty { return message + " (see the console for the build output)" }
        message += ":\n" + shown.prefix(limit).map { "  " + $0 }.joined(separator: "\n")
        if shown.count > limit { message += "\n  … and \(shown.count - limit) more (see the console)" }
        return message
    }

    /// The compiler's diagnostics in build output ("file.swift:12:5: error: …"), once each
    /// (the swift-build backend repeats them), terminal colors removed; else lines with "error:".
    static func compilerErrors(in output: String) -> [String] {
        let lines = output.split(separator: "\n").map { strippingEscapes(String($0)).trimmingCharacters(in: .whitespaces) }
        var seen = Set<String>()
        let diagnostics = lines.filter { line in
            line.range(of: #"^\S.*:\d+:\d+: error: "#, options: .regularExpression) != nil && seen.insert(line).inserted
        }
        return diagnostics.isEmpty ? lines.filter { $0.contains("error:") && seen.insert($0).inserted } : diagnostics
    }

    nonisolated static func strippingEscapes(_ line: String) -> String {
        line.replacingOccurrences(of: "\u{1B}\\[[0-9;]*m|\u{1B}\\]8;;[^\u{1B}]*\u{1B}\\\\", with: "", options: .regularExpression)
    }

    private func log(_ report: GameReloadReport) {
        var parts = ["\(report.components.count) components", "\(report.systems.count) systems"]
        if let libraries = report.libraryTargets, !libraries.isEmpty { parts.append("with \(libraries.joined(separator: ", "))") }
        if let build = report.buildSeconds { parts.append(String(format: "%@ %.2f s", report.buildMode ?? "build", build)) }
        if let link = report.linkSeconds { parts.append(String(format: "link %.2f s", link)) }
        parts.append(String(format: "load %.0f ms, swap %.0f ms, total %.2f s", report.loadSeconds * 1000, report.swapSeconds * 1000,
                            report.totalSeconds))
        session.log.info("Game: loaded \(report.module) (\(parts.joined(separator: ", ")))")
        if let reason = report.fastBuildSkipped, report.built {
            let lines = reason.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let detail = lines.count > 1 ? " " + (lines.dropFirst().first { $0.contains("error") } ?? lines[1]) : ""
            session.log.info("Game: built with swift build: \(lines.first ?? "")\(detail)")
        }
        for (name, count) in report.removed.sorted(by: { $0.key < $1.key }) {
            session.log.warning("Game: component \(name) no longer exists; \(count) entit\(count == 1 ? "y keeps" : "ies keep") its data as JSON")
        }
        for (name, fields) in report.resetFields.sorted(by: { $0.key < $1.key }) {
            session.log.warning("Game: \(name) fields reset to defaults (their type changed): \(fields.joined(separator: ", "))")
        }
        for (name, reason) in report.failed.sorted(by: { $0.key < $1.key }) {
            session.log.warning("Game: couldn't restore \(name) (kept as JSON): \(reason)")
        }
        for warning in report.warnings { session.log.warning("Game: \(warning)") }
    }

    // MARK: Swapping

    /// Takes the loaded module out and puts `new` in (steps 2–4 in the notes).
    private func swap(to new: LoadedGameModule) throws -> GameReloadReport {
        let start = Date()
        session.onWillReplaceWorld?()
        // Out-of-process play: edits made here go to the game before its types change.
        session.playHost?.sendEdits()
        // New code is about to run: unsaved work goes to disk first.
        session.recovery?.checkpoint()
        defer { session.recovery?.invalidate() }
        var old = loaded
        var oldNames = Set(registeredNames)
        if let previous = old, let loadedBase, loadedBase.standardizedFileURL.path != baseURL.standardizedFileURL.path {
            // Another project's game (the project changed while it was loaded): take it out whole.
            // Its types aren't "removed" from this game, and its willUnload state isn't this game's.
            try detach(previous)
            session.log.info("Game: unloaded \(previous.module.name) (\(loadedBase.lastPathComponent)'s game)")
            old = nil
            oldNames = []
            carriedState = nil
        }
        if let old {
            carriedState = saveState(of: old) ?? carriedState
            try detach(old)
        }

        var warnings: [String] = []
        var names: [String] = []
        for component in new.module.components {
            if let existing = ComponentRegistry.type(named: component.name), ObjectIdentifier(existing) != ObjectIdentifier(component.type) {
                warnings.append("component name '\(component.name)' is taken by \(existing); \(component.type) skipped")
                continue
            }
            guard !names.contains(component.name) else { continue }
            ComponentRegistry.register(component.type)
            let make = component.makeDefault
            EditorComponentCatalog.register(named: component.name, make: make)
            names.append(component.name)
            // Its icon (ABI 1.2; older modules have none and get the fallback).
            if let icon = new.module.componentIcons[component.name] {
                do { try EditorIcons.register(icon, forComponent: component.name) } catch {
                    warnings.append("icon of \(component.name): \(error)")
                }
            }
        }
        loaded = new
        loadedBase = baseURL
        registeredNames = names
        AssetChoices.resetCaches()

        // Decode the JSON back, in the scene and in the play-mode snapshot.
        let defaults: (String) -> (any Component)? = { EditorComponentCatalog.makeDefault(named: $0) }
        var resolve = session.world.resolveUnresolvedComponents(defaults: defaults)
        try session.transformPlaySnapshot { world in
            let report = world.resolveUnresolvedComponents(defaults: defaults)
            resolve.resolved += report.resolved
            resolve.resetFields.merge(report.resetFields) { $0.union($1) }
            resolve.failures.merge(report.failures) { first, _ in first }
        }
        let undoRestored = session.undo.resolveDetachedComponents(defaults: defaults)
        // Non-ECS state from the previous version (statics, caches), after the types are back.
        let state = carriedState
        if let restore = new.module.restoreState {
            restore(state)
            carriedState = nil
        }
        if session.isPlaying { addSystems() }

        let unresolved = session.world.unresolvedComponentCounts()
        let removed = oldNames.subtracting(names).reduce(into: [String: Int]()) { $0[$1] = unresolved[$1] ?? 0 }
        session.changed()
        onChange?()
        return GameReloadReport(
            module: new.module.name, components: names, systems: new.module.systems.map(\.name),
            added: names.filter { !oldNames.contains($0) }, removed: removed, restored: resolve.resolved,
            resetFields: resolve.resetFields.mapValues { $0.sorted() }, failed: resolve.failures, warnings: warnings,
            built: false, buildSeconds: nil, linkSeconds: nil, loadSeconds: 0, swapSeconds: Date().timeIntervalSince(start),
            totalSeconds: 0, playing: session.isPlaying,
            carriedStateBytes: new.module.restoreState != nil ? state?.count : nil,
            undoValuesRestored: old != nil ? undoRestored : nil)
    }

    /// The module's `willUnload` state, or nil (none, or it failed: logged).
    private func saveState(of module: LoadedGameModule) -> Data? {
        guard let save = module.module.saveState else { return nil }
        do {
            return try save()
        } catch {
            session.log.warning("Game: \(module.module.name)'s willUnload state didn't encode: \(error)")
            return nil
        }
    }

    /// Removes `module`'s systems and moves its components into JSON everywhere; unregisters
    /// its types. On failure (a component that doesn't encode) nothing changes.
    private func detach(_ module: LoadedGameModule) throws {
        // Client worlds hold the module's types too: network play ends first.
        session.endNetPlay(reason: "game code reloaded")
        let names = Set(registeredNames)
        // Encode everything before changing anything.
        let world = session.world
        do {
            try session.transformPlaySnapshot { try $0.detachComponents(named: names) }
        } catch {
            throw CommandError.failed("Couldn't serialize the play-mode snapshot's game components: \(error)")
        }
        do {
            try world.detachComponents(named: names)
        } catch {
            try? session.transformPlaySnapshot { $0.resolveUnresolvedComponents(defaults: { EditorComponentCatalog.makeDefault(named: $0) }) }
            throw CommandError.failed("Couldn't serialize the scene's game components: \(error)")
        }
        // The history's values of those types go to JSON too; one that doesn't encode costs the history.
        do {
            try session.undo.detachComponents(named: names)
        } catch {
            clearUndoHistory(because: "a step's \(names.sorted().joined(separator: ", ")) value didn't encode: \(error)")
        }
        if systemsInWorld {
            module.module.removeSystems(from: world)
            systemsInWorld = false
        }
        ComponentRegistry.unregister(names)
        EditorComponentCatalog.unregister(names)
        VisualScriptNodes.unregister(owner: module.module.scriptNodeOwner)
        EditorIcons.unregister(names)
        registeredNames = []
    }

    private func clearUndoHistory(because reason: String) {
        let undo = session.undo
        let dirty = undo.isDirty
        undo.clear()
        if dirty { undo.markUnsaved() }
        session.log.warning("Game: undo history cleared (\(reason))")
    }

    // MARK: Play mode

    /// Play started: the module's systems join the world.
    func addSystems() {
        // Out-of-process play: the game's process has the systems; a reload while playing
        // swaps the new code in there too.
        if let host = session.playHost {
            if let loaded { session.reloadPlayHostModule(host, loaded.loadedURL) }
            return
        }
        guard let loaded, !systemsInWorld else { return }
        session.recovery?.checkpoint()
        for warning in loaded.module.addSystems(to: session.world, context: context) { session.log.warning("Game: \(warning)") }
        systemsInWorld = true
    }

    /// Play stopped: they leave it.
    func removeSystems() {
        guard let loaded, systemsInWorld else { return }
        loaded.module.removeSystems(from: session.world)
        systemsInWorld = false
    }

    // MARK: Info

    /// `game.info`'s answer.
    public var info: GameInfoResult {
        GameInfoResult(
            configured: settings != nil, settings: settings, loaded: loaded != nil, module: loaded?.module.name,
            summary: loaded?.module.summary, components: registeredNames, systems: loaded?.module.systems.map(\.name) ?? [],
            library: loaded?.sourceURL.path, busy: isBusy, progress: progress ?? session.gameExport.progress, lastError: lastError,
            diagnostics: lastDiagnostics.isEmpty ? nil : lastDiagnostics, lastReport: lastReport,
            unresolved: session.world.unresolvedComponentCounts())
    }
}

/// A background build and link; `markDone` from the worker, read on the main actor.
private final class ReloadJob: @unchecked Sendable {
    /// What the worker produced. Written by the worker only, before `markDone`.
    final class Outcome: @unchecked Sendable {
        let output: URL
        let copy: Bool
        var build: GameModuleBuilder.StepResult?
        var link: GameModuleBuilder.StepResult?
        var error: String?
        var mode: GameModuleBuildOutcome.Mode = .swiftBuild
        var fastBuildSkipped: String?
        var libraryTargets: [String]?
        /// The game's targets' source folders (for `watch`).
        var folders: [String]?
        /// Why a direct-only build didn't run (`reload(allowFullBuild: false)`).
        var skipped: String?

        init(output: URL, link: GameModuleBuilder.StepResult? = nil, copy: Bool = false) {
            self.output = output
            self.link = link
            self.copy = copy
        }
    }

    let future: CommandFuture<GameReloadReport>
    let start: Date
    let outcome: Outcome
    /// The game and folder it was started for (another project may be open when it finishes).
    let settings: GameModuleSettings?
    let base: URL
    let tracker: JobTracker
    private let lock = NSLock()
    private var done = false

    init(future: CommandFuture<GameReloadReport>, start: Date, outcome: Outcome, settings: GameModuleSettings?, base: URL, tracker: JobTracker) {
        self.tracker = tracker
        self.future = future
        self.start = start
        self.outcome = outcome
        self.settings = settings
        self.base = base
    }

    var isDone: Bool { lock.withLock { done } }
    func markDone() { lock.withLock { done = true } }
}

/// `game.info`'s result.
public struct GameInfoResult: Codable, Equatable, Sendable {
    /// Whether a module source is set (`--game`, Project.json, `game.load`), and which.
    public var configured: Bool
    public var settings: GameModuleSettings?
    /// Whether a module is loaded; its name, summary, components and systems.
    public var loaded: Bool
    public var module: String?
    public var summary: String?
    public var components: [String]
    public var systems: [String]
    /// The library that was loaded.
    public var library: String?
    /// Whether a build or reload is running.
    public var busy: Bool
    /// How far that build is, or a running game.build.
    public var progress: JobProgress?
    public var lastError: String?
    /// The last failed build's compiler errors with file, line and column (nil: none).
    public var diagnostics: [GameBuildDiagnostic]?
    public var lastReport: GameReloadReport?
    /// Components the scene holds as JSON because their type isn't loaded: name → entities.
    public var unresolved: [String: Int]
}

extension EditorSession {
    /// Applies `body` to the play-mode snapshot, through a scratch world, while playing.
    func transformPlaySnapshot(_ body: (World) throws -> Void) throws {
        guard let snapshot = playSnapshot else { return }
        let scratch = World()
        scratch.restore(snapshot)
        try body(scratch)
        playSnapshot = scratch.snapshot()
    }
}
