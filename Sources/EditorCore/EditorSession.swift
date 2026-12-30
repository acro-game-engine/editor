import Engine
import Foundation

/// The transform tool the toolbar selects. The viewport passes it to its tools
/// (`ViewportToolContext.toolMode`); the gizmos that act on it plug in as `ViewportTool`s.
public enum EditorTool: String, CaseIterable, Codable, Sendable {
    case move, rotate, scale

    public var title: String {
        switch self {
        case .move: "Move"
        case .rotate: "Rotate"
        case .scale: "Scale"
        }
    }
}

public enum PlayState: Sendable, Equatable {
    case editing, playing
}

/// What the "Create" menu makes.
public enum EntityTemplate: String, CaseIterable, Codable, Sendable {
    case empty, cube, sphere, plane, cylinder, capsule, cone, torus
    /// A camera looking at `position` from above and in front (what the Game view shows).
    case camera

    public var title: String {
        switch self {
        case .empty: "Empty"
        case .cube: "Cube"
        case .sphere: "Sphere"
        case .plane: "Plane"
        case .cylinder: "Cylinder"
        case .capsule: "Capsule"
        case .cone: "Cone"
        case .torus: "Torus"
        case .camera: "Camera"
        }
    }

    @MainActor func components(at position: Vec3, in mode: SceneMode = .threeD) -> [any Component] {
        let transform = Transform(position: position)
        switch self {
        case .empty: return [transform]
        case .cube: return [transform, MeshRenderer(mesh: .cube)]
        case .sphere: return [transform, MeshRenderer(mesh: .sphere)]
        case .plane: return [Transform(position: position, scale: Vec3(4, 1, 4)), MeshRenderer(mesh: .plane)]
        case .cylinder: return [transform, MeshRenderer(mesh: .cylinder)]
        case .capsule: return [transform, MeshRenderer(mesh: .capsule)]
        case .cone: return [transform, MeshRenderer(mesh: .cone)]
        case .torus: return [transform, MeshRenderer(mesh: .torus)]
        case .camera where mode.isPlanar: return StarterScene.camera2D(at: position, sortsSpritesByY: mode == .isometric2D)
        case .camera where mode == .isometric: return StarterScene.cameraIsometric(at: position)
        case .camera: return [Transform.looking(from: position + Vec3(0, 3, 8), at: position), Camera()]
        }
    }
}

/// The editor's model, independent of any GPU or window: the document, the selection, the log,
/// the current tool and play mode, and the actions behind every command (`commands`, the
/// `CommandRegistry` the toolbar, menus, shortcuts and panels run). Edits go through the
/// document's `UndoStack`; failures are logged rather than thrown.
///
/// ## Play mode
/// `play()` takes a `world.snapshot()`, turns undo recording off and from then on `tick(dt:)`
/// runs the world's systems (`world.update`). Edits while playing are allowed and applied but
/// not recorded, and they are lost on stop. `stop()` restores the snapshot and turns recording
/// back on, so the undo history is exactly as before. The selection stores `EntityID`s, which
/// the snapshot keeps, so it survives. Saving, New and Open are refused while playing.
///
/// While playing, `isPaused` stops the world (`setPaused`), `step(frames:dt:)` runs frames at a
/// fixed dt, and `timeScale` scales real dt. Game systems read `gameInput`, fed by the app (the
/// keyboard and mouse over the game view) and by `inputPlayer` scripts (`input.inject`), never
/// the window's input. The session's systems (physics for colliders, sprite animation, tweens)
/// are added on play and removed on stop (see EditorPlayCommands.swift).
@MainActor
public final class EditorSession {
    public let document: EditorDocument
    public let selection = EditorSelection()
    public let log: EditorLog
    public var tool: EditorTool = .move { didSet { if tool != oldValue { changed() } } }
    /// Gizmo drags snap (to `editorSettings`' steps); holding Cmd/Ctrl inverts it for one drag.
    public var snapping = false { didSet { if snapping != oldValue { changed() } } }
    /// The user's editor settings (snap steps, viewport camera); persisted in the prefs by the app.
    public var editorSettings = EditorSettings() {
        didSet { if editorSettings != oldValue { onEditorSettingsChange?(); changed() } }
    }
    /// Called after `editorSettings` changed.
    public var onEditorSettingsChange: (() -> Void)?
    /// Called after the open project's settings were saved (`saveProjectSettings`).
    public var onProjectSettingsChange: (() -> Void)?
    public private(set) var playState: PlayState = .editing
    /// Play asked for while the game code was building (or waiting for the engine modules): it
    /// starts when the build finishes (`tick`), or says why it didn't.
    public private(set) var pendingPlay: (paused: Bool, inProcess: Bool, debug: Bool)?
    /// Why the game code isn't loaded in this play session (it plays without the game's
    /// components and systems); nil when it is, or the project has none.
    public private(set) var playingWithoutGameCode: String?
    /// Called after the tool, the play state or the document changed (toolbar refresh).
    public var onChange: (() -> Void)?
    /// Called before play / stop / reload, to end in-progress edits (an inspector drag's undo group).
    public var onWillReplaceWorld: (() -> Void)?

