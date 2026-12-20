import Engine
import Foundation

// The Water tab: a workspace for one `.water` file, tabbed with the Scene view. A lake in a sandy
// basin (a shelf, a slope into deep water, posts, a floating crate and buoys) under the
// profile's waves, seen from the shore; presets replace the whole profile; the form edits its
// keys, each change one undo step written to the file (Ctrl+Z). Right-drag orbits, the wheel
// zooms. The view draws the water as the editor's views do (waves, reflections, the sun's glint
// and crest foam over the body color); refraction, screen-space reflections and shore foam are
// the game camera's post-processing, so Play shows them.

/// The proxy the form's property grid edits: encodes as the profile itself.
struct WaterFormComponent: Component {
    static var componentName: String { "Water" }
    static var fieldHints: [String: FieldHints] {
        ["wind": FieldHints(range: 0...30, step: 0.1, tooltip: "m/s: makes the waves when `waves` is empty"),
         "windDirection": FieldHints(range: -180...360, step: 1, tooltip: "Degrees: 0 +X, 90 +Z"),
         "choppiness": FieldHints(range: 0...1, step: 0.01, tooltip: "How sharp the crests are"),
         "waveScale": FieldHints(range: 0...4, step: 0.01),
         "clarity": FieldHints(range: 0...100, step: 0.1, tooltip: "Meters you see into it (0: use absorption)"),
         "roughness": FieldHints(range: 0.005...0.5, step: 0.005),
         "refraction": FieldHints(range: 0...2, step: 0.01),
         "reflectivity": FieldHints(range: 0...1, step: 0.01),
         "flowSpeed": FieldHints(range: 0...10, step: 0.05, tooltip: "m/s: rivers"),
         "density": FieldHints(range: 1...2000, step: 1, tooltip: "kg/m³: what Buoyancy floats in"),
         "color": FieldHints(color: true, tooltip: "The color the water scatters where it is deep"),
         "shallowColor": FieldHints(color: true, tooltip: "Tint of shallow water over its bed"),
         "foam.color": FieldHints(color: true)]
    }

    var profile: WaterProfile

    init(profile: WaterProfile) { self.profile = profile }
    init(from decoder: any Decoder) throws { profile = try WaterProfile(from: decoder) }
    func encode(to encoder: any Encoder) throws { try profile.encode(to: encoder) }
}

@MainActor
public final class WaterWorkspace {
    public let session: EditorSession
    public let view: VStack
    public private(set) var asset: AssetID?
    /// What the tab shows while no water profile is open.
    private lazy var emptyState = BuilderEmptyState(
        session: session, panelID: EditorLayout.waterBuilder, thing: "water profile", fileExtension: "water", newTitle: "New Water",
        newCommand: WaterNewCommand.id, name: "water", hasDocument: { [unowned self] in asset != nil }) { [unowned self] in
        if let id = session.run(WaterNewCommand.self, .init())?.asset {
            session.run(WaterOpenCommand.self, .init(asset: AssetReference(id)))
        }
    }
    public private(set) var profile = WaterProfile()
    /// The sample scene, apart from the project's scene.
    public private(set) var world = World()
    public let viewport = ViewportController(camera: EditorCamera(pivot: Vec3(0, 0, -4), yaw: 0, pitch: 0.32, distance: 24))
    public var device: RenderDevice?
    public var quality = RenderQuality.high
    /// Where `water.preview` looks from, and at.
    public static let eye = Vec3(0, 5, 18)
    public static let target = Vec3(0, 0, -6)

