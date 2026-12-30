#if canImport(Darwin)
import Darwin
#elseif os(Windows)
import ucrt
#elseif canImport(Glibc)
// Glibc declares `stdout` as a mutable global, which Swift 6 rejects; @preconcurrency allows
// it, but only when this import comes before Foundation's (which re-exports Glibc).
@preconcurrency import Glibc
#endif
import Engine
import EngineMCP
import Foundation

// The play host: the editor executable started as `Editor --play-host` by EditorPlayHost.swift,
// with no window and no GPU. It gets the editor's scene (saved with its entity ids), the project
// folder and the game module the editor loaded, then plays the scene exactly as in-process play
// does: an `EditorSession` of its own runs `play()`, `tick(dt:)` and the play commands
// (`play.step`, `input.inject`…), so systems, scripts, physics, visual scripts, the fixed step
// and time scale are the same code. After every frame it sends the world (a `WorldMirrorSource`
// delta), the play state and its console to the editor.
//
// Phase 2: edits made in the editor arrive as `WorldMirrorEdits` and apply before the next tick;
// the game UI layer's layouts (and the dialogue box's conversation) go to the editor with the
// frames and the widgets used there come back as events (delivered to the same layout here);
// assets the read-only Library hasn't imported are imported by the editor on request
// (`AssetDatabase.importRequester`, answered on the reader thread so a waiting loader thread
// needn't involve the main one); the visual script tab's graph and the breakpoint trace, and
// the process's own timings, go with the frames. Debug Play waits for `debugContinue` first.
//
// A crash here (a trap in game code, a bad pointer) ends only this process: the engine's
// `CrashReporter` writes a report with the backtrace into `ENGINE_CRASH_DIR` (the editor gives
// each session a folder) before the process dies, and the editor reads it. SIGUSR1 (the editor's
// watchdog, when the game stops answering) is turned into SIGABRT on the main thread, so the
// report shows where the main thread was stuck.

/// Runs the play host (`Editor --play-host`). Never returns.
@MainActor
public enum PlayHostChild {
    /// The host's state once `start` arrived.
    private static var session: EditorSession?
    private static var mirror: WorldMirrorSource?
    private static var audio: AudioSystem?
    private static var out: FileHandle?
    private static var logMark = 0
    private static let inbox = EngineMessageInbox()
    private static let messages = PlayHostInbox()
    private static let imports = PlayHostImportWaiters()
    private static var lastUI: PlayHostUIState?
    private static var lastDialogue: PlayHostDialogue?
    private static var lastScripts: PlayHostVisualScripts?
    private static var lastHeartbeat = Date()
    private static var controlSequence = 0
    private static var watchedScript = ""
    private static let dialogue = PlayHostDialogueProxy()
    /// Timings since the last `PlayHostProfile`.
    private static var profileFrames = 0
    private static var profileTime = 0.0
    private static var profileMax = 0.0
    private static var profileMirror = 0.0
    private static var profileSystems: [String: UInt64] = [:]
    private static var lastProfile = Date()
    /// Network play: what the editor was last sent, and the mirror of the client world the Game view shows.
    private static var lastNet: PlayHostNet?
    private static var viewMirror: (client: Int, source: WorldMirrorSource)?

    public static func run() -> Never {
        out = takeOverStandardOutput()
        PlayHostChildOutput.handle = out
        CrashReporter.install()
        CrashReporter.setInfo("Process", "editor play host")
        installWatchdogSignal()
        inbox.install()
        let input = PlayHostUnchecked(FileHandle.standardInput)
        let messages = messages, imports = imports
        let reader = Thread {
            let input = input.value
            while let message = PlayHostWire.readMessage(input) {
                // Import replies go straight to the thread waiting for them (maybe the main one).
                if message.kind == PlayHostMessageKind.importReply.rawValue {
                    imports.answer(message.payload)
                } else {
                    messages.push(.message(message.kind, message.payload))
                }
            }
            imports.cancelAll()
            messages.push(.closed)
            // The editor is gone (Stop, quit, or it crashed). The main thread exits when it sees
            // that; if game code keeps it busy (an endless loop), this thread ends the process so
            // no orphan is left playing.
            Thread.sleep(forTimeInterval: 2)
            _exit(0)
        }
        reader.stackSize = 1 << 20
        reader.start()
        // The main thread runs the game (the watchdog's abort lands here) and, between messages,
        // the work game code queued on the main queue.
        while true {
            for event in messages.take(waitingUntil: Date().addingTimeInterval(0.01)) {
                switch event {
                case .message(let kind, let payload): handle(kind, payload)
                // The editor closed the pipe (Stop, or it quit or crashed): nothing left to play for.
                case .closed: exit(0)
                }
            }
            RunLoop.main.run(until: Date())
        }
    }