    /// The open project's asset database (nil without a project). Its meshes and materials
    /// show in the inspector's dropdowns, and `MeshRenderer`s can reference them.
    public private(set) var assets: AssetDatabase?
    public var project: Project? { assets?.project }
    /// The folder the editor started in: where scenes are saved while no project is open.
    public var startFolder = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).standardizedFileURL
    /// Where scenes may be saved: anywhere inside the open project's folder, or the start
    /// folder when no project is open. Relative save paths resolve against it.
    public var sceneSaveRoot: URL { project?.root ?? startFolder }
    /// Called after a project was opened or created, or its assets changed.
    public var onAssetsChange: (() -> Void)?
    /// The projects opened before, for the launcher (RecentProjects.swift); every project
    /// opened or created goes to its top. The app loads and saves it with the prefs.
    public let recentProjects = RecentProjectList()
    /// The scene was saved (to its file or a new one); the app refreshes the project's thumbnail.
    public var onSceneSaved: (() -> Void)?

    /// The asset the inspector shows instead of the selected entity (picked in the asset
    /// browser). Selecting entities clears it.
    public var inspectedAsset: AssetItem? {
        didSet { if inspectedAsset != oldValue { onInspectedAssetChange?() } }
    }
    /// Called after `inspectedAsset` changed.
    public var onInspectedAssetChange: (() -> Void)?
    /// Shows an asset in the browser (a path under `Assets/`, `file#sub-asset` for an object;
    /// the app reveals it). Set by the app; `selectAsset` calls it.
    public var onRevealAsset: ((String) -> Void)?
    /// Opens a script in the editor. Set by the app.
    public var onOpenScript: ((String) -> Void)?
    /// The mesh build open in the Mesh Builder tab (`meshBuild.open`), and how the app shows it.
    public var openMeshBuild: AssetID?
    public var onOpenMeshBuild: ((AssetID) -> Void)?
    /// The effect open in the VFX Builder tab (`vfx.open`), and how the app shows it.
    public var openVFX: AssetID?
    public var onOpenVFX: ((AssetID) -> Void)?
    /// The groom open in the Groom Builder tab (`groom.open`), and how the app shows it.
    public var openGroom: AssetID?
    public var onOpenGroom: ((AssetID) -> Void)?
    /// The sound build open in the Sound Builder tab (`sfx.open`), and how the app shows it.
    public var openSoundBuild: AssetID?
    public var onOpenSoundBuild: ((AssetID) -> Void)?
    /// The song open in the Music Builder tab (`music.open`), and how the app shows it.
    public var openMusicBuild: AssetID?
    public var onOpenMusicBuild: ((AssetID) -> Void)?
    /// The post-fx profile open in the Post-FX tab (`postfx.open`), and how the app shows it.
    public var openPostFX: AssetID?
    /// Post-processing in the Scene view (`view.scenePostFX`): off, on or a before/after split.
    public var scenePostFX = ScenePostFXSettings()
    public var onOpenPostFX: ((AssetID) -> Void)?
    /// The sky profile open in the Sky tab (`sky.open`), and how the app shows it (with an hour to show, or nil).
    public var openSky: AssetID?
    public var onOpenSky: ((AssetID, Float?) -> Void)?
    /// The weather profile open in the Weather tab (`weather.open`), and how the app shows it (with a type to show, or nil).
    public var openWeather: AssetID?
    public var onOpenWeather: ((AssetID, String?) -> Void)?
    /// The water profile open in the Water tab (`water.open`), and how the app shows it.
    public var openWater: AssetID?
    public var onOpenWater: ((AssetID) -> Void)?
    /// The data table open in the Data Table tab (`table.open`), and how the app shows it.
    public var openTable: AssetID?
    public var onOpenTable: ((AssetID) -> Void)?
    /// The dialogue open in the Dialogue tab (`dialogue.open`), and how the app shows it.
    public var openDialogue: AssetID?
    public var onOpenDialogue: ((AssetID) -> Void)?
    /// The string table open in the Strings tab (`strings.open`), and how the app shows it (with a language to show first, or nil).
    public var openStrings: AssetID?
    public var onOpenStrings: ((AssetID, String?) -> Void)?
    /// The ability or aura open in the Ability tab (`ability.open`, `aura.open`), and how the app shows it.
    public var openAbility: AssetID?
    public var onOpenAbility: ((AssetID) -> Void)?
    /// The weapon open in the Weapon tab (`weapon.open`), and how the app shows it.
    public var openWeapon: AssetID?
    public var onOpenWeapon: ((AssetID) -> Void)?
    /// The brain open in the Brain tab (`brain.open`), and how the app shows it.
    public var openBrain: AssetID?
    public var onOpenBrain: ((AssetID) -> Void)?
    /// Shows `DialoguePlayer` conversations while playing (the app's box over the Game view).
    public var dialoguePresenter: (any DialoguePresenter)?
    /// Where `UILayoutPlayer` layouts show while playing (the app's layer over the Game view), and
    /// how their images load. See `GameUILayer`.
    public var gameUIRoot: Widget?
    public var gameUIImages: ((String) -> GPUTexture?)?
    /// The terrain open in the Terrain Builder tab (`terrain.open`), and how the app shows it.
    public var openTerrain: AssetID?
    public var onOpenTerrain: ((AssetID) -> Void)?
    /// The sprite open in the Pixel Sprite Builder tab (`sprite.open`), and how the app shows it.
    public var openPixelSprite: AssetID?
    public var onOpenPixelSprite: ((AssetID) -> Void)?
    /// The tilemap open in the Tilemap Builder tab (`tilemap.open`), and how the app shows it.
    public var openTilemap: AssetID?
    public var onOpenTilemap: ((AssetID) -> Void)?
    /// The grid map open in the GridMap Builder tab (`gridMap.open`), the floor to edit, and how the app shows it.
    public var openGridMap: AssetID?
    public var openGridMapFloor = 0
    public var onOpenGridMap: ((AssetID) -> Void)?
    /// The path open in the Path Builder tab (`path.open`), and how the app shows it.
    public var openPathBuild: AssetID?
    public var onOpenPathBuild: ((AssetID) -> Void)?
    /// The behavior tree open in the Behavior Tree tab (`behavior.open`), and how the app shows it.
    public var openBehavior: AssetID?
    public var onOpenBehavior: ((AssetID) -> Void)?
    /// Extra Scene view overlays by name, drawn with the gizmos into the editor view (builder
    /// tools add them: `navigation.overlay` draws the navmesh). Each gets the draw list and the
    /// current world (the play world while playing).
    public var sceneOverlays: [String: @MainActor (DebugDraw, World) -> Void] = [:]
    /// The light probe debug views the Scene view renders with (`lighting.debug`).
    public var lightProbeDebug = LightProbeDebug()
    /// The layout open in the UI Builder tab (`uiLayout.open`), and how the app shows it.
    public var openUIBuild: AssetID?
    public var onOpenUIBuild: ((AssetID) -> Void)?
    /// Preview size, values and selection the last `uiLayout.open` asked for (the tab takes it).
    public var uiPreviewRequest: UIPreviewRequest?
    /// The timeline open in the Timeline tab (`timeline.open`), and how the app shows it.
    public var openTimeline: AssetID?
    public var onOpenTimeline: ((AssetID) -> Void)?
    /// The graph open in the Animation Graph Builder tab (`animGraph.open`), and how the app shows it.
    public var openAnimationGraph: AssetID?
    public var onOpenAnimationGraph: ((AssetID) -> Void)?
    /// The character open in the Character Builder tab (`character.open`), and how the app shows it.
    public var openCharacter: AssetID?
    public var onOpenCharacter: ((AssetID) -> Void)?
    /// The cloth open in the Cloth tab (`cloth.open`), and how the app shows it.
    public var openCloth: AssetID?
    public var onOpenCloth: ((AssetID) -> Void)?
    /// The clip `character.open` asked the tab to play (nil: keep the current one).
    public var characterPreviewClip: String?
    /// Characters and other asset-driven animators playing in the edit-mode Scene view
    /// (`view.animateInEditMode`), without changing the scene.
    public let editAnimation = EditModeAnimationPreview()
    /// The material open in the Material Builder tab (`materialGraph.open`), how the app shows
    /// it, and the preview settings that call asked for.
    public var openMaterialGraph: AssetID?
    public var onOpenMaterialGraph: ((AssetID) -> Void)?
    public var materialPreviewRequest: MaterialPreviewRequest?
    /// The graph open in the Visual Script tab (`vscript.open`), and how the app shows it.
    public var openVisualScript: AssetID?
    public var onOpenVisualScript: ((AssetID) -> Void)?
    /// Where visual scripts' `ui.show` puts layouts while playing (the app's Game view).
    public var visualScriptUILayer: Widget?
    /// A visual script node with a breakpoint ran: play pauses after this frame.
    var visualScriptBreakPending = false
    /// Paused at a visual script breakpoint: the step of the runtime's trace shown (`vscript.step`).
    public package(set) var visualScriptStep: Int?

    /// Keeps the scene's prefab instances in step with their prefabs (see EditorSession+Prefabs.swift).
    public let prefabs = PrefabSync()
    /// A prefab changed while playing: instances are rebuilt on Stop.
    var prefabSyncPending = false
    /// Set while an action updates instances itself (Extract Materials).
    var suspendsPrefabSync = false

    /// Every editor action by id (see EditorCommand.swift). The UI runs these, never the
    /// methods below directly.
    public private(set) lazy var commands: CommandRegistry = {
        let registry = CommandRegistry(session: self)
        registry.register(BuiltinCommands.all)
        return registry
    }()
    /// The application around the session, for commands that act on its widgets (layout, camera).
    public weak var host: (any EditorHost)?
    /// The batch `edit.beginBatch` opened (one undo group until `edit.endBatch`), if any.
    public internal(set) var batch: EditorBatch?
    /// Meshes for picking without a host renderer: the built-in shapes and the project's meshes.
    public private(set) lazy var cpuPickMeshes = EditorPickMeshes(session: self)
    /// What `view.pick` and `scene.raycast` test against: the host's renderer, else `cpuPickMeshes`.
    public var pickMeshes: any PickMeshSource { host?.pickMeshes ?? cpuPickMeshes }

    /// Every call AI clients made, for the Activity panel (see EditorSafety.swift).
    public let activity = EditorActivityLog()
    /// What AI clients may do (read-only, confirmations, HTTP); persisted in the prefs by the app.
    public var aiSettings = AISettings() {
        didSet { if aiSettings != oldValue { onAISettingsChange?(); changed() } }
    }
    /// Called after `aiSettings` changed.
    public var onAISettingsChange: (() -> Void)?
    /// While set, file paths given to actions must lie inside one of these folders (the MCP
    /// server sets the project folder around each call); relative paths resolve against the
    /// first. Nil: anywhere, relative to the working directory.
    public var fileAccessRoots: [URL]?

    var playSnapshot: WorldSnapshot?

    /// Play mode is paused: the world doesn't update and scheduled input waits (`setPaused`, `step`).
    public private(set) var isPaused = false
    /// The game code (EditorGameModule.swift): loaded from a library, reloaded with the scene kept.
    public private(set) lazy var gameModule = EditorGameModule(session: self)
    /// The engine modules game code is compiled against, made ready for this machine's Swift
    /// toolchain (EngineModulesPreparation.swift; the process's, tests may give their own).
    public var engineModules = EngineModulesPreparation.shared
    /// Build Game (EditorBuildGame.swift): cooking and exporting in the background.
    public private(set) lazy var gameExport = EditorGameExport(session: self)
    /// How long builds and exports took before, to estimate the next ones (JobProgress.swift); the
    /// app keeps them beside its prefs.
    public var jobDurations = JobDurations()
    /// The imports running now: since when, the most that were pending, and how many still are.
    var importRun: (start: Date, total: Int, left: Int)?
    /// Engine updates: update.check / update.install / update.restart (EditorUpdater.swift).
    public private(set) lazy var updater = EditorUpdater(session: self)
    /// Keeps unsaved work recoverable after a crash (EditorRecovery.swift); set by the app when
    /// it has a prefs folder.
    public var recovery: EditorRecovery?
    /// Multiplies play mode's dt (0 to 100; 1 is real time). Steps ignore it.
    public var timeScale: Double = 1 {
        didSet {
            timeScale = min(max(timeScale.isFinite ? timeScale : 1, 0), 100)
            if timeScale != oldValue {
                playHost?.setTimeScale(timeScale)
                changed()
            }
        }
    }
    /// This session is the play host's (EditorPlayHostChild.swift): play commands that start
    /// play (playtest.start, playtest.run) find it playing already.
    package var isPlayHostChild = false
    /// A playtest runs in the game's process (out-of-process play), and its result and recording
    /// as of Stop (playtest.result and playtest.save read them after Stop).
    var playHostPlaytestActive = false
    var playHostPlaytest: PlayHostPlaytest?
    /// How Play starts the game in a child process (EditorPlayHost.swift): set by the editor app
    /// to its own executable. Nil (tests, headless editors) plays in this process.
    public var playHostLauncher: PlayHostLauncher?
    /// The child process playing the game, while playing out of process.
    public private(set) var playHost: EditorPlayHost?
    /// Whether play mode runs the game in a child process (the world here mirrors it).
    public var isPlayingOutOfProcess: Bool { playHost != nil }
    /// The last time the game crashed (or hung) in out-of-process play, and how many times.
    public private(set) var lastPlayCrash: PlayCrashReport?
    public private(set) var playCrashCount = 0
    /// Called when out-of-process play ended because the game crashed (play has stopped and the
    /// scene is restored by then): the app shows the "Game crashed" dialog.
    public var onPlayCrash: ((PlayCrashReport) -> Void)?
    /// Called after every game frame of in-process play (the play host's heartbeat).
    var afterGameFrame: (() -> Void)?
    /// The layouts on the game's UI layer (out-of-process play), as shown on this side's layer, by the child's view id.
    fileprivate var mirroredViews: [Int: (info: PlayHostUIView, view: UIBuildView)] = [:]
    /// The dialogue box's answers before out-of-process play took them over.
    fileprivate var dialogueCallbacks: (advance: (() -> Void)?, choose: ((Int) -> Void)?)?
    /// Game frames and seconds of game time run in this play session.
    public private(set) var playFrame = 0
    public private(set) var playTime: Double = 0
    /// What game systems read in play mode instead of the window's input, so the editor's own
    /// keys and clicks never reach them. It is fed by `inputPlayer` (`input.inject`) and by
    /// the real keyboard and mouse the app forwards while the viewport shows the game camera.
    /// Capture it in your systems: `world.addSystem("player") { [session] world in session.gameInput.isDown(.w) … }`.
    public let gameInput = Input()
    /// Scripted input for `gameInput`, over game time; a new one each play session.
    public private(set) var inputPlayer = InputPlayer()
    /// The playtest session (EditorPlaytestCommands.swift): input actions and the virtual
    /// gamepad, assertions and the recording. Play drops it; `playtest.start` makes one.
    public internal(set) var playtest: PlaytestDriver?
    private var forwardedInput: [InputEvent] = []
    /// The editor window's gamepads, for the game's next frames.
    private var forwardedGamepads: [GamepadSnapshot] = []
    private var gameHasForwardedGamepads = false
    /// Whether play happens in the Game view (`view.gameCamera`): Play brings the Game tab to the
    /// front and the game gets the keyboard and mouse; off, the Scene view keeps them. On by default.
    public var showsGameCamera = true { didSet { if showsGameCamera != oldValue { changed() } } }
    /// Touch simulation (`play.touchSimulation`): in the Game view the left mouse button is a
    /// finger (touch 0), and Option / Alt held while dragging adds a second finger mirrored
    /// around the view's center, for pinch and twist. Virtual sticks and buttons in the game's
    /// `.ui` layouts take those touches. Off by default.
    public var simulatesTouch = false { didSet { if simulatesTouch != oldValue { changed() } } }
    /// Hands `gameInput`'s touches to the touch controls (virtual sticks, buttons) in the game UI
    /// layer, which lives in the editor's own widget tree.
    private let gameTouchControls = TouchControlDriver()
    /// The sound output play mode uses (set by the editor app; nil headless: no sound). Asked each
    /// time play systems start. Emitters spawned by game code after that still play (their `clip`
    /// assets load from the project) until Stop.
    public var audioProvider: (() -> AudioSystem?)?
    private var spatialAudio: SpatialAudioHandle?
    /// Plays `TimelinePlayer`s while playing.
    private var timelinePlayers: TimelinePlayerSystem?
    private var pathFollowers: PathFollowerSystem?
    /// The play session's physics, when the scene has colliders (see `addPlaySystems`).
    public private(set) var physics: PhysicsWorld?
    /// The play session's 2D physics, when the scene has `Collider2D`s.
    public private(set) var physics2D: PhysicsWorld2D?
    /// Tweens for the play session, updated after the world each game frame.
    public private(set) var tweens: TweenSystem?
    /// Network play: this world as a server plus client worlds (`net.start`, EditorNetPlay.swift).
    public internal(set) var netPlay: EditorNetPlay?

    public var world: World { document.world }
    public var undo: UndoStack { document.undo }
    public var isPlaying: Bool { playState == .playing }

    public init(document: EditorDocument = EditorDocument(), log: EditorLog = EditorLog()) {
        self.document = document
        self.log = log
        EditorComponentCatalog.registerBuiltins()
        ImportSettingsForms.registerBuiltins()
        // Builder nodes (animation graphs, dialogue, timelines…) known to tools and validation before play.
        VisualScriptNodes.registerEngineNodes()
        document.world.addEditorSystems(input: gameInput)
        document.onReload = { [unowned self] in
            selection.prune(in: world)
            // A scene was opened (or a new one made): its instances follow their prefabs as they are now.
            prefabs.reset()
            syncPrefabs(force: true)
        }
        selection.observe { [unowned self] selection in if !selection.isEmpty { inspectedAsset = nil } }
    }

    /// Advances the world one frame: its systems in play mode (dt times `timeScale`; nothing
    /// while paused), only transforms (and the `editAnimation` preview) while editing.
    public func tick(dt: Double) {
        gameModule.poll()
        if pendingPlay != nil { startPendingPlay() }
        if isPlaying, playingWithoutGameCode == Self.gameCodeStillBuilding, !gameModule.isBusy, gameModule.loaded == nil,
           gameModule.isConfigured {
            // The build that was running when Play started failed: say so (it doesn't join).
            let reason = gameModule.lastError ?? "the game code didn't load"
            playingWithoutGameCode = reason.split(separator: "\n").first.map(String.init) ?? reason
            log.error("Play: running without the game code: its components and systems don't run. \(reason)")
        }
        gameExport.poll()
        trackImports()
        updater.poll()
        if let host = playHost {
            tickOutOfProcess(host, dt: dt)
        } else if isPlaying && !isPaused {
            advanceGame(dt: dt * timeScale)
        } else {
            world.propagateTransforms()
            if !isPlaying { editAnimation.advance(world, assets: assets, dt: Float(dt)) }
        }
    }

    // MARK: Document

    /// A scene file that failed to open, while the document shown is still the one from before
    /// (often the untitled starter scene, which looks like a real scene): the editor shows it
    /// (`failedSceneOpenCount` changes for each failure), Save refuses to write the untitled
    /// document over it, and a successful game reload opens it again.
    public struct FailedSceneOpen: Equatable, Sendable {
        /// The scene file.
        public var path: String
        /// Why: for a scene that doesn't decode, the entity and field (`EditorSession.describeSceneError`).
        public var error: String
    }
    public private(set) var failedSceneOpen: FailedSceneOpen?
    /// Counts failures, so the editor can show each new one once.
    public private(set) var failedSceneOpenCount = 0

    /// A scene load error for people: a decoding error names where in the file it is
    /// ("entities[0].components.VoxelPlayer: missing field 'riding'").
    public nonisolated static func describeSceneError(_ error: any Error) -> String {
        guard let error = error as? DecodingError else { return String(describing: error) }
        func path(_ context: DecodingError.Context) -> String {
            var text = ""
            for key in context.codingPath {
                if let index = key.intValue { text += "[\(index)]" } else { text += (text.isEmpty ? "" : ".") + key.stringValue }
            }
            return text.isEmpty ? "" : "\(text): "
        }
        switch error {
        case .keyNotFound(let key, let c): return "\(path(c))missing field '\(key.stringValue)'"
        case .typeMismatch(let type, let c): return "\(path(c))expected \(type) (\(c.debugDescription))"
        case .valueNotFound(let type, let c): return "\(path(c))missing \(type) value"
        case .dataCorrupted(let c): return "\(path(c))\(c.debugDescription)"
        @unknown default: return String(describing: error)
        }
    }

    /// Warns about what loading `url` had to work around (`World.lastLoadReport`): fields the
    /// file didn't have, which took their defaults; fields reset; components kept as JSON.
    func logLoadReport(of url: URL) {
        let report = world.lastLoadReport
        let name = url.lastPathComponent
        for (component, fields) in report.defaultedFields.sorted(by: { $0.key < $1.key }) {
            log.info("\(name): \(component) had no \(fields.sorted().joined(separator: ", ")) (added since it was saved): defaults used; save to keep them")
        }
        for (component, fields) in report.resetFields.sorted(by: { $0.key < $1.key }) {
            log.warning("\(name): \(component)'s \(fields.sorted().joined(separator: ", ")) didn't decode and were reset to their defaults")
        }
        for (component, reason) in report.failures.sorted(by: { $0.key < $1.key }) {
            log.warning("\(name): \(component) didn't decode (\(reason)); its data is kept and saved back unchanged")
        }
    }

    /// Opens the scene that failed to open again (after the game code changed), when the
    /// document shown is still an untitled one without changes. Returns whether it opened.
    @discardableResult
    func retryFailedSceneOpen() -> Bool {
        guard let failed = failedSceneOpen, document.url == nil, !document.isDirty, !isPlaying else { return false }
        log.info("Opening \((failed.path as NSString).lastPathComponent) again")
        return open(path: failed.path)
    }

    /// Starts a new untitled scene. `logs` false: quietly (behind the launcher, where nobody sees
    /// it; a project created there then logged "New scene" a second time).
    @discardableResult
    public func newDocument(empty: Bool = false, mode: SceneMode = .threeD, logs: Bool = true) -> Bool {
        guard !refuseWhilePlaying("New") else { return false }
        onWillReplaceWorld?()
        failedSceneOpen = nil
        document.newDocument(empty: empty, mode: mode)
        if logs { log.info(mode == .threeD ? "New scene" : "New \(mode.title) scene") }
        changed()
        return true
    }

    /// `path` for opening a scene: as given when that file exists; else, with a project open
    /// and a relative path, the same path under the project folder ("Assets/Scenes/Main.scene")
    /// or under `Assets/` (the form the project settings' `build.scenes` use:
    /// "Scenes/Main.scene"), whichever file exists. The sandbox check
    /// still applies to the result.
    func sceneOpenPath(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespaces)
        guard let project, !(trimmed as NSString).expandingTildeInPath.hasPrefix("/") else { return path }
        let fm = FileManager.default
        if fm.fileExists(atPath: resolvedFileURL(forPath: trimmed).path) { return path }
        for candidate in [project.root.appendingPathComponent(trimmed), project.url(forAssetPath: trimmed)]
        where fm.fileExists(atPath: candidate.path) {
            return candidate.standardizedFileURL.path
        }
        return path
    }

    @discardableResult
    public func open(path: String) -> Bool {
        guard !refuseWhilePlaying("Open") else { return false }
        guard let url = fileURL(forPath: sceneOpenPath(path), "Open") else { return false }
        onWillReplaceWorld?()
        do {
            try document.open(url)
            failedSceneOpen = nil
            log.info("Opened \(url.lastPathComponent) (\(world.entityCount) entities)")
            logLoadReport(of: url)
            noteSceneInProject()
            changed()
            return true
        } catch {
            let reason = Self.describeSceneError(error)
            log.error("Couldn't open \(url.path): \(reason)")
            // Never leave a sample in its place: an untitled scene (the starter scene) or another
            // project's scene, without unsaved changes, becomes an empty scene.
            let elsewhere = document.url.map { scene in project.map { !scene.standardizedFileURL.path.hasPrefix($0.root.standardizedFileURL.path + "/") } ?? false } ?? true
            if elsewhere, !document.isDirty, document.region == nil {
                document.newDocument(empty: true)
            }
            // Say so where it shows, not just in the Console.
            failedSceneOpen = FailedSceneOpen(path: url.path, error: reason)
            failedSceneOpenCount += 1
            changed()
            return false
        }
    }

    /// Saves to the document's file, or to `fallbackPath` when it has none yet.
    @discardableResult
    public func save(fallbackPath: String? = nil) -> Bool {
        if document.url == nil, let fallbackPath, !fallbackPath.trimmingCharacters(in: .whitespaces).isEmpty {
            return save(as: fallbackPath)
        }
        guard !refuseWhilePlaying("Save") else { return false }
        if document.region != nil { return saveWorldRegion() }
        if let url = document.url, !checkFileAccess(url, "Save") || !checkSceneSaveLocation(url, "Save") { return false }
        refreshPrefabOverrides()
        do {
            try document.save()
            log.info("Saved \(document.displayName)")
            noteSceneInProject()
            onSceneSaved?()
            changed()
            return true
        } catch {
            log.error("Couldn't save: \(error)")
            return false
        }
    }

    @discardableResult
    public func save(as path: String) -> Bool {
        guard !refuseWhilePlaying("Save As") else { return false }
        guard let url = fileURL(forPath: sceneSavePath(path), "Save As"), checkSceneSaveLocation(url, "Save As") else { return false }
        // The scene that failed to open is still on disk; the document shown isn't it.
        if let failed = failedSceneOpen, document.url == nil,
           URL(fileURLWithPath: failed.path).standardizedFileURL.path == url.standardizedFileURL.path {
            log.error("Not saved: \(url.lastPathComponent) failed to open (\(failed.error)), and this untitled scene would replace it. "
                      + "Fix the error and open it again, or save under another name")
            return false
        }
        refreshPrefabOverrides()
        do {
            try document.save(to: url)
            log.info("Saved \(url.path)")
            noteSceneInProject()
            onSceneSaved?()
            changed()
            return true
        } catch {
            log.error("Couldn't save \(url.path): \(error)")
            return false
        }
    }

    /// `path` with a relative path made absolute against `sceneSaveRoot`.
    func sceneSavePath(_ path: String) -> String {
        let expanded = (path.trimmingCharacters(in: .whitespaces) as NSString).expandingTildeInPath
        return expanded.hasPrefix("/") ? expanded : sceneSaveRoot.appendingPathComponent(expanded).standardizedFileURL.path
    }

    /// Whether a scene may be saved to `url` (inside `sceneSaveRoot`, symbolic links resolved);
    /// logs an error when not.
    func checkSceneSaveLocation(_ url: URL, _ action: String) -> Bool {
        if Self.isInside(url, sceneSaveRoot) { return true }
        let place = project == nil ? "the editor's start folder" : "the project folder"
        log.error("\(action): \(url.path) is outside \(place) (\(sceneSaveRoot.path)); scenes are saved there or in its subfolders. Use Save As with a path inside it.")
        return false
    }

    /// A file URL for a path typed by the user (`~` expanded, relative to the working directory).
    public static func url(forPath path: String) -> URL {
        let expanded = (path.trimmingCharacters(in: .whitespaces) as NSString).expandingTildeInPath
        return URL(fileURLWithPath: expanded).standardizedFileURL
    }

    // MARK: Project

    /// Opens the project at `path` (its folder or its `Project.json`), scans its assets and
    /// imports what changed. The scene stays open. Records this engine's version in its
    /// Project.json; a project from another version opens with a warning (`project.open` and
    /// the editor's UI ask first).
    @discardableResult
    public func openProject(path: String) -> Bool {
        guard let url = fileURL(forPath: path, "Open Project") else { return false }
        do {
            var project = try Project.open(at: url)
            if let mismatch = project.engineVersionMismatch {
                log.warning("Project \(project.name) was \(mismatch); its Project.json now records \(mismatch.current)")
            }
            // Record this engine's version (also in projects from before versions were recorded).
            do { try project.stampEngineVersion() } catch { log.warning("Couldn't record the engine version in \(project.settingsURL.path): \(error)") }
            setProject(project, verb: "Opened")
            return true
        } catch {
            log.error("Couldn't open the project at \(url.path): \(error)")
            return false
        }
    }

    /// The play host's view of the project the editor has open (EditorPlayHostChild.swift): its
    /// assets load from what the editor imported into `Library/`, which this process never writes
    /// (`AssetDatabase.readOnlyLibrary`); its game isn't built or loaded (the host loads the
    /// editor's module itself), and nothing is recorded in Project.json or the recent projects.
    /// Assets the editor hasn't imported yet are imported by it on request (`importRequester`).
    package func openProjectForPlayHost(path: String, importRequester: (@Sendable (AssetID, String) -> Bool)? = nil) throws {
        let project = try Project.open(at: URL(fileURLWithPath: path, isDirectory: true))
        let database = AssetDatabase(project: project)
        database.readOnlyLibrary = true
        database.importRequester = importRequester
        database.logsHotReloads = false
        let report = database.refreshAsync()
        logReport(report, prefix: nil)
        assets = database
    }

    /// Creates a project at `path` (a new or existing folder without a project) and opens it.
    /// With a `template` it is filled from it and its scene opened (an empty one for `.empty`),
    /// replacing the open scene; without, the scene stays. `name` defaults to the folder's.
    @discardableResult
    public func newProject(path: String, name: String? = nil, template: ProjectTemplate? = nil) -> Bool {
        guard let url = fileURL(forPath: path, "New Project") else { return false }
        if template != nil, refuseWhilePlaying("New Project") { return false }
        if let reason = template?.unavailableReason {
            log.error("New Project: \(reason)")
            return false
        }
        let created: (project: Project, scene: URL?, scaffold: ProjectScaffold.Result)
        do {
            created = try (template ?? .empty).create(at: url, name: name.flatMap { $0.isEmpty ? nil : $0 })
        } catch {
            log.error("Couldn't create a project at \(url.path): \(error)")
            return false
        }
        setProject(created.project, verb: "Created")
        if let target = created.scaffold.target {
            // The game module compiles it against the editor's own engine modules in the background
            // (seconds); only when those aren't there does the first build go through SwiftPM.
            log.info("Game code: Sources/\(target)/ (Package.swift); it builds against the editor's engine in seconds and reloads when its files are saved (Reload Game Code builds it too)")
        } else if let reason = created.scaffold.skipped {
            log.warning("New Project: no Swift package for game code: \(reason)")
        }
        guard template != nil else { return true }
        if let scene = created.scene { return open(path: scene.path) }
        // The scene shown is already an empty, untitled one without changes (the launcher's):
        // keep it rather than start another ("New scene" logged twice).
        if document.url == nil, !document.isDirty, world.roots.isEmpty { return true }
        return newDocument(empty: true)
    }

    /// The document's file is in the open project: remember it as the project's last scene.
    private func noteSceneInProject() {
        guard let project, let url = document.url else { return }
        recentProjects.noteScene(url, in: project)
    }

    /// Closes the open project (the scene stays open; asset references in it stay as they are).
    /// Returns false when no project is open.
    @discardableResult
    public func closeProject() -> Bool {
        guard let assets else {
            log.warning("Close Project: no project is open")
            return false
        }
        // The game belongs to the project (out of process: its process ends with it).
        if isPlaying { stop() }
        assets.stopWatching()
        assets.onChange = nil
        self.assets = nil
        inspectedAsset = nil
        prefabs.reset()
        log.info("Closed project \(assets.project.name)")
        onAssetsChange?()
        changed()
        return true
    }

    /// Feeds file changes under `Assets/` (from a `FileWatcher`) to the database.
    public func assetsChanged(_ changes: [FileChange]) {
        guard let assets, !changes.isEmpty else { return }
        // Errors and warnings are logged by the database's `onChange`, as each report arrives.
        let report = assets.reimportAsync(changed: changes)
        if report.hasChanges { log.info("Assets changed: \(report.summary)") }
        if assets.isLoading { log.info("Importing \(assets.pendingLoadCount) assets in the background") }
    }

    private func setProject(_ project: Project, verb: String) {
        // Another project's game doesn't go on playing (nor its process).
        if isPlaying { stop() }
        assets?.stopWatching()
        assets?.onChange = nil
        prefabs.reset()
        let database = AssetDatabase(project: project)
        // Imports run in the background (the viewport draws placeholders until they finish);
        // `ENGINE_SCREENSHOT` runs wait so the picture is complete.
        let report = database.refreshAsync()
        assets = database
        inspectedAsset = nil
        log.info("\(verb) project \(project.name) (\(database.records.count) assets: \(report.summary))")
        if database.isLoading { log.info("Importing \(database.pendingLoadCount) assets in the background") }
        logReport(report, prefix: nil)
        database.onChange = { [unowned self, unowned database] report in
            logReport(report, prefix: nil)
            if report.hasChanges && !database.isLoading && report.imported.count > 0 { log.info("Assets ready: \(report.summary)") }
            // Prefab instances follow reimported prefabs (and models).
            if !report.imported.isEmpty || !report.removed.isEmpty { syncPrefabs() }
            // Out-of-process play: the game's process reloads them from the Library too.
            playHost?.assetsChanged(report.imported)
            onAssetsChange?()
        }
        if ProcessInfo.processInfo.environment["ENGINE_SCREENSHOT"] != nil { database.waitForAll() }
        recentProjects.noteOpened(project)
        noteSceneInProject()
        gameModule.projectOpened(project)
        syncPrefabs(force: true)
        onAssetsChange?()
        changed()
    }

    private func logReport(_ report: AssetScanReport, prefix: String?) {
        if let prefix, report.hasChanges || !report.errors.isEmpty { log.info("\(prefix): \(report.summary)") }
        for (path, message) in report.errors { log.error("\(path): \(message)") }
        for warning in report.warnings { log.warning(warning) }
        for (path, old, new) in report.reassigned {
            log.warning("\(path) had the same asset id as another file (\(old.description.prefix(8))); it now has \(new.description.prefix(8))")
        }
    }

    // MARK: Undo

    /// Undoes the last step. Returns false when there was nothing to undo or it failed.
    @discardableResult
    public func performUndo() -> Bool {
        do {
            guard try undo.undo() else { return false }
            changed()
            return true
        } catch {
            log.error("Undo failed: \(error)")
            changed()
            return false
        }
    }

    @discardableResult
    public func performRedo() -> Bool {
        do {
            guard try undo.redo() else { return false }
            changed()
            return true
        } catch {
            log.error("Redo failed: \(error)")
            changed()
            return false
        }
    }

    /// Runs `command` through the undo stack, logging a failure. Returns whether it succeeded.
    @discardableResult
    public func perform(_ command: some UndoCommand) -> Bool {
        do {
            try undo.perform(command)
            changed()
            return true
        } catch {
            log.error("\(command.label) failed: \(error)")
            return false
        }
    }

    // MARK: Play mode

    /// Enters play mode (`paused`: paused before the first frame, for stepping from the start).
    /// The game runs in a child process when `playHostLauncher` is set and the editor setting
    /// `playInSeparateProcess` is on, unless `inProcess` (network play and playtests run in the
    /// game's process too; docs/PlayHost.md).
    /// `debug` (Debug Play, out of process only): the game process waits for a debugger to
    /// attach before it loads anything (`continueDebugPlay()` lets it go on), with no watchdog.
    public func play(paused: Bool = false, inProcess: Bool = false, debug: Bool = false) {
        guard !isPlaying else { return }
        // Never play a game without its code silently: wait while the engine modules are prepared
        // (then the build), else say so.
        playingWithoutGameCode = nil
        if gameModule.isConfigured, gameModule.loaded == nil {
            if gameModule.isWaitingForEngineModules {
                // Minutes, once: play when the game code is in, rather than without it.
                if pendingPlay == nil {
                    log.info("Play: starts once the engine modules are prepared for your Swift toolchain and the game code is built")
                }
                pendingPlay = (paused, inProcess, debug)
                changed()
                return
            }
            if gameModule.isBusy && !engineModules.status.isProblem {
                // Seconds: its components and systems join this play session when it loads.
                playingWithoutGameCode = Self.gameCodeStillBuilding
                log.info("Play: the game code is still building; its systems join this play session when it loads")
            } else {
                let reason = gameModule.lastError ?? (engineModules.status.isProblem ? engineModules.status.problemText : nil)
                    ?? "the game code isn't built yet (Reload Game builds it)"
                playingWithoutGameCode = reason.split(separator: "\n").first.map(String.init) ?? reason
                log.error("Play: without the game code: its components and systems don't run. \(reason)")
            }
        }
        if !inProcess, editorSettings.playInSeparateProcess || debug, let launcher = playHostLauncher {
            if playOutOfProcess(launcher, paused: paused, debug: debug) { return }
            log.warning("Playing in the editor's process instead")
        }
        if debug { log.warning("Debug Play needs the game in a separate process (the editor window's play host); playing in the editor's process") }
        onWillReplaceWorld?()
        playSnapshot = world.snapshot()
        undo.isRecording = false
        playState = .playing
        isPaused = paused
        playFrame = 0
        playTime = 0
        gameInput.reset()
        inputPlayer = InputPlayer()
        forwardedInput.removeAll()
        clearForwardedGamepads()
        playtest = nil
        gameModule.context.scene = document.url.map { project?.assetPath(for: $0) ?? $0.path }
        _ = gameModule.context.takePendingScene()
        addPlaySystems()
        log.info(paused ? "Play (paused)" : "Play")
        changed()
    }

    public func stop() {
        guard isPlaying, let snapshot = playSnapshot else { return }
        playingWithoutGameCode = nil
        onWillReplaceWorld?()
        playtest?.stopRecording()
        playtest?.discardScheduledInput()
        endNetPlay(reason: nil)
        if let host = playHost {
            // A playtest in the game's process: its result and recording stay readable here.
            if playHostPlaytestActive, host.crash == nil { keepPlayHostPlaytest(host) }
            playHostPlaytestActive = false
            host.stop()
            playHost = nil
            world.removeGameUI()
            endMirroredPlay()
        } else {
            removePlaySystems()
        }
        world.restore(snapshot)
        world.propagateTransforms()
        playSnapshot = nil
        undo.isRecording = true
        playState = .editing
        isPaused = false
        gameInput.reset()
        inputPlayer.clear()
        forwardedInput.removeAll()
        clearForwardedGamepads()
        log.info("Stop: scene restored")
        if prefabSyncPending {
            prefabSyncPending = false
            syncPrefabs()
        }
        changed()
    }

    public func togglePlay() {
        if pendingPlay != nil {
            pendingPlay = nil
            log.info("Play: cancelled (no longer waiting for the game code)")
            changed()
            return
        }
        if isPlaying { stop() } else { play() }
    }

    static let gameCodeStillBuilding = "the game code is still building; it joins this play session when it loads"

    /// Starts the Play asked for while the game code built, once it has (or says why not).
    private func startPendingPlay() {
        guard let pending = pendingPlay, !gameModule.isBusy else { return }
        pendingPlay = nil
        guard !isPlaying else { return }
        if gameModule.loaded == nil {
            let reason = gameModule.lastError ?? "the game code didn't load"
            log.error("Play: not started, the game code isn't loaded: \(reason)")
            changed()
            return
        }
        play(paused: pending.paused, inProcess: pending.inProcess, debug: pending.debug)
    }

    /// Pauses or resumes play mode. Paused, the world doesn't update (edits still apply) and
    /// scheduled input waits.
    public func setPaused(_ paused: Bool) {
        guard isPlaying, paused != isPaused else { return }
        isPaused = paused
        playHost?.setPaused(paused)
        log.info(paused ? "Paused at frame \(playFrame)" : "Resumed")
        changed()
    }

    /// Pauses and runs `frames` game frames now, each `dt` seconds (default the world's fixed
    /// step), with the input scheduled for them. Deterministic: the same scene, script and
    /// steps give the same world. Returns false when not playing.
    @discardableResult
    public func step(frames: Int = 1, dt: Double? = nil) -> Bool {
        guard isPlaying else { return false }
        if playHost != nil {
            return (try? commands.run(PlayStepCommand.self, .init(frames: frames, dt: dt))) != nil
        }
        isPaused = true
        let dt = dt ?? world.fixedTimestep
        for _ in 0..<max(frames, 0) { advanceGame(dt: dt) }
        changed()
        return true
    }

    /// Like `step`, but stops early: after each frame `stop` says whether to. Returns the frames
    /// run (nil when not playing).
    public func step(maxFrames: Int, dt: Double? = nil, stopAfterFrame stop: () -> Bool) -> Int? {
        guard isPlaying else { return nil }
        if playHost != nil {
            // Frame by frame in the child, checking the mirror after each.
            var run = 0
            while run < max(maxFrames, 0), playHost != nil {
                guard (try? commands.run(PlayStepCommand.self, .init(frames: 1, dt: dt))) != nil else { break }
                run += 1
                if stop() { break }
            }
            return run
        }
        isPaused = true
        let dt = dt ?? world.fixedTimestep
        var run = 0
        while run < max(maxFrames, 0) {
            advanceGame(dt: dt)
            run += 1
            if stop() { break }
        }
        changed()
        return run
    }

    /// Real input to hand the game in its next frame (the app forwards the keyboard and the
    /// mouse over the game view).
    public func forwardToGame(_ events: [InputEvent]) {
        guard isPlaying else { return }
        if let playHost {
            playHost.forward(events)
            return
        }
        forwardedInput += events
    }

    /// The real gamepads' state for the game's next frames, until the next call (the app forwards
    /// its window's pads while the Game view plays). A playtest session doesn't get them: it has
    /// its virtual pad, and a stick someone touches would change its result.
    public func forwardToGame(gamepads: [GamepadSnapshot]) {
        guard isPlaying else { return }
        if let playHost {
            playHost.forward(gamepads: gamepads)
            return
        }
        forwardedGamepads = gamepads
    }

    private func applyForwardedGamepads() {
        if playtest == nil, !forwardedGamepads.isEmpty {
            gameInput.updateGamepads(forwardedGamepads)
            gameHasForwardedGamepads = true
        } else if gameHasForwardedGamepads {
            // Unplugged, or a playtest took over (its virtual pad connects after this).
            gameInput.updateGamepads([])
            gameHasForwardedGamepads = false
        }
    }

    private func clearForwardedGamepads() {
        forwardedGamepads = []
        gameHasForwardedGamepads = false
        gameInput.updateGamepads([])
    }

    /// The game UI layer's virtual sticks and buttons read `gameInput`'s touches, which are in
    /// Game view points: the layer sits inside the Game view in the editor's tree.
    private func driveGameTouchControls() {
        guard let root = gameUIRoot, !gameInput.touches.isEmpty || gameTouchControls.isActive else { return }
        let origin = root.parent.map { Vec2($0.frame.x, $0.frame.y) } ?? .zero
        let touches = gameInput.touches.map { touch in
            var t = touch
            t.position += origin
            t.startPosition += origin
            return t
        }
        gameTouchControls.update(roots: [root], touches: touches, input: gameInput)
    }

    /// One game frame: `gameInput` gets this frame's forwarded and scheduled events, the world
    /// updates by `dt`, then the input script's clock moves on.
    private func advanceGame(dt: Double) {
        gameInput.beginFrame()
        for event in forwardedInput { gameInput.inject(event) }
        forwardedInput.removeAll()
        inputPlayer.apply(to: gameInput)
        applyForwardedGamepads()
        playtest?.applyFrameInput(to: gameInput)
        gameInput.endEvents()
        driveGameTouchControls()
        visualScriptStep = nil
        world.update(dt: dt)
        if visualScriptBreakPending {
            visualScriptBreakPending = false
            isPaused = true
            visualScriptStep = visualScriptRuntime?.trace?.steps.isEmpty == false ? 0 : nil
            changed()
        }
        if let scene = gameModule.context.takePendingScene() { loadPlayScene(scene) }
        netPlay?.advance(dt: dt)
        tweens?.update(dt: Float(dt))
        inputPlayer.advance(by: dt)
        playFrame += 1
        playTime += dt
        afterGameFrame?()
    }

    /// Switches the play session to another scene (game code's `context.loadScene`): the
    /// world's entities are replaced by the scene file's and the play systems restart. Stop
    /// still restores the scene that was open at Play. `path` resolves like Open's (relative
    /// to the project or its `Assets/`). Logs and keeps the current scene on failure.
    @discardableResult
    public func loadPlayScene(_ path: String) -> Bool {
        guard isPlaying else { return false }
        guard netPlay == nil else {
            log.error("Scene '\(path)': can't switch scenes during network play")
            return false
        }
        guard let url = fileURL(forPath: sceneOpenPath(path), "Load Scene") else { return false }
        let data: Data
        do {
            data = try Data(contentsOf: url)
            _ = try World().load(data)  // validate before clearing
        } catch {
            log.error("Scene '\(path)' failed to load: \(error)")
            return false
        }
        onWillReplaceWorld?()
        removePlaySystems()
        for root in world.roots { world.despawn(root) }
        do {
            _ = try world.load(data)
        } catch {
            log.error("Scene '\(path)' failed to load: \(error)")
        }
        world.propagateTransforms()
        selection.prune(in: world)
        gameModule.context.scene = project?.assetPath(for: url) ?? path
        addPlaySystems()
        if let project, let scenes = project.settings.build?.scenes, !scenes.isEmpty,
           let assetPath = project.assetPath(for: url), !scenes.contains(assetPath) {
            log.warning("Scene \(assetPath) isn't in the project's build.scenes: an exported game can't load it")
        }
        log.info("Scene: \(url.lastPathComponent) (\(world.entityCount) entities)")
        changed()
        return true
    }

    /// The play session's systems: physics (3D, 2D) when the scene has colliders, sprite animation when
    /// it has animators, spatial audio whenever `audioProvider` returns a device. Systems are code,
    /// not data, so the snapshot doesn't hold them: they are added on play and removed on stop, with
    /// a new `PhysicsWorld` each time. The project's runtime settings (gravity, fixed timestep) apply
    /// while playing.
    ///
    /// Spatial audio starts with no `AudioEmitter` in the scene. A module spawns shots, explosions
    /// and music while it runs, and those need the system already installed. Physics and sprite
    /// animation stay gated: nothing needs them until a collider, ragdoll or animator exists.
    private func addPlaySystems() {
        let runtime = project?.settings.runtime ?? ProjectRuntimeSettings()
        timestepBeforePlay = world.fixedTimestep
        runtime.apply(to: world)
        if world.needsPhysics {
            let physics = PhysicsWorld()
            runtime.apply(to: physics)
            world.addPhysics(physics)
            // Physics materials (.physmat files) and their footstep, impact and scrape effects.
            world.addSurfaceEffects(physics, assets: { [weak self] in self?.assets })
            self.physics = physics
        }
        if world.count(of: Collider2D.self) > 0 {
            let physics = PhysicsWorld2D()
            runtime.apply(to: physics)
            world.addPhysics2D(physics)
            physics2D = physics
        }
        if world.count(of: SpriteAnimator.self) > 0 { world.addSpriteAnimationSystem(name: Self.spriteSystem) }
        world.addSceneAnimationSystem(assets: { [weak self] in self?.assets }, name: Self.animationSystem)
        tweens = TweenSystem()
        if let audio = audioProvider?() {
            spatialAudio = world.addSpatialAudio(audio, assets: { [weak self] in self?.assets })
            // Weather loops and thunder (ACRO_NEEDS 25), when the scene has weather.
            if world.count(of: WeatherVolume.self) > 0 { world.addWeatherAudio(audio) }
        }
        // Water (Roadmap 5A): `.water` files for the renderer and buoyancy.
        if world.count(of: WaterBody.self) > 0 { world.useWaterAssets { [weak self] in self?.assets } }
        if world.count(of: WeatherVolume.self) > 0 {
            world.useWeatherAssets { [weak self] in self?.assets }
            world.addCameraWeatherSystem()
        }
        world.addBehaviorTrees(name: Self.behaviorSystem, assets: { [weak self] in self?.assets }, physics: { [weak self] in self?.physics })
        // The project's `.strings` files in `Localization.current`, reloaded as they change.
        world.addLocalizationSystem(assets: { [weak self] in self?.assets })
        world.addDialogueSystem(assets: { [weak self] in self?.assets }).presenter = dialoguePresenter
        let gameUI = world.addGameUI(assets: { [weak self] in self?.assets }, in: gameUIRoot)
        gameUI.images = gameUIImages
        // The menus and settings screens in the project's UI style (Roadmap 5C).
        gameUI.style = runtime.ui
        // Achievements (Roadmap 7C): the project's table, kept in memory, with the unlock toast.
        addPlayAchievements(runtime: runtime)
        timelinePlayers = world.addTimelinePlayers(assets: { [weak self] in self?.assets })
        pathFollowers = world.addPathFollowers(assets: { [weak self] in self?.assets })
        // Interaction, combat (hitboxes, damage, hit effects) and game feel (GameFeel.swift).
        world.addGameplay(input: gameInput, assets: { [weak self] in self?.assets }, physics: { [weak self] in self?.physics })
        // Camera rigs drive the scene's camera (what the Game view shows) from the game's input.
        world.addCameraRigs(input: gameInput)
        // Streamed worlds (ACRO_NEEDS 19): a WorldStreaming entity's cells load around the player.
        world.addWorldStreaming(assets: { [weak self] in self?.assets })
        gameModule.addSystems()
        let scripts = world.addVisualScripts(context: gameModule.context, assets: { [weak self] in self?.assets },
                                             physics: { [weak self] in self?.physics }, physics2D: { [weak self] in self?.physics2D },
                                             uiLayer: visualScriptUILayer)
        scripts.recordsActivity = true
        scripts.host.onBreakpoint = { [weak self] hit in
            guard let self, !visualScriptBreakPending else { return }
            visualScriptBreakPending = true
            log.warning("Breakpoint: \(hit.graph) node \(hit.node) (paused after this frame; step with F10 / F11 in the Visual Script tab or vscript.step)")
        }
    }

    /// The world's fixed timestep before play applied the project's.
    private var timestepBeforePlay: Double?

    private func removePlaySystems() {
        if let step = timestepBeforePlay {
            world.fixedTimestep = step
            timestepBeforePlay = nil
        }
        if physics != nil {
            world.removePhysics()
            physics = nil
        }
        if physics2D != nil {
            world.removePhysics2D()
            physics2D = nil
        }
        world.removeWorldStreaming()
        world.achievements = nil
        world.removeSystem(named: Self.spriteSystem)
        world.removeSystem(named: Self.behaviorSystem)
        world.removeSystem(named: Self.animationSystem)
        spatialAudio?.remove()
        spatialAudio = nil
        world.removeDialogueSystem()
        world.removeLocalizationSystem()
        world.removeGameUI()
        timelinePlayers?.remove()
        timelinePlayers = nil
        pathFollowers?.remove()
        pathFollowers = nil
        world.removeGameplay()
        world.removeCameraRigs()
        tweens = nil
        world.removeVisualScripts()
        visualScriptBreakPending = false
        gameModule.removeSystems()
    }

    private static let spriteSystem = "editor.spriteAnimation"
    /// Runs `BehaviorTreeRunner`s while playing (BehaviorTreeRuntime.swift).
    static let behaviorSystem = "editor.behaviorTrees"
    private static let animationSystem = "editor.sceneAnimation"

    // MARK: Entities

    /// Creates an entity from `template` at `position` (in `parent`'s space; default a root),
    /// named `name` (default the template's title, numbered when taken); selected afterwards.
    @discardableResult
    public func create(_ template: EntityTemplate, at position: Vec3 = .zero, name: String? = nil,
                       parent: EntityID? = nil) -> EntityID? {
        do {
            let parentEntity = try parent.map { try world.require($0) }
            let command = try SpawnCommand(components: template.components(at: position, in: world.sceneMode), name: name ?? uniqueName(template.title),
                                           parent: parentEntity, in: world, label: "Create \(template.title)")
            guard perform(command) else { return nil }
            selection.set(command.rootIDs)
            return command.rootIDs.first
        } catch {
            log.error("Create \(template.title) failed: \(error)")
            return nil
        }
    }

    /// Duplicates the selected subtrees next to their originals (one undo step) and selects the
    /// copies. Returns their ids.
    @discardableResult
    public func duplicateSelection() -> [EntityID] {
        duplicate(selection.topLevelEntities(in: world))
    }

    /// Duplicates `entities` with their subtrees next to the originals (one undo step) and
    /// selects the copies. An entity under another one in the list is copied with it, once.
    @discardableResult
    public func duplicate(_ entities: [Entity]) -> [EntityID] {
        let originals = topLevel(entities)
        guard !originals.isEmpty else { return [] }
        var copies: [EntityID] = []
        undo.beginGroup("Duplicate")
        defer { undo.endGroup(); changed() }
        for entity in originals {
            do {
                let index = (world.siblingIndex(of: entity) ?? 0) + 1
                let command = try SpawnCommand(duplicating: [entity], parent: world.parent(of: entity), index: index, in: world)
                try undo.perform(command)
                copies += command.rootIDs
            } catch {
                log.error("Duplicate failed: \(error)")
            }
        }
        selection.set(copies)
        return copies
    }

    /// Deletes the selected subtrees (one undo step) and clears the selection. Returns the
    /// number deleted.
    @discardableResult
    public func deleteSelection() -> Int {
        delete(selection.topLevelEntities(in: world))
    }

    /// Deletes `entities` with their subtrees (one undo step) and deselects what went. Returns
    /// the number of subtrees deleted.
    @discardableResult
    public func delete(_ entities: [Entity]) -> Int {
        let doomed = topLevel(entities)
        guard !doomed.isEmpty else { return 0 }
        undo.beginGroup(doomed.count == 1 ? "Delete Entity" : "Delete \(doomed.count) Entities")
        defer { undo.endGroup(); changed() }
        var deleted = 0
        for entity in doomed {
            do {
                try undo.perform(DespawnCommand(entity, in: world))
                deleted += 1
            } catch {
                log.error("Delete failed: \(error)")
            }
        }
        selection.prune(in: world)
        return deleted
    }

    /// The live ones of `entities` that have no ancestor among them, in order, without repeats.
    private func topLevel(_ entities: [Entity]) -> [Entity] {
        let set = Set(entities.filter { world.isAlive($0) })
        var seen = Set<Entity>()
        return entities.filter { entity in
            guard set.contains(entity), seen.insert(entity).inserted else { return false }
            var ancestor = world.parent(of: entity)
            while let current = ancestor {
                if set.contains(current) { return false }
                ancestor = world.parent(of: current)
            }
            return true
        }
    }

    /// Renames `id` (one undo step). Returns false when the entity is gone or it failed.
    @discardableResult
    public func rename(_ id: EntityID, to name: String) -> Bool {
        guard let entity = world.entity(for: id) else {
            log.error("Rename failed: \(UndoError.entityNotFound(id))")
            return false
        }
        guard world.get(Name.self, for: entity)?.value != name else { return true }
        do { return perform(try RenameCommand(entity, to: name, in: world)) } catch {
            log.error("Rename failed: \(error)")
            return false
        }
    }

    /// Moves `ids` (in order) to become children of `parent` (nil: roots) starting at `index`
    /// among its children once they have been taken out (`TreeDropTarget.index`), keeping their
    /// world transforms. One undo step. Returns whether every move succeeded.
    @discardableResult
    public func move(_ ids: [EntityID], to parent: EntityID?, at index: Int) -> Bool {
        guard !ids.isEmpty else { return true }
        let label = ids.count == 1 ? "Reparent" : "Reparent \(ids.count) Entities"
        if ids.count == 1 {
            return perform(ReparentCommand(id: ids[0], newParent: parent, index: index, keepWorldTransform: true, label: label))
        }
        // Several: first append them all to the new parent, in order (so the ones not yet
        // moved can't shift the positions of the ones already placed), then put each at its slot.
        undo.beginGroup(label)
        defer { undo.endGroup(); changed() }
        do {
            for id in ids {
                try undo.perform(ReparentCommand(id: id, newParent: parent, index: Int.max, keepWorldTransform: true))
            }
            for (k, id) in ids.enumerated() {
                try undo.perform(ReparentCommand(id: id, newParent: parent, index: index + k))
            }
            return true
        } catch {
            log.error("\(label) failed: \(error)")
            return false
        }
    }

    // MARK: Components

    /// Adds the catalog's default `name` component to `id` (one undo step). Returns whether it worked.
    @discardableResult
    public func addComponent(named name: String, to id: EntityID) -> Bool {
        guard let entity = world.entity(for: id) else {
            log.error("Add \(name) failed: \(UndoError.entityNotFound(id))")
            return false
        }
        guard let component = EditorComponentCatalog.makeDefault(named: name) else {
            log.error("Add component: \(EditorError.unknownComponent(name))")
            return false
        }
        do { return perform(try AddComponentCommand(entity, component, in: world)) } catch {
            log.error("Add \(name) failed: \(error)")
            return false
        }
    }

    /// Removes the `name` component from `id` (one undo step). Returns whether it worked.
    @discardableResult
    public func removeComponent(named name: String, from id: EntityID) -> Bool {
        guard let entity = world.entity(for: id) else {
            log.error("Remove \(name) failed: \(UndoError.entityNotFound(id))")
            return false
        }
        guard let type = ComponentRegistry.type(named: name) else {
            log.error("Remove component: \(EditorError.unknownComponent(name))")
            return false
        }
        do { return perform(try RemoveComponentCommand(entity, type, in: world)) } catch {
            log.error("Remove \(name) failed: \(error)")
            return false
        }
    }

    // MARK: Helpers

    /// The display name of `entity`: its `Name`, or "Entity <id prefix>".
    public func displayName(of entity: Entity) -> String {
        if let name = world.get(Name.self, for: entity)?.value, !name.isEmpty { return name }
        return Self.fallbackName(world.id(of: entity))
    }

    public static func fallbackName(_ id: EntityID?) -> String {
        id.map { "Entity \($0.description.prefix(8))" } ?? "Entity"
    }

    /// `base`, or `base 2`, `base 3`… so new entities are told apart in the hierarchy.
    private func uniqueName(_ base: String) -> String {
        var taken = Set<String>()
        world.query(Name.self) { _, name in taken.insert(name.value) }
        guard taken.contains(base) else { return base }
        var n = 2
        while taken.contains("\(base) \(n)") { n += 1 }
        return "\(base) \(n)"
    }

    func refuseWhilePlaying(_ action: String) -> Bool {
        guard isPlaying else { return false }
        log.warning("\(action): \(EditorError.playing)")
        return true
    }

    package func changed() { onChange?() }
}

