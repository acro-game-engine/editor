import Engine
import Foundation

// Play-mode control and input injection, for the toolbar and for AI playtesters: pause, step a
// number of frames (deterministic), time scale, the game camera view, and keyboard, mouse,
// scroll and text played into the game's input (`EditorSession.gameInput`) over game time.
// While playing, the scene and entity commands read and write the live world; Stop restores
// the scene as it was.
//
// ```
// play.start {paused: true}
// input.inject {steps: [{key: "w", duration: 2}]}      // hold W for two seconds of game time
// play.step {frames: 120}                               // run them now, at 1/60 s per frame
// view.screenshot {source: "game"}
// play.stop                                             // the scene is back, byte for byte
// ```
//
// Input actions by name, a virtual gamepad, assertions and recorded playtests are in
// EditorPlaytestCommands.swift (`input.action`, `input.gamepad`, `playtest.*`).

/// Play mode's state, which the play and input commands return.
public struct PlayStateResult: Codable, Equatable, Sendable {
    public var playing: Bool
    public var paused: Bool
    public var timeScale: Double
    /// Game frames and seconds of game time run since Play.
    public var frame: Int
    public var time: Double
    /// Injected events still scheduled, and the seconds of game time until the last.
    public var inputPending: Int
    public var inputSeconds: Double
    /// Keys and mouse buttons down in the game's input.
    public var keys: [Key]
    public var buttons: [MouseButton]
    /// Whether the viewport shows the game camera while playing.
    public var gameCamera: Bool
    /// Whether the play session simulates physics (the scene has colliders).
    public var physics: Bool
    /// Set by play.step: the frames it ran, and why it stopped ("frames", "stopped", "maxFrames" or "entity removed").
    public var stepped: Int?
    public var reason: String?
    /// Whether the game runs in its own process (the editor setting "Run play mode in a separate
    /// process"); nil for in-process play.
    public var separateProcess: Bool?
    /// Out-of-process play: the child's process id and the session's IPC numbers (frames, bytes,
    /// round trips), nil otherwise.
    public var hostPID: Int32?
    public var host: PlayHostStats?
    /// Debug Play: the game process waits for a debugger (`play.continue` lets it go on), and
    /// whether a debugger is attached to it.
    public var debug: Bool?
    public var waitingForDebugger: Bool?
    public var debuggerAttached: Bool?
    /// The last time the game crashed or hung in its own process this session (play ended
    /// then), and how many times; nil when it never did.
    public var lastCrash: PlayCrashReport?
    public var crashes: Int?
    /// Play waits for the game code to build (or for the engine modules to be prepared for this
    /// Swift toolchain, game.modules): it starts by itself when it is; play.state says when.
    public var waitingForGameCode: String?
    /// The project has game code, but it isn't loaded: this play session runs without its
    /// components and systems. Why (the build error, the engine modules' problem).
    public var withoutGameCode: String?
}

extension EditorSession {
    public var playStateResult: PlayStateResult {
        var state = currentPlayState
        if pendingPlay != nil {
            state.waitingForGameCode = gameModule.isWaitingForEngineModules
                ? "the engine modules are being prepared for this Swift toolchain (game.modules), then the game code builds"
                : "the game code is building"
        }
        if isPlaying, gameModule.loaded == nil, let reason = playingWithoutGameCode { state.withoutGameCode = reason }
        if let crash = lastPlayCrash {
            state.lastCrash = crash
            state.crashes = playCrashCount
        }
        return state
    }