    /// Keeps the real stdout for messages and points file descriptor 1 at stderr, so whatever
    /// game code prints goes to the editor's console instead of into the message stream.
    private static func takeOverStandardOutput() -> FileHandle {
        fflush(stdout)
        #if os(Windows)
        let fd = _dup(1)
        _ = _dup2(2, 1)
        #else
        let fd = dup(1)
        _ = dup2(2, 1)
        #endif
        setvbuf(stdout, nil, _IOLBF, 0)
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }

    private static func installWatchdogSignal() {
        #if !os(Windows)
        playHostMainThread = pthread_self()
        signal(SIGUSR1, playHostWatchdogHandler)
        #endif
    }

    // MARK: Messages

    private static func send(_ kind: PlayHostMessageKind, _ payload: Data = Data()) {
        guard let out else { return }
        if !PlayHostChildOutput.write(out, PlayHostWire.frame(kind, payload)) {
            // The editor went away.
            exit(0)
        }
    }

    private static func handle(_ kind: UInt8, _ payload: Data) {
        switch PlayHostMessageKind(rawValue: kind) {
        case .start?:
            guard let (json, scene) = PlayHostWire.split(payload),
                  let start = try? JSONDecoder().decode(PlayHostStart.self, from: json) else { return fail("bad start message") }
            do {
                try begin(start, scene: scene)
            } catch {
                fail("\(error)")
            }
        case .tick?:
            guard let session, let tick = try? JSONDecoder().decode(PlayHostTick.self, from: payload) else { return }
            if let size = tick.screenSize { session.gameInput.screenSize = size }
            session.forwardToGame(tick.events.compactMap(\.event))
            if let gamepads = tick.gamepads { session.forwardToGame(gamepads: gamepads) }
            session.assets?.pump()
            let started = Date()
            session.tick(dt: tick.dt)
            audio?.update(dt: tick.dt)
            noteFrame(seconds: Date().timeIntervalSince(started))
            sendFrame()
        case .command?:
            guard let session, let command = try? JSONDecoder().decode(PlayHostCommand.self, from: payload) else { return }
            var reply = PlayHostReply(id: command.id)
            if let events = command.events { session.forwardToGame(events.compactMap(\.event)) }
            if let gamepads = command.gamepads { session.forwardToGame(gamepads: gamepads) }
            do {
                let id = CommandID(command.command)
                let arguments = Data(command.arguments.utf8)
                let result = try id == PlayHostChild.playtestCommand ? PlayHostWire.json(playtestState(session))
                    : session.commands.run(id, json: arguments)
                reply.result = String(decoding: result, as: UTF8.self)
                // A recording playtest records tool steps (network play, tools acting as a client)
                // as the editor's MCP server does for in-process play.
                if let playtest = session.playtest, playtest.isRecording, let json = try? JSONDecoder().decode(JSON.self, from: arguments),
                   EditorSession.recordsAsPlaytestTool(id, json) {
                    playtest.record(.tool(id.rawValue, json))
                }
            } catch {
                reply.error = "\(error)"
            }
            sendFrame()
            send(.reply, PlayHostWire.json(reply))
        case .reloadModule?:
            guard let session, let reload = try? JSONDecoder().decode(PlayHostReload.self, from: payload) else { return }
            var reply = PlayHostReply(id: reload.id)
            do {
                let report = try session.gameModule.loadForPlayHost(URL(fileURLWithPath: reload.module))
                reply.result = String(decoding: PlayHostWire.json(report), as: UTF8.self)
                // Where the new code is, for symbolicating a later crash.
                var ready = PlayHostReady(pid: ProcessInfo.processInfo.processIdentifier)
                ready.moduleName = report.module
                ready.modulePath = session.gameModule.loaded?.loadedURL.path
                ready.moduleBase = ready.modulePath.flatMap(loadAddress(ofImageAt:))
                send(.ready, PlayHostWire.json(ready))
            } catch {
                reply.error = "\(error)"
            }
            // The component types changed: every value is encoded again, in a full frame.
            mirror?.invalidate()
            viewMirror = nil
            sendFrame()
            send(.reply, PlayHostWire.json(reply))
        case .control?:
            guard let session, let control = try? JSONDecoder().decode(PlayHostControl.self, from: payload) else { return }
            if let sequence = control.sequence { controlSequence = max(controlSequence, sequence) }
            if let paused = control.paused {
                // Resuming from a breakpoint forgets its trace, as the Visual Script tab's Continue does.
                if !paused, session.visualScriptStep != nil { session.visualScriptRuntime?.clearTrace(); session.visualScriptStep = nil }
                session.setPaused(paused)
            }
            if let scale = control.timeScale { session.timeScale = scale }
            if let audio {
                if let volume = control.audioVolume { audio.master.volume = volume }
                if let muted = control.audioMuted { audio.master.isMuted = muted }
            }
            if let watched = control.watchedScript { watchedScript = watched }
            flushLog()
        case .edits?:
            guard let session, let mirror, let edits = try? WorldMirrorEdits(decoding: [UInt8](payload)) else { return }
            mirror.apply(edits) { name, error in session.log.warning("Play host: an edit of \(name) didn't apply: \(error)") }
            session.world.propagateTransforms()
        case .uiEvent?:
            guard let session, let event = try? JSONDecoder().decode(PlayHostUIEvent.self, from: payload), let layer = session.world.gameUI else { return }
            let view = event.view.flatMap { layer.shownView(id: $0) } ?? event.entity.flatMap { session.world.entity(for: $0) }.flatMap { layer.view(for: $0) }
            view?.deliver(UIBuildEvent(name: event.name, widget: event.widget, value: event.value, key: event.key))
        case .dialogue?:
            guard let answer = try? JSONDecoder().decode(PlayHostDialogueAnswer.self, from: payload) else { return }
            if answer.advance == true { dialogue.runner?.advance() }
            if let index = answer.choose { dialogue.runner?.choose(index) }
        case .assetsChanged?:
            guard let assets = session?.assets, let ids = try? JSONDecoder().decode([String].self, from: payload) else { return }
            assets.scan()
            for id in ids.compactMap(AssetID.init) where assets.record(id) != nil { assets.reimport(id) }
        case .stop?:
            flushLog()
            audio?.stopAll(fade: 0)
            exit(0)
        default:
            break
        }
    }