/// Turns `PropertyGrid` edits into undo steps: one step per gesture. `.began` opens an undo
/// group, `.changed` applies the value live (`component.setField`, transient), and `.ended`
/// runs `component.setField` from the value at `.began` to the final one and closes the group. A whole
/// scrub or drag is then exactly one step, as is a typed value, and a gesture that ends where
/// it began records nothing. Use it with `grid.appliesEditsToWorld = false`.
@MainActor
public final class InspectorEditRecorder {
    public let session: EditorSession
    /// The gesture in progress (component, path), if any.
    public private(set) var openGesture: (component: String, path: String)?

    public init(session: EditorSession) {
        self.session = session
    }

    public func handle(_ edit: PropertyEdit) {
        let world = session.world
        switch edit.phase {
        case .began:
            finishGesture()
            session.undo.beginGroup("Edit \(edit.path)")
            openGesture = (edit.componentName, edit.path)
        case .changed:
            guard let id = world.id(of: edit.entity) else { return }
            session.run(ComponentSetFieldCommand.self, .init(entity: id, component: edit.componentName, path: edit.path,
                                                             value: edit.newValue, transient: true, in: world))
        case .ended:
            if edit.newValue != edit.oldValue, let id = world.id(of: edit.entity) {
                session.run(ComponentSetFieldCommand.self, .init(entity: id, component: edit.componentName, path: edit.path,
                                                                 value: edit.newValue, previous: edit.oldValue, in: world))
            }
            finishGesture()
        }
    }

