import Engine
import Foundation

// The Sky tab: a workspace for one `.sky` file, tabbed with the Scene view. A sample plain
// (spheres, pillars from 40 m to 2 km, mountains 3-9 km away) under the profile's atmosphere and
// clouds, seen from eye height; a time-of-day scrubber (and Play, a day per minute) moves the sun
// and moon; presets replace the whole profile; the form edits its keys, each change one undo
// step written to the file (Ctrl+Z). Right-drag looks around, the wheel does nothing (the eye
// stays on the ground). Aerial perspective is a post-processing pass of the game's camera, so
// the tab shows the sky, clouds, sun, moon, stars and lighting, not the haze over the mountains.

/// The proxy the form's property grid edits: encodes as the profile itself.
struct SkyFormComponent: Component {
    static var componentName: String { "Sky" }
    static var fieldHints: [String: FieldHints] {
        ["nightExposure": FieldHints(range: -10...10, step: 0.1, tooltip: "EV added at full night"),
         "atmosphere.mieColor": FieldHints(color: true, tooltip: "Tints the haze (white: white haze; reddish: dust)"),
         "atmosphere.groundAlbedo": FieldHints(color: true, tooltip: "Ground reflectance seen from above (light bounced into the sky)"),
         "atmosphere.sunColor": FieldHints(color: true, tooltip: "The sun's color outside the atmosphere"),
         "atmosphere.moonColor": FieldHints(color: true, tooltip: "The moonlight's color"),
         "atmosphere.nightSkyColor": FieldHints(color: true, tooltip: "Light of the night sky itself (airglow and starlight)"),
         "clouds.color": FieldHints(color: true, tooltip: "Albedo tint of the clouds")]
    }

    var profile: SkyProfile

    init(profile: SkyProfile) { self.profile = profile }
    init(from decoder: any Decoder) throws { profile = try SkyProfile(from: decoder) }
    func encode(to encoder: any Encoder) throws { try profile.encode(to: encoder) }
}

@MainActor
public final class SkyWorkspace {
    public let session: EditorSession
    public let view: VStack
    public private(set) var asset: AssetID?
    /// What the tab shows while no sky profile is open.
    private lazy var emptyState = BuilderEmptyState(
        session: session, panelID: EditorLayout.skyBuilder, thing: "sky profile", fileExtension: "sky", newTitle: "New Sky",
        newCommand: SkyNewCommand.id, name: "sky", hasDocument: { [unowned self] in asset != nil }) { [unowned self] in
        if let id = session.run(SkyNewCommand.self, .init())?.asset {
            session.run(SkyOpenCommand.self, .init(asset: AssetReference(id)))
        }
    }
    public private(set) var profile = SkyProfile()
    /// The sample scene, apart from the project's scene.
    public private(set) var world = World()
    public let viewport = ViewportController(camera: EditorCamera(pivot: Vec3(0, 2.5, 22), yaw: 0, pitch: -0.08, distance: 10))
    /// The hour shown (the scrubber) and whether the clock runs (a day per minute).
    public private(set) var hour: Float = 10
    public private(set) var playing = false
    public var device: RenderDevice?
    public var quality = RenderQuality.high

