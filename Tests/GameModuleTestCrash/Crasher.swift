import Engine
import Foundation

// A game that crashes on purpose, for PlayHostTests (out-of-process play): a `Crasher` goes off
// after `afterFrames` frames, or when `key` or `padButton` is down, by calling `fatalError`, writing through a
// bad pointer or looping forever. A `Spinner` moves, turns and spawns children, so the tests can
// check the editor's mirror of the game's world.

public struct Crasher: Component, Equatable, Sendable {
    public static let componentName = "Crasher"
    /// "fatalError", "badPointer" or "hang".
    public var mode: String = "fatalError"
    /// Goes off once it has run this many frames (when `key` is nil).
    public var afterFrames: Int = 3
    /// Goes off when this key is down instead.
    public var key: Key?
    /// Goes off when this gamepad button is down instead.
    public var padButton: GamepadButton?
    public var frames: Int = 0

    public init() {}
}

public struct Spinner: Component, Equatable, Sendable {
    public static let componentName = "Spinner"
    /// Radians per second about y, and units per second along x.
    public var speed: Float = 1
    public var drift: Float = 0.5
    /// Spawns a child every this many frames (0: never).
    public var spawnEvery: Int = 0
    public var frames: Int = 0

    public init() {}
}

/// How many times this game's code was loaded in this process (carried across reloads by the
/// willUnload / didLoad hooks), shown in every `LoadCounter`.
public struct LoadCounter: Component, Equatable, Sendable {
    public static let componentName = "LoadCounter"
    public var loads: Int = 0

    public init() {}
}

nonisolated(unsafe) var crashFixtureLoads = 0

@_cdecl("acro_module_v1")
public func registerCrashFixture(_ module: UnsafeMutableRawPointer) -> Int32 {
    GameModule.register(module) { game in
        game.name = "CrashFixture"
        game.component(Crasher.self) { Crasher() }
        game.component(Spinner.self) { Spinner() }
        game.component(LoadCounter.self) { LoadCounter() }
        game.willUnload { crashFixtureLoads }
        game.didLoad(Int.self) { loads in
            crashFixtureLoads = (loads ?? 0) + 1
            // PlayHostTests: new code that crashes as it loads (in the play host only).
            if CommandLine.arguments.contains("--play-host"), let flag = ProcessInfo.processInfo.environment["ACRO_CRASH_FIXTURE_ON_LOAD"],
               FileManager.default.fileExists(atPath: flag) {
                crasherCallsFatalError()
            }
        }
        game.system("crash.loads") { world, _ in
            world.queryMutating(LoadCounter.self) { _, counter in counter.loads = crashFixtureLoads }
        }
        game.system("crash.spin") { world, _ in
            let dt = world.time.delta
            var spawns: [Entity] = []
            world.queryMutating(Transform.self, Spinner.self) { entity, transform, spinner in
                spinner.frames += 1
                transform.rotation = Quat(angle: spinner.speed * dt, axis: Vec3(0, 1, 0)) * transform.rotation
                transform.position.x += spinner.drift * dt
                if spinner.spawnEvery > 0, spinner.frames % spinner.spawnEvery == 0 { spawns.append(entity) }
            }
            for parent in spawns {
                let child = world.spawn()
                world.add(Transform(position: Vec3(0, 1, 0)), to: child)
                world.add(Name("Spawned"), to: child)
                world.setParent(child, to: parent)
            }
        }
        game.system("crash.crasher") { world, context in
            var mode: String?
            world.queryMutating(Crasher.self) { _, crasher in
                crasher.frames += 1
                if let key = crasher.key {
                    if context.input.isDown(key) { mode = crasher.mode }
                } else if let button = crasher.padButton {
                    if context.input.gamepads.contains(where: { $0.isDown(button) }) { mode = crasher.mode }
                } else if crasher.frames >= crasher.afterFrames {
                    mode = crasher.mode
                }
            }
            if let mode { crasherGoesOff(mode) }
        }
    }
}

nonisolated(unsafe) var crasherKeepsLooping = true
nonisolated(unsafe) var crasherLoops = 0

@inline(never)
func crasherGoesOff(_ mode: String) {
    switch mode {
    case "badPointer": crasherWritesThroughABadPointer()
    case "hang": crasherLoopsForever()
    default: crasherCallsFatalError()
    }
}

@inline(never)
func crasherCallsFatalError() {
    fatalError("Crasher went off")
}

@inline(never)
func crasherWritesThroughABadPointer() {
    let pointer = UnsafeMutablePointer<Int>(bitPattern: 0x10)!
    pointer.pointee = 42
}

@inline(never)
func crasherLoopsForever() {
    while crasherKeepsLooping { crasherLoops &+= 1 }
}