    /// Closes a gesture whose `.ended` never came (the entity went away mid-drag, play started).
    public func finishGesture() {
        guard openGesture != nil else { return }
        openGesture = nil
        session.undo.endGroup()
        session.changed()
    }
}

// MARK: Out-of-process play (EditorPlayHost.swift)

extension EditorSession {
    /// Play with the game in a child process; false (logged) when it couldn't start, so the
    /// caller plays in process instead.
    fileprivate func playOutOfProcess(_ launcher: PlayHostLauncher, paused: Bool, debug: Bool) -> Bool {
        onWillReplaceWorld?()
        WorldMirror.registerStandardChannels()
        // Captured before saving: it gives every entity an id, which the saved scene then carries.
        let baseline = WorldMirrorTarget.capture(of: world)
        let scene: Data
        do {
            scene = try world.save()
        } catch {
            log.error("Play: the scene couldn't be saved for the game process: \(error)")
            return false
        }
        let audio = audioProvider?()
        var start = PlayHostStart(project: project?.root.path, module: gameModule.loaded?.loadedURL.path, sceneURL: document.url?.path,
                                  paused: paused, timeScale: timeScale, screenSize: gameInput.screenSize, audio: audio != nil)
        start.debug = debug ? true : nil
        if let audio {
            start.audioVolume = audio.master.volume
            start.audioMuted = audio.master.isMuted
        }
        let snapshot = world.snapshot()
        let host: EditorPlayHost
        do {
            host = try EditorPlayHost.launch(launcher, start: start, scene: scene, baseline: baseline, session: self,
                                             watchdog: editorSettings.playWatchdogSeconds)
        } catch {
            log.error("Play: couldn't start the game process (\(launcher.executable.path)): \(error)")
            return false
        }
        host.onImportRequest = { [weak self] id, path in self?.importForPlayHost(id, path: path) ?? false }
        playSnapshot = snapshot
        playHost = host
        undo.isRecording = false
        playState = .playing
        isPaused = paused
        playFrame = 0
        playTime = 0
        gameInput.reset()
        inputPlayer = InputPlayer()
        forwardedInput.removeAll()
        clearForwardedGamepads()
        playtest = nil
        visualScriptStep = nil
        mirroredViews = [:]
        // The game UI layer shows here, over the Game view: the mirrored UILayoutPlayers and the
        // layouts on the game's layer (their values and list come with the frames). Widgets used
        // here are delivered to the game's copy of the layout.
        let gameUI = world.addGameUI(assets: { [weak self] in self?.assets }, in: gameUIRoot)
        gameUI.images = gameUIImages
        gameUI.style = (project?.settings.runtime ?? ProjectRuntimeSettings()).ui
        gameUI.isMirror = true
        gameUI.mirrorEvents = { [weak self, weak host] event, entity in
            guard let self, let host, let entity, let id = world.id(of: entity) else { return }
            host.sendUIEvent(view: nil, entity: id, event)
        }
        // Conversations: the game's dialogue system runs there; the box here shows its state and
        // sends the player's answers back.
        if let box = dialoguePresenter as? DialogueBox {
            dialogueCallbacks = (box.onAdvance, box.onChoose)
            box.onAdvance = { [weak host] in host?.sendDialogue(PlayHostDialogueAnswer(advance: true)) }
            box.onChoose = { [weak host] index in host?.sendDialogue(PlayHostDialogueAnswer(choose: index)) }
        }
        log.info(debug ? "Debug Play (the game runs in its own process, waiting for a debugger)"
                 : paused ? "Play (paused; the game runs in its own process)" : "Play (the game runs in its own process)")
        // Play has started once the child sent its first frame (module, assets and scene loaded);
        // Debug Play goes on now and shows the game once the debugger let it continue.
        do {
            try host.waitUntilReady()
            syncFromPlayHost(host)
        } catch let crash as PlayCrashReport {
            handlePlayCrash(crash)
            return true
        } catch {
            log.error("Play: \(error)")
        }
        changed()
        return true
    }

