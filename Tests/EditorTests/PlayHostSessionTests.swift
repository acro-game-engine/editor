#if !os(Windows)  // POSIX process checks (kill, setenv)
import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineNet

// Out-of-process play, phase 3 (PlayHostTests' suite, so its child processes run one at a time):
// network play and playtests run in the game's process, game code reloads there while playing,
// the play tools answer as in-process play does, and starting, stopping and quitting never
// hang or leave a game process behind.

extension PlayHostTests {
    /// Steps out of process (play.step) until `done`, at most `frames`.
    func step(_ session: EditorSession, frames: Int, until done: () -> Bool) throws {
        var run = 0
        while !done(), run < frames, session.isPlaying {
            try session.commands.run(PlayStepCommand.self, .init(frames: 5))
            run += 5
        }
    }

    func isRunning(_ pid: Int32) -> Bool { kill(pid, 0) == 0 }

    func waitForExit(_ pid: Int32, seconds: Double = 5) -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while isRunning(pid), Date() < deadline { Thread.sleep(forTimeInterval: 0.05) }
        return !isRunning(pid)
    }

    @Test func networkPlayRunsInTheGameProcess() throws {
        let session = try makeSession()
        defer { unload(session) }
        let spinning = spawn(session, "Spinner", [Transform(), try spinner()])
        spawn(session, "Camera", [Transform(position: Vec3(0, 2, 8)), Camera()])
        // net.start plays (out of process) and starts network play there.
        var state = try call(session, "net.start", ["clients": 2])
        #expect(session.isPlayingOutOfProcess)
        #expect(state["active"] as? Bool == true && (state["clients"] as? [Any])?.count == 2)
        #expect(session.netPlay == nil && session.isNetPlaying)
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        #expect(session.netPlayState.clients.count == 2)
        try step(session, frames: 120) { session.netPlayState.clients.allSatisfy { $0.connected } }
        #expect(session.netPlayState.clients.allSatisfy { $0.connected })

        // The Game view shows client 2's world, mirrored from the game's process.
        state = try call(session, "net.view", ["target": "client 2"])
        #expect(state["view"] as? String == "client 2")
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        let client = session.gameWorld
        #expect(client !== session.world)
        let id = try #require(session.world.id(of: spinning))
        let mirrored = try #require(client.entity(for: id))
        #expect((client.get(Transform.self, for: mirrored)?.position.x ?? 0) > 0)
        #expect(session.playHost?.net?.viewedClient == 2)

        // Conditions, stats, overlay, bandwidth and desync replay answer from there.
        state = try call(session, "net.setConditions", ["client": 1, "latencyMs": 40])
        #expect(((state["clients"] as? [[String: Any]])?.first?["down"] as? [String: Any])?["latencyMs"] as? Double == 40)
        let stats = try session.commands.run(NetStatsCommand.self)
        #expect(stats.clients.count == 2 && stats.time > 0)
        try session.commands.run(PlayStepCommand.self, .init(frames: 1))
        #expect(session.playHost?.net?.overlay.first?.hasPrefix("Game View: client 2") == true)
        _ = try call(session, "net.overlay", ["show": false])
        try session.commands.run(PlayStepCommand.self, .init(frames: 1))
        #expect(session.playHost?.net?.overlay.isEmpty == true)
        _ = try call(session, "net.bandwidth", ["client": 1])
        _ = try call(session, "net.desync.start", ["client": 1])
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))
        #expect(session.playHost?.net?.desync?.recording == true)
        _ = try call(session, "net.desync.stop")
        let report = try call(session, "net.desync.report")
        #expect(report["summary"] != nil)
        // The Network panel reads it all from there too.
        let panel = NetworkDebuggerPanel(session: session)
        panel.refresh(time: 0, force: true)
        #expect(panel.clientsTable.rowCount == 3)

        // Back to the server, then net.stop: play goes on.
        _ = try call(session, "net.view", ["target": "server"])
        #expect(session.gameWorld === session.world)
        _ = try call(session, "net.stop")
        try session.commands.run(PlayStepCommand.self, .init(frames: 1))
        #expect(!session.isNetPlaying && session.isPlayingOutOfProcess)
        session.stop()
    }

    @Test func aCrashDuringNetworkPlayEndsItWithTheReport() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Spinner", [Transform(), try spinner()])
        spawn(session, "Crasher", [try crasher("fatalError", key: .k)])
        _ = try call(session, "net.start", ["clients": 2])
        _ = try call(session, "net.view", ["target": "client 1"])
        session.setPaused(false)
        tick(session, seconds: 5) { session.playFrame >= 20 }
        #expect(session.isNetPlaying)
        let pid = try #require(session.playHost?.process.processIdentifier)
        session.forwardToGame([.key(.k, down: true)])
        tick(session, seconds: 30) { !session.isPlaying }
        #expect(!session.isPlaying && !session.isNetPlaying)
        #expect(session.gameWorld === session.world)
        let crash = try #require(session.lastPlayCrash)
        #expect(crash.message?.contains("Crasher went off") == true)
        #expect(session.playStateResult.lastCrash == crash)
        #expect(waitForExit(pid))
    }

    @Test func playtestsRecordAndReplayInTheGameProcess() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Spinner", [Transform(), try spinner()])
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("PlayHostTests-\(UUID().uuidString).playtest.json")
        defer { try? FileManager.default.removeItem(at: file) }

        _ = try session.commands.run(PlaytestStartCommand.self, .init(name: "spin"))
        #expect(session.isPlayingOutOfProcess && session.isPaused && session.playFrame == 0)
        _ = try session.commands.run(InputInjectCommand.self, .init(steps: [InputStep(key: .space, duration: 0.1)]))
        try session.commands.run(PlayStepCommand.self, .init(frames: 30))
        let check = try session.commands.run(PlaytestAssertCommand.self,
                                             PlaytestAssertion(entity: "Spinner", component: "Spinner", field: "frames", equals: .int(30)))
        #expect(check.passed, "\(check.message)")
        let failing = try session.commands.run(PlaytestAssertCommand.self,
                                               PlaytestAssertion(entity: "Spinner", component: "Spinner", field: "frames", equals: .int(31)))
        #expect(!failing.passed)
        let running = try session.commands.run(PlaytestResultCommand.self)
        #expect(running.checks.count == 2 && running.recording)
        let stopped = try session.commands.run(PlaytestStopCommand.self, .init())
        #expect(!session.isPlaying)
        #expect(stopped.checks.count == 2 && stopped.passedCount == 1)
        // Readable and saveable after Stop, as in-process.
        let after = try session.commands.run(PlaytestResultCommand.self)
        #expect(after == stopped)
        let saved = try session.commands.run(PlaytestSaveCommand.self, .init(path: file.path))
        #expect(saved.steps >= 4 && saved.assertions == 2)

        // Replayed in the game's process: the same checks, the same result as in process.
        let replayed = try session.commands.run(PlaytestRunCommand.self, .init(path: file.path))
        #expect(!session.isPlaying)
        #expect(replayed.checks.map(\.passed) == [true, false])
        session.editorSettings.playInSeparateProcess = false
        let inProcess = try session.commands.run(PlaytestRunCommand.self, .init(path: file.path))
        session.editorSettings.playInSeparateProcess = true
        #expect(inProcess.checks.map(\.actual) == replayed.checks.map(\.actual))
        #expect(inProcess.frames == replayed.frames)
    }

    @Test func aCrashDuringAPlaytestFailsItWithTheReport() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Crasher", [try crasher("fatalError", afterFrames: 10)])
        let playtest = Playtest(name: "crash", steps: [PlaytestStep(frames: 30)])
        let result = try session.commands.run(PlaytestRunCommand.self, .init(playtest: playtest))
        #expect(!result.passed)
        #expect(result.errors.last?.contains("Game crashed") == true)
        #expect(result.errors.last?.contains("crasherCallsFatalError") == true, "\(result.errors)")
        #expect(!session.isPlaying && session.lastPlayCrash != nil)
        let after = try session.commands.run(PlaytestResultCommand.self)
        #expect(after.passed == false)
    }

    @Test func gameReloadWhilePlayingSwapsTheCodeInTheGameProcess() throws {
        let session = try makeSession()
        defer { unload(session) }
        let world = session.world
        let spinning = spawn(session, "Spinner", [Transform(), try spinner()])
        let counter = spawn(session, "Counter", [try component("LoadCounter", #"{"loads": 0}"#)])
        func loads() -> Int? {
            world.component(named: "LoadCounter", of: counter).flatMap { Mirror(reflecting: $0).children.first?.value as? Int }
        }
        session.play(paused: true)
        let host = try #require(session.playHost)
        try session.commands.run(PlayStepCommand.self, .init(frames: 10))
        #expect(loads() == 1 && frames("Spinner", of: spinning, in: world) == 10)

        // Reload: didLoad got willUnload's count there, the play state is kept, nothing bounces back as an edit.
        let report = try #require(try session.gameModule.reload(build: false).outcome?.get())
        #expect(report.playing)
        #expect(session.isPlayingOutOfProcess && session.playHost === host)
        try session.commands.run(PlayStepCommand.self, .init(frames: 5))
        #expect(loads() == 2)
        #expect(frames("Spinner", of: spinning, in: world) == 15)
        #expect(host.stats.edits == 0)
        // Edits still go there, with the new types.
        let spinnerType = try #require(ComponentRegistry.type(named: "Spinner"))
        _ = spinnerType
        try call(session, "component.setField", ["entity": try #require(world.id(of: spinning)).description, "component": "Spinner",
                                                  "path": "frames", "value": 100])
        try session.commands.run(PlayStepCommand.self, .init(frames: 1))
        #expect(frames("Spinner", of: spinning, in: world) == 101)

        // New code that crashes as it loads: the crash report, the editor fine.
        let flag = FileManager.default.temporaryDirectory.appendingPathComponent("PlayHostTests-crash-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: flag) }
        session.stop()
        setenv("ACRO_CRASH_FIXTURE_ON_LOAD", flag.path, 1)
        defer { unsetenv("ACRO_CRASH_FIXTURE_ON_LOAD") }
        session.play(paused: true)
        try session.commands.run(PlayStepCommand.self, .init(frames: 2))
        FileManager.default.createFile(atPath: flag.path, contents: Data())
        _ = try session.gameModule.reload(build: false).outcome?.get()
        #expect(!session.isPlaying)
        let crash = try #require(session.lastPlayCrash)
        #expect(crash.gameFrames.contains { $0.contains("crasherCallsFatalError") }, "\(crash.text)")
        // The scene and the editor's own (new) code are fine.
        #expect(frames("Spinner", of: spinning, in: world) == 0)
        #expect(ComponentRegistry.type(named: "Spinner") != nil)
    }

    /// A representative set of play tools gives the same answers in both modes.
    @Test func playToolsAnswerAlikeInAndOutOfProcess() throws {
        let session = try makeSession()
        defer { unload(session) }
        let spinning = spawn(session, "Spinner", [Transform(position: Vec3(1, 0, 0)), try spinner(spawnEvery: 9)])
        let id = try #require(session.world.id(of: spinning)).description
        /// Results without what says which process ran them.
        func normalized(_ value: Any) -> Any {
            if let object = value as? [String: Any] {
                var copy: [String: Any] = [:]
                for (key, value) in object where !["separateProcess", "hostPID", "host", "debug", "waitingForDebugger", "debuggerAttached",
                                                   "lastCrash", "crashes", "id", "time"].contains(key) {
                    copy[key] = normalized(value)
                }
                return copy
            }
            if let array = value as? [Any] { return array.map(normalized) }
            if let id = value as? String, id.count == 32, id.allSatisfy(\.isHexDigit) { return "<id>" }  // spawned while playing
            if let number = value as? Double { return (number * 1e4).rounded() / 1e4 }
            return value
        }
        func run() throws -> [String] {
            var results: [Any] = []
            session.timeScale = 1
            func record(_ command: CommandID, _ arguments: [String: Any] = [:]) throws {
                results.append(normalized(try call(session, command, arguments)))
            }
            try record("play.start", ["paused": true])
            try record("play.step", ["frames": 20])
            try record("input.inject", ["steps": [["key": "w", "duration": 0.2]]])
            try record("play.step", ["frames": 3])
            try record("input.state")
            try record("entity.get", ["entity": id])
            try record("entity.find", ["name": "Spawned"])
            try record("component.setField", ["entity": id, "component": "Spinner", "path": "drift", "value": 2])
            try record("play.step", ["frames": 10])
            try record("entity.get", ["entity": id])
            try record("playtest.assert", ["entity": "Spinner", "component": "Spinner", "field": "frames", "equals": 33])
            try record("input.actions")
            try record("play.setTimeScale", ["scale": 0.5])
            try record("play.state")
            try record("net.start", ["clients": 1])
            try record("play.step", ["frames": 60])
            try record("net.view", ["target": "client 1"])
            try record("net.stop")
            try record("playtest.result")
            try record("play.stop")
            return try results.map { String(decoding: try JSONSerialization.data(withJSONObject: $0, options: .sortedKeys), as: UTF8.self) }
        }
        session.editorSettings.playInSeparateProcess = false
        let inProcess = try run()
        session.editorSettings.playInSeparateProcess = true
        let outOfProcess = try run()
        #expect(!session.isPlaying)
        for (i, (a, b)) in zip(inProcess, outOfProcess).enumerated() {
            #expect(a == b, "step \(i)")
        }
    }

    @Test func startupFailuresAreClearErrorsNotHangs() throws {
        // A module that isn't there.
        let session = try makeSession()
        defer { unload(session) }
        let start = Date()
        var start1 = PlayHostStart(project: nil, module: "/nonexistent/libGame.dylib", sceneURL: nil, paused: true, timeScale: 1,
                                   screenSize: Vec2(100, 100), audio: false)
        let host = try EditorPlayHost.launch(PlayHostLauncher(executable: Self.executable), start: start1, scene: try session.world.save(),
                                             baseline: [:], session: session, watchdog: 10)
        #expect(throws: PlayCrashReport.self) { try host.waitUntilReady() }
        #expect(Date().timeIntervalSince(start) < 15)
        let crash = try #require(host.crash)
        #expect(crash.kind == "start", "\(crash)")
        #expect(crash.reason.contains("couldn't start"))
        // A scene that doesn't decode.
        start1.module = nil
        let broken = try EditorPlayHost.launch(PlayHostLauncher(executable: Self.executable), start: start1, scene: Data("not a scene".utf8),
                                               baseline: [:], session: session, watchdog: 10)
        #expect(throws: PlayCrashReport.self) { try broken.waitUntilReady() }
        #expect(broken.crash?.kind == "start")
        // Through Play: play ends with the report, the editor plays again afterwards.
        session.playHostLauncher = PlayHostLauncher(executable: URL(fileURLWithPath: "/nonexistent/Editor"))
        session.play(paused: true)
        #expect(session.isPlaying && !session.isPlayingOutOfProcess)  // fell back to in-process
        session.stop()
    }

    @Test func rapidPlayStopAndStopAtABreakpointLeaveNoProcesses() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Spinner", [Transform(), try spinner()])
        var pids: [Int32] = []
        for _ in 0..<5 {
            session.play()
            pids.append(try #require(session.playHost?.process.processIdentifier))
            session.tick(dt: 1.0 / 60)
            session.stop()
            session.play(paused: true)
            pids.append(try #require(session.playHost?.process.processIdentifier))
            session.stop()
        }
        #expect(!session.isPlaying)
        for pid in pids { #expect(waitForExit(pid), "pid \(pid)") }
        // A game stuck in an endless loop is gone soon after the editor closes its pipe (as when it quits or crashes).
        spawn(session, "Crasher", [try crasher("hang", afterFrames: 2)])
        session.play()
        let pid = try #require(session.playHost?.process.processIdentifier)
        tick(session, seconds: 0.5) { false }
        session.playHost?.terminateNow()
        #expect(waitForExit(pid, seconds: 3))
        tick(session, seconds: 5) { !session.isPlaying }
    }

    @Test func stopWhilePausedAtABreakpoint() throws {
        let (session, folder) = try projectSession()
        defer {
            if session.isPlaying { session.stop() }
            try? FileManager.default.removeItem(at: folder)
        }
        let id = try #require(session.create(.empty))
        let created = try call(session, "vscript.new", ["name": "tick", "template": "timer", "target": id.description])
        let asset = try #require((created["asset"] as? String).flatMap(AssetID.init))
        try call(session, "vscript.edit", ["asset": "asset:\(asset)", "updateNodes": [["id": "log", "breakpoint": true]]])
        session.openVisualScript = asset
        session.play()
        let pid = try #require(session.playHost?.process.processIdentifier)
        tick(session, seconds: 15) { session.isPaused }
        #expect(session.visualScriptStep != nil)
        session.stop()
        #expect(!session.isPlaying && session.visualScriptStep == nil)
        #expect(waitForExit(pid))
        // And Play again works.
        session.play(paused: true)
        #expect(session.isPlayingOutOfProcess)
        session.stop()
    }

    @Test func twoSessionsPlayAtOnce() throws {
        let first = try makeSession()
        let second = try makeSession()
        defer {
            unload(first)
            unload(second)
        }
        let a = spawn(first, "Spinner", [Transform(), try spinner()])
        let b = spawn(second, "Spinner", [Transform(), try spinner()])
        first.play(paused: true)
        second.play(paused: true)
        #expect(first.playHost?.process.processIdentifier != second.playHost?.process.processIdentifier)
        try first.commands.run(PlayStepCommand.self, .init(frames: 4))
        try second.commands.run(PlayStepCommand.self, .init(frames: 9))
        #expect(frames("Spinner", of: a, in: first.world) == 4)
        #expect(frames("Spinner", of: b, in: second.world) == 9)
        first.stop()
        try second.commands.run(PlayStepCommand.self, .init(frames: 1))
        #expect(frames("Spinner", of: b, in: second.world) == 10)
        second.stop()
    }
}
#endif