    private var currentPlayState: PlayStateResult {
        if let playHost, var state = playHost.state {
            // The child's frame, time, input and physics; this side's pause, scale and view.
            state.playing = true
            state.paused = isPaused
            state.timeScale = timeScale
            state.gameCamera = showsGameCamera
            state.separateProcess = true
            state.hostPID = playHost.process.processIdentifier
            state.host = playHost.stats
            if playHost.debug || playHost.waitingForDebugger {
                state.debug = true
                state.waitingForDebugger = playHost.waitingForDebugger
                state.debuggerAttached = playHost.isBeingDebugged
            }
            return state
        }
        if let playHost {
            // Debug Play before the game started: nothing from it yet.
            return PlayStateResult(playing: true, paused: isPaused, timeScale: timeScale, frame: 0, time: 0, inputPending: 0, inputSeconds: 0,
                                   keys: [], buttons: [], gameCamera: showsGameCamera, physics: false, separateProcess: true,
                                   hostPID: playHost.process.processIdentifier, host: playHost.stats, debug: playHost.debug ? true : nil,
                                   waitingForDebugger: playHost.waitingForDebugger, debuggerAttached: playHost.isBeingDebugged)
        }
        return PlayStateResult(playing: isPlaying, paused: isPaused, timeScale: timeScale, frame: playFrame, time: playTime,
                        inputPending: inputPlayer.pendingCount, inputSeconds: inputPlayer.remaining,
                        keys: Key.allCases.filter { gameInput.isDown($0) }, buttons: MouseButton.allCases.filter { gameInput.isDown($0) },
                        gameCamera: showsGameCamera, physics: physics != nil)
    }
}

private let notPlaying = "not playing (play.start first)"

public enum PlayPauseCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// true pauses, false resumes; omitted toggles.
        public var paused: Bool?
        public init(paused: Bool? = nil) { self.paused = paused }
    }

    public static let id: CommandID = .togglePause
    public static let title = "Pause"
    public static let doc = "Pauses play mode (`paused` true), resumes it (false) or toggles (omitted). Paused, the world doesn't update and scheduled input waits; edits still apply."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PlayStateResult {
        session.setPaused(arguments.paused ?? !session.isPaused)
        return session.playStateResult
    }
}

/// `play.step`'s condition: stop once an entity has stopped moving.
public struct PlayStepCondition: Codable, Equatable, Sendable {
    /// The entity to watch.
    public var entity: EntityID
    /// Stop when the entity's world position has changed by less than `epsilon` over the last
    /// `window` frames. (Only `stopped: true` is supported.)
    public var stopped: Bool
    /// World units (default 0.001).
    public var epsilon: Double?
    /// Frames to compare over (default 10, at least 1): the entity must also have run that many frames.
    public var window: Int?
    public init(entity: EntityID, stopped: Bool = true, epsilon: Double? = nil, window: Int? = nil) {
        self.entity = entity
        self.stopped = stopped
        self.epsilon = epsilon
        self.window = window
    }
}

public enum PlayStepCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Frames to run (default 1, at most 10000). Not with `until`: use `maxFrames`.
        public var frames: Int?
        /// Seconds per frame (default the world's fixed step, 1/60).
        public var dt: Double?
        /// Run until this holds, at most `maxFrames` frames.
        public var until: PlayStepCondition?
        /// With `until`: the most frames to run (default 600, at most 10000).
        public var maxFrames: Int?
        public init(frames: Int? = nil, dt: Double? = nil, until: PlayStepCondition? = nil, maxFrames: Int? = nil) {
            self.frames = frames
            self.dt = dt
            self.until = until
            self.maxFrames = maxFrames
        }
    }

    public static let id: CommandID = .step
    public static let title = "Step"
    public static let doc = "Pauses play mode and runs `frames` game frames now (default 1), each `dt` seconds (default 1/60), with the input scheduled for them. Deterministic: the same scene, input and steps give the same result. With `until` {entity, stopped: true, epsilon?, window?} it runs frames (at most `maxFrames`, default 600) until the entity's world position moved less than `epsilon` (default 0.001) over the last `window` frames (default 10), i.e. it came to rest. Returns the play state with `stepped` (frames run) and `reason`: \"frames\" (ran them all), \"stopped\" (the condition held) or \"maxFrames\" (it never did: the entity is still moving)."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PlayStateResult {
        if let dt = arguments.dt, !(dt > 0 && dt <= 1) { throw CommandError.failed("`dt` must be in (0, 1] seconds") }
        // A recording playtest gets the frames that ran before (real time) and these, at their dt.
        session.playtest?.syncFrames()
        defer { session.playtest?.noteFrames(dt: arguments.dt) }
        guard let condition = arguments.until else {
            if arguments.maxFrames != nil { throw CommandError.failed("`maxFrames` goes with `until`; use `frames`") }
            let frames = arguments.frames ?? 1
            guard (0...10_000).contains(frames) else { throw CommandError.failed("`frames` must be between 0 and 10000") }
            session.step(frames: frames, dt: arguments.dt)
            var state = session.playStateResult
            (state.stepped, state.reason) = (frames, "frames")
            return state
        }
        if arguments.frames != nil { throw CommandError.failed("Give `maxFrames` with `until`, not `frames`") }
        guard condition.stopped else { throw CommandError.failed("`until` needs `stopped: true`") }
        let maxFrames = arguments.maxFrames ?? 600
        guard (0...10_000).contains(maxFrames) else { throw CommandError.failed("`maxFrames` must be between 0 and 10000") }
        let window = max(condition.window ?? 10, 1)
        let epsilon = Float(condition.epsilon ?? 0.001)
        let world = session.world
        _ = try world.require(condition.entity)
        func position() -> Vec3? {
            world.entity(for: condition.entity).map { Transform(matrix: world.worldMatrix(of: $0)).position }
        }
        var history = [position() ?? Vec3.zero]
        var reason = "maxFrames"
        let stepped = session.step(maxFrames: maxFrames, dt: arguments.dt) {
            guard let now = position() else {
                reason = "entity removed"
                return true
            }
            history.append(now)
            guard history.count > window else { return false }
            if length(now - history[history.count - 1 - window]) < epsilon {
                reason = "stopped"
                return true
            }
            return false
        }
        var state = session.playStateResult
        (state.stepped, state.reason) = (stepped ?? 0, reason)
        return state
    }
}