    /// The live state of the visual script graph `asset` (its instances: variables, output
    /// values, which nodes ran when) and the breakpoint trace while playing: from the runtime
    /// here, or as the game's process sent it (for the graph the Visual Script tab watches).
    public func visualScriptLive(watching asset: AssetID?) -> PlayHostVisualScripts? {
        guard isPlaying else { return nil }
        if let playHost {
            guard let live = playHost.scripts else { return nil }
            return live.watched == (asset?.description ?? "") || live.steps != nil ? live : nil
        }
        return visualScriptLiveState(watching: asset?.description ?? "")
    }

    /// `visualScriptLive` from this session's runtime (the play host sends it to the editor).
    package func visualScriptLiveState(watching watched: String) -> PlayHostVisualScripts? {
        guard let runtime = visualScriptRuntime else { return nil }
        var instances: [PlayHostVisualScripts.Instance] = []
        if !watched.isEmpty, let assets {
            for instance in runtime.instances.values.sorted(by: { $0.entity.index < $1.entity.index })
            where assets.visualScriptID(for: instance.key)?.description == watched {
                var outputs: [String: [String: String]] = [:]
                for node in instance.program.graph.nodes {
                    let values = instance.outputs(of: node.id)
                    if !values.isEmpty { outputs[node.id] = values.mapValues { String($0.asString.prefix(64)) } }
                }
                instances.append(PlayHostVisualScripts.Instance(entity: world.id(of: instance.entity), key: instance.key,
                                                                variables: instance.variables.mapValues(\.asString), outputs: outputs,
                                                                halted: instance.halted, pending: instance.pendingCount,
                                                                activity: runtime.activity[instance.key] ?? [:]))
            }
        }
        let trace = visualScriptStep == nil ? nil : runtime.trace
        if instances.isEmpty && trace == nil && runtime.lastBreak == nil { return nil }
        func text(_ values: [String: VisualScriptValue]) -> [String: String] { values.mapValues(\.asString) }
        let steps = trace?.steps.map { step in
            PlayHostVisualScripts.Step(graph: step.graph, entity: world.id(of: step.entity), function: step.function, node: step.node,
                                       depth: step.depth, inputs: text(step.inputs), outputs: text(step.outputs), variables: text(step.variables),
                                       error: step.error)
        }
        return PlayHostVisualScripts(watched: watched, instances: instances, steps: steps, step: trace == nil ? nil : visualScriptStep,
                                     truncated: trace?.truncated ?? false, lastBreakNode: runtime.lastBreak?.node)
    }

