import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineNet

// Out-of-process play (EditorPlayHost.swift): the game (GameModuleTestCrash, linked from the test
// build's objects) runs in a child process, the editor's built `Editor --play-host`, and the
// session's world mirrors it. Frames, steps and Stop; the same result as in-process play; and
// the crashes the child exists for: `fatalError`, a bad pointer (on a key the Game view
// forwarded) and an endless loop (the watchdog), each ending play with the scene restored and a
// report naming the game function, plus a play.step that was waiting failing with it.
//
// The child is `.build/debug/Editor` from the same build (SwiftPM builds it with the tests).

@MainActor @Suite(.serialized) struct PlayHostTests {
    /// The editor executable of this build.
    static let executable = editorPackageRoot.appendingPathComponent(".build/debug/Editor")

    /// A session that plays out of process, with the crash fixture loaded.
    func makeSession(watchdog: Double = 10) throws -> EditorSession {
        let log = EditorLog()
        log.echoesToStandardOutput = ProcessInfo.processInfo.environment["PLAY_HOST_TEST_LOG"] != nil
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument(empty: true)
        try #require(FileManager.default.isExecutableFile(atPath: Self.executable.path), "build the Editor executable first")
        session.playHostLauncher = PlayHostLauncher(executable: Self.executable)
        session.editorSettings.playWatchdogSeconds = watchdog
        session.gameModule.configure(GameModuleSettings(target: "GameModuleTestCrash", package: editorPackageRoot.path), base: editorPackageRoot)
        let future = try session.gameModule.reload(build: false)
        if case .failure(let error)? = future.outcome { throw error }
        return session
    }

    func unload(_ session: EditorSession) {
        if session.isPlaying { session.stop() }
        try? session.gameModule.unload()
    }

    @discardableResult
    func spawn(_ session: EditorSession, _ name: String, _ components: [any Component]) -> Entity {
        let world = session.world
        let entity = world.spawn()
        world.add(Name(name), to: entity)
        for component in components { world.add(component, to: entity) }
        world.ensureID(of: entity)
        return entity
    }