    private static func fail(_ message: String) {
        flushLog()
        send(.failed, PlayHostWire.json(PlayHostReply(id: 0, result: nil, error: message)))
        exit(3)
    }

    /// Debug Play: says where to attach, then waits for the editor's go-ahead (other messages
    /// wait their turn; Stop or the editor going away ends the process).
    private static func waitForDebugger() {
        let pid = ProcessInfo.processInfo.processIdentifier
        send(.waitingForDebugger, PlayHostWire.json(PlayHostReady(pid: pid)))
        var held: [PlayHostInbox.Event] = []
        while true {
            for event in messages.take(waitingUntil: Date().addingTimeInterval(0.1)) {
                switch event {
                case .message(let kind, _) where kind == PlayHostMessageKind.debugContinue.rawValue:
                    for event in held { messages.push(event) }
                    return
                case .message(let kind, _) where kind == PlayHostMessageKind.stop.rawValue: exit(0)
                case .closed: exit(0)
                default: held.append(event)
                }
            }
        }
    }

    private static func begin(_ start: PlayHostStart, scene: Data) throws {
        if start.debug == true { waitForDebugger() }
        WorldMirror.registerStandardChannels()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.isPlayHostChild = true
        self.session = session
        if start.audio {
            let audio = AudioSystem.makeDefault()
            self.audio = audio
            if let volume = start.audioVolume { audio.master.volume = volume }
            if let muted = start.audioMuted { audio.master.isMuted = muted }
            session.audioProvider = { audio }
        }
        // Conversations show in the editor's dialogue box; its answers come back as `dialogue`.
        session.dialoguePresenter = dialogue
        let imports = imports
        let requester: @Sendable (AssetID, String) -> Bool = { id, path in
            imports.request(asset: id.description, path: path) { payload in
                PlayHostChildOutput.write(PlayHostChildOutput.handle, PlayHostWire.frame(.importRequest, payload))
            }
        }
        if let project = start.project { try session.openProjectForPlayHost(path: project, importRequester: requester) }
        var ready = PlayHostReady(pid: ProcessInfo.processInfo.processIdentifier)
        if let module = start.module {
            let report = try session.gameModule.loadForPlayHost(URL(fileURLWithPath: module))
            ready.moduleName = report.module
            ready.modulePath = session.gameModule.loaded?.loadedURL.path
            ready.moduleBase = ready.modulePath.flatMap(loadAddress(ofImageAt:))
        }
        // After the module: its components decode as themselves, not as JSON.
        try session.document.loadForPlayHost(scene, url: start.sceneURL.map { URL(fileURLWithPath: $0) })
        session.timeScale = start.timeScale
        session.gameInput.screenSize = start.screenSize
        // A long `play.step` still says it is alive (the watchdog waits for any message).
        session.afterGameFrame = {
            let now = Date()
            if now.timeIntervalSince(lastHeartbeat) > 0.25 {
                lastHeartbeat = now
                send(.heartbeat)
            }
        }
        session.play(paused: start.paused)
        session.world.systemTimer = WorldSystemTimer()
        let mirror = WorldMirrorSource(world: session.world)
        mirror.onEncodingFailure = { name, error in session.log.warning("Play host: \(name) isn't mirrored to the editor: \(error)") }
        self.mirror = mirror
        send(.ready, PlayHostWire.json(ready))
        sendFrame()
    }

