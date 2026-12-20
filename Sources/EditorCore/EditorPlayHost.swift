import Engine
import Foundation
#if canImport(Darwin)
import Darwin
#elseif os(Windows)
import ucrt
#elseif canImport(Glibc)
import Glibc
#endif

// Out-of-process play mode (phase 1): game code runs in a child process, so a crash in it (a
// trap, `fatalError`, a bad pointer, an infinite loop) ends that process and not the editor.
//
// On Play the editor starts its own executable as `Editor --play-host` (the same engine build by
// construction, so the game module the editor loaded links against it as it does in the editor)
// and sends it the scene as it is at Play (saved with its entity ids), the project folder and the
// path of the module the editor has mapped (EditorPlayHostChild.swift). The child plays it with an
// `EditorSession` of its own, which runs the same play-mode code as in-process play.
//
// The editor's world becomes a mirror while playing: the edit snapshot is taken as for
// in-process play and restored on Stop. Every editor frame sends one `tick` (real dt; the child
// applies pause and time scale as `EditorSession.tick` does) with the input the Game view
// forwarded, and the child answers with a frame: the world's change (EngineNet's
// `WorldMirrorSource`/`WorldMirrorTarget`, every entity and component type, entities matched by
// `EntityID`), the play state and the game UI layer's values and shown layouts. The editor waits a
// few milliseconds for it, so a fast game is shown in the same editor frame (no added frame of
// latency); a slower one is shown when it arrives (at most one tick in flight, dt accumulates).
//
// Play commands run in the child (`forwardedCommands`: play.step, input.inject…), synchronously:
// the editor waits for the reply, applying the frames that come before it.
//
// Crashes: the child's stdout closing (or its exit) while playing, or no message for
// `EditorSettings.playWatchdogSeconds` while the editor waits for one (then the child gets
// SIGUSR1, which it turns into an abort on its main thread so its crash report shows where it
// was stuck, then SIGKILL), ends play: the edit snapshot comes back and the session reports a
// `PlayCrashReport` (the signal or exit status, the runtime's message from stderr, the crash
// report's backtrace with the game module's frames symbolicated by `atos` on macOS) through
// `EditorSession.onPlayCrash`; commands waiting on the child fail with it.

/// How the editor starts its play host: `executable --play-host` by default.
public struct PlayHostLauncher: Sendable {
    public var executable: URL
    public var arguments: [String]
    /// Added to the editor's environment.
    public var environment: [String: String]

    public init(executable: URL, arguments: [String] = ["--play-host"], environment: [String: String] = [:]) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
    }

    /// This process's executable (the editor's), when it can be found.
    public static var currentExecutable: PlayHostLauncher? {
        guard let url = Bundle.main.executableURL?.resolvingSymlinksInPath(),
              FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
        return PlayHostLauncher(executable: url)
    }
}

/// Why out-of-process play ended without Stop, for the "Game crashed" dialog, the console and
/// the play commands that were waiting.
public struct PlayCrashReport: Codable, Equatable, Sendable, Error, CustomStringConvertible {
    /// "signal", "exit", "hang" or "start".
    public var kind: String
    /// One line: "SIGTRAP: a Swift runtime trap (fatalError, failed precondition, force-unwrapped nil…)".
    public var reason: String
    public var signal: Int32?
    public var exitStatus: Int32?
    /// The game frame it got to.
    public var frame: Int
    /// What the runtime or the game said last ("Fatal error: …" from stderr), if anything.
    public var message: String?
    /// The backtrace's frames in the game module, symbolicated where possible (macOS: `atos`),
    /// innermost first.
    public var gameFrames: [String]
    /// The whole backtrace (Swift symbols demangled).
    public var backtrace: [String]
    /// The child's last lines on stderr.
    public var output: [String]
    /// The engine crash report file, when the child wrote one.
    public var reportFile: String?

    public var description: String { "Game crashed: \(reason)" + (message.map { " (\($0))" } ?? "") }

