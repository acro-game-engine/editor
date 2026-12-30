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
    /// Entities edited in the editor and sent to the game while playing.
    public var edits = 0
    /// Assets the game's process asked the editor to import (its Library is read-only).
    public var importRequests = 0
    /// The game process's own timings and memory (every half second).
    public var game: PlayHostProfile?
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
    /// Play commands that run in the child (their results come from its session): everything
    /// that reads or changes state the mirror doesn't have (docs/PlayHost.md, "Tools").
    public static let forwardedCommands: Set<CommandID> = [
        PlayStepCommand.id, InputInjectCommand.id, InputClearCommand.id, InputStateCommand.id, "input.action", "input.gamepad",
        "input.actions",
        // Live physics and the character controller's state (the editor's world has no physics
        // while it mirrors), and the visual script debugger (the runtime and its trace are there).
        "physics.materialAt", "character.state", "character.action", "vscript.step",
        // The gameplay runtimes (abilities, targeting and threat, inventory use, quests, vendors,
        // loot, combat events, interactions, social), which live beside the world, not in components.
        "ability.cast", "ability.state", "ability.log", "target.get", "target.set", "target.tab", "threat.get",
        "inventory.get", "inventory.give", "inventory.move", "inventory.equip", "inventory.remove", "quest.state", "vendor.trade",
        "loot.state", "loot.group", "combat.state", "combat.inspect", "combat.simulateHit", "interaction.list", "interaction.use",
        "chat.send", "chat.log", "chat.mute", "chat.channel", "chat.friends", "group.state", "guild.state", "guild.bank",
        "mail.send", "mail.state",
        // The game's UI layer's settings and menu, its world streaming and its systems' timings.
        "gameSettings.get", "gameSettings.set", "gameMenu.show", "world.state", "profiler.systems",
        // Network play runs in the game's process (server and client worlds).
        "net.start", "net.stop", "net.view", "net.setConditions", "net.stats", "net.overlay", "net.relevance", "net.bandwidth",
        "net.desync.start", "net.desync.stop", "net.desync.report", "server.profile",
    ]

    /// Whether `id` with `arguments` (JSON) runs in the child while playing out of process: a
    /// forwarded command, a tool acting as a network play client (`client`), the play weather
    /// (`weather.force {play: true}`) or a player's key bindings (`input.bindings.* {player}`).
    public static func forwards(_ id: CommandID, arguments: Data?) -> Bool {
        if forwardedCommands.contains(id) { return true }
        guard let arguments, let object = try? JSONSerialization.jsonObject(with: arguments) as? [String: Any] else { return false }
        if let client = object["client"], !(client is NSNull) { return true }
        if id == "weather.force", object["play"] as? Bool == true { return true }
        if id.rawValue.hasPrefix("input.bindings."), let player = object["player"], !(player is NSNull) {
            return (player as? Bool) ?? true
        }
        return false
    }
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
    public internal(set) var stats = PlayHostStats()
    /// Set once the child crashed, hung or exited (the session ends play).
    public private(set) var crash: PlayCrashReport?
    /// The game UI layer's state as of the last frame that changed it.
    private(set) var ui: PlayHostUIState?
    private(set) var uiChanged = false
    /// The conversation shown, the watched graph's live state and the process's timings, as
    /// of the last frame that changed them.
    private(set) var dialogue: PlayHostDialogue?
    private(set) var dialogueChanged = false
    /// Network play in the child (nil: none), and the client world the Game view shows, mirrored.
    public private(set) var net: PlayHostNet?
    public private(set) var viewWorld: World?
    private var viewTarget: WorldMirrorTarget?
    /// The client world the Game view shows during network play (nil: the server's, this world).
    public var viewedWorld: World? { net?.viewedClient == nil ? nil : viewWorld }
    public private(set) var scripts: PlayHostVisualScripts?
    public private(set) var profile: PlayHostProfile?
    /// Debug Play: no watchdog; `waitingForDebugger` until `continueDebugging()`.
    public let debug: Bool
    public private(set) var waitingForDebugger = false
    /// Asked to import an asset the child's read-only Library doesn't have (id, path); true
    /// when it was imported.
    var onImportRequest: ((AssetID, String) -> Bool)?
    /// The last control message sent, and the last the child said it applied.
    private var controlSequence = 0
    private var appliedControl = 0
    private var watchedScript: String?
    private var audioSettings: (volume: Float, muted: Bool)?

    private let launched = Date()
    private var lastHeard = Date()
    private var startPending = true
    private var ticksInFlight = 0
    private var tickSent: Date?
    private var pendingDT = 0.0
    private var pendingEvents: [InputEvent] = []
    private var gamepads: [GamepadSnapshot] = []
    private var sentGamepads: [GamepadSnapshot] = []
    private var lastScreenSize: Vec2?
    private var nextID = 1
    private var replies: [Int: PlayHostReply] = [:]
    private var stopping = false
    private var startError: String?
    /// The file names of every game module copy the child mapped (the first and reloaded ones).
    private var gameImages: Set<String> = []

    private init(process: Process, toChild: FileHandle, crashFolder: URL, mirror: WorldMirrorTarget, session: EditorSession, watchdog: Double,
                 debug: Bool) {
        self.process = process
        self.toChild = toChild
        self.crashFolder = crashFolder
        self.mirror = mirror
        self.session = session
        self.watchdog = watchdog
        self.debug = debug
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
                                  session: session, watchdog: watchdog, debug: start.debug == true)
        host.audioSettings = start.audioVolume.map { ($0, start.audioMuted ?? false) }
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

    private func sendControl(_ control: PlayHostControl) {
        var control = control
        controlSequence += 1
        control.sequence = controlSequence
        send(.control, PlayHostWire.json(control))
    }

    func setPaused(_ paused: Bool) { sendControl(PlayHostControl(paused: paused)) }
    func setTimeScale(_ scale: Double) { sendControl(PlayHostControl(timeScale: scale)) }
    func forward(_ events: [InputEvent]) { pendingEvents += events }

    /// The gamepads' state for the next frame the child runs.
    func forward(gamepads: [GamepadSnapshot]) { self.gamepads = gamepads }

    /// The gamepads if the child doesn't have this state yet.
    private func takeGamepads() -> [GamepadSnapshot]? {
        guard gamepads != sentGamepads else { return nil }
        sentGamepads = gamepads
        return gamepads
    }

    /// The game's master volume and mute (sent when they change).
    func setAudio(volume: Float, muted: Bool) {
        guard audioSettings.map({ $0.volume != volume || $0.muted != muted }) ?? true else { return }
        audioSettings = (volume, muted)
        sendControl(PlayHostControl(audioVolume: volume, audioMuted: muted))
    }

    /// The graph whose live state the child sends (the Visual Script tab's; nil: none).
    func watch(script: AssetID?) {
        let key = script?.description ?? ""
        guard key != watchedScript else { return }
        watchedScript = key
        sendControl(PlayHostControl(watchedScript: key))
    }

    /// Whether the child's play state is newer than every pause / resume sent from here (so a
    /// pause it reports started there: a breakpoint, a step).
    var childStateIsCurrent: Bool { appliedControl >= controlSequence }

    /// Edits made to the world here since the mirror last wrote it go to the child (before
    /// anything else that reads the world there).
    func sendEdits() {
        guard crash == nil, !stopping, let edits = mirror.takeLocalEdits() else { return }
        do {
            send(.edits, Data(try edits.encoded()))
            stats.edits += edits.entities.count
        } catch {
            session.log.warning("Play: an edit couldn't be sent to the game: \(error)")
        }
    }

    /// A widget of a game UI layout was used here: the child's copy of the layout gets it.
    func sendUIEvent(view: Int?, entity: EntityID?, _ event: UIBuildEvent) {
        sendEdits()
        send(.uiEvent, PlayHostWire.json(PlayHostUIEvent(view: view, entity: entity, name: event.name, widget: event.widget, value: event.value,
                                                         key: event.key)))
    }

    /// The player continued past the line or chose an option in the editor's dialogue box.
    func sendDialogue(_ answer: PlayHostDialogueAnswer) { send(.dialogue, PlayHostWire.json(answer)) }

    /// Assets the editor reimported: the child reloads them from the Library.
    func assetsChanged(_ ids: [AssetID]) {
        guard !ids.isEmpty else { return }
        send(.assetsChanged, PlayHostWire.json(ids.map(\.description)))
    }

    /// Debug Play: the child goes on (a debugger attached, or not).
    func continueDebugging() {
        guard waitingForDebugger else { return }
        waitingForDebugger = false
        lastHeard = Date()
        send(.debugContinue)
    }

    /// Whether a debugger is attached to the child (macOS: P_TRACED; Linux: TracerPid).
    public var isBeingDebugged: Bool { Self.isTraced(process.processIdentifier) }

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

    /// The editor is quitting: stops the child now (killed if it doesn't exit within half a
    /// second), so no game process outlives the editor.
    func terminateNow() {
        stop()
        waitForExit(0.5)
        if process.isRunning {
            Self.kill(process, hard: true)
            waitForExit(1)
        }
    }

    // MARK: Frames

    /// One editor frame: takes what the child sent, then (unless `dt` is nil: paused) sends a
    /// tick and waits briefly for its frame. Returns the crash once the child died or hung.
    func update(dt: Double?, screenSize: Vec2) -> PlayCrashReport? {
        if let crash { return crash }
        // Edits first: frames that arrive now predate them and must not undo them.
        sendEdits()
        handleEvents(inbox.take())
        if let dt, crash == nil {
            pendingDT += dt
            if ticksInFlight == 0 && !startPending {
                let size = screenSize != lastScreenSize ? screenSize : nil
                lastScreenSize = screenSize
                let tick = PlayHostTick(dt: min(pendingDT, 0.25), events: pendingEvents.compactMap(PlayHostInputEvent.init), screenSize: size,
                                        gamepads: takeGamepads())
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
        sendEdits()
        // Input the Game view forwarded goes first (in-process play would apply it next frame too).
        let events = pendingEvents.compactMap(PlayHostInputEvent.init)
        pendingEvents = []
        send(.command, PlayHostWire.json(PlayHostCommand(id: id, command: command.rawValue, arguments: String(decoding: arguments, as: UTF8.self),
                                                         events: events.isEmpty ? nil : events, gamepads: takeGamepads())))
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
        while startPending && !waitingForDebugger {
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
            // Also after a reload: the new module's copy and where it is mapped.
            ready = try? JSONDecoder().decode(PlayHostReady.self, from: payload)
            if let path = ready?.modulePath { gameImages.insert((path as NSString).lastPathComponent) }
        case .frame?:
            guard let (json, payloadBytes) = PlayHostWire.split(payload),
                  let header = try? JSONDecoder().decode(PlayHostFrameHeader.self, from: json) else { return }
            var bytes = [UInt8](payloadBytes)
            if let net = header.net { self.net = net.state.active ? net : nil }
            if let count = header.viewBytes, count <= bytes.count {
                let view = Array(bytes.suffix(count))
                bytes.removeLast(count)
                applyView(view, reset: header.viewReset == true)
            } else if net?.viewedClient == nil {
                viewWorld = nil
                viewTarget = nil
            }
            do {
                let applied = try mirror.apply(bytes, acknowledging: header.edits)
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
            if let control = header.control { appliedControl = max(appliedControl, control) }
            if let dialogue = header.dialogue {
                self.dialogue = dialogue
                dialogueChanged = true
            }
            if let scripts = header.scripts { self.scripts = scripts.watched.isEmpty && scripts.instances.isEmpty && scripts.steps == nil ? nil : scripts }
            if let profile = header.profile {
                self.profile = profile
                stats.game = profile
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
        case .importRequest?:
            guard let request = try? JSONDecoder().decode(PlayHostImportRequest.self, from: payload) else { return }
            let imported = AssetID(request.asset).map { onImportRequest?($0, request.path) ?? false } ?? false
            send(.importReply, PlayHostWire.json(PlayHostImportReply(id: request.id, imported: imported)))
            // Importing took this side's time, not the child's.
            lastHeard = Date()
        case .waitingForDebugger?:
            waitingForDebugger = true
            let pid = (try? JSONDecoder().decode(PlayHostReady.self, from: payload))?.pid ?? process.processIdentifier
            session.log.warning("Debug Play: the game process (pid \(pid)) is waiting for a debugger. Attach with: lldb -p \(pid)"
                                + " (or Debug > Attach to Process… in Xcode), then press Continue (play.continue).")
        default:
            break
        }
    }

    /// The viewed client world's frame (a new, empty world first when `reset`).
    private func applyView(_ bytes: [UInt8], reset: Bool) {
        if reset || viewTarget == nil {
            let world = World()
            viewWorld = world
            viewTarget = WorldMirrorTarget(world: world, baseline: [:])
        }
        do {
            try viewTarget?.apply(bytes)
            viewWorld?.propagateTransforms()
        } catch {
            // Out of step: the next view reset (net.view) starts over.
            session.log.warning("Play: the network client view didn't apply (\(error))")
            viewTarget = nil
            viewWorld = nil
        }
    }

    /// Game code was reloaded here while playing: the child swaps the new module in (its
    /// willUnload / didLoad hooks run and its components are re-decoded, as in-process reload
    /// does) and answers with a full frame. The mirror takes the world's re-decoded values as
    /// written first, so they don't go back as edits. Throws the crash report when the new code
    /// crashed, or the child's error when it couldn't load it (the old code goes on then).
    func reloadModule(_ url: URL) throws -> GameReloadReport {
        if let crash { throw crash }
        mirror.rememberWorld()
        gameImages.insert(url.lastPathComponent)
        let id = nextID
        nextID += 1
        send(.reloadModule, PlayHostWire.json(PlayHostReload(id: id, module: url.path)))
        lastHeard = Date()
        while replies[id] == nil {
            handleEvents(inbox.take(waitingUntil: Date().addingTimeInterval(0.1)))
            if replies[id] != nil { break }
            // Loading the module (didLoad) may take a while: as long as starting does.
            checkWatchdog(waiting: true, limit: max(watchdog, 30))
            if let crash { throw crash }
        }
        let reply = replies.removeValue(forKey: id)!
        if let error = reply.error { throw CommandError.failed(error) }
        return try JSONDecoder().decode(GameReloadReport.self, from: Data((reply.result ?? "{}").utf8))
    }

    /// Takes the UI layer's state if a frame changed it since the last call.
    func takeUIChange() -> PlayHostUIState? {
        guard uiChanged else { return nil }
        uiChanged = false
        return ui
    }

    /// Takes the conversation if a frame changed it since the last call.
    func takeDialogueChange() -> PlayHostDialogue? {
        guard dialogueChanged else { return nil }
        dialogueChanged = false
        return dialogue
    }

    private var lastTraceCheck = Date.distantPast
    private var lastTraced = false

    private func checkWatchdog(waiting: Bool = false, limit longer: Double? = nil) {
        guard crash == nil, !stopping, !debug, !waitingForDebugger, waiting || ticksInFlight > 0 || startPending else { return }
        // Stopped in a debugger (a breakpoint in game code): not hung.
        if Date().timeIntervalSince(lastHeard) > min(watchdog, 1) {
            if Date().timeIntervalSince(lastTraceCheck) > 0.5 {
                lastTraceCheck = Date()
                lastTraced = isBeingDebugged
            }
            if lastTraced {
                lastHeard = Date()
                return
            }
        }
        // Starting loads the module, the project's assets and the scene: give it longer.
        let limit = startPending ? max(watchdog, 30) : longer ?? watchdog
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
        // glibc's backtrace_symbols (Linux): "/path/libGame-1.so(symbol+0x1c) [0x7f12345678]"
        // (or "(+0x1c)" without a symbol).
        if let open = line.firstIndex(of: "("), let bracket = line.range(of: " [0x", options: .backwards), let close = line.lastIndex(of: "]"),
           let address = UInt64(line[bracket.upperBound..<close], radix: 16) {
            let path = line[line.startIndex..<open].trimmingCharacters(in: .whitespaces)
            var symbol = String(line[line.index(after: open)..<(line[open...].firstIndex(of: ")") ?? bracket.lowerBound)])
            if let plus = symbol.lastIndex(of: "+") { symbol = String(symbol[..<plus]) }
            return Frame(image: (path as NSString).lastPathComponent, address: address, symbol: symbol.isEmpty ? "0x" + String(address, radix: 16) : symbol)
        }
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 4, Int(parts[0]) != nil, let hex = parts.firstIndex(where: { $0.hasPrefix("0x") }), hex >= 2,
              let address = UInt64(parts[hex].dropFirst(2), radix: 16) else { return nil }
        let image = parts[1..<hex].joined(separator: " ")
        var symbol = parts[(hex + 1)...].joined(separator: " ")
        if let plus = symbol.range(of: " + ", options: .backwards) { symbol = String(symbol[..<plus.lowerBound]) }
        return Frame(image: image, address: address, symbol: symbol)
    }

    /// The backtrace demangled, and the game module's frames (by `atos` on macOS, else by
    /// `llvm-symbolizer` / `addr2line` or as module offsets, when the module's load address is
    /// known; else demangled symbols).
    private func symbolicate(_ lines: [String]) -> (all: [String], game: [String]) {
        let moduleImage = ready?.modulePath.map { ($0 as NSString).lastPathComponent }
        var all: [String] = []
        var gameIndices: [Int] = []
        var frames: [Frame] = []
        // Frames of an older or newer copy of the module (a reload) are named but not symbolicated.
        var otherCopies: [Int: String] = [:]
        for line in lines {
            guard let frame = Self.parse(line) else {
                all.append(line)
                continue
            }
            if let moduleImage, frame.image == moduleImage {
                gameIndices.append(all.count)
                frames.append(frame)
            } else if gameImages.contains(frame.image) {
                otherCopies[all.count] = Self.demangle(frame.symbol)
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
        #else
        if let path = ready?.modulePath, let base = ready?.moduleBase, !frames.isEmpty {
            game = Self.symbolizeWithoutAtos(module: path, base: base, addresses: frames.map(\.address))
        }
        #endif
        for (i, index) in gameIndices.enumerated() { all[index] = "\(moduleImage ?? "game")  \(game[i])" }
        if !otherCopies.isEmpty {
            // In backtrace order with the symbolicated ones.
            var ordered = Dictionary(uniqueKeysWithValues: zip(gameIndices, game))
            ordered.merge(otherCopies) { a, _ in a }
            game = ordered.keys.sorted().map { ordered[$0]! }
        }
        // A leaf function that faulted shows its caller twice (its return address and the frame's).
        game = game.enumerated().filter { $0.offset == 0 || game[$0.offset - 1] != $0.element }.map(\.element)
        return (all, game)
    }

    /// Whether process `pid` is being debugged (macOS: P_TRACED; Linux: a TracerPid).
    nonisolated static func isTraced(_ pid: Int32) -> Bool {
        #if canImport(Darwin)
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0) == 0 else { return false }
        return info.kp_proc.p_flag & P_TRACED != 0
        #elseif os(Linux)
        guard let status = try? String(contentsOfFile: "/proc/\(pid)/status", encoding: .utf8),
              let line = status.split(separator: "\n").first(where: { $0.hasPrefix("TracerPid:") }),
              let tracer = Int(line.dropFirst("TracerPid:".count).trimmingCharacters(in: .whitespaces)) else { return false }
        return tracer != 0
        #else
        return false
        #endif
    }

    /// Linux, where there is no `atos`: the frames' offsets in the module (address minus where
    /// it is mapped) named by `llvm-symbolizer` or `addr2line` when one is installed (with file
    /// and line from the module's debug info), else "module+0xoffset" (feed those to either
    /// later). `tools` overrides the search (tests).
    nonisolated static func symbolizeWithoutAtos(module: String, base: UInt64, addresses: [UInt64],
                                                 tools: [String]? = nil) -> [String] {
        let name = (module as NSString).lastPathComponent
        let offsets = addresses.map { $0 >= base ? $0 - base : $0 }
        let fallback = offsets.map { "\(name)+0x" + String($0, radix: 16) }
        let found = (tools ?? ["llvm-symbolizer", "addr2line"]).lazy.compactMap { Self.findTool($0) }.first
        guard let tool = found else { return fallback }
        let isSymbolizer = (tool as NSString).lastPathComponent.contains("symbolizer")
        let hex = offsets.map { "0x" + String($0, radix: 16) }
        let arguments = isSymbolizer ? ["--obj=\(module)", "--demangle", "--functions=linkage", "--output-style=GNU"] + hex
                                     : ["-f", "-C", "-e", module] + hex
        guard let output = runTool(tool, arguments) else { return fallback }
        let named = parseSymbolizer(output, count: offsets.count)
        return zip(named, fallback).map { named, plain in named ?? plain }
    }

    /// `addr2line -f` / `llvm-symbolizer --output-style=GNU` output: a function line, then a
    /// "file:line" line per address ("??" and "??:0" when unknown; llvm-symbolizer adds a blank
    /// line between addresses). "f() (File.swift:12)", or nil for an unknown function.
    nonisolated static func parseSymbolizer(_ output: String, count: Int) -> [String?] {
        let lines = output.split(separator: "\n", omittingEmptySubsequences: true).map { $0.trimmingCharacters(in: .whitespaces) }
        var result: [String?] = []
        var i = 0
        while result.count < count, i + 1 < lines.count {
            let function = lines[i], place = lines[i + 1]
            i += 2
            guard function != "??" else {
                result.append(nil)
                continue
            }
            let file = place.hasPrefix("??") || place.hasSuffix(":0") ? nil : (place as NSString).lastPathComponent
            result.append(file.map { "\(demangle(function)) (\($0))" } ?? demangle(function))
        }
        while result.count < count { result.append(nil) }
        return result
    }

    nonisolated private static func findTool(_ name: String) -> String? {
        if name.hasPrefix("/") { return FileManager.default.isExecutableFile(atPath: name) ? name : nil }
        let paths = (ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/usr/local/bin").split(separator: ":").map(String.init)
        return paths.map { ($0 as NSString).appendingPathComponent(name) }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    nonisolated private static func runTool(_ path: String, _ arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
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
    nonisolated static func demangle(_ symbol: String) -> String {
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