    /// The world's change since the last frame, the play state, the game UI, the dialogue, the
    /// visual script tab's graph and (every half second) the timings, then the console.
    private static func sendFrame() {
        guard let session, let mirror else { return }
        inbox.drain(into: session.log)
        let started = Date()
        var (bytes, _) = mirror.nextFrame()
        var header = PlayHostFrameHeader(state: session.playStateResult, mouseCaptured: session.gameInput.isMouseCaptured)
        addNetwork(session, to: &header, bytes: &bytes)
        header.edits = mirror.appliedEdits
        header.control = controlSequence
        if let layer = session.world.gameUI {
            let ui = uiState(layer, world: session.world)
            if ui != lastUI {
                header.ui = ui
                lastUI = ui
            }
        }
        let shown = PlayHostDialogue(state: dialogue.runner.map(\.state), layout: dialogue.layout)
        if shown != lastDialogue {
            header.dialogue = shown
            lastDialogue = shown
        }
        let scripts = session.visualScriptLiveState(watching: watchedScript)
        if scripts != lastScripts {
            header.scripts = scripts ?? PlayHostVisualScripts(watched: "", instances: [], steps: nil, step: nil, truncated: false, lastBreakNode: nil)
            lastScripts = scripts
        }
        if let timer = session.world.systemTimer {
            for (name, ns) in timer.take() { profileSystems[name, default: 0] &+= ns }
        }
        profileMirror += Date().timeIntervalSince(started)
        if Date().timeIntervalSince(lastProfile) >= 0.5, profileFrames > 0 {
            header.profile = takeProfile(session)
        }
        lastHeartbeat = Date()
        send(.frame, PlayHostWire.prefixed(PlayHostWire.json(header), Data(bytes)))
        flushLog()
    }