    /// Everything, as text (the dialog's Copy Report).
    public var text: String {
        var text = "Game crashed: \(reason)\n"
        if let message { text += "\(message)\n" }
        text += "Game frame: \(frame)\n"
        if !gameFrames.isEmpty { text += "\nGame code:\n" + gameFrames.map { "  \($0)\n" }.joined() }
        if !backtrace.isEmpty { text += "\nBacktrace:\n" + backtrace.map { "  \($0)\n" }.joined() }
        if !output.isEmpty { text += "\nOutput (last lines):\n" + output.map { "  \($0)\n" }.joined() }
        if let reportFile { text += "\nCrash report: \(reportFile)\n" }
        return text
    }
}

/// Numbers of an out-of-process play session (`play.state`'s `host`).
public struct PlayHostStats: Codable, Equatable, Sendable {
    /// Frames received, and bytes from the child (all messages; and the mirror's part).
    public var frames = 0
    public var bytes = 0
    public var mirrorBytes = 0
    /// The last frame's mirror bytes, and the largest after the first (full) one.
    public var lastFrameBytes = 0
    public var maxFrameBytes = 0
    public var firstFrameBytes = 0
    /// Seconds from sending a tick to applying its frame: last, mean and max.
    public var lastRoundTrip = 0.0
    public var meanRoundTrip = 0.0
    public var maxRoundTrip = 0.0
    /// Ticks whose frame arrived in the same editor frame (no added latency) and later.
    public var sameFrame = 0
    public var nextFrame = 0
    /// Seconds from Play to the first frame (child start, module, project and scene).
    public var startSeconds = 0.0
}

/// What the stdout and stderr reader threads hand the main thread.
final class PlayHostInbox: @unchecked Sendable {
    enum Event {
        case message(UInt8, Data)
        case closed
    }

    private let condition = NSCondition()
    private var events: [Event] = []
    private var newOutput: [String] = []
    private var tail: [String] = []
    private var outputClosed = false
    private var partial = Data()

    func push(_ event: Event) {
        condition.lock()
        events.append(event)
        condition.broadcast()
        condition.unlock()
    }

    /// stderr bytes: split into lines.
    func pushOutput(_ data: Data?) {
        condition.lock()
        defer { condition.broadcast(); condition.unlock() }
        guard let data, !data.isEmpty else {
            if !partial.isEmpty { add(String(decoding: partial, as: UTF8.self)) }
            partial = Data()
            outputClosed = true
            return
        }
        partial.append(data)
        while let newline = partial.firstIndex(of: 10) {
            add(String(decoding: partial[partial.startIndex..<newline], as: UTF8.self))
            partial = Data(partial[partial.index(after: newline)...])
        }
    }

    private func add(_ line: String) {
        newOutput.append(line)
        tail.append(line)
        if tail.count > 200 { tail.removeFirst(tail.count - 200) }
    }

    /// The events so far; waits until `deadline` for one when there are none.
    func take(waitingUntil deadline: Date? = nil) -> [Event] {
        condition.lock()
        defer { condition.unlock() }
        if let deadline {
            while events.isEmpty, Date() < deadline { _ = condition.wait(until: deadline) }
        }
        defer { events.removeAll() }
        return events
    }

    func takeOutput() -> [String] {
        condition.lock()
        defer { newOutput.removeAll(); condition.unlock() }
        return newOutput
    }

    var outputTail: [String] {
        condition.lock()
        defer { condition.unlock() }
        return tail
    }

    /// Waits until stderr closed (the child exited), at most `timeout` seconds.
    func waitForOutputEnd(timeout: Double) {
        let deadline = Date().addingTimeInterval(timeout)
        condition.lock()
        while !outputClosed, Date() < deadline { _ = condition.wait(until: deadline) }
        condition.unlock()
    }
}

/// The editor's side of one out-of-process play session (see the notes at the top).
@MainActor
public final class EditorPlayHost {
    /// Play commands that run in the child (their results come from its session).
    public static let forwardedCommands: Set<CommandID> = [
        PlayStepCommand.id, InputInjectCommand.id, InputClearCommand.id, InputStateCommand.id, "input.action", "input.gamepad",
    ]
    /// How long a tick waits for its frame before the editor goes on with its own frame.
    public static var sameFrameBudget = 0.006

