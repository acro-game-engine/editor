import EditorCore
import Engine
import Foundation

// The Cloth tab: a workspace for one `.cloth` file, tabbed with the Scene view. The file's preview
// (a flag or banner on its pole, a cape or skirt on a mannequin) simulates live in its own world,
// in a wind the toolbar sets; presets replace the whole file, the form edits its keys, each change
// one undo step written to the file (Ctrl+Z). Right-drag orbits, the wheel zooms.

/// The proxy the form's property grid edits: encodes as the profile itself.
struct ClothFormComponent: Component {
    static var componentName: String { "ClothProfile" }
    static var fieldHints: [String: FieldHints] { ClothProfile.fieldHints }

    var profile: ClothProfile

    init(profile: ClothProfile) { self.profile = profile }
    init(from decoder: any Decoder) throws { profile = try ClothProfile(from: decoder) }
    func encode(to encoder: any Encoder) throws { try profile.encode(to: encoder) }
}

@MainActor
public final class ClothWorkspace {
    public let session: EditorSession
    public let view: VStack
    public private(set) var asset: AssetID?
    public private(set) var profile = ClothProfile()
    /// The preview, apart from the project's scene.
    public private(set) var world = World()
    /// Steps the preview's cloth (nil before a file is open).
    public private(set) var system: ClothSystem?
    public let viewport = ViewportController(camera: EditorCamera(pivot: Vec3(0, 1.2, 0), yaw: 0.6, pitch: 0.15, distance: 5))
    public var device: RenderDevice?
    public var quality = RenderQuality.high
    /// The preview's wind strength (0 calm .. 2 a gale).
    public private(set) var wind: Float = 0.8
    public private(set) var isPaused = false

    package let viewportWidget = ViewportWidget(name: "clothViewport", label: "Cloth viewport")
    private let title = Label("Cloth", role: .heading, name: "clothTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "clothSidebar")
    private let pauseToggle = Checkbox("Pause", kind: .toggleSwitch, name: "clothPause")
    private let stats = Label("", role: .caption, name: "clothStats")
    private let formWorld = World()
    private var formEntity: Entity?
    private var grid: PropertyGrid?
    private var shownRevision = -1
    private var pendingEdit: (ClothProfile, String)?
    private let undoStack: UndoStack

    private var renderer: SceneRenderer?
    private var target: RenderTarget?
    private var sizer = ViewportTargetSizer()
    private var currentView: SceneView?

    public init(session: EditorSession) {
        self.session = session
        undoStack = UndoStack(world: world)
        view = VStack(spacing: 0, name: "clothWorkspace")
        layOutChrome()
        showEmpty()
    }

    /// The preview of the cloth `id` (its imported prefab) on a ground with a light and a scene wind
    /// of `wind` (also `cloth.preview`'s world), with a cloth system stepping it at the fixed step.
    public static func sampleWorld(cloth id: AssetID, wind: Float, assets: AssetDatabase) -> (World, ClothSystem)? {
        guard let prefab = assets.prefab(AssetReference(id)) else { return nil }
        let world = World()
        world.spawn(Transform(rotation: Quat(eulerDegrees: Vec3(-50, 35, 0))), Name("Light"),
                    DirectionalLight(intensity: 2.2, castsShadows: true, shadowExtent: 6))
        var environment = SceneEnvironment(ambientIntensity: 0.6, fogDensity: 0)
        environment.wind = Wind(direction: Vec3(1, 0, 0.35), strength: max(wind, 0), gustiness: 0.5)
        world.spawn(Name("Environment"), environment)
        world.spawn(Transform(scale: Vec3(12, 1, 12)), Name("Ground"), MeshRenderer(mesh: .plane))
        guard world.instantiate(prefab).first != nil else { return nil }
        world.propagateTransforms()
        let system = world.addClothSimulation(assets: { [weak assets] in assets })
        return (world, system)
    }

    /// The world-space box around everything `world` draws but the ground.
    static func bounds(of world: World, assets: AssetDatabase?) -> (center: Vec3, halfExtent: Vec3) {
        var lo = Vec3(repeating: .infinity), hi = Vec3(repeating: -.infinity)
        world.query(MeshRenderer.self) { entity, renderer in
            guard world.get(Name.self, for: entity)?.value != "Ground" else { return }
            let key = world.get(Cloth.self, for: entity).map(\.simulatedMesh).flatMap { $0.isEmpty ? nil : $0 }
            guard let geometry = key.flatMap({ world.runtimeMeshes.mesh($0) })
                    ?? renderer.mesh.assetReference.flatMap({ assets?.mesh($0) }) ?? MeshGeometry.builtin(renderer.mesh) else { return }
            let b = geometry.bounds.transformed(by: world.get(GlobalTransform.self, for: entity)?.matrix ?? world.worldMatrix(of: entity))
            lo = pointwiseMin(lo, b.center - b.halfExtent)
            hi = pointwiseMax(hi, b.center + b.halfExtent)
        }
        guard lo.x <= hi.x else { return (Vec3(0, 1, 0), Vec3(repeating: 1)) }
        return ((lo + hi) / 2, (hi - lo) / 2)
    }

    /// The simulation of the first cloth in `world`.
    static func firstSimulation(in world: World, system: ClothSystem) -> ClothSimulation? {
        var found: ClothSimulation?
        world.query(Cloth.self) { entity, _ in
            if found == nil { found = system.simulation(of: entity) }
        }
        return found
    }

    /// The tiles side by side.
    static func compose(_ tiles: [Image], gap: Int = 2) -> Image {
        guard let first = tiles.first else { return Image(width: 1, height: 1, pixels: [0, 0, 0, 255]) }
        let w = first.width, h = first.height
        let width = tiles.count * w + (tiles.count - 1) * gap
        var pixels = [UInt8](repeating: 0, count: width * h * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = 20; pixels[i + 1] = 21; pixels[i + 2] = 24; pixels[i + 3] = 255
        }
        for (index, tile) in tiles.enumerated() where tile.width == w && tile.height == h {
            let x0 = index * (w + gap)
            for row in 0..<h {
                let source = row * w * 4, destination = (row * width + x0) * 4
                pixels.replaceSubrange(destination..<(destination + w * 4), with: tile.pixels[source..<(source + w * 4)])
            }
        }
        return Image(width: width, height: h, pixels: pixels)
    }

    // MARK: Opening

    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isClothFile(id), let profile = session.assets?.cloth(of: id) else { return false }
        if asset != id {
            asset = id
            shownRevision = -1
            self.profile = profile
            rebuildWorld()
            buildForm()
        }
        title.text = session.assets?.record(id)?.fileName ?? "Cloth"
        title.icon = EditorIcons.named("cloth")
        return true
    }

