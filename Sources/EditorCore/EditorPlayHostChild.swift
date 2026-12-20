import Engine
import Foundation
#if canImport(Darwin)
import Darwin
#elseif os(Windows)
import ucrt
#elseif canImport(Glibc)
import Glibc
#endif

// The play host: the editor executable started as `Editor --play-host` by EditorPlayHost.swift,
// with no window and no GPU. It gets the editor's scene (saved with its entity ids), the project
// folder and the game module the editor loaded, then plays the scene exactly as in-process play
// does: an `EditorSession` of its own runs `play()`, `tick(dt:)` and the play commands
// (`play.step`, `input.inject`…), so systems, scripts, physics, visual scripts, the fixed step
// and time scale are the same code. After every frame it sends the world (a `WorldMirrorSource`
// delta), the play state and its console to the editor.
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
    private static var lastUI: PlayHostUIState?
    private static var lastHeartbeat = Date()

    public static func run() -> Never {
        out = takeOverStandardOutput()
        CrashReporter.install()
        CrashReporter.setInfo("Process", "editor play host")
        installWatchdogSignal()
        inbox.install()
        let input = PlayHostUnchecked(FileHandle.standardInput)
        let messages = PlayHostInbox()
        let reader = Thread {
            let input = input.value
            while let message = PlayHostWire.readMessage(input) { messages.push(.message(message.kind, message.payload)) }
            messages.push(.closed)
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
        do {
            try out.write(contentsOf: PlayHostWire.frame(kind, payload))
        } catch {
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
            session.assets?.pump()
            session.tick(dt: tick.dt)
            audio?.update(dt: tick.dt)
            sendFrame()
        case .command?:
            guard let session, let command = try? JSONDecoder().decode(PlayHostCommand.self, from: payload) else { return }
            var reply = PlayHostReply(id: command.id)
            if let events = command.events { session.forwardToGame(events.compactMap(\.event)) }
            do {
                let result = try session.commands.run(CommandID(command.command), json: Data(command.arguments.utf8))
                reply.result = String(decoding: result, as: UTF8.self)
            } catch {
                reply.error = "\(error)"
            }
            sendFrame()
            send(.reply, PlayHostWire.json(reply))
        case .control?:
            guard let session, let control = try? JSONDecoder().decode(PlayHostControl.self, from: payload) else { return }
            if let paused = control.paused { session.setPaused(paused) }
            if let scale = control.timeScale { session.timeScale = scale }
            flushLog()
        case .stop?:
            flushLog()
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

    private static func begin(_ start: PlayHostStart, scene: Data) throws {
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        self.session = session
        if start.audio {
            let audio = AudioSystem.makeDefault()
            self.audio = audio
            session.audioProvider = { audio }
        }
        if let project = start.project { try session.openProjectForPlayHost(path: project) }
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
        let mirror = WorldMirrorSource(world: session.world)
        mirror.onEncodingFailure = { name, error in session.log.warning("Play host: \(name) isn't mirrored to the editor: \(error)") }
        self.mirror = mirror
        send(.ready, PlayHostWire.json(ready))
        sendFrame()
    }

    /// The world's change since the last frame, the play state and the game UI, then the console.
    private static func sendFrame() {
        guard let session, let mirror else { return }
        inbox.drain(into: session.log)
        let (bytes, _) = mirror.nextFrame()
        var header = PlayHostFrameHeader(state: session.playStateResult, mouseCaptured: session.gameInput.isMouseCaptured)
        if let layer = session.world.gameUI {
            let ui = PlayHostUIState(values: layer.values, layouts: layer.shownLayouts.map { PlayHostShownLayout(layout: $0.layout, order: $0.order) })
            if ui != lastUI {
                header.ui = ui
                lastUI = ui
            }
        }
        lastHeartbeat = Date()
        send(.frame, PlayHostWire.prefixed(PlayHostWire.json(header), Data(bytes)))
        flushLog()
    }

    private static func flushLog() {
        guard let log = session?.log else { return }
        let lines = log.entries.filter { $0.sequence >= logMark }.map { PlayHostLogLine(level: $0.level.rawValue, message: $0.message) }
        logMark = log.nextSequence
        if !lines.isEmpty { send(.log, PlayHostWire.json(lines)) }
    }

    /// Where the library at `path` is mapped (macOS; nil elsewhere): `atos` needs it to name the
    /// game's frames in a backtrace.
    private static func loadAddress(ofImageAt path: String) -> UInt64? {
        #if canImport(Darwin)
        let name = (path as NSString).lastPathComponent
        for i in 0..<_dyld_image_count() {
            guard let image = _dyld_get_image_name(i), (String(cString: image) as NSString).lastPathComponent == name,
                  let header = _dyld_get_image_header(i) else { continue }
            return UInt64(UInt(bitPattern: header))
        }
        #endif
        return nil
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