    public let process: Process
    unowned let session: EditorSession
    private let toChild: FileHandle
    private let inbox = PlayHostInbox()
    /// Where the child's crash report goes.
    let crashFolder: URL
    let mirror: WorldMirrorTarget
    /// Seconds without a message, while one is expected, before the child counts as hung.
    public var watchdog: Double
    /// The child's answer to `start` (its pid, the module it mapped and where).
    private(set) var ready: PlayHostReady?
    /// The child's play state as of its last frame.
    public private(set) var state: PlayStateResult?
    /// The game captured the mouse.
    public private(set) var mouseCaptured = false
    public private(set) var stats = PlayHostStats()
    /// Set once the child crashed, hung or exited (the session ends play).
    public private(set) var crash: PlayCrashReport?
    /// The game UI layer's state as of the last frame that changed it.
    private(set) var ui: PlayHostUIState?
    private(set) var uiChanged = false

    private let launched = Date()
    private var lastHeard = Date()
    private var startPending = true
    private var ticksInFlight = 0
    private var tickSent: Date?
    private var pendingDT = 0.0
    private var pendingEvents: [InputEvent] = []
    private var lastScreenSize: Vec2?
    private var nextID = 1
    private var replies: [Int: PlayHostReply] = [:]
    private var stopping = false
    private var startError: String?

    private init(process: Process, toChild: FileHandle, crashFolder: URL, mirror: WorldMirrorTarget, session: EditorSession, watchdog: Double) {
        self.process = process
        self.toChild = toChild
        self.crashFolder = crashFolder
        self.mirror = mirror
        self.session = session
        self.watchdog = watchdog
    }

    /// Starts the child and sends it the scene. `baseline`: the editor world captured just
    /// before `scene` was saved from it.
    static func launch(_ launcher: PlayHostLauncher, start: PlayHostStart, scene: Data, baseline: NetWorldState,
                       session: EditorSession, watchdog: Double) throws -> EditorPlayHost {
        #if !os(Windows)
        // Writing to a child that just died must fail, not kill the editor.
        signal(SIGPIPE, SIG_IGN)
        #endif
        let crashFolder = FileManager.default.temporaryDirectory.appendingPathComponent("AcroPlayHost", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: crashFolder, withIntermediateDirectories: true)
        let process = Process()
        process.executableURL = launcher.executable
        process.arguments = launcher.arguments
        var environment = ProcessInfo.processInfo.environment.merging(launcher.environment) { $1 }
        environment["ENGINE_CRASH_DIR"] = crashFolder.path
        environment["ENGINE_CRASH_REPORTS"] = "1"
        // The child is not an MCP server, nor a screenshot run.
        environment["ENGINE_SCREENSHOT"] = nil
        process.environment = environment
        if let project = start.project { process.currentDirectoryURL = URL(fileURLWithPath: project, isDirectory: true) }
        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()

        let mirror = WorldMirrorTarget(world: session.world, baseline: baseline)
        let host = EditorPlayHost(process: process, toChild: stdin.fileHandleForWriting, crashFolder: crashFolder, mirror: mirror,
                                  session: session, watchdog: watchdog)
        mirror.onDecodingFailure = { [weak session] name, error in session?.log.warning("Play: \(name) from the game didn't decode: \(error)") }
        let inbox = host.inbox
        let handles = PlayHostUnchecked((stdout.fileHandleForReading, stderr.fileHandleForReading))
        let reader = Thread {
            let messages = handles.value.0
            while let message = PlayHostWire.readMessage(messages) { inbox.push(.message(message.kind, message.payload)) }
            inbox.push(.closed)
        }
        reader.name = "play host reader"
        reader.start()
        let errorReader = Thread {
            let errors = handles.value.1
            while true {
                let data = errors.availableData
                inbox.pushOutput(data)
                if data.isEmpty { break }
            }
        }
        errorReader.name = "play host stderr"
        errorReader.start()
        let json = PlayHostWire.json(start)
        host.send(.start, PlayHostWire.prefixed(json, scene))
        return host
    }

    // MARK: Sending

