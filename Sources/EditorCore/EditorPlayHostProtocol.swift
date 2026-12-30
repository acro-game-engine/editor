import Engine
import Foundation

// The wire protocol between the editor and its play host (EditorPlayHost.swift: the editor's
// side; EditorPlayHostChild.swift: the child's). Messages go over the child's stdin (editor to
// child) and a copy of its original stdout (child to editor; the child points its own stdout at
// stderr, so `print` from game code can't corrupt the stream), as frames:
//
//     u32 little-endian length (of what follows), u8 kind, payload
//
// Control messages are JSON. A frame message is a u32 length and its JSON header, then the
// world mirror's bytes (EngineNet's `WorldMirrorSource`: a NetSnapshot delta against the
// previous frame). Everything is ordered and reliable, so there are no acks: each request the
// editor sends has a reply or a frame, in order.

/// Message kinds.
enum PlayHostMessageKind: UInt8 {
    // Editor → child.
    /// `PlayHostStart` JSON (u32 length) then the scene file's bytes.
    case start = 1
    /// `PlayHostTick` JSON: run one frame (the child answers with a frame).
    case tick = 2
    /// `PlayHostCommand` JSON: run an editor command in the child (answered by a frame, then a reply).
    case command = 3
    /// `PlayHostControl` JSON: pause, time scale.
    case control = 4
    /// End play: the child exits.
    case stop = 5
    /// `WorldMirrorEdits` (binary): edits made in the editor while playing, applied before the next tick.
    case edits = 6
    /// `PlayHostUIEvent` JSON: a game UI widget was used in the editor's copy of a layout.
    case uiEvent = 7
    /// `PlayHostDialogueAnswer` JSON: the player continued or chose in the editor's dialogue box.
    case dialogue = 8
    /// `PlayHostImportReply` JSON: the editor imported (or failed to import) a requested asset.
    case importReply = 9
    /// `[String]` JSON: asset ids the editor reimported (the child reloads them from the Library).
    case assetsChanged = 20
    /// Debug Play: a debugger is attached (or the user went on without one): load and play.
    case debugContinue = 21
    /// `PlayHostReload` JSON: the editor reloaded game code while playing: the child swaps the
    /// module in as in-process reload does (answered by a full frame, then a reply).
    case reloadModule = 22

    // Child → editor.
    /// `PlayHostReady` JSON: the game is loaded and play started (a full frame follows).
    case ready = 10
    /// `PlayHostFrameHeader` JSON (u32 length), then the mirror bytes.
    case frame = 11
    /// `PlayHostReply` JSON.
    case reply = 12
    /// `[PlayHostLogLine]` JSON: the child's console.
    case log = 13
    /// Nothing: the child is alive (sent during long steps).
    case heartbeat = 14
    /// `PlayHostReply` JSON with the error: starting failed; the child exits.
    case failed = 15
    /// `PlayHostImportRequest` JSON: an asset isn't imported yet (the child's Library is read-only).
    case importRequest = 16
    /// `PlayHostReady` JSON (pid only): Debug Play: the child waits for `debugContinue`.
    case waitingForDebugger = 17
}

/// What the child needs to start playing the editor's scene.
struct PlayHostStart: Codable, Equatable, Sendable {
    /// The open project's folder (nil: none).
    var project: String?
    /// The game module library the editor has loaded (its mapped copy), nil without game code.
    var module: String?
    /// The scene's file (for `context.scene` and relative scene loads), nil when untitled.
    var sceneURL: String?
    var paused: Bool
    var timeScale: Double
    /// Game view size in points (`Input.screenSize`).
    var screenSize: Vec2
    /// Open an audio device (the editor has one); else the offline device.
    var audio: Bool
    /// Debug Play: wait for `debugContinue` before loading anything (attach a debugger meanwhile).
    var debug: Bool? = nil
    /// The editor's master volume and mute at Play (later changes come as `PlayHostControl`).
    var audioVolume: Float? = nil
    var audioMuted: Bool? = nil
}