    /// The fixture's components are only known by name here (the module is loaded at run time).
    func component(_ name: String, _ json: String) throws -> any Component {
        let type = try #require(ComponentRegistry.type(named: name))
        return try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    func spinner(spawnEvery: Int = 0) throws -> any Component {
        try component("Spinner", #"{"speed": 1, "drift": 0.5, "spawnEvery": \#(spawnEvery), "frames": 0}"#)
    }

    func crasher(_ mode: String, afterFrames: Int = 3, key: Key? = nil) throws -> any Component {
        let keyField = key.map { ", \"key\": \"\($0.rawValue)\"" } ?? ""
        return try component("Crasher", "{\"mode\": \"\(mode)\", \"afterFrames\": \(afterFrames), \"frames\": 0\(keyField)}")
    }

    /// `entity`'s fixture component `name` as JSON (sorted keys), nil when it has none.
    func json(_ name: String, of entity: Entity, in world: World) -> String? {
        guard let value = world.component(named: name, of: entity) else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// The `frames` field of `entity`'s fixture component `name`.
    func frames(_ name: String, of entity: Entity, in world: World) -> Int? {
        guard let value = world.component(named: name, of: entity) else { return nil }
        return Mirror(reflecting: value).children.first { $0.label == "frames" }?.value as? Int
    }

    /// Ticks the session in real time until `done` or `seconds` pass.
    func tick(_ session: EditorSession, seconds: Double, until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(seconds)
        while !done(), Date() < deadline {
            session.tick(dt: 1.0 / 60)
            Thread.sleep(forTimeInterval: 1.0 / 120)
        }
    }

    @Test func mirrorsTheGameStepsAndRestoresOnStop() throws {
        let session = try makeSession()
        defer { unload(session) }
        let world = session.world
        let spinning = spawn(session, "Spinner", [Transform(), try spinner(spawnEvery: 5)])
        session.play(paused: true)
        #expect(session.isPlayingOutOfProcess)
        let pid = try #require(session.playHost?.process.processIdentifier)
        #expect(pid != ProcessInfo.processInfo.processIdentifier)
        #expect(session.playFrame == 0)

        let state = try session.commands.run(PlayStepCommand.self, .init(frames: 10))
        #expect(state.frame == 10 && state.separateProcess == true)
        #expect(session.playFrame == 10 && session.isPaused)
        // The game's world, here: moved, counted, and two children spawned there.
        #expect(frames("Spinner", of: spinning, in: world) == 10)
        let x = try #require(world.get(Transform.self, for: spinning)?.position.x)
        #expect(abs(x - 0.5 * 10 / 60) < 1e-5)
        #expect(world.children(of: spinning).count == 2)
        #expect(world.children(of: spinning).allSatisfy { world.get(Name.self, for: $0)?.value == "Spawned" })

        // Real time: unpaused, ticks advance the game.
        session.setPaused(false)
        tick(session, seconds: 10) { session.playFrame >= 20 }
        #expect(session.playFrame >= 20)
        #expect(session.playHost?.stats.frames ?? 0 >= 10)

        session.stop()
        #expect(!session.isPlaying && session.playHost == nil)
        #expect(world.get(Transform.self, for: spinning)?.position == .zero)
        #expect(frames("Spinner", of: spinning, in: world) == 0)
        #expect(world.children(of: spinning).isEmpty)
        #expect(session.lastPlayCrash == nil)
    }

    @Test func outOfProcessStepsMatchInProcessPlay() throws {
        let session = try makeSession()
        defer { unload(session) }
        let world = session.world
        let spinning = spawn(session, "Spinner", [Transform(position: Vec3(1, 2, 3)), try spinner(spawnEvery: 7)])
        func run() throws -> (Transform?, String?, [Transform?]) {
            session.play(paused: true)
            try session.commands.run(PlayStepCommand.self, .init(frames: 45))
            defer { session.stop() }
            return (world.get(Transform.self, for: spinning), json("Spinner", of: spinning, in: world),
                    world.children(of: spinning).map { world.get(Transform.self, for: $0) })
        }
        session.editorSettings.playInSeparateProcess = false
        let inProcess = try run()
        session.editorSettings.playInSeparateProcess = true
        let outOfProcess = try run()
        #expect(inProcess.0 != nil && inProcess.2.count == 6)
        #expect(outOfProcess.0 == inProcess.0)
        #expect(outOfProcess.1 == inProcess.1)
        #expect(outOfProcess.2 == inProcess.2)
    }

    @Test func fatalErrorEndsPlayWithAReport() throws {
        let session = try makeSession()
        defer { unload(session) }
        let world = session.world
        let entity = spawn(session, "Crasher", [Transform(), try crasher("fatalError", afterFrames: 3)])
        var reported: PlayCrashReport?
        session.onPlayCrash = { reported = $0 }
        session.play()
        #expect(session.isPlayingOutOfProcess)
        tick(session, seconds: 30) { !session.isPlaying }
        #expect(!session.isPlaying)
        let crash = try #require(session.lastPlayCrash)
        #expect(reported == crash)
        #expect(crash.kind == "signal")
        #expect(crash.signal == SIGTRAP || crash.signal == SIGILL)
        #expect(crash.message?.contains("Crasher went off") == true)
        #expect(crash.gameFrames.contains { $0.contains("crasherCallsFatalError") }, "\(crash.text)")
        #expect(crash.text.contains("Game crashed: SIG"))
        // The scene as it was at Play; the editor's console has it.
        #expect(frames("Crasher", of: entity, in: world) == 0)
        #expect(session.log.entries.contains { $0.level == .error && $0.message.hasPrefix("Game crashed") })
        #expect(session.playCrashCount == 1)
        // And play works again.
        let crasherType = try #require(ComponentRegistry.type(named: "Crasher"))
        world.remove(crasherType, from: entity)
        session.play(paused: true)
        #expect(session.isPlayingOutOfProcess)
        try session.commands.run(PlayStepCommand.self, .init(frames: 5))
        #expect(session.playFrame == 5)
        session.stop()
    }

    @Test func badPointerOnAForwardedKey() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Crasher", [try crasher("badPointer", key: .k)])
        session.play()
        tick(session, seconds: 1) { session.playFrame >= 5 }
        #expect(session.isPlaying && session.playFrame >= 5)
        session.forwardToGame([.key(.k, down: true)])
        tick(session, seconds: 30) { !session.isPlaying }
        let crash = try #require(session.lastPlayCrash)
        #expect(crash.signal == SIGSEGV || crash.signal == SIGBUS)
        #expect(crash.gameFrames.contains { $0.contains("crasherWritesThroughABadPointer") }, "\(crash.text)")
    }

    @Test func endlessLoopTripsTheWatchdog() throws {
        let session = try makeSession(watchdog: 2)
        defer { unload(session) }
        spawn(session, "Crasher", [try crasher("hang", afterFrames: 2)])
        let start = Date()
        session.play()
        tick(session, seconds: 30) { !session.isPlaying }
        #expect(!session.isPlaying)
        #expect(Date().timeIntervalSince(start) < 15)
        let crash = try #require(session.lastPlayCrash)
        #expect(crash.kind == "hang")
        #expect(crash.reason.contains("stopped answering"))
        #expect(crash.gameFrames.contains { $0.contains("crasherLoopsForever") }, "\(crash.text)")
    }

    @Test func waitingStepFailsWithTheCrash() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Crasher", [try crasher("fatalError", key: .space)])
        session.play(paused: true)
        try session.commands.run(PlayStepCommand.self, .init(frames: 3))
        // Injected input runs in the game's process too.
        _ = try session.commands.run(InputInjectCommand.self, .init(steps: [InputStep(key: .space, duration: 1)]))
        do {
            try session.commands.run(PlayStepCommand.self, .init(frames: 10))
            Issue.record("play.step should have failed")
        } catch {
            #expect("\(error)".hasPrefix("Game crashed: SIG"))
        }
        #expect(!session.isPlaying)
        let crash = try #require(session.lastPlayCrash)
        #expect(crash.frame >= 3)
    }

    @Test func inProcessWhenTheSettingIsOffOrThereIsNoLauncher() throws {
        let session = try makeSession()
        defer { unload(session) }
        session.editorSettings.playInSeparateProcess = false
        session.play()
        #expect(session.isPlaying && !session.isPlayingOutOfProcess)
        #expect(session.playStateResult.separateProcess == nil)
        session.stop()
        session.editorSettings.playInSeparateProcess = true
        session.playHostLauncher = nil
        session.play()
        #expect(session.isPlaying && !session.isPlayingOutOfProcess)
        session.stop()
        // Playtests always play here.
        session.playHostLauncher = PlayHostLauncher(executable: Self.executable)
        _ = try session.commands.run(PlaytestStartCommand.self, .init())
        #expect(session.isPlaying && !session.isPlayingOutOfProcess)
        session.stop()
    }

    @Test func settingsValidateTheWatchdog() throws {
        let session = EditorSession()
        #expect(session.editorSettings.playInSeparateProcess && session.editorSettings.playWatchdogSeconds == 10)
        #expect(throws: (any Error).self) { try session.commands.run(SettingsSetEditorCommand.self, .init(playWatchdogSeconds: 0)) }
        let settings = try session.commands.run(SettingsSetEditorCommand.self, .init(playInSeparateProcess: false, playWatchdogSeconds: 30))
        #expect(!settings.playInSeparateProcess && settings.playWatchdogSeconds == 30)
        let decoded = try JSONDecoder().decode(EditorSettings.self, from: Data(#"{"playWatchdogSeconds": 9999}"#.utf8))
        #expect(decoded.playInSeparateProcess && decoded.playWatchdogSeconds == 600)
    }
}