    private func send(_ kind: PlayHostMessageKind, _ payload: Data = Data()) {
        do {
            try toChild.write(contentsOf: PlayHostWire.frame(kind, payload))
        } catch {
            // The child is gone; its stdout closing reports it.
        }
    }

    func setPaused(_ paused: Bool) { send(.control, PlayHostWire.json(PlayHostControl(paused: paused))) }
    func setTimeScale(_ scale: Double) { send(.control, PlayHostWire.json(PlayHostControl(timeScale: scale))) }
    func forward(_ events: [InputEvent]) { pendingEvents += events }

    /// Ends the session: the child is told to exit, then terminated if it doesn't.
    func stop() {
        guard !stopping else { return }
        stopping = true
        send(.stop)
        try? toChild.close()
        let box = PlayHostUnchecked((process, crashFolder))
        DispatchQueue.global().async {
            let (process, folder) = box.value
            let deadline = Date().addingTimeInterval(2)
            while process.isRunning, Date() < deadline { Thread.sleep(forTimeInterval: 0.01) }
            if process.isRunning { EditorPlayHost.kill(process, hard: true) }
            try? FileManager.default.removeItem(at: folder)
        }
    }

    // MARK: Frames

    /// One editor frame: takes what the child sent, then (unless `dt` is nil: paused) sends a
    /// tick and waits briefly for its frame. Returns the crash once the child died or hung.
    func update(dt: Double?, screenSize: Vec2) -> PlayCrashReport? {
        if let crash { return crash }
        handleEvents(inbox.take())
        if let dt, crash == nil {
            pendingDT += dt
            if ticksInFlight == 0 && !startPending {
                let size = screenSize != lastScreenSize ? screenSize : nil
                lastScreenSize = screenSize
                let tick = PlayHostTick(dt: min(pendingDT, 0.25), events: pendingEvents.compactMap(PlayHostInputEvent.init), screenSize: size)
                pendingDT = 0
                pendingEvents = []
                ticksInFlight += 1
                tickSent = Date()
                send(.tick, PlayHostWire.json(tick))
                let deadline = Date().addingTimeInterval(Self.sameFrameBudget)
                while ticksInFlight > 0, crash == nil, Date() < deadline {
                    handleEvents(inbox.take(waitingUntil: deadline))
                }
                if ticksInFlight == 0 { stats.sameFrame += 1 }
            }
        }
        checkWatchdog()
        return crash
    }

    /// Runs `command` in the child and returns its JSON result; waits (applying frames) until
    /// the reply comes, the child dies or the watchdog fires. Throws the crash report then.
    func call(_ command: CommandID, json arguments: Data) throws -> Data {
        if let crash { throw crash }
        let id = nextID
        nextID += 1
        // Input the Game view forwarded goes first (in-process play would apply it next frame too).
        let events = pendingEvents.compactMap(PlayHostInputEvent.init)
        pendingEvents = []
        send(.command, PlayHostWire.json(PlayHostCommand(id: id, command: command.rawValue, arguments: String(decoding: arguments, as: UTF8.self),
                                                         events: events.isEmpty ? nil : events)))
        lastHeard = Date()
        while replies[id] == nil {
            handleEvents(inbox.take(waitingUntil: Date().addingTimeInterval(0.1)))
            if replies[id] != nil { break }
            checkWatchdog(waiting: true)
            if let crash { throw crash }
        }
        let reply = replies.removeValue(forKey: id)!
        if let error = reply.error { throw CommandError.failed(error) }
        return Data((reply.result ?? "{}").utf8)
    }

    /// Waits until the child sent its first frame (play started there). Throws if it crashed.
    func waitUntilReady() throws {
        while startPending {
            if let crash { throw crash }
            handleEvents(inbox.take(waitingUntil: Date().addingTimeInterval(0.1)))
            checkWatchdog(waiting: true)
        }
        if let crash { throw crash }
    }

