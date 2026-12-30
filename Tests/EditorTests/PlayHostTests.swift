import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineNet
@testable import EditorBuildersLogic

// Out-of-process play (EditorPlayHost.swift): the game (GameModuleTestCrash, linked from the test
// build's objects) runs in a child process, the editor's built `Editor --play-host`, and the
// session's world mirrors it. Frames, steps and Stop; the same result as in-process play; and
// the crashes the child exists for: `fatalError`, a bad pointer (on a key the Game view
// forwarded) and an endless loop (the watchdog), each ending play with the scene restored and a
// report naming the game function, plus a play.step that was waiting failing with it.
//
// The child is `.build/debug/Editor` from the same build (SwiftPM builds it with the tests), run
// through a hard link named `EditorPlayHostTests` (see `executable`).

@MainActor @Suite(.serialized) struct PlayHostTests {
    /// The editor executable of this build, run under another name. These tests crash it on
    /// purpose, and macOS keeps at most 25 crash reports a day per process name: as `Editor` they
    /// used up the quota, so a real editor crash later that day got no report (bug report
    /// 2026-12-20). A hard link in the same folder is the same binary with the same resources.
    static let executable: URL = {
        let editor = editorPackageRoot.appendingPathComponent(".build/debug/Editor")
        let link = editor.deletingLastPathComponent().appendingPathComponent("EditorPlayHostTests")
        let files = FileManager.default
        func inode(_ url: URL) -> NSNumber? { (try? files.attributesOfItem(atPath: url.path))?[.systemFileNumber] as? NSNumber }
        if let current = inode(editor), inode(link) == current { return link }
        try? files.removeItem(at: link)
        return (try? files.linkItem(at: editor, to: link)) != nil ? link : editor
    }()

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