    /// Network play: its state when it changed, and the client world the Game view shows,
    /// mirrored after the server's bytes.
    private static func addNetwork(_ session: EditorSession, to header: inout PlayHostFrameHeader, bytes: inout [UInt8]) {
        let net = session.netPlay
        let state = net.map { net in
            PlayHostNet(state: net.stateResult, viewedClient: net.viewedClient, overlay: net.showsOverlay ? net.overlayLines() : [],
                        desync: net.desync.map { NetDesyncStateResult($0) }, relevanceRadius: net.server.relevance?.radius,
                        bandwidthLimit: net.server.bandwidthLimit)
        } ?? (lastNet == nil ? nil : PlayHostNet(state: .inactive, viewedClient: nil, overlay: []))
        if state != lastNet {
            header.net = state
            lastNet = state?.state.active == true ? state : nil
        }
        guard let net, let index = net.viewedClient, let client = net.client(index) else {
            viewMirror = nil
            return
        }
        if viewMirror?.client != index || viewMirror?.source.world !== client.world {
            viewMirror = (index, WorldMirrorSource(world: client.world))
            header.viewReset = true
        }
        let view = viewMirror!.source.nextFrame().bytes
        header.viewBytes = view.count
        bytes += view
    }

    /// `host.playtest`: the child's playtest session (its result and recording) for the editor,
    /// which keeps them after Stop (playtest.result, playtest.save).
    static let playtestCommand: CommandID = "host.playtest"

    private static func playtestState(_ session: EditorSession) -> PlayHostPlaytest {
        guard let playtest = session.playtest else { return PlayHostPlaytest(result: session.playtestResult, recording: nil) }
        let recording = playtest.finishedRecording()
        return PlayHostPlaytest(result: playtest.result, recording: recording.steps.isEmpty ? nil : recording)
    }

    private static func noteFrame(seconds: Double) {
        profileFrames += 1
        profileTime += seconds
        profileMax = max(profileMax, seconds)
    }

    private static func takeProfile(_ session: EditorSession) -> PlayHostProfile {
        let frames = max(profileFrames, 1)
        let systems = profileSystems.map { PlayHostSystemTime(name: $0.key, ms: Double($0.value) / 1e6 / Double(frames)) }
            .sorted { $0.ms > $1.ms }.prefix(24)
        let profile = PlayHostProfile(frameMS: profileTime * 1000 / Double(frames), maxFrameMS: profileMax * 1000,
                                      mirrorMS: profileMirror * 1000 / Double(frames), systems: Array(systems),
                                      residentMB: PlayHostChildOutput.residentMegabytes(), entities: session.world.entityCount, frames: profileFrames)
        profileFrames = 0
        profileTime = 0
        profileMax = 0
        profileMirror = 0
        profileSystems = [:]
        lastProfile = Date()
        return profile
    }

    /// The layer as the editor shows it: values, every shown layout and the components' layouts' own values.
    private static func uiState(_ layer: GameUILayer, world: World) -> PlayHostUIState {
        let views = layer.shownViews.map { shown -> PlayHostUIView in
            var source: String? = shown.source.isEmpty ? nil : shown.source
            if source == nil, let asset = shown.view.followedAssetID { source = AssetReference(asset).description }
            return PlayHostUIView(id: shown.id, order: shown.order, source: source, build: source == nil ? shown.view.build : nil,
                                  values: shown.view.values, shown: shown.view.isShown)
        }
        var entityValues: [EntityID: [String: JSONValue]] = [:]
        world.query(UILayoutPlayer.self) { entity, _ in
            guard let id = world.id(of: entity), let view = layer.view(for: entity), !view.values.isEmpty else { return }
            entityValues[id] = view.values
        }
        return PlayHostUIState(values: layer.values, views: views, entityValues: entityValues.isEmpty ? nil : entityValues)
    }

    private static func flushLog() {
        guard let log = session?.log else { return }
        let lines = log.entries.filter { $0.sequence >= logMark }.map { PlayHostLogLine(level: $0.level.rawValue, message: $0.message) }
        logMark = log.nextSequence
        if !lines.isEmpty { send(.log, PlayHostWire.json(lines)) }
    }

