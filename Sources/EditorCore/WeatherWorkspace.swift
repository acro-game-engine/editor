import Engine
import Foundation

// The Weather tab: a workspace for one `.weather` file, tabbed with the Scene view. A sample yard
// (asphalt, a roofed shelter whose floor stays dry, a wall, spheres) under an atmosphere sky with
// the profile's weather; a row of buttons shows each of its types (forced in the sample, so the
// rain, snow, fog, sandstorm or storm is on screen at once), presets replace the whole profile and
// the form edits its keys (each change one undo step written to the file, Ctrl+Z). Right-drag
// looks around. The blowing dust, sky fog and rain shafts are a post-processing pass of the game
// camera, so the tab shows the precipitation, surfaces, clouds, fog on geometry and lightning.

/// The proxy the form's property grid edits: encodes as the profile itself.
struct WeatherFormComponent: Component {
    static var componentName: String { "Weather" }
    static var fieldHints: [String: FieldHints] {
        ["transitionTime": FieldHints(range: 0...3600, step: 1, tooltip: "Seconds one type blends into the next"),
         "types": FieldHints(hidden: true),
         "types.*.intensity": FieldHints(range: 0...1, step: 0.01),
         "types.*.cloudCoverage": FieldHints(range: 0...1, step: 0.01),
         "types.*.cloudType": FieldHints(range: 0...1, step: 0.01),
         "types.*.cloudDarkness": FieldHints(range: 0...1, step: 0.01),
         "types.*.rainShafts": FieldHints(range: 0...1, step: 0.01),
         "types.*.sunlight": FieldHints(range: 0...2, step: 0.01),
         "types.*.ambient": FieldHints(range: 0...2, step: 0.01),
         "types.*.fogDensity": FieldHints(range: 0...0.1, step: 0.001),
         "types.*.windStrength": FieldHints(range: 0...4, step: 0.05),
         "types.*.gustiness": FieldHints(range: 0...1, step: 0.01),
         "types.*.wetness": FieldHints(range: 0...1, step: 0.01),
         "types.*.puddles": FieldHints(range: 0...1, step: 0.01),
         "types.*.snowCover": FieldHints(range: 0...1, step: 0.01),
         "types.*.lightning": FieldHints(range: 0...30, step: 0.5, tooltip: "Flashes per minute"),
         "types.*.dust": FieldHints(range: 0...1, step: 0.01),
         "types.*.soundVolume": FieldHints(range: 0...2, step: 0.01),
         "types.*.weight": FieldHints(range: 0...10, step: 0.1),
         "types.*.fogColor": FieldHints(color: true, tooltip: "The fog's color, multiplied by the sky's light"),
         "types.*.dustColor": FieldHints(color: true, tooltip: "The blowing dust's color"),
         "types.*.duration": .minMax(range: 0...86_400, step: 1, tooltip: "Seconds it lasts: a random length between the two")]
    }

    var profile: WeatherProfile

    init(profile: WeatherProfile) { self.profile = profile }
    init(from decoder: any Decoder) throws { profile = try WeatherProfile(from: decoder) }
    func encode(to encoder: any Encoder) throws { try profile.encode(to: encoder) }
}

/// The proxy the form's second grid edits: the type shown in the sample, encoded as itself (the
/// profile's grid hides `types`, whose rows the grid can't edit and which would show the first
/// type, not the one on screen).
struct WeatherTypeFormComponent: Component {
    static var componentName: String { "Weather Type" }
    /// `WeatherFormComponent`'s `types.*.` hints, by the type's own keys.
    static var fieldHints: [String: FieldHints] {
        let prefix = "types.*."
        return Dictionary(uniqueKeysWithValues: WeatherFormComponent.fieldHints.compactMap { key, hints in
            key.hasPrefix(prefix) ? (String(key.dropFirst(prefix.count)), hints) : nil
        })
    }

    var type: WeatherType

    init(type: WeatherType) { self.type = type }
    init(from decoder: any Decoder) throws { type = try WeatherType(from: decoder) }
    func encode(to encoder: any Encoder) throws { try type.encode(to: encoder) }
}