/// One frame's worth of real time and the input the Game view forwarded.
struct PlayHostTick: Codable, Equatable, Sendable {
    var dt: Double
    var events: [PlayHostInputEvent]
    var screenSize: Vec2?
    /// The editor window's gamepads, when they changed since the last message (nil: as before).
    var gamepads: [GamepadSnapshot]? = nil
}

struct PlayHostCommand: Codable, Equatable, Sendable {
    var id: Int
    var command: String
    /// The arguments' JSON (UTF-8).
    var arguments: String
    /// Input the Game view forwarded since the last tick (the command's frames get it first).
    var events: [PlayHostInputEvent]?
    /// The gamepads, as in `PlayHostTick`.
    var gamepads: [GamepadSnapshot]? = nil
}

struct PlayHostControl: Codable, Equatable, Sendable {
    /// Increases with every control message: frames say which one the child applied last, so
    /// a pause that starts in the child (a breakpoint) is told from one the editor just undid.
    var sequence: Int? = nil
    var paused: Bool? = nil
    var timeScale: Double? = nil
    /// The game's master bus: the editor's volume and mute.
    var audioVolume: Float? = nil
    var audioMuted: Bool? = nil
    /// The visual script graph the editor's Visual Script tab shows ("" for none): the child
    /// sends its instances' live state (`PlayHostVisualScripts`).
    var watchedScript: String? = nil
}

struct PlayHostReady: Codable, Equatable, Sendable {
    var pid: Int32
    /// The game module as the child mapped it and its load address (for symbolicating backtraces).
    var modulePath: String?
    var moduleBase: UInt64?
    var moduleName: String?
}

/// What travels with each mirrored frame.
struct PlayHostFrameHeader: Codable, Equatable, Sendable {
    var state: PlayStateResult
    /// The game captured the mouse (FPS look): the editor locks the cursor.
    var mouseCaptured: Bool
    /// The game UI layer's values and the layouts on it (nil: unchanged since the last frame).
    var ui: PlayHostUIState?
    /// The last `WorldMirrorEdits.sequence` and `PlayHostControl.sequence` the child applied.
    var edits: UInt32? = nil
    var control: Int? = nil
    /// The child's visual script debugging state for the watched graph (nil: unchanged).
    var scripts: PlayHostVisualScripts? = nil
    /// The conversation the game shows (nil: unchanged; `.none` state: none).
    var dialogue: PlayHostDialogue? = nil
    /// The game process's timings and memory, every few frames.
    var profile: PlayHostProfile? = nil
    /// Network play in the child (nil: unchanged; `state.active` false: none).
    var net: PlayHostNet? = nil
    /// Network play: bytes at the end of the mirror's that mirror the client world the Game view
    /// shows (`net.view`); `viewReset` when they start a new one (a full frame for an empty world).
    var viewBytes: Int? = nil
    var viewReset: Bool? = nil
}

/// The child's network play (`EditorNetPlay`), for the editor's Network menu, panel and overlay.
public struct PlayHostNet: Codable, Equatable, Sendable {
    public var state: NetPlayStateResult
    /// The client the Game view shows (nil: the server).
    public var viewedClient: Int?
    /// The viewport overlay's lines (empty when it is off).
    public var overlay: [String]
    public var desync: NetDesyncStateResult?
    public var relevanceRadius: Float?
    public var bandwidthLimit: Int?
}

/// The child's playtest session (`host.playtest`).
struct PlayHostPlaytest: Codable, Equatable, Sendable {
    var result: PlaytestResult
    var recording: Playtest?
}

struct PlayHostReload: Codable, Equatable, Sendable {
    var id: Int
    /// The new module's library (the editor's mapped copy).
    var module: String
}

/// The child's game UI layer: values every layout reads, the `UILayoutPlayer` layouts' own
/// values (by entity id), and every layout shown by code or added (`GameUILayer.shownViews`).
struct PlayHostUIState: Codable, Equatable, Sendable {
    var values: [String: JSONValue]
    var views: [PlayHostUIView]
    var entityValues: [EntityID: [String: JSONValue]]? = nil
}