    @Test func realGamepadReachesTheGameProcess() throws {
        let session = try makeSession()
        defer { unload(session) }
        spawn(session, "Crasher", [try component("Crasher", #"{"mode": "fatalError", "afterFrames": 3, "frames": 0, "padButton": "south"}"#)])
        session.play()
        // Connected with nothing held, the game goes on; pressing Cross sets it off.
        session.forwardToGame(gamepads: [GamepadSnapshot(id: 0, name: "DUALSHOCK 4 Wireless Controller")])
        tick(session, seconds: 5) { session.playFrame >= 10 }
        #expect(session.isPlaying && session.playFrame >= 10)
        session.forwardToGame(gamepads: [GamepadSnapshot(id: 0, name: "DUALSHOCK 4 Wireless Controller", buttons: [.south])])
        tick(session, seconds: 30) { !session.isPlaying }
        #expect(session.lastPlayCrash?.gameFrames.contains { $0.contains("crasherCallsFatalError") } == true)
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
        // Playtests and network play follow the setting too (PlayHostSessionTests).
        session.playHostLauncher = PlayHostLauncher(executable: Self.executable)
        _ = try session.commands.run(PlaytestStartCommand.self, .init())
        #expect(session.isPlaying && session.isPlayingOutOfProcess)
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

    // MARK: Phase 2

    @MainActor @discardableResult
    func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
        let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    /// A new project (no game code) whose Play runs out of process.
    func projectSession() throws -> (session: EditorSession, folder: URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("PlayHostTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let log = EditorLog()
        log.echoesToStandardOutput = ProcessInfo.processInfo.environment["PLAY_HOST_TEST_LOG"] != nil
        let session = EditorSession(document: EditorDocument(), log: log)
        try #require(FileManager.default.isExecutableFile(atPath: Self.executable.path), "build the Editor executable first")
        session.playHostLauncher = PlayHostLauncher(executable: Self.executable)
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        session.assets?.waitForAll()
        return (session, folder)
    }

    @Test func editsDuringPlayGoToTheGame() throws {
        let session = try makeSession()
        defer { unload(session) }
        let world = session.world
        let spinning = spawn(session, "Spinner", [Transform(), try spinner()])
        session.play(paused: true)
        let host = try #require(session.playHost)
        try session.commands.run(PlayStepCommand.self, .init(frames: 5))
        #expect(frames("Spinner", of: spinning, in: world) == 5)
        #expect(host.stats.edits == 0)

        // An Inspector field edit, a gizmo drag and a rename, then a frame there.
        world.modify(Transform.self, for: spinning) { $0.position.x = 10 }
        world.add(try component("Spinner", #"{"speed": 1, "drift": 6, "spawnEvery": 0, "frames": 5}"#), to: spinning)
        world.add(Name("Renamed"), to: spinning)
        // A new entity (Create), with the game's component: the game runs it.
        let made = spawn(session, "Made", [Transform(position: Vec3(0, 3, 0)), try spinner()])
        try session.commands.run(PlayStepCommand.self, .init(frames: 1))
        let x = try #require(world.get(Transform.self, for: spinning)?.position.x)
        #expect(abs(x - (10 + 6.0 / 60)) < 1e-4)
        #expect(frames("Spinner", of: spinning, in: world) == 6)
        #expect(world.get(Name.self, for: spinning)?.value == "Renamed")
        #expect(frames("Spinner", of: made, in: world) == 1)
        #expect(host.stats.edits >= 2)

        // Remove a component, reparent, then delete.
        let spinnerType = try #require(ComponentRegistry.type(named: "Spinner"))
        world.remove(spinnerType, from: made)
        world.setParent(made, to: spinning)
        let resting = world.get(Transform.self, for: made)
        try session.commands.run(PlayStepCommand.self, .init(frames: 2))
        #expect(world.component(named: "Spinner", of: made) == nil)
        #expect(world.get(Transform.self, for: made) == resting)
        #expect(world.parent(of: made) == spinning)
        let madeID = try #require(world.id(of: made))
        world.despawn(made)
        try session.commands.run(PlayStepCommand.self, .init(frames: 2))
        #expect(world.entity(for: madeID) == nil)
        #expect(frames("Spinner", of: spinning, in: world) == 10)

        // Real time without edits sends none; the game process's timings come with the frames.
        let edits = host.stats.edits
        session.setPaused(false)
        tick(session, seconds: 5) { host.profile != nil && session.playFrame >= 40 }
        #expect(host.stats.edits == edits)
        let profile = try #require(host.profile)
        #expect(profile.frameMS > 0 && profile.frames > 0 && profile.entities >= 1)
        #expect(profile.systems.contains { $0.name == "crash.spin" })
        #expect(session.playStateResult.host?.game != nil)

        // Stop: the scene as it was at Play.
        session.stop()
        #expect(world.get(Transform.self, for: spinning)?.position == .zero)
        #expect(world.get(Name.self, for: spinning)?.value == "Spinner")
        #expect(world.entity(for: madeID) == nil)
    }

    @Test func raycastAndPhysicsQueriesSeeTheLiveGame() throws {
        let session = try makeSession()
        defer { unload(session) }
        let world = session.world
        let cube = try #require(session.create(.cube))
        let entity = try #require(world.entity(for: cube))
        world.add(try component("Spinner", #"{"speed": 0, "drift": 0.5, "spawnEvery": 0, "frames": 0}"#), to: entity)
        world.add(Collider(.box(halfExtents: Vec3(0.5, 0.5, 0.5))), to: entity)
        let ray = SceneRaycastCommand.Arguments(origin: Vec3(0.9, 5, 0), direction: Vec3(0, -1, 0))
        #expect(try session.commands.run(SceneRaycastCommand.self, ray).hit == false)
        session.play(paused: true)
        #expect(session.isPlayingOutOfProcess)
        try session.commands.run(PlayStepCommand.self, .init(frames: 60))
        // The cube moved half a metre in the game: the ray now hits it (picking reads the mirror).
        let hit = try session.commands.run(SceneRaycastCommand.self, ray)
        #expect(hit.hit && hit.entity == cube)
        // Physics answers from the game's own physics world.
        let probe = try call(session, "physics.materialAt", ["point": [0.9, 2, 0], "distance": 5])
        #expect(probe["hit"] as? Bool == true)
        #expect(probe["entity"] as? String == cube.description)
        session.stop()
    }

    @Test func visualScriptBreakpointPausesInTheGameProcess() throws {
        let (session, folder) = try projectSession()
        defer {
            if session.isPlaying { session.stop() }
            try? FileManager.default.removeItem(at: folder)
        }
        let id = try #require(session.create(.empty))
        let created = try call(session, "vscript.new", ["name": "tick", "template": "timer", "target": id.description])
        let asset = try #require((created["asset"] as? String).flatMap(AssetID.init))
        try call(session, "vscript.edit", ["asset": "asset:\(asset)", "updateNodes": [["id": "log", "breakpoint": true]]])
        let workspace = VisualScriptWorkspace(session: session)
        #expect(workspace.open(asset))
        session.openVisualScript = asset
        session.play()
        #expect(session.isPlayingOutOfProcess)
        // The breakpoint is in the game's process; the pause shows here.
        tick(session, seconds: 15) { session.isPaused }
        #expect(session.isPaused)
        #expect(session.visualScriptStep != nil)
        #expect(session.playStateResult.paused)
        var state = try call(session, "vscript.step")
        #expect(state["atBreakpoint"] as? Bool == true)
        #expect((state["step"] as? [String: Any])?["node"] as? String == "log")
        #expect(session.visualScriptLive(watching: asset)?.lastBreakNode == "log")
        workspace.update()
        #expect(workspace.canvas.pausedAt == "log")
        // Continue resumes play there and here.
        state = try call(session, "vscript.step", ["mode": "continue"])
        #expect(state["paused"] as? Bool == false)
        #expect(!session.isPaused && session.visualScriptStep == nil)
        session.stop()
    }

    @Test func gameUIButtonClickedInTheEditorReachesTheGame() throws {
        let (session, folder) = try projectSession()
        defer {
            if session.isPlaying { session.stop() }
            try? FileManager.default.removeItem(at: folder)
        }
        let project = try #require(session.project)
        let ui = project.assetsURL.appendingPathComponent("UI", isDirectory: true)
        try FileManager.default.createDirectory(at: ui, withIntermediateDirectories: true)
        try Data(#"{"widgets": [{"id": "go", "type": "button", "text": "Go", "event": "go", "width": 120, "height": 40}]}"#.utf8)
            .write(to: ui.appendingPathComponent("menu.ui"))
        session.assets?.refresh()
        let layout = try #require(session.assets?.id(forPath: "UI/menu.ui"))
        let id = try #require(session.create(.empty))
        let created = try call(session, "vscript.new", ["name": "clicks", "target": id.description])
        let asset = try #require((created["asset"] as? String).flatMap(AssetID.init))
        let graph: [String: Any] = [
            "variables": [["name": "clicks", "type": "int"]],
            "nodes": [["id": "start", "type": "event.start"],
                      ["id": "show", "type": "ui.show", "inputs": ["layout": "asset:\(layout)", "name": "menu"]],
                      ["id": "button", "type": "event.uiButton", "config": ["view": "menu"]],
                      ["id": "count", "type": "var.set", "config": ["variable": "clicks"], "inputs": ["value": 1]]],
            "links": [["from": "start.out", "to": "show.in"], ["from": "button.out", "to": "count.in"]],
        ]
        try call(session, "vscript.set", ["asset": "asset:\(asset)", "graph": graph])
        session.openVisualScript = asset
        session.play()
        let host = try #require(session.playHost)
        let layer = try #require(session.world.gameUI)
        // The layout the graph showed there shows here.
        tick(session, seconds: 10) { !layer.shownViews.isEmpty }
        let view = try #require(layer.shownViews.first?.view)
        #expect(view.build.widget("go") != nil)
        tick(session, seconds: 5) { host.scripts?.instances.first != nil }
        #expect(host.scripts?.instances.first?.variables["clicks"] == "0")
        // Clicked here (the button's own path), handled there: the graph counted it.
        #expect(view.press("go"))
        tick(session, seconds: 5) { host.scripts?.instances.first?.variables["clicks"] == "1" }
        #expect(host.scripts?.instances.first?.variables["clicks"] == "1")
        session.stop()
        #expect(layer.shownViews.isEmpty || session.world.gameUI == nil)
    }

    @Test func dialogueShowsInTheEditorsBoxAndAnswersGoBack() throws {
        let (session, folder) = try projectSession()
        defer {
            if session.isPlaying { session.stop() }
            try? FileManager.default.removeItem(at: folder)
        }
        try call(session, "dialogue.new", ["name": "npc"])
        session.assets?.waitForAll()
        session.world.spawn(DialoguePlayer(dialogue: "npc.dialogue", autoStart: true))
        let box = DialogueBox()
        box.charactersPerSecond = 0
        session.dialoguePresenter = box
        session.play()
        let host = try #require(session.playHost)
        tick(session, seconds: 10) { host.dialogue?.state != nil && host.dialogue?.state != .idle }
        guard case .line(let first)? = host.dialogue?.state else { Issue.record("expected the first line, got \(String(describing: host.dialogue))"); return }
        #expect(first.text == "Hello there, traveler.")
        #expect(!box.isHidden)
        // Continue in the box here: the game's conversation moves on.
        box.continueOrComplete()
        tick(session, seconds: 5) { host.dialogue?.state != .line(first) }
        #expect(host.dialogue?.state != .line(first))
        session.stop()
        #expect(box.isHidden)
    }

    @Test func assetsTheLibraryLacksAreImportedOnRequest() throws {
        let (session, folder) = try projectSession()
        defer {
            if session.isPlaying { session.stop() }
            try? FileManager.default.removeItem(at: folder)
        }
        let project = try #require(session.project)
        // A layout written after the editor's last scan: not in its Library.
        let ui = project.assetsURL.appendingPathComponent("UI", isDirectory: true)
        try FileManager.default.createDirectory(at: ui, withIntermediateDirectories: true)
        try Data(#"{"widgets": [{"id": "late", "type": "label", "text": "Late"}]}"#.utf8).write(to: ui.appendingPathComponent("late.ui"))
        session.world.spawn(UILayoutPlayer(layout: "UI/late.ui"))
        session.play()
        let host = try #require(session.playHost)
        try session.commands.run(PlayStepCommand.self, .init(frames: 3))
        #expect(host.stats.importRequests >= 1)
        let id = try #require(session.assets?.id(forPath: "UI/late.ui"))
        #expect(session.assets?.record(id)?.importError == nil)
        #expect(FileManager.default.fileExists(atPath: project.libraryURL.appendingPathComponent("Artifacts/\(id)").path))
        #expect(!session.log.entries.contains { $0.message.contains("not imported yet") })
        // The layout loaded there too (its view's values would come back; at least no failure).
        #expect(session.isPlaying)
        session.stop()
    }

    @Test func debugPlayWaitsForADebuggerThenContinues() throws {
        let session = try makeSession(watchdog: 1)
        defer { unload(session) }
        spawn(session, "Spinner", [Transform(), try spinner()])
        var state = try session.commands.run(PlayStartCommand.self, .init(debug: true))
        let host = try #require(session.playHost)
        #expect(host.debug)
        tick(session, seconds: 5) { host.waitingForDebugger }
        state = session.playStateResult
        #expect(state.waitingForDebugger == true && state.debuggerAttached == false && state.hostPID == host.process.processIdentifier)
        #expect(session.log.entries.contains { $0.message.contains("lldb -p \(host.process.processIdentifier)") })
        // Longer than the watchdog: still waiting, not "hung".
        tick(session, seconds: 2.5) { false }
        #expect(session.isPlaying && session.lastPlayCrash == nil && session.playFrame == 0)
        state = try session.commands.run(PlayContinueCommand.self, NoArguments())
        #expect(state.waitingForDebugger == false)
        tick(session, seconds: 10) { session.playFrame >= 5 }
        #expect(session.playFrame >= 5)
        session.stop()
        #expect(!session.commands.isAvailable(PlayContinueCommand.self))
    }

    @Test func linuxBacktracesAreSymbolizedOrLeftAsModuleOffsets() throws {
        // glibc's backtrace_symbols lines parse like macOS ones.
        let frame = try #require(EditorPlayHost.parse("/tmp/game/libGame-2.so($s4Game5crashyyF+0x1c) [0x7f0000001234]"))
        #expect(frame.image == "libGame-2.so" && frame.address == 0x7f00_0000_1234 && frame.symbol == "$s4Game5crashyyF")
        #expect(EditorPlayHost.parse("/tmp/game/libGame-2.so(+0x1c) [0x10]")?.symbol == "0x10")
        // addr2line -f / llvm-symbolizer GNU output: function, then file:line per address.
        let named = EditorPlayHost.parseSymbolizer("$s4Game5crashyyF\n/src/Game/Crash.swift:12\n??\n??:0\n", count: 2)
        #expect(named.count == 2 && named[1] == nil)
        #expect(named[0]?.hasPrefix("Game.crash()") == true && named[0]?.hasSuffix(" (Crash.swift:12)") == true, "\(named)")
        // No tool: module offsets, readable and ready for either tool later.
        #expect(EditorPlayHost.symbolizeWithoutAtos(module: "/x/libGame.so", base: 0x1000, addresses: [0x1010, 0x2000], tools: ["/nonexistent/addr2line"])
                == ["libGame.so+0x10", "libGame.so+0x1000"])
        // A tool (a stand-in printing addr2line's answer) names what it knows, offsets the rest.
        let script = FileManager.default.temporaryDirectory.appendingPathComponent("fake-addr2line-\(UUID().uuidString)")
        try "#!/bin/sh\nprintf 'crash()\\n/src/Crash.swift:7\\n??\\n??:0\\n'\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        defer { try? FileManager.default.removeItem(at: script) }
        #expect(EditorPlayHost.symbolizeWithoutAtos(module: "/x/libGame.so", base: 0x1000, addresses: [0x1010, 0x1020], tools: [script.path])
                == ["crash() (Crash.swift:7)", "libGame.so+0x20"])
    }
}