    package let viewportWidget = ViewportWidget(name: "waterViewport", label: "Water viewport")
    private let title = Label("Water", role: .heading, name: "waterTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "waterSidebar")
    private let formWorld = World()
    private var formEntity: Entity?
    private var grid: PropertyGrid?
    private var shownRevision = -1
    private var pendingEdit: (WaterProfile, String)?
    private let undoStack: UndoStack
    private var physics: PhysicsWorld?

    private var renderer: SceneRenderer?
    private var target: RenderTarget?
    private var sizer = ViewportTargetSizer()
    private var currentView: SceneView?

    public init(session: EditorSession) {
        self.session = session
        undoStack = UndoStack(world: world)
        view = VStack(spacing: 0, name: "waterWorkspace")
        layOutChrome()
        showEmpty()
    }

    /// The sample lake under `profile` (a key as `WaterBody.profile` takes) at `hour` (also
    /// `water.preview`'s world). With `assets`, `.water` files resolve.
    public static func sampleWorld(profile: String, hour: Float, assets: AssetDatabase?) -> World {
        let world = World()
        if let assets { world.useWaterAssets { [weak assets] in assets } }
        var sand = MeshRenderer(mesh: .cube, castsShadows: false)
        sand.tint = Vec3(0.3, 0.25, 0.17)
        // A shore shelf, a slope down, the deep bed.
        world.spawn(Transform(position: Vec3(0, -0.5, 14), scale: Vec3(400, 1.4, 12)), Name("Shore"), sand)
        world.spawn(Transform(position: Vec3(0, -1.6, 4), rotation: Quat(angle: -0.28, axis: Vec3(1, 0, 0)), scale: Vec3(400, 1, 14)), Name("Slope"), sand)
        world.spawn(Transform(position: Vec3(0, -6, -150), scale: Vec3(400, 1, 300)), Name("Bed"), sand)
        var wood = MeshRenderer(mesh: .cube)
        wood.tint = Vec3(0.42, 0.3, 0.2)
        for (i, x) in [Float(-5), -2, 3.5].enumerated() {
            world.spawn(Transform(position: Vec3(x, -0.5, Float(i) * -2 - 1), scale: Vec3(0.3, 4, 0.3)), Name("Post \(i)"), wood)
        }
        world.spawn(Transform(position: Vec3(1, 0.1, -3), rotation: Quat(angle: 0.5, axis: Vec3(0, 1, 0))), Name("Crate"), wood,
                    Collider(.box(halfExtents: Vec3(0.5, 0.5, 0.5)), density: 450), RigidBody(.dynamic), Buoyancy())
        var red = MeshRenderer(mesh: .sphere)
        red.tint = Vec3(0.8, 0.15, 0.08)
        for (i, p) in [Vec3(-3, 0.1, -6), Vec3(4, 0.1, -9)].enumerated() {
            world.spawn(Transform(position: p, scale: Vec3(repeating: 0.7)), Name("Buoy \(i)"), red,
                        Collider(.sphere(radius: 0.5), density: 300), RigidBody(.dynamic), Buoyancy())
        }
        world.spawn(Transform(position: .zero), Name("Water"), WaterBody(profile: profile, shape: .box, size: Vec2(400, 400)))
        world.spawn(Name("Environment"), SceneEnvironment(sky: .atmosphere, skyProfile: "preset:earth"),
                    TimeOfDay(time: min(max(hour, 0), 23.999), speed: 0, latitude: 40, dayOfYear: 172))
        world.spawn(Name("Sun"), DirectionalLight(intensity: 3, shadowDistance: 120, shadowMaxDistance: 80))
        world.propagateTransforms()
        return world
    }

    // MARK: Opening

    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isWaterFile(id), let profile = session.assets?.waterProfile(of: id) else { return false }
        if asset != id {
            asset = id
            shownRevision = -1
            self.profile = profile
            world = Self.sampleWorld(profile: AssetReference(id).description, hour: 15, assets: session.assets)
            let physics = PhysicsWorld()
            world.addPhysics(physics)
            self.physics = physics
            buildForm()
        }
        title.text = session.assets?.record(id)?.fileName ?? "Water"
        emptyState.sync()
        return true
    }

    public func close() {
        asset = nil
        grid = nil
        physics = nil
        showEmpty()
    }

    // MARK: Chrome