struct PlayHostUIView: Codable, Equatable, Sendable {
    /// `GameUILayer.ShownView.id` in the child.
    var id: Int
    var order: Int
    /// The `.ui` file ("UI/hud.ui" or "asset:<id>"), or the layout itself when built in code.
    var source: String?
    var build: UIBuild?
    /// The view's own values (`UIBuildView.set`).
    var values: [String: JSONValue]
    var shown: Bool
}

/// A game UI widget used in the editor's copy of a layout, for the child's layout.
struct PlayHostUIEvent: Codable, Equatable, Sendable {
    /// The child's `PlayHostUIView.id`, or the entity whose `UILayoutPlayer` layout it is.
    var view: Int?
    var entity: EntityID?
    var name: String
    var widget: String
    var value: JSONValue?
    var key: String?
}

/// The conversation the child's dialogue system shows (`DialoguePresenter`), and its layout.
struct PlayHostDialogue: Codable, Equatable, Sendable {
    var state: DialogueRunner.State?
    var layout: String
}

struct PlayHostDialogueAnswer: Codable, Equatable, Sendable {
    var advance: Bool? = nil
    var choose: Int? = nil
}

struct PlayHostImportRequest: Codable, Equatable, Sendable {
    var id: Int
    var asset: String
    var path: String
}

struct PlayHostImportReply: Codable, Equatable, Sendable {
    var id: Int
    var imported: Bool
}

/// The game process's own numbers (`play.state`'s `host.game`, the Stats and Profiler panels).
public struct PlayHostProfile: Codable, Equatable, Sendable {
    /// Milliseconds per game frame (the world's update, its systems and the play loop), mean
    /// and max over the frames since the last report.
    public var frameMS: Double
    public var maxFrameMS: Double
    /// Encoding the mirror and the frame message, mean ms.
    public var mirrorMS: Double
    /// The systems by time, ms per frame (mean), most expensive first (at most 24).
    public var systems: [PlayHostSystemTime]
    /// The child's resident memory in MB (nil where it can't be read).
    public var residentMB: Double?
    public var entities: Int
    public var frames: Int
}

public struct PlayHostSystemTime: Codable, Equatable, Sendable {
    public var name: String
    public var ms: Double
}

/// Live visual script state from the child for the graph the Visual Script tab shows, and the
/// breakpoint trace (`vscript.step`).
public struct PlayHostVisualScripts: Codable, Equatable, Sendable {
    public struct Instance: Codable, Equatable, Sendable {
        public var entity: EntityID?
        public var key: String
        public var variables: [String: String]
        /// Node id → pin → value, as text.
        public var outputs: [String: [String: String]]
        public var halted: Bool
        public var pending: Int
        /// Node id → seconds of world time it last ran.
        public var activity: [String: Double]
    }
    public struct Step: Codable, Equatable, Sendable {
        public var graph: String
        public var entity: EntityID?
        public var function: String?
        public var node: String
        public var depth: Int
        public var inputs: [String: String]
        public var outputs: [String: String]
        public var variables: [String: String]
        public var error: String?
    }
    /// The graph watched ("" none).
    public var watched: String
    public var instances: [Instance]
    /// The breakpoint trace and the step shown (nil when not paused at one).
    public var steps: [Step]?
    public var step: Int?
    public var truncated: Bool
    public var lastBreakNode: String?
}

struct PlayHostReply: Codable, Equatable, Sendable {
    var id: Int
    /// The command's JSON result (UTF-8), or why it failed.
    var result: String?
    var error: String?
}

struct PlayHostLogLine: Codable, Equatable, Sendable {
    var level: Int
    var message: String
}