    package let viewportWidget = ViewportWidget(name: "skyViewport", label: "Sky viewport")
    private let title = Label("Sky", role: .heading, name: "skyTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "skySidebar")
    private let hourSlider = Slider(value: 10, in: 0...24, step: 0.05, name: "skyHour")
    private let hourLabel = Label("10:00", role: .secondary, name: "skyHourLabel")
    private let playToggle = Checkbox("Play", kind: .toggleSwitch, name: "skyPlay")
    private let formWorld = World()
    private var formEntity: Entity?
    private var grid: PropertyGrid?
    private var shownRevision = -1
    private var pendingEdit: (SkyProfile, String)?
    private let undoStack: UndoStack

    private var renderer: SceneRenderer?
    private var target: RenderTarget?
    private var sizer = ViewportTargetSizer()
    private var currentView: SceneView?

    public init(session: EditorSession) {
        self.session = session
        undoStack = UndoStack(world: world)
        view = VStack(spacing: 0, name: "skyWorkspace")
        layOutChrome()
        showEmpty()
    }

    /// The sample plain under `profile` (a key as `SceneEnvironment.skyProfile` takes) at `hour`
    /// (also `sky.preview`'s world).
    public static func sampleWorld(profile: String, hour: Float) -> World {
        let world = World()
        // Dark albedos (the preview has no exposure), so a daylight sun lights them to readable
        // greys rather than white.
        func grey(_ mesh: MeshHandle, _ albedo: Float, shadows: Bool = true) -> MeshRenderer {
            var renderer = MeshRenderer(mesh: mesh, castsShadows: shadows)
            renderer.tint = Vec3(repeating: albedo)
            return renderer
        }
        world.spawn(Transform(position: .zero, scale: Vec3(60000, 1, 60000)), Name("Ground"), grey(.plane, 0.1, shadows: false))
        for (i, x) in [Float(-2.4), 0, 2.4].enumerated() {
            world.spawn(Transform(position: Vec3(x, 1, 8), scale: Vec3(repeating: 2)), Name("Sphere \(i)"), grey(.sphere, 0.3))
        }
        for (i, distance) in [40, 150, 400, 900, 2000].enumerated() {
            let height = 6 + Float(distance) * 0.03
            world.spawn(Transform(position: Vec3(Float(i % 2 == 0 ? -1 : 1) * (8 + Float(distance) * 0.12), height / 2, -Float(distance)),
                                  scale: Vec3(3 + Float(distance) * 0.01, height, 3 + Float(distance) * 0.01)),
                        Name("Pillar \(distance) m"), grey(.cube, 0.3))
        }
        for (i, m) in [(-2600, 3500, 1300), (900, 5200, 1700), (4200, 7400, 2200), (-6000, 8800, 2000), (6500, 4200, 900)].enumerated() {
            world.spawn(Transform(position: Vec3(Float(m.0), 0, -Float(m.1)), scale: Vec3(Float(m.2) * 2.4, Float(m.2), Float(m.2) * 2.2)),
                        Name("Mountain \(i)"), grey(.cone, 0.15, shadows: false))
        }
        world.spawn(Name("Environment"), SceneEnvironment(sky: .atmosphere, skyProfile: profile),
                    TimeOfDay(time: min(max(hour, 0), 23.999), speed: 0, latitude: 40, dayOfYear: 172))
        world.spawn(Name("Sun"), DirectionalLight(intensity: 3, shadowDistance: 300, shadowMaxDistance: 200))
        world.propagateTransforms()
        return world
    }

    // MARK: Opening

    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isSkyFile(id), let profile = session.assets?.skyProfile(of: id) else { return false }
        if asset != id {
            asset = id
            shownRevision = -1
            self.profile = profile
            world = Self.sampleWorld(profile: AssetReference(id).description, hour: hour)
            buildForm()
        }
        title.text = session.assets?.record(id)?.fileName ?? "Sky"
        emptyState.sync()
        return true
    }

    public func close() {
        asset = nil
        grid = nil
        showEmpty()
    }

    /// Sets the hour shown (0...24).
    public func setHour(_ value: Float) {
        hour = min(max(value, 0), 23.999)
        hourSlider.setValue(hour)
        hourLabel.text = String(format: "%02d:%02d", Int(hour), Int(hour.truncatingRemainder(dividingBy: 1) * 60))
        if let (entity, clock) = world.timeOfDay() {
            var c = clock
            c.time = hour
            world.add(c, to: entity)
        }
    }

    // MARK: Chrome

