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
}

/// One frame's worth of real time and the input the Game view forwarded.
struct PlayHostTick: Codable, Equatable, Sendable {
    var dt: Double
    var events: [PlayHostInputEvent]
    var screenSize: Vec2?
}

struct PlayHostCommand: Codable, Equatable, Sendable {
    var id: Int
    var command: String
    /// The arguments' JSON (UTF-8).
    var arguments: String
    /// Input the Game view forwarded since the last tick (the command's frames get it first).
    var events: [PlayHostInputEvent]?
}

struct PlayHostControl: Codable, Equatable, Sendable {
    var paused: Bool?
    var timeScale: Double?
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
    /// The game UI layer's values and the layouts game code shown (nil: unchanged since the last frame).
    var ui: PlayHostUIState?
}

struct PlayHostUIState: Codable, Equatable, Sendable {
    var values: [String: JSONValue]
    var layouts: [PlayHostShownLayout]
}

struct PlayHostShownLayout: Codable, Equatable, Sendable {
    var layout: String
    var order: Int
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