    public func close() {
        asset = nil
        grid = nil
        system = nil
        world = World()
        showEmpty()
    }

    /// Starts the preview over (after an edit, a reimport or Restart).
    public func rebuildWorld() {
        guard let asset, let assets = session.assets, let (world, system) = Self.sampleWorld(cloth: asset, wind: wind, assets: assets) else { return }
        self.world = world
        self.system = system
    }

    public func setWind(_ strength: Float) {
        wind = min(max(strength, 0), 3)
        world.query(SceneEnvironment.self) { entity, environment in
            var environment = environment
            environment.wind.strength = wind
            world.add(environment, to: entity)
        }
    }

    public func setPaused(_ paused: Bool) {
        isPaused = paused
        pauseToggle.isOn = paused
    }

    // MARK: Chrome

    private func layOutChrome() {
        let bar = HStack(spacing: 6, padding: EdgeInsets(top: 6, left: 10, bottom: 6, right: 10), name: "clothToolbar")
        title.style.shrink = 1
        bar.addChild(title)
        bar.addChild(Spacer())
        let windSlider = Slider(value: wind, in: 0...3, step: 0, name: "clothWind")
        windSlider.onChange = { [unowned self] value in setWind(value) }
        windSlider.accessibilityLabel = "Wind"
        windSlider.tooltip = "The preview's wind strength (the scene's wind: 0 calm, 1 windy, 2 a gale)"
        windSlider.style.width = 120
        bar.addChild(Label("Wind", role: .caption))
        bar.addChild(windSlider)
        pauseToggle.onChange = { [unowned self] on in isPaused = on }
        bar.addChild(pauseToggle)
        let restart = Button("Restart", name: "clothRestart") { [unowned self] in rebuildWorld() }
        restart.tooltip = "Drop the cloth from its rest shape again"
        bar.addChild(restart)
        let closeButton = Button("Close", name: "clothClose") { [unowned self] in self.close() }
        closeButton.tooltip = "Stop editing this cloth"
        bar.addChild(closeButton)

        viewportWidget.style.grow = 1
        viewportWidget.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "clothSidebarScroll")
        scroll.style.width = 360
        let body = HStack(spacing: 0, alignment: .stretch, name: "clothBody", [viewportWidget, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
    }

    private func showEmpty() {
        title.text = "Cloth"
        title.icon = EditorIcons.named("cloth")
        sidebar.removeAllChildren()
        let note = Label("Double-click a .cloth file in the Assets panel to edit it here, or make one with the Assets panel's New Cloth.",
                         role: .caption)
        note.wraps = true
        let new = Button("New Cloth", name: "clothNew") { [unowned self] in
            if let id = session.run(ClothNewCommand.self, .init())?.asset {
                session.run(ClothOpenCommand.self, .init(asset: AssetReference(id)))
            }
        }
        new.command = ClothNewCommand.id.rawValue
        sidebar.addChildren([note, HStack(spacing: 6, [new, Spacer()])])
        viewportWidget.placeholder = "No cloth open"
    }

    private func buildForm() {
        sidebar.removeAllChildren()
        let presets = HStack(spacing: 4, name: "clothPresets")
        presets.wraps = true
        for name in ClothProfile.presetNames {
            let button = Button(name.capitalized, name: "clothPreset.\(name)") { [unowned self] in
                if let preset = ClothProfile.preset(name) { pendingEdit = (preset, "Cloth Preset \(name.capitalized)") }
            }
            button.command = ClothEditCommand.id.rawValue
            button.tooltip = ClothProfile.presetSummary(name)
            presets.addChild(button)
        }
        sidebar.addChildren([Label("Presets", role: .secondary), presets, stats])

        if let formEntity { formWorld.despawn(formEntity) }
        let entity = formWorld.spawn(ClothFormComponent(profile: profile))
        formEntity = entity
        let grid = PropertyGrid(world: formWorld, name: "clothGrid")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 130
        grid.entity = entity
        grid.command = ClothEditCommand.id.rawValue
        grid.onFieldEdit = { [unowned self] edit in
            do { try formWorld.setField(edit.path, of: ClothFormComponent.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Cloth \(edit.path): \(error)")
                return
            }
            if edit.phase == .ended, let edited = formWorld.get(ClothFormComponent.self, for: entity)?.profile {
                pendingEdit = (edited, "Edit Cloth")
            }
        }
        self.grid = grid
        sidebar.addChild(grid)
        let warnings = profile.validationWarnings()
        for warning in warnings {
            let label = Label(warning, role: .caption, name: "clothWarning")
            label.wraps = true
            sidebar.addChild(label)
        }
        let note = Label("Put it on a scene entity or a character with cloth.apply, or in the Character Builder's Cloth section. "
                         + "Cloth simulates in play mode at the fixed step, pinned to its entity or bones, in the scene's wind.",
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
            if session.applyCloth(edited, to: asset, label: label) != nil { profile = assets.cloth(of: asset) ?? edited }
        }
        grid?.refresh()
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            if let fresh = assets.cloth(of: asset), fresh != profile || formEntity == nil {
                profile = fresh
                buildForm()
            }
            rebuildWorld()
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
        world.update(dt: isPaused ? 0 : Double(min(dt, 1.0 / 20)))
        if let system, let simulation = ClothWorkspace.firstSimulation(in: world, system: system) {
            stats.text = String(format: "%d particles · longest edge x%.2f · %.2f ms a frame", simulation.particleCount,
                                simulation.maxStretch, system.lastStepSeconds * 1000)
        }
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
                session.log.error("Cloth: resizing the view failed: \(error)")
            }
        }
        let aspect = target?.aspectRatio ?? (rect.height > 0 ? rect.width / rect.height : 1)
        currentView = viewport.view(aspect: aspect, clearColor: Vec4(0.12, 0.13, 0.15, 1))
        viewportWidget.texture = target?.texture
        viewportWidget.placeholder = target == nil ? "The Cloth tab needs the GPU to draw" : nil
        viewportWidget.caption = "Right-drag orbits · wheel zooms"
    }

    public func render(frame: Frame) {
        guard let renderer, let target, let view = currentView, sizer.width > 0 else { return }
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
            target = try RenderTarget(device: device, width: 640, height: 360, label: "cloth view")
            sizer = ViewportTargetSizer()
        } catch {
            session.log.error("Cloth: the view can't render: \(error)")
            self.device = nil
        }
    }
}

extension ClothWorkspace: EditorViewportBuilder {}

public enum ClothOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, ClothTarget {
        public var asset: AssetReference?
        public var path: String?
        public init(asset: AssetReference? = nil, path: String? = nil) {
            self.asset = asset
            self.path = path
        }
    }

    public static let id: CommandID = "cloth.open"
    public static let title = "Open in Cloth Builder"
    public static let doc = "Opens a .cloth file in the editor's Cloth tab (its preview simulating live in an adjustable wind, presets and the file's keys as a form) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"clothBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveCloth(arguments, title)
        session.openCloth = id
        session.onOpenCloth?(id)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}