extension WeatherPreset {
    /// The preset's button title: climates by name ("Pale Reaches"), single-weather presets as
    /// "Always rain", so none reads like one of a profile's types ("clear", "storm", "fog").
    public var title: String {
        if summary.hasPrefix("always") { return "Always \(rawValue)" }
        var words = ""
        for c in rawValue {
            if c.isUppercase { words += " " }
            words.append(c)
        }
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

@MainActor
public final class WeatherWorkspace {
    public let session: EditorSession
    public let view: VStack
    public private(set) var asset: AssetID?
    /// What the tab shows while no weather profile is open.
    private lazy var emptyState = BuilderEmptyState(
        session: session, panelID: EditorLayout.weatherBuilder, thing: "weather profile", fileExtension: "weather", newTitle: "New Weather",
        newCommand: WeatherNewCommand.id, name: "weather", hasDocument: { [unowned self] in asset != nil }) { [unowned self] in
        if let id = session.run(WeatherNewCommand.self, .init())?.asset {
            session.run(WeatherOpenCommand.self, .init(asset: AssetReference(id)))
        }
    }
    public private(set) var profile = WeatherProfile()
    /// The sample scene, apart from the project's scene.
    public private(set) var world = World()
    /// The type forced in the sample (nil: the schedule).
    public private(set) var shownType: String?
    public let viewport = ViewportController(camera: EditorCamera(pivot: Vec3(-1, 1.5, -1), yaw: 0.35, pitch: 0.1, distance: 12))
    public var device: RenderDevice?
    public var quality = RenderQuality.high

    package let viewportWidget = ViewportWidget(name: "weatherViewport", label: "Weather viewport")
    private let title = Label("Weather", role: .heading, name: "weatherTitle")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "weatherSidebar")
    private let formWorld = World()
    private var formEntity: Entity?
    private var typeEntity: Entity?
    private var grid: PropertyGrid?
    private var typeGrid: PropertyGrid?
    private var shownRevision = -1
    private var pendingEdit: (WeatherProfile, String)?
    private let undoStack: UndoStack

    private var renderer: SceneRenderer?
    private var target: RenderTarget?
    private var sizer = ViewportTargetSizer()
    private var currentView: SceneView?

    public init(session: EditorSession) {
        self.session = session
        undoStack = UndoStack(world: world)
        view = VStack(spacing: 0, name: "weatherWorkspace")
        layOutChrome()
        showEmpty()
    }

    /// The sample yard under the weather `profile` (a key as `WeatherVolume.profile` takes), with
    /// `type` forced when given (also `weather.preview`'s world).
    public static func sampleWorld(profile: String, type: String?, hour: Float = 14, assets: (@MainActor () -> AssetDatabase?)? = nil) -> World {
        let world = World()
        if let assets { world.useWeatherAssets(assets) }
        // Darkish albedos (the preview has no exposure), so the sun lights them to readable greys
        // rather than white.
        func grey(_ mesh: MeshHandle, _ albedo: Float, shadows: Bool = true) -> MeshRenderer {
            var renderer = MeshRenderer(mesh: mesh, castsShadows: shadows)
            renderer.tint = Vec3(repeating: albedo)
            return renderer
        }
        func box(_ name: String, _ center: Vec3, _ size: Vec3, shadows: Bool = true) {
            world.spawn(Transform(position: center, scale: size), Name(name), grey(.cube, 0.4, shadows: shadows))
        }
        world.spawn(Transform(scale: Vec3(4000, 1, 4000)), Name("Ground"), grey(.plane, 0.15, shadows: false))
        box("Roof", Vec3(-3, 3.1, -1), Vec3(6, 0.2, 4.5))
        for (x, z) in [(-5.7, -3.0), (-0.3, -3.0), (-5.7, 1.0), (-0.3, 1.0)] { box("Post", Vec3(Float(x), 1.5, Float(z)), Vec3(0.2, 3, 0.2)) }
        box("Wall", Vec3(4, 1.25, -5), Vec3(8, 2.5, 0.4))
        box("Step", Vec3(4, 0.15, -3.5), Vec3(6, 0.3, 1.4))
        for i in 0..<3 {
            world.spawn(Transform(position: Vec3(Float(i) * 1.4 + 1.5, 0.5, 3.5)), Name("Sphere \(i)"), grey(.sphere, 0.4))
        }
        world.spawn(Name("Environment"), SceneEnvironment(sky: .atmosphere, skyProfile: "preset:earth"),
                    TimeOfDay(time: hour, speed: 0, latitude: 40, dayOfYear: 172))
        world.spawn(Name("Sun"), DirectionalLight(intensity: 3, shadowDistance: 80, shadowMaxDistance: 60))
        world.spawn(Name("Weather"), WeatherVolume(profile: profile, zone: "sample", isGlobal: true))
        let start: Double = 1_800_000_000
        world.weather.clock = { [weak world] in start + (world?.time.elapsed ?? 0) }
        if let type { world.weather.force(zone: "sample", profileKey: profile, type: type, duration: 1e9, transition: 0) }
        world.addCameraWeatherSystem()
        world.propagateTransforms()
        return world
    }

    // MARK: Opening

    @discardableResult
    public func open(_ id: AssetID) -> Bool {
        guard session.isWeatherFile(id), let profile = session.assets?.weatherProfile(of: id) else { return false }
        if asset != id {
            asset = id
            shownRevision = -1
            self.profile = profile
            shownType = profile.types.first(where: { $0.precipitation != .none })?.name ?? profile.types.first?.name
            rebuildWorld()
            buildForm()
        }
        title.text = session.assets?.record(id)?.fileName ?? "Weather"
        emptyState.sync()
        return true
    }

    public func close() {
        asset = nil
        grid = nil
        typeGrid = nil
        showEmpty()
    }

    /// Shows `type` in the sample (nil: run the schedule).
    public func show(type: String?) {
        shownType = type
        rebuildWorld()
    }

    private func rebuildWorld() {
        guard let asset else { return }
        world = Self.sampleWorld(profile: AssetReference(asset).description, type: shownType, assets: { [weak session] in session?.assets })
    }

    // MARK: Chrome

    private func layOutChrome() {
        let bar = BuilderToolbar(panelID: EditorLayout.weatherBuilder, title: title, name: "weatherToolbar")
        let closeButton = Button("Close", name: "weatherClose") { [unowned self] in self.close() }
        closeButton.tooltip = "Stop editing this profile"
        bar.closeButton = closeButton
        viewportWidget.style.grow = 1
        viewportWidget.style.shrink = 1
        let scroll = ScrollView(sidebar, name: "weatherSidebarScroll")
        scroll.style.width = 380
        let body = HStack(spacing: 0, alignment: .stretch, name: "weatherBody", [viewportWidget, Separator(.vertical), scroll])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
        emptyState.install(in: body, toolbar: bar)
    }

    private func showEmpty() {
        title.text = "Weather"
        sidebar.removeAllChildren()
        sidebar.addChild(BuilderEmptyState.sidebarNote("weather profile"))
        emptyState.sync()
    }

    private func buildForm() {
        sidebar.removeAllChildren()
        let shown = HStack(spacing: 4, name: "weatherTypes")
        shown.wraps = true
        for type in profile.types {
            let button = Button(type.name, role: type.name == shownType ? .primary : .normal, name: "weatherType.\(type.name)") { [unowned self] in
                show(type: type.name)
                buildForm()
            }
            button.tooltip = "Show \(type.name) in the sample yard"
            shown.addChild(button)
        }
        let schedule = Button("Schedule", role: shownType == nil ? .primary : .normal, name: "weatherScheduleRun") { [unowned self] in
            show(type: nil)
            buildForm()
        }
        schedule.tooltip = "Let the schedule pick the weather (types last minutes each)"
        shown.addChild(schedule)
        let presets = HStack(spacing: 4, name: "weatherPresets")
        presets.wraps = true
        for preset in WeatherPreset.allCases {
            let button = Button(preset.title, name: "weatherPreset.\(preset.rawValue)") { [unowned self] in
                pendingEdit = (preset.profile, "Weather Preset \(preset.rawValue)")
            }
            button.command = WeatherEditCommand.id.rawValue
            button.tooltip = "Replace the whole profile: \(preset.summary)"
            presets.addChild(button)
        }
        let assign = BuilderSceneAction.useInScene.button(name: "weatherAssign") { [unowned self] in
            if let asset { session.run(WeatherAssignCommand.self, .init(asset: AssetReference(asset))) }
        }
        assign.command = WeatherAssignCommand.id.rawValue
        assign.tooltip = "Give the scene's global WeatherVolume this profile (made when missing)"
        sidebar.addChildren([HStack(spacing: 6, [assign, Spacer()]), Label("Preview type", role: .secondary), shown,
                             Label("Replace with preset", role: .secondary), presets])

        if let formEntity { formWorld.despawn(formEntity) }
        if let typeEntity { formWorld.despawn(typeEntity) }
        typeEntity = nil
        typeGrid = nil
        let entity = formWorld.spawn(WeatherFormComponent(profile: profile))
        formEntity = entity
        let grid = PropertyGrid(world: formWorld, name: "weatherGrid")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 150
        grid.entity = entity
        grid.command = WeatherEditCommand.id.rawValue
        grid.onFieldEdit = { [unowned self] edit in
            do { try formWorld.setField(edit.path, of: WeatherFormComponent.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Weather \(edit.path): \(error)")
                return
            }
            if edit.phase == .ended, let edited = formWorld.get(WeatherFormComponent.self, for: entity)?.profile {
                pendingEdit = (edited, "Edit Weather")
            }
        }
        self.grid = grid
        sidebar.addChild(grid)
        addTypeForm()
        let note = Label("Blowing dust, fog on the sky and rain shafts are the game camera's post-processing; this view shows the "
                         + "precipitation, wet, puddled and snowy surfaces, clouds, fog on geometry and lightning.", role: .caption)
        note.wraps = true
        sidebar.addChild(note)
    }

    /// The grid of the type shown in the sample (the schedule: a note to pick one).
    private func addTypeForm() {
        guard let name = shownType, let index = profile.types.firstIndex(where: { $0.name == name }) else {
            let note = Label("Pick a type under Preview type to edit it.", role: .caption, name: "weatherTypeNote")
            note.wraps = true
            sidebar.addChild(note)
            return
        }
        let entity = formWorld.spawn(WeatherTypeFormComponent(type: profile.types[index]))
        typeEntity = entity
        let grid = PropertyGrid(world: formWorld, name: "weatherTypeGrid")
        grid.appliesEditsToWorld = false
        grid.labelWidth = 150
        grid.entity = entity
        grid.command = WeatherEditCommand.id.rawValue
        grid.onFieldEdit = { [unowned self] edit in
            do { try formWorld.setField(edit.path, of: WeatherTypeFormComponent.componentName, for: entity, to: edit.newValue) } catch {
                session.log.error("Weather type \(edit.path): \(error)")
                return
            }
            if edit.phase == .ended, let edited = formWorld.get(WeatherTypeFormComponent.self, for: entity)?.type,
               profile.types.indices.contains(index) {
                var changed = profile
                changed.types[index] = edited
                if edited.name != name { shownType = edited.name }
                pendingEdit = (changed, "Edit Weather Type")
            }
        }
        typeGrid = grid
        sidebar.addChild(grid)
    }

    // MARK: Per frame

    public func update(input: ViewportInput?, dt: Float) {
        guard let asset, let assets = session.assets else { return }
        guard assets.record(asset) != nil else { return close() }
        if let (edited, label) = pendingEdit {
            pendingEdit = nil
            if session.applyWeather(edited, to: asset, label: label) != nil { profile = assets.weatherProfile(of: asset) ?? edited }
        }
        grid?.refresh()
        typeGrid?.refresh()
        let revision = assets.revision(of: asset)
        if revision != shownRevision {
            shownRevision = revision
            if let fresh = assets.weatherProfile(of: asset), fresh != profile || formEntity == nil {
                profile = fresh
                if let shownType, profile.type(named: shownType) == nil { self.shownType = profile.types.first?.name }
                rebuildWorld()
                buildForm()
            }
        }
        viewport.rect = viewportWidget.isEffectivelyVisible ? viewportWidget.frame : .zero
        if let input, viewportWidget.isEffectivelyVisible {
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
                session.log.error("Weather: resizing the view failed: \(error)")
            }
        }
        let aspect = rect.height > 0 ? rect.width / rect.height : 1
        let orbit = viewport.view(aspect: target?.aspectRatio ?? aspect, clearColor: Vec4(0, 0, 0, 1))
        currentView = SceneView(view: orbit.view,
                                projection: Mat4.perspective(fovY: .pi / 3, aspect: target?.aspectRatio ?? aspect, near: 0.1, far: 20000),
                                clearColor: Vec4(0, 0, 0, 1))
        viewportWidget.texture = target?.texture
        viewportWidget.placeholder = target == nil ? "The Weather tab needs the GPU to draw" : nil
        viewportWidget.caption = "Drag to orbit · the buttons show each type"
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
            target = try RenderTarget(device: device, width: 640, height: 360, label: "weather view")
            sizer = ViewportTargetSizer()
        } catch {
            session.log.error("Weather: the view can't render: \(error)")
            self.device = nil
        }
    }
}