    private func layOutChrome() {
        let bar = BuilderToolbar(panelID: EditorLayout.waterBuilder, title: title, name: "waterToolbar")
        let closeButton = Button("Close", name: "waterClose") { [unowned self] in self.close() }
        closeButton.tooltip = "Stop editing this profile"
        bar.closeButton = closeButton

        viewportWidget.style.grow = 1
        viewportWidget.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "waterSidebarScroll")
        scroll.style.width = 360
        let body = HStack(spacing: 0, alignment: .stretch, name: "waterBody", [viewportWidget, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
        emptyState.install(in: body, toolbar: bar)
    }

    private func showEmpty() {
        title.text = "Water"
        sidebar.removeAllChildren()
        sidebar.addChild(BuilderEmptyState.sidebarNote("water profile"))
        emptyState.sync()
    }

    private func buildForm() {
        sidebar.removeAllChildren()
        let presets = HStack(spacing: 4, name: "waterPresets")
        presets.wraps = true
        for preset in WaterPreset.allCases {
            let button = Button(preset.rawValue.capitalized, name: "waterPreset.\(preset.rawValue)") { [unowned self] in
                pendingEdit = (preset.profile, "Water Preset \(preset.rawValue.capitalized)")
            }
            button.command = WaterEditCommand.id.rawValue
            button.tooltip = preset.summary
            presets.addChild(button)
        }
        let place = BuilderSceneAction.place.button(name: "waterPlace") { [unowned self] in
            if let asset { session.run(WaterPlaceCommand.self, .init(asset: AssetReference(asset))) }
        }
        place.command = WaterPlaceCommand.id.rawValue
        place.tooltip = "Put a 40 x 40 m surface with this profile at the scene's origin (water.lake fills a terrain's basin, water.river follows a path)"
        sidebar.addChildren([Label("Presets", role: .secondary), presets, HStack(spacing: 6, [place, Spacer()])])

        if let formEntity { formWorld.despawn(formEntity) }
        let entity = formWorld.spawn(WaterFormComponent(profile: profile))
        formEntity = entity
        let grid = PropertyGrid(world: formWorld, name: "waterGrid")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 150
        grid.entity = entity
        grid.command = WaterEditCommand.id.rawValue
        grid.onFieldEdit = { [unowned self] edit in
            do { try formWorld.setField(edit.path, of: WaterFormComponent.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Water \(edit.path): \(error)")
                return
            }
            if edit.phase == .ended, let edited = formWorld.get(WaterFormComponent.self, for: entity)?.profile {
                pendingEdit = (edited, "Edit Water")
            }
        }
        self.grid = grid
        sidebar.addChild(grid)
        let note = Label("Refraction, screen-space reflections and the foam along the shore are the game camera's post-processing (Play "
                         + "shows them); this view draws the waves, reflections, the sun's glint and crest foam over the body color.",
                         role: .caption)
        note.wraps = true
        sidebar.addChild(note)
    }

    // MARK: Per frame

    public func update(input: ViewportInput?, dt: Float) {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let (edited, label) = pendingEdit {
            pendingEdit = nil
            if session.applyWater(edited, to: asset, label: label) != nil { profile = assets.waterProfile(of: asset) ?? edited }
        }
        grid?.refresh()
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            world.water.invalidate()
            if let fresh = assets.waterProfile(of: asset), fresh != profile || formEntity == nil {
                profile = fresh
                buildForm()
            }
        }
        viewport.rect = viewportWidget.isEffectivelyVisible ? viewportWidget.frame : .zero
        if var input, viewportWidget.isEffectivelyVisible {
            for set in [\ViewportInput.pressed, \ViewportInput.released, \ViewportInput.down] where input[keyPath: set].contains(.right) {
                input[keyPath: set].remove(.right)
                input[keyPath: set].insert(.middle)
            }
            input.move = .zero
            viewport.update(input) { [unowned self] view in toolContext(view: view) }
        }
        world.update(dt: Double(min(dt, 1.0 / 20)))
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
                session.log.error("Water: resizing the view failed: \(error)")
            }
        }
        let aspect = target?.aspectRatio ?? (rect.height > 0 ? rect.width / rect.height : 1)
        let orbit = viewport.view(aspect: aspect, clearColor: Vec4(0, 0, 0, 1))
        currentView = SceneView(view: orbit.view, projection: Mat4.perspective(fovY: .pi / 3, aspect: aspect, near: 0.1, far: 20000),
                                clearColor: Vec4(0, 0, 0, 1))
        viewportWidget.texture = target?.texture
        viewportWidget.placeholder = target == nil ? "The Water tab needs the GPU to draw" : nil
        viewportWidget.caption = "Right-drag orbits · wheel zooms"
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
            target = try RenderTarget(device: device, width: 640, height: 360, label: "water view")
            sizer = ViewportTargetSizer()
        } catch {
            session.log.error("Water: the view can't render: \(error)")
            self.device = nil
        }
    }
}

extension WaterWorkspace: EditorViewportBuilder {}

public enum WaterOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WaterTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "water.open"
    public static let title = "Open in Water Builder"
    public static let doc = "Opens a .water file in the editor's Water tab (a lake in a sandy basin with posts and floating things under the profile, presets and the profile's keys as a form) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"waterBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveWater(arguments, title)
        session.openWater = id
        session.onOpenWater?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}