    private func handleEvents(_ events: [PlayHostInbox.Event]) {
        for line in inbox.takeOutput() where !line.isEmpty {
            let lower = line.lowercased()
            session.log.log(lower.contains("fatal error") || lower.contains("crash report") ? .error : .info, "Game: \(line)")
        }
        for event in events {
            guard crash == nil else { return }
            switch event {
            case .closed:
                if !stopping { crash = collectCrash(hung: false) }
            case .message(let kind, let payload):
                lastHeard = Date()
                stats.bytes += payload.count + 5
                handle(kind, payload)
            }
        }
    }

    private func handle(_ kind: UInt8, _ payload: Data) {
        switch PlayHostMessageKind(rawValue: kind) {
        case .ready?:
            ready = try? JSONDecoder().decode(PlayHostReady.self, from: payload)
        case .frame?:
            guard let (json, bytes) = PlayHostWire.split(payload),
                  let header = try? JSONDecoder().decode(PlayHostFrameHeader.self, from: json) else { return }
            do {
                let applied = try mirror.apply([UInt8](bytes))
                if stats.frames == 0 {
                    stats.firstFrameBytes = applied.bytes
                } else {
                    stats.maxFrameBytes = max(stats.maxFrameBytes, applied.bytes)
                }
                stats.lastFrameBytes = applied.bytes
                stats.mirrorBytes += applied.bytes
            } catch {
                session.log.error("Play: a frame from the game didn't apply (\(error)); stopping it")
                crash = collectCrash(hung: false, forced: "the editor couldn't read the game's frame (\(error))")
                return
            }
            stats.frames += 1
            state = header.state
            mouseCaptured = header.mouseCaptured
            if let ui = header.ui {
                self.ui = ui
                uiChanged = true
            }
            if startPending {
                startPending = false
                stats.startSeconds = Date().timeIntervalSince(launched)
            }
            if ticksInFlight > 0 {
                ticksInFlight -= 1
                if let sent = tickSent {
                    let trip = Date().timeIntervalSince(sent)
                    stats.lastRoundTrip = trip
                    let n = Double(stats.sameFrame + stats.nextFrame + 1)
                    stats.meanRoundTrip += (trip - stats.meanRoundTrip) / n
                    stats.maxRoundTrip = max(stats.maxRoundTrip, trip)
                    if trip > Self.sameFrameBudget { stats.nextFrame += 1 }
                }
                tickSent = nil
            }
        case .reply?:
            if let reply = try? JSONDecoder().decode(PlayHostReply.self, from: payload) {
                replies[reply.id] = reply
                // Frames come before replies: every tick sent before the command was answered.
                ticksInFlight = 0
            }
        case .log?:
            guard let lines = try? JSONDecoder().decode([PlayHostLogLine].self, from: payload) else { return }
            // The editor logs play, pause and stop itself.
            for line in lines where line.level > 0 || !["Play", "Paused", "Resumed", "Stop"].contains(where: line.message.hasPrefix) {
                session.log.log(LogLevel(rawValue: line.level) ?? .info, line.message)
            }
        case .heartbeat?:
            break
        case .failed?:
            let reply = try? JSONDecoder().decode(PlayHostReply.self, from: payload)
            startError = reply?.error ?? "the game didn't start"
        default:
            break
        }
    }

    /// Takes the UI layer's state if a frame changed it since the last call.
    func takeUIChange() -> PlayHostUIState? {
        guard uiChanged else { return nil }
        uiChanged = false
        return ui
    }

    private func checkWatchdog(waiting: Bool = false) {
        guard crash == nil, !stopping, waiting || ticksInFlight > 0 || startPending else { return }
        // Starting loads the module, the project's assets and the scene: give it longer.
        let limit = startPending ? max(watchdog, 30) : watchdog
        if Date().timeIntervalSince(lastHeard) > limit { crash = collectCrash(hung: true) }
    }

    // MARK: Crash reports

    nonisolated private static func kill(_ process: Process, hard: Bool) {
        #if os(Windows)
        process.terminate()
        #else
        sendSignal(process.processIdentifier, hard ? SIGKILL : SIGUSR1)
        #endif
    }

    private func waitForExit(_ seconds: Double) {
        let deadline = Date().addingTimeInterval(seconds)
        while process.isRunning, Date() < deadline { Thread.sleep(forTimeInterval: 0.01) }
    }