    /// Debug Play: lets the game process go on (after attaching a debugger). False when it isn't waiting.
    @discardableResult
    public func continueDebugPlay() -> Bool {
        guard let host = playHost, host.waitingForDebugger else { return false }
        host.continueDebugging()
        log.info("Debug Play: continuing (pid \(host.process.processIdentifier))")
        changed()
        return true
    }

    /// The asset the play host asked for, imported now (it waits). True when it imported.
    fileprivate func importForPlayHost(_ id: AssetID, path: String) -> Bool {
        guard let assets else { return false }
        // A file new since the last scan (the play host scanned it first and wrote its sidecar).
        if assets.record(id) == nil { assets.scan() }
        guard assets.record(id) != nil else { return false }
        playHost?.stats.importRequests += 1
        let report = assets.reimport(id)
        if let error = report.errors.first {
            log.warning("Play: \(path) didn't import for the game: \(error.1)")
            return false
        }
        return true
    }

    /// Fetches the child's playtest session (`host.playtest`) into `playHostPlaytest`.
    @discardableResult
    func keepPlayHostPlaytest(_ host: EditorPlayHost) -> PlayHostPlaytest? {
        guard let data = try? host.call(PlayHostChild.playtestCommand, json: Data("{}".utf8)),
              let state = try? JSONDecoder().decode(PlayHostPlaytest.self, from: data) else { return nil }
        playHostPlaytest = state
        return state
    }