/// `InputEvent` on the wire (the engine's type isn't Codable).
struct PlayHostInputEvent: Codable, Equatable, Sendable {
    var kind: String
    var key: Key?
    var button: MouseButton?
    var down: Bool?
    var vector: Vec2?
    var text: String?
    var touch: Int?
    var phase: TouchPhase?

    init?(_ event: InputEvent) {
        kind = ""
        switch event {
        case .key(let key, let down): (kind, self.key, self.down) = ("key", key, down)
        case .button(let button, let down): (kind, self.button, self.down) = ("button", button, down)
        case .mouseMove(let to): (kind, vector) = ("mouseMove", to)
        case .mouseMotion(let by): (kind, vector) = ("mouseMotion", by)
        case .scroll(let delta): (kind, vector) = ("scroll", delta)
        case .text(let text): (kind, self.text) = ("text", text)
        case .touch(let id, let phase, let position): (kind, touch, self.phase, vector) = ("touch", id, phase, position)
        case .deviceMotion: return nil
        }
    }

    var event: InputEvent? {
        switch kind {
        case "key": key.map { .key($0, down: down ?? false) }
        case "button": button.map { .button($0, down: down ?? false) }
        case "mouseMove": vector.map { .mouseMove(to: $0) }
        case "mouseMotion": vector.map { .mouseMotion(by: $0) }
        case "scroll": vector.map { .scroll($0) }
        case "text": text.map { .text($0) }
        case "touch": (touch.flatMap { id in phase.flatMap { p in vector.map { InputEvent.touch(id: id, phase: p, position: $0) } } })
        default: nil
        }
    }
}

/// Reads and writes framed messages on file handles (blocking; the reader runs on a thread of its own).
enum PlayHostWire {
    /// Messages larger than this are refused (a corrupt stream).
    static let maxMessage = 1 << 30

    static func frame(_ kind: PlayHostMessageKind, _ payload: Data) -> Data {
        var data = Data(capacity: payload.count + 5)
        var length = UInt32(payload.count + 1).littleEndian
        withUnsafeBytes(of: &length) { data.append(contentsOf: $0) }
        data.append(kind.rawValue)
        data.append(payload)
        return data
    }

    /// A JSON part with its u32 length, then `rest`.
    static func prefixed(_ json: Data, _ rest: Data) -> Data {
        var data = Data(capacity: json.count + rest.count + 4)
        var length = UInt32(json.count).littleEndian
        withUnsafeBytes(of: &length) { data.append(contentsOf: $0) }
        data.append(json)
        data.append(rest)
        return data
    }

    /// Splits `prefixed`'s output.
    static func split(_ payload: Data) -> (json: Data, rest: Data)? {
        guard payload.count >= 4 else { return nil }
        let bytes = [UInt8](payload.prefix(4))
        let length = Int(UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24)
        guard payload.count >= 4 + length else { return nil }
        let start = payload.startIndex + 4
        return (Data(payload[start..<start + length]), Data(payload[(start + length)...]))
    }

    /// Reads exactly `count` bytes; nil at the end of the stream.
    static func read(_ handle: FileHandle, count: Int) -> Data? {
        var data = Data()
        while data.count < count {
            guard let chunk = try? handle.read(upToCount: count - data.count), !chunk.isEmpty else { return nil }
            data.append(chunk)
        }
        return data
    }

    /// The next message; nil at the end of the stream (or a malformed one).
    static func readMessage(_ handle: FileHandle) -> (kind: UInt8, payload: Data)? {
        guard let header = read(handle, count: 4) else { return nil }
        let b = [UInt8](header)
        let length = Int(UInt32(b[0]) | UInt32(b[1]) << 8 | UInt32(b[2]) << 16 | UInt32(b[3]) << 24)
        guard length >= 1, length <= maxMessage, let body = read(handle, count: length) else { return nil }
        return (body[body.startIndex], Data(body.dropFirst()))
    }

    static func json<T: Encodable>(_ value: T) -> Data {
        (try? JSONEncoder().encode(value)) ?? Data("{}".utf8)
    }
}