    /// Waits for the child to be gone (stopping it when `hung`), then reads what it left.
    private func collectCrash(hung: Bool, forced: String? = nil) -> PlayCrashReport {
        if hung {
            session.log.error("Play: the game stopped answering for \(Int(watchdog)) s; stopping it")
            if process.isRunning { Self.kill(process, hard: false) }
            waitForExit(3)
        } else if forced == nil {
            waitForExit(3)
        }
        if process.isRunning {
            Self.kill(process, hard: true)
            waitForExit(2)
        }
        inbox.waitForOutputEnd(timeout: 1)
        for line in inbox.takeOutput() where !line.isEmpty { session.log.info("Game: \(line)") }
        let output = inbox.outputTail
        var report = PlayCrashReport(kind: "exit", reason: "", frame: state?.frame ?? 0, gameFrames: [], backtrace: [], output: Array(output.suffix(40)))
        if !process.isRunning {
            if process.terminationReason == .uncaughtSignal {
                report.kind = "signal"
                report.signal = process.terminationStatus
                report.reason = Self.describe(signal: process.terminationStatus)
            } else {
                report.exitStatus = process.terminationStatus
                report.reason = process.terminationStatus == 0 ? "the game exited (status 0)" : "the game exited with status \(process.terminationStatus)"
            }
        }
        if hung {
            report.kind = "hang"
            report.reason = "the game stopped answering for \(Int(watchdog)) s (an infinite loop or a deadlock); it was stopped"
        }
        if let startError {
            report.kind = "start"
            report.reason = "the game couldn't start: \(startError)"
        }
        if let forced {
            report.kind = "protocol"
            report.reason = forced
        }
        report.message = output.last { line in
            ["Fatal error", "fatal error", "Precondition failed", "Assertion failed", "Unexpectedly found nil", "Index out of range"]
                .contains { line.contains($0) }
        }.map { $0.trimmingCharacters(in: .whitespaces) }
        if let file = newestReport() {
            report.reportFile = file.path
            let backtrace = Self.backtrace(inReport: (try? String(contentsOf: file, encoding: .utf8)) ?? "")
            let symbolicated = symbolicate(backtrace)
            report.backtrace = symbolicated.all
            report.gameFrames = symbolicated.game
        }
        return report
    }