public enum PlaySetTimeScaleCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// 0 to 100; 1 is real time, 0.5 half speed.
        public var scale: Double
        public init(scale: Double) { self.scale = scale }
    }

    public static let id: CommandID = "play.setTimeScale"
    public static let title = "Set Time Scale"
    public static let doc = "Multiplies play mode's dt by `scale` (0 to 100; 1 is real time). Steps use their own dt."
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PlayStateResult {
        guard (0...100).contains(arguments.scale) else { throw CommandError.failed("`scale` must be between 0 and 100") }
        session.timeScale = arguments.scale
        return session.playStateResult
    }
}

public enum PlayStateCommand: EditorCommand {
    public static let id: CommandID = "play.state"
    public static let title = "Play State"
    public static let doc = "Returns whether the editor is playing and paused, the time scale, game frames and seconds run, scheduled input, keys and buttons down in the game, and whether physics runs."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> PlayStateResult {
        session.playStateResult
    }
}

public enum ViewGameCameraCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// true shows the game camera while playing, false the editor camera; omitted toggles.
        public var enabled: Bool?
        public init(enabled: Bool? = nil) { self.enabled = enabled }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var enabled: Bool
    }

    public static let id: CommandID = .toggleGameCamera
    public static let title = "Game View"
    public static let doc = "Whether play happens in the Game view: Play brings the Game tab (the scene's Camera entity) to the front and the game gets the keyboard and the mouse over it; off, Play stays in the Scene view (the editor camera). While playing it switches between the two tabs, and picking a tab sets it. On by default."
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.showsGameCamera = arguments.enabled ?? !session.showsGameCamera
        return Result(enabled: session.showsGameCamera)
    }
}

public enum PlayTouchSimulationCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// true turns touch simulation on, false off; omitted toggles.
        public var enabled: Bool?
        public init(enabled: Bool? = nil) { self.enabled = enabled }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var enabled: Bool
    }

    public static let id: CommandID = "play.touchSimulation"
    public static let title = "Simulate Touch"
    public static let doc = "Whether the mouse acts as a touch screen in the Game view while playing: the left button is a finger (touch 0), and Option / Alt held while dragging adds a second finger mirrored around the view's center, to pinch and twist. The game sees touches and gestures (Input.touches, Input.gestures, touch bindings) instead of the left button, and the .ui layouts' virtual sticks and buttons take them. Agents can also inject touches with input.inject's `touch` steps. Off by default."
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.simulatesTouch = arguments.enabled ?? !session.simulatesTouch
        return Result(enabled: session.simulatesTouch)
    }
}

// MARK: Input