    private func layOutChrome() {
        let bar = BuilderToolbar(panelID: EditorLayout.skyBuilder, title: title, name: "skyToolbar")
        hourSlider.style.width = 220
        hourSlider.tooltip = "Time of day: scrub the sun and moon across the sky"
        hourSlider.onChange = { [unowned self] value in setHour(value) }
        playToggle.tooltip = "Run the clock (a day per minute)"
        playToggle.onChange = { [unowned self] on in playing = on }
        let closeButton = Button("Close", name: "skyClose") { [unowned self] in self.close() }
        closeButton.tooltip = "Stop editing this profile"
        // The label stays with its slider when the controls wrap.
        bar.controls.addChildren([HStack(spacing: 6, name: "skyTime", [Label("Time", role: .secondary), hourSlider, hourLabel]),
                                  playToggle])
        bar.closeButton = closeButton

        viewportWidget.style.grow = 1
        viewportWidget.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "skySidebarScroll")
        scroll.style.width = 360
        let body = HStack(spacing: 0, alignment: .stretch, name: "skyBody", [viewportWidget, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
        emptyState.install(in: body, toolbar: bar)
    }

    private func showEmpty() {
        title.text = "Sky"
        sidebar.removeAllChildren()
        sidebar.addChild(BuilderEmptyState.sidebarNote("sky profile"))
        emptyState.sync()
    }

    private func buildForm() {
        sidebar.removeAllChildren()
        let presets = HStack(spacing: 4, name: "skyPresets")
        presets.wraps = true
        for preset in SkyPreset.allCases {
            let button = Button(preset.rawValue.capitalized, name: "skyPreset.\(preset.rawValue)") { [unowned self] in
                pendingEdit = (preset.profile, "Sky Preset \(preset.rawValue.capitalized)")
            }
            button.command = SkyEditCommand.id.rawValue
            button.tooltip = preset.summary
            presets.addChild(button)
        }
        let assign = BuilderSceneAction.useInScene.button(name: "skyAssign") { [unowned self] in
            if let asset { session.run(SkyAssignCommand.self, .init(asset: AssetReference(asset))) }
        }
        assign.command = SkyAssignCommand.id.rawValue
        assign.tooltip = "Draw the scene's sky with this profile (SceneEnvironment.sky = atmosphere)"
        sidebar.addChildren([Label("Presets", role: .secondary), presets, HStack(spacing: 6, [assign, Spacer()])])

        if let formEntity { formWorld.despawn(formEntity) }
        let entity = formWorld.spawn(SkyFormComponent(profile: profile))
        formEntity = entity
        let grid = PropertyGrid(world: formWorld, name: "skyGrid")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 150
        grid.entity = entity
        grid.command = SkyEditCommand.id.rawValue
        grid.onFieldEdit = { [unowned self] edit in
            do { try formWorld.setField(edit.path, of: SkyFormComponent.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Sky \(edit.path): \(error)")
                return
            }
            if edit.phase == .ended, let edited = formWorld.get(SkyFormComponent.self, for: entity)?.profile {
                pendingEdit = (edited, "Edit Sky")
            }
        }
        self.grid = grid
        sidebar.addChild(grid)
        let note = Label("Aerial perspective (the haze over the far mountains) is applied by the game camera's post-processing; this view "
                         + "shows the sky, clouds, sun, moon, stars and the light they give.", role: .caption)
        note.wraps = true
        sidebar.addChild(note)
    }

    // MARK: Per frame

    public func update(input: ViewportInput?, dt: Float) {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let (edited, label) = pendingEdit {
            pendingEdit = nil
            if session.applySky(edited, to: asset, label: label) != nil { profile = assets.skyProfile(of: asset) ?? edited }
        }
        grid?.refresh()
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            if let fresh = assets.skyProfile(of: asset), fresh != profile || formEntity == nil {
                profile = fresh
                buildForm()
            }
        }
        if playing { setHour((hour + dt * 24 / 60).truncatingRemainder(dividingBy: 24)) }
        viewport.rect = viewportWidget.isEffectivelyVisible ? viewportWidget.frame : .zero
        if var input, viewportWidget.isEffectivelyVisible {
            for set in [\ViewportInput.pressed, \ViewportInput.released, \ViewportInput.down] where input[keyPath: set].contains(.right) {
                input[keyPath: set].remove(.right)
                input[keyPath: set].insert(.middle)
            }
            input.move = .zero
            input.scroll = .zero
            viewport.update(input) { [unowned self] view in toolContext(view: view) }
        }
        world.update(dt: Double(dt))
    }

    public func prepareFrame(pixelScale: Float) {
        guard asset != nil, viewportWidget.isEffectivelyVisible else {
            currentView = nil
            return
        }
        setUpRenderingIfNeeded()
        let rect = viewportWidget.frame
        if let target, let size = sizer.update(rect: rect, scale: pixelScale) {
            do { try target.resize(width: size.width, height: size.height) } catch {
                session.log.error("Sky: resizing the view failed: \(error)")
            }
        }
        let aspect = rect.height > 0 ? rect.width / rect.height : 1
        // Stand at the pivot and look the way the orbit points.
        let orbit = viewport.view(aspect: target?.aspectRatio ?? aspect, clearColor: Vec4(0, 0, 0, 1))
        let forward = -Vec3(orbit.view.c0.z, orbit.view.c1.z, orbit.view.c2.z)
        let eye = Vec3(0, 2.5, 22)
        currentView = SceneView(view: Mat4.lookAt(eye: eye, target: eye + forward),
                                projection: Mat4.perspective(fovY: .pi / 3, aspect: target?.aspectRatio ?? aspect, near: 0.2, far: 40000),
                                clearColor: Vec4(0, 0, 0, 1))
        viewportWidget.texture = target?.texture
        viewportWidget.placeholder = target == nil ? "The Sky tab needs the GPU to draw" : nil
        viewportWidget.caption = "Right-drag looks around · scrub the time above"
    }

    public func render(frame: Frame) {
        guard let renderer, let target, let view = currentView, sizer.width > 0 else { return }
        renderer.atmosphereViewSize = (target.width, target.height)
        renderer.beginViews(world: world, frame: frame, shadowFocus: view)
        renderer.renderView(view, into: target, frame: frame)
    }

    public func hasPointer(_ input: ViewportInput) -> Bool {
        viewportWidget.isEffectivelyVisible && viewport.hasPointer(input)
    }

    func toolContext(view: SceneView) -> ViewportToolContext {
        ViewportToolContext(world: world, selection: EditorSelection(), undo: undoStack, view: view, viewportRect: viewport.rect,
                            pixelScale: 1, toolMode: session.tool, isPlaying: false,
                            meshBounds: { _ in nil }, commands: nil, snapping: false,
                            snapSteps: session.editorSettings.gizmoSnapping(enabled: false))
    }

    private func setUpRenderingIfNeeded() {
        guard renderer == nil, let device else { return }
        do {
            let renderer = try SceneRenderer(device: device, quality: quality)
            renderer.assets = session.assets
            self.renderer = renderer
            target = try RenderTarget(device: device, width: 640, height: 360, label: "sky view")
            sizer = ViewportTargetSizer()
        } catch {
            session.log.error("Sky: the view can't render: \(error)")
            self.device = nil
        }
    }
}

extension SkyWorkspace: EditorViewportBuilder {}

public enum SkyOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, SkyTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The hour to show (default: unchanged).
        public var time: Float?
        public init(asset: AssetReference? = nil, path: String? = nil, time: Float? = nil) {
            self.asset = asset
            self.path = path
            self.time = time
        }
    }

    public static let id: CommandID = "sky.open"
    public static let title = "Open in Sky Builder"
    public static let doc = "Opens a .sky file in the editor's Sky tab (a sample plain under the profile, a time-of-day scrubber and Play, presets and the profile's keys) and brings the tab to the front; `time` sets the hour shown. view.screenshot {source: \"panel\", panel: \"skyBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveSky(arguments, title)
        session.openSky = id
        session.onOpenSky?(id, arguments.time)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}