    private func newestReport() -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: crashFolder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.filter { $0.pathExtension == "txt" }.max { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da < db
        }
    }

    static func describe(signal: Int32) -> String {
        #if os(Windows)
        switch signal {
        case SIGILL: "SIGILL: an illegal instruction (a Swift runtime trap)"
        case SIGSEGV: "SIGSEGV: a bad memory access"
        case SIGABRT: "SIGABRT: the game aborted"
        default: "exception \(signal)"
        }
        #else
        switch signal {
        case SIGTRAP: "SIGTRAP: a Swift runtime trap (fatalError, a failed precondition, a force-unwrapped nil, an index out of range…)"
        case SIGILL: "SIGILL: an illegal instruction (a Swift runtime trap)"
        case SIGSEGV: "SIGSEGV: a bad memory access"
        case SIGBUS: "SIGBUS: a bad memory access (bus error)"
        case SIGABRT: "SIGABRT: the game aborted"
        case SIGFPE: "SIGFPE: an arithmetic error"
        case SIGKILL: "SIGKILL: the game was killed"
        default: "signal \(signal)"
        }
        #endif
    }

    /// The "Backtrace" section of an engine crash report (`CrashReporter`).
    static func backtrace(inReport text: String) -> [String] {
        var lines: [String] = []
        var inside = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line == "Backtrace" {
                inside = true
                continue
            }
            guard inside else { continue }
            if line.trimmingCharacters(in: .whitespaces).isEmpty { break }
            lines.append(line.trimmingCharacters(in: .whitespaces))
        }
        return lines
    }

    /// One backtrace line as `Thread.callStackSymbols` writes it: "3   Image   0x0000000104b7c5d8 symbol + 120".
    struct Frame {
        var image: String
        var address: UInt64
        var symbol: String
    }

    static func parse(_ line: String) -> Frame? {
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 4, Int(parts[0]) != nil, let hex = parts.firstIndex(where: { $0.hasPrefix("0x") }), hex >= 2,
              let address = UInt64(parts[hex].dropFirst(2), radix: 16) else { return nil }
        let image = parts[1..<hex].joined(separator: " ")
        var symbol = parts[(hex + 1)...].joined(separator: " ")
        if let plus = symbol.range(of: " + ", options: .backwards) { symbol = String(symbol[..<plus.lowerBound]) }
        return Frame(image: image, address: address, symbol: symbol)
    }

    /// The backtrace demangled, and the game module's frames (by `atos` on macOS when the
    /// module's load address is known, else demangled symbols).
    private func symbolicate(_ lines: [String]) -> (all: [String], game: [String]) {
        let moduleImage = ready?.modulePath.map { ($0 as NSString).lastPathComponent }
        var all: [String] = []
        var gameIndices: [Int] = []
        var frames: [Frame] = []
        for line in lines {
            guard let frame = Self.parse(line) else {
                all.append(line)
                continue
            }
            if let moduleImage, frame.image == moduleImage {
                gameIndices.append(all.count)
                frames.append(frame)
            }
            all.append("\(frame.image)  \(Self.demangle(frame.symbol))")
        }
        var game = frames.map { "\(Self.demangle($0.symbol))" }
        #if os(macOS)
        if let path = ready?.modulePath, let base = ready?.moduleBase, !frames.isEmpty,
           let named = Self.atos(module: path, base: base, addresses: frames.map(\.address)), named.count == frames.count {
            // "f() (in Game-2.dylib) (File.swift:12)" → "f() (File.swift:12)"; no line when unknown.
            game = named.map { line in
                var line = line.replacingOccurrences(of: " (in \((path as NSString).lastPathComponent))", with: "")
                for unknown in [" (/<compiler-generated>:0)", " (<compiler-generated>:0)"] { line = line.replacingOccurrences(of: unknown, with: "") }
                if let range = line.range(of: #" \([^()]*:0\)$"#, options: .regularExpression) { line.removeSubrange(range) }
                return line
            }
        }
        #endif
        for (i, index) in gameIndices.enumerated() { all[index] = "\(moduleImage ?? "game")  \(game[i])" }
        // A leaf function that faulted shows its caller twice (its return address and the frame's).
        game = game.enumerated().filter { $0.offset == 0 || game[$0.offset - 1] != $0.element }.map(\.element)
        return (all, game)
    }

    #if os(macOS)
    /// `atos` names of `addresses` in the library at `module` mapped at `base` ("closure #1 in
    /// MyGame.addSystems() (in MyGame-1.dylib) (Crash.swift:12)"); nil when it fails.
    static func atos(module: String, base: UInt64, addresses: [UInt64]) -> [String]? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/atos")
        process.arguments = ["-o", module, "-l", "0x" + String(base, radix: 16)] + addresses.map { "0x" + String($0, radix: 16) }
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
    }
    #endif

    /// A Swift symbol demangled (others as they are).
    static func demangle(_ symbol: String) -> String {
        guard symbol.hasPrefix("$s") || symbol.hasPrefix("_$s") || symbol.hasPrefix("$S") || symbol.hasPrefix("_T") else { return symbol }
        return symbol.withCString { name in
            guard let result = _playHostDemangle(name, UInt(strlen(name)), nil, nil, 0) else { return symbol }
            defer { free(result) }
            return String(cString: result)
        }
    }
}

@_silgen_name("swift_demangle")
private func _playHostDemangle(_ mangled: UnsafePointer<CChar>?, _ length: UInt, _ output: UnsafeMutablePointer<CChar>?,
                               _ outputSize: UnsafeMutablePointer<UInt>?, _ flags: UInt32) -> UnsafeMutablePointer<CChar>?

/// Hands a value to another thread (Process and FileHandle, used there only).
struct PlayHostUnchecked<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

#if !os(Windows)
private func sendSignal(_ pid: Int32, _ signal: Int32) {
    _ = kill(pid, signal)
}
#endif