extension WeatherWorkspace: EditorViewportBuilder {}

public enum WeatherOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The type to show in the sample (default: its first wet one).
        public var type: String?
        public init(asset: AssetReference? = nil, path: String? = nil, type: String? = nil) {
            self.asset = asset
            self.path = path
            self.type = type
        }
    }

    public static let id: CommandID = "weather.open"
    public static let title = "Open in Weather Builder"
    public static let doc = "Opens a .weather file in the editor's Weather tab (a sample yard with a roofed shelter under the profile's weather, a button per type to show it, presets and the profile's keys as a form) and brings the tab to the front; `type` picks the type shown. view.screenshot {source: \"panel\", panel: \"weatherBuilder\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, profile) = try session.resolveWeather(arguments, title)
        if let type = arguments.type, profile.type(named: type) == nil {
            throw CommandError.failed("\(title): no type '\(type)' (\(profile.types.map(\.name).joined(separator: ", ")))")
        }
        session.openWeather = id
        session.onOpenWeather?(id, arguments.type)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum WeatherPreviewCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable, WeatherTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Or a preset instead of a file.
        public var preset: String?
        /// The types to show, one tile each (default: every type of the profile, up to 6).
        public var types: [String]?
        /// Each tile's width in pixels (16:9; default 384).
        public var size: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, preset: String? = nil, types: [String]? = nil, size: Int? = nil) {
            self.asset = asset
            self.path = path
            self.preset = preset
            self.types = types
            self.size = size
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "weather.preview"
    public static let title = "Preview Weather"
    public static let doc = "Returns one PNG of a .weather profile (or `preset`) over a sample yard with a roofed shelter, one tile per type (`types`, default all, up to 6; `size` tile width, default 384): precipitation, wet / puddled / snowy surfaces, clouds and fog. Screen-space dust, sky fog and rain shafts are the game camera's and don't show. Needs the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.host?.canRender == true }
    public static func unavailableReason(in session: EditorSession) -> String? { "previews need the editor window and GPU (the editor is running headless)" }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let key: String
        let profile: WeatherProfile
        var warnings: [String] = []
        if let preset = arguments.preset {
            profile = try session.commands.require(try WeatherEditCommand.preset(named: preset), title)
            key = "preset:" + (WeatherPreset.named(preset)?.rawValue ?? preset)
        } else {
            let (id, found) = try session.resolveWeather(arguments, title)
            key = AssetReference(id).description
            profile = found
            warnings = found.validationWarnings()
        }
        guard let host = session.host else { throw CommandError.failed(unavailableReason(in: session) ?? "No window") }
        let types = (arguments.types ?? profile.types.map(\.name)).prefix(6)
        for type in types where profile.type(named: type) == nil {
            throw CommandError.failed("\(title): no type '\(type)' (\(profile.types.map(\.name).joined(separator: ", ")))")
        }
        let width = min(max(arguments.size ?? 384, 128), 1024), height = width * 9 / 16
        var tiles: [CommandFuture<[Image]>] = []
        for type in types {
            let world = WeatherWorkspace.sampleWorld(profile: key, type: type, assets: { [weak session] in session?.assets })
            let target = Vec3(-1, 1.2, -1)
            let eye = target + Vec3(sinf(0.35) * cosf(0.18), sinf(0.18), cosf(0.35) * cosf(0.18)) * 12
            let view = SceneView(view: Mat4.lookAt(eye: eye, target: target),
                                 projection: Mat4.perspective(fovY: .pi / 3, aspect: Float(width) / Float(height), near: 0.1, far: 20000),
                                 clearColor: Vec4(0, 0, 0, 1))
            guard let future = host.capture(world: world, views: [WorldCaptureView(view: view, width: width, height: height, title: type)]) else {
                throw CommandError.failed("This editor can't render previews")
            }
            tiles.append(future)
        }
        let summary = "\(key): " + types.joined(separator: ", ")
        let result = CommandFuture<Result>()
        var images = [Image?](repeating: nil, count: tiles.count)
        var left = tiles.count
        for (index, tile) in tiles.enumerated() {
            tile.onFinish { outcome in
                switch outcome {
                case .success(let rendered): images[index] = rendered.first
                case .failure(let error): result.fail(error)
                }
                left -= 1
                guard left == 0 else { return }
                let flat = images.compactMap { $0 }
                guard flat.count == tiles.count else { return result.fail(CommandError.failed("\(title): a view didn't render")) }
                result.resolve(Result(image: CommandImage(png: SkyPreviewCommand.compose(flat)), summary: summary, warnings: warnings))
            }
        }
        return result
    }
}