    /// Game code was reloaded while playing out of process: the game's process swaps it in too.
    func reloadPlayHostModule(_ host: EditorPlayHost, _ url: URL) {
        do {
            let report = try host.reloadModule(url)
            log.info("Game: the game's process reloaded \(report.module) (\(report.restored) components restored)")
            syncFromPlayHost(host)
            changed()
        } catch let crash as PlayCrashReport {
            handlePlayCrash(crash)
        } catch {
            log.error("Game: the game's process couldn't load the new code (\(error)); it goes on with the old code")
        }
    }

    /// Out-of-process play ended: the dialogue box answers for in-process play again.
    fileprivate func endMirroredPlay() {
        if let box = dialoguePresenter as? DialogueBox, let callbacks = dialogueCallbacks {
            box.onAdvance = callbacks.advance
            box.onChoose = callbacks.choose
            box.show(nil)
        }
        dialogueCallbacks = nil
        mirroredViews = [:]
        visualScriptStep = nil
    }

    /// One editor frame of out-of-process play: the child's frames are applied to the world.
    fileprivate func tickOutOfProcess(_ host: EditorPlayHost, dt: Double) {
        if let audio = audioProvider?() { host.setAudio(volume: audio.master.volume, muted: audio.master.isMuted) }
        host.watch(script: openVisualScript)
        if let crash = host.update(dt: isPaused || host.waitingForDebugger ? nil : dt, screenSize: gameInput.screenSize) {
            handlePlayCrash(crash)
            return
        }
        syncFromPlayHost(host)
    }