public enum InputInjectCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Run one after another; see the command's doc.
        public var steps: [InputStep]
        /// Drop what is scheduled (and release injected keys) first.
        public var replace: Bool?
        public init(steps: [InputStep], replace: Bool? = nil) {
            self.steps = steps
            self.replace = replace
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// Seconds of game time until the scheduled input is done.
        public var seconds: Double
        public var state: PlayStateResult
    }

    public static let id: CommandID = "input.inject"
    public static let title = "Inject Input"
    public static let doc = """
        Plays input into the game (play mode) over game time, after what is already scheduled (`replace`: instead). \
        Each step does one thing: `key` (or `keys` together) / `button` tapped for one frame, held `duration` seconds, \
        or pressed (`down`: true) / released (false); `mouseTo` [x, y] in game-view points; `mouseBy`; `scroll`; \
        `text`; `touch` [x, y] taps a finger there (`down` true puts it down, false lifts it; `finger` 0, 1… for \
        several), `touchTo` [x, y] moves it (drags, swipes, pinches). The next step starts `wait` seconds later (default the step's `duration`; 0 overlaps them). \
        Game systems read it from the session's gameInput, never the editor's UI. Paused, it waits: play.step runs it \
        frame by frame. Example: [{"key": "w", "duration": 2}, {"key": "space"}].
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { notPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        if arguments.replace == true {
            session.inputPlayer.clear()
            session.gameInput.releaseInjected()
        }
        do {
            let seconds = try session.inputPlayer.enqueue(arguments.steps)
            session.playtest?.record(PlaytestStep(input: arguments.steps, replace: arguments.replace))
            return Result(seconds: seconds, state: session.playStateResult)
        } catch {
            throw CommandError.failed("Inject Input: \(error)")
        }
    }
}

public enum InputClearCommand: EditorCommand {
    public static let id: CommandID = "input.clear"
    public static let title = "Clear Input"
    public static let doc = "Drops scheduled input (input.inject's, input.action's and input.gamepad's) and releases every injected key and button and the virtual gamepad."
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> PlayStateResult {
        session.inputPlayer.clear()
        session.gameInput.releaseInjected()
        if let playtest = session.playtest, session.isPlaying {
            playtest.clearScheduledInput()
            playtest.record(PlaytestStep(clearInput: true))
        }
        return session.playStateResult
    }
}

public enum InputStateCommand: EditorCommand {
    public struct Result: Codable, Equatable, Sendable {
        public var keys: [Key]
        public var buttons: [MouseButton]
        /// Cursor position in game-view points, and its last frame's movement.
        public var mouse: Vec2
        public var mouseDelta: Vec2
        /// Held by injected input (released by input.clear or a step with `down`: false).
        public var injectedKeys: [Key]
        public var pending: Int
        /// Fingers on the screen (touch simulation, `touch` steps): id, position in game-view points, phase.
        public var touches: [TouchInfo]?
        /// Gestures recognized in the last game frame ("tap", "swipe left", "pinch", "drag"…).
        public var gestures: [String]?
    }

    public struct TouchInfo: Codable, Equatable, Sendable {
        public var id: Int
        public var position: Vec2
        public var phase: TouchPhase
    }

    public static let id: CommandID = "input.state"
    public static let title = "Input State"
    public static let doc = "Returns the game's input as of the last game frame: keys and buttons down, the cursor, keys held by injection, events still scheduled, and fingers on the screen and the gestures they made."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> Result {
        let input = session.gameInput
        var gestures = input.gestures.events.map { event in event.direction.map { "\(event.kind.rawValue) \($0.rawValue)" } ?? event.kind.rawValue }
        if input.gestures.drag != nil { gestures.append("drag") }
        if input.gestures.pinch != nil { gestures.append("pinch") }
        return Result(keys: Key.allCases.filter { input.isDown($0) }, buttons: MouseButton.allCases.filter { input.isDown($0) },
                      mouse: input.mousePosition, mouseDelta: input.mouseDelta,
                      injectedKeys: input.injectedHeldKeys.sorted { $0.rawValue < $1.rawValue }, pending: session.inputPlayer.pendingCount,
                      touches: input.touches.isEmpty ? nil : input.touches.map { TouchInfo(id: $0.id, position: $0.position, phase: $0.phase) },
                      gestures: gestures.isEmpty ? nil : gestures)
    }
}