    /// Where the library at `path` is mapped (macOS and Linux; nil elsewhere): `atos`,
    /// `llvm-symbolizer` and `addr2line` need it to name the game's frames in a backtrace.
    private static func loadAddress(ofImageAt path: String) -> UInt64? {
        #if canImport(Darwin)
        let name = (path as NSString).lastPathComponent
        for i in 0..<_dyld_image_count() {
            guard let image = _dyld_get_image_name(i), (String(cString: image) as NSString).lastPathComponent == name,
                  let header = _dyld_get_image_header(i) else { continue }
            return UInt64(UInt(bitPattern: header))
        }
        return nil
        #elseif os(Linux)
        // The lowest mapping of the file in /proc/self/maps ("start-end perms offset dev inode path").
        guard let maps = try? String(contentsOfFile: "/proc/self/maps", encoding: .utf8) else { return nil }
        let name = (path as NSString).lastPathComponent
        var lowest: UInt64?
        for line in maps.split(separator: "\n") where (line.split(separator: " ").last.map { ($0 as Substring).hasSuffix("/" + name) } ?? false) {
            guard let start = line.split(separator: "-").first.flatMap({ UInt64($0, radix: 16) }) else { continue }
            lowest = min(lowest ?? start, start)
        }
        return lowest
        #else
        return nil
        #endif
    }
}

/// The child's stdout for messages, written from the main thread and from asset loader
/// threads (import requests): one writer at a time.
enum PlayHostChildOutput {
    nonisolated(unsafe) static var handle: FileHandle?
    private static let lock = NSLock()

    @discardableResult
    static func write(_ handle: FileHandle?, _ data: Data) -> Bool {
        guard let handle = handle ?? self.handle else { return false }
        lock.lock()
        defer { lock.unlock() }
        do {
            try handle.write(contentsOf: data)
            return true
        } catch {
            return false
        }
    }

    /// This process's resident memory in MB (macOS: the task's; Linux: /proc/self/statm).
    static func residentMegabytes() -> Double? {
        #if canImport(Darwin)
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Double(info.resident_size) / 1_048_576 : nil
        #elseif os(Linux)
        guard let text = try? String(contentsOfFile: "/proc/self/statm", encoding: .utf8),
              let pages = text.split(separator: " ").dropFirst().first.flatMap({ Double($0) }) else { return nil }
        return pages * Double(sysconf(Int32(_SC_PAGESIZE))) / 1_048_576
        #else
        return nil
        #endif
    }
}

/// Import requests waiting for the editor's reply (`PlayHostImportReply`), by id. Any thread.
final class PlayHostImportWaiters: @unchecked Sendable {
    private let condition = NSCondition()
    private var nextID = 1
    private var answers: [Int: Bool] = [:]
    private var closed = false

    /// Sends a request with `send` and waits for its answer (false when the editor went away).
    func request(asset: String, path: String, send: (Data) -> Void) -> Bool {
        condition.lock()
        let id = nextID
        nextID += 1
        let isClosed = closed
        condition.unlock()
        if isClosed { return false }
        send(PlayHostWire.json(PlayHostImportRequest(id: id, asset: asset, path: path)))
        condition.lock()
        defer { condition.unlock() }
        while answers[id] == nil, !closed { condition.wait() }
        return answers.removeValue(forKey: id) ?? false
    }

    func answer(_ payload: Data) {
        guard let reply = try? JSONDecoder().decode(PlayHostImportReply.self, from: payload) else { return }
        condition.lock()
        answers[reply.id] = reply.imported
        condition.broadcast()
        condition.unlock()
    }

    func cancelAll() {
        condition.lock()
        closed = true
        condition.broadcast()
        condition.unlock()
    }
}

/// The child's dialogue presenter: keeps the runner shown (the frames carry its state to the
/// editor's dialogue box, whose answers come back as `dialogue` messages).
@MainActor
final class PlayHostDialogueProxy: DialoguePresenter {
    private(set) var runner: DialogueRunner?
    private(set) var layout = ""

    func present(_ runner: DialogueRunner?) { present(runner, layout: "") }

    func present(_ runner: DialogueRunner?, layout: String) {
        self.runner = runner
        self.layout = layout
    }
}

#if !os(Windows)
/// The main thread, for the watchdog signal handler.
nonisolated(unsafe) private var playHostMainThread: pthread_t?

/// SIGUSR1 from the editor's watchdog: abort on the main thread (where the game is stuck), so the
/// crash report's backtrace is the loop's. `pthread_kill` is async-signal-safe.
private func playHostWatchdogHandler(_ signalNumber: Int32) {
    if let main = playHostMainThread { pthread_kill(main, SIGABRT) } else { raise(SIGABRT) }
}
#endif