    /// The play state, the mouse capture, the game UI, the dialogue and the visual script
    /// debugger from the child's last frame.
    fileprivate func syncFromPlayHost(_ host: EditorPlayHost) {
        if let state = host.state {
            playFrame = state.frame
            playTime = state.time
            // A pause that started there (a breakpoint, game code), or a resume (vscript.step continue).
            if host.childStateIsCurrent, state.paused != isPaused {
                isPaused = state.paused
                log.info(isPaused ? "Paused at frame \(playFrame) (by the game)" : "Resumed")
                changed()
            }
        }
        let step = host.scripts?.step
        if step != visualScriptStep {
            visualScriptStep = step
            changed()
        }
        gameInput.isMouseCaptured = host.mouseCaptured
        world.propagateTransforms()
        if let dialogue = host.takeDialogueChange(), let box = dialoguePresenter as? DialogueBox {
            box.show(dialogue.state)
        }
        if let layer = world.gameUI {
            if let ui = host.takeUIChange() { syncGameUI(ui, layer: layer, host: host) }
            layer.update()
        }
    }

    /// Shows the child's layouts on this side's layer: new ones made (from the same file, or the
    /// same layout when built in code), gone ones hidden, values set.
    private func syncGameUI(_ ui: PlayHostUIState, layer: GameUILayer, host: EditorPlayHost) {
        layer.set(ui.values)
        var kept: [Int: (info: PlayHostUIView, view: UIBuildView)] = [:]
        for info in ui.views {
            if var entry = mirroredViews[info.id], entry.info.source == info.source, entry.info.build == info.build {
                for key in entry.info.values.keys where info.values[key] == nil { entry.view.clear(key) }
                if entry.info.values != info.values { entry.view.set(info.values) }
                entry.info = info
                kept[info.id] = entry
                continue
            }
            if let old = mirroredViews[info.id] { layer.hide(old.view) }
            let made: UIBuildView? = if let source = info.source { layer.show(source, order: info.order) }
                else { info.build.map { layer.show($0, order: info.order) } }
            guard let view = made else { continue }
            view.set(info.values)
            let id = info.id
            view.onEvent = { [weak host] event in host?.sendUIEvent(view: id, entity: nil, event) }
            kept[id] = (info, view)
        }
        for (id, entry) in mirroredViews where kept[id] == nil { layer.hide(entry.view) }
        mirroredViews = kept
        for (id, values) in ui.entityValues ?? [:] {
            if let entity = world.entity(for: id), let view = layer.view(for: entity), view.values != values { view.set(values) }
        }
    }

    /// Runs a play command (`EditorPlayHost.forwardedCommands`) in the child; a crash while
    /// waiting ends play and fails the command with the report.
    func runInPlayHost<C: EditorCommand>(_ host: EditorPlayHost, _ command: C.Type, _ arguments: C.Arguments) throws -> C.Result {
        let json = try JSONEncoder().encode(arguments)
        do {
            let result = try host.call(C.id, json: json)
            syncFromPlayHost(host)
            // A step pauses there as here.
            if let paused = host.state?.paused, paused != isPaused { isPaused = paused }
            changed()
            // The state as this side reports it (with the child's frame and input), and what the step said.
            if C.Result.self == PlayStateResult.self, let stepped = try? JSONDecoder().decode(PlayStateResult.self, from: result) {
                var state = playStateResult
                state.stepped = stepped.stepped
                state.reason = stepped.reason
                if let merged = state as? C.Result { return merged }
            }
            return try JSONDecoder().decode(C.Result.self, from: result)
        } catch let crash as PlayCrashReport {
            handlePlayCrash(crash)
            throw CommandError.failed(crash.description)
        }
    }

    /// The game crashed or hung: play ends (the scene comes back) and the app is told.
    func handlePlayCrash(_ crash: PlayCrashReport) {
        guard playHost != nil else { return }
        if playHostPlaytestActive {
            // The playtest fails with the crash (what it checked before stays in its result).
            let before = playHostPlaytest?.result
            let result = PlaytestResult(name: before?.name, checks: before?.checks ?? [], errors: (before?.errors ?? []) + [crash.text],
                                        frames: crash.frame, time: playTime, recording: false, recordedSteps: before?.recordedSteps ?? 0)
            playHostPlaytest = PlayHostPlaytest(result: result, recording: playHostPlaytest?.recording)
            playHostPlaytestActive = false
        }
        log.error(crash.description)
        for frame in crash.gameFrames.prefix(8) { log.error("  at \(frame)") }
        if crash.gameFrames.isEmpty, let file = crash.reportFile { log.error("  crash report: \(file)") }
        stop()
        lastPlayCrash = crash
        playCrashCount += 1
        onPlayCrash?(crash)
        changed()
    }
}
