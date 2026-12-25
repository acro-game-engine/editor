import Engine
import Foundation

/// One open scene: the `World` being edited (with `assignsEntityIDs` on), its `UndoStack`, the
/// file it came from and whether it has unsaved changes.
///
/// The world and the undo stack are created once and reused for every document (New / Open
/// clear the world and load into it), so panels holding them (`PropertyGrid(world:)`) and the
/// world's systems stay valid. Files are plain scene files (`World.save` / `load`, JSON).
@MainActor
public final class EditorDocument {
    public let world: World
    public let undo: UndoStack
    /// Where the document was opened from or last saved to; nil for a new, never-saved scene.
    public private(set) var url: URL?
    /// Called after New and Open replaced the world's contents (panels resync, the selection is pruned).
    public var onReload: (() -> Void)?
    /// The streamed world's region open in place of a scene file (`world.open`,
    /// EditorWorldCommands.swift): saving writes its cells' scenes. Nil for a scene file.
    public private(set) var region: WorldRegionDocument?

    public init(world: World = World()) {
        self.world = world
        world.assignsEntityIDs = true
        undo = UndoStack(world: world)
    }

    /// The file name ("Vale.world region 0_1" for a region), or "Untitled".
    public var displayName: String { region?.displayName ?? url?.lastPathComponent ?? "Untitled" }

    /// Whether there are changes since the last save (or since New / Open).
    public var isDirty: Bool { undo.isDirty }

    /// "Untitled", "scene.json *" (unsaved changes).
    public var title: String { displayName + (isDirty ? " *" : "") }

    // MARK: New / Open / Save

    /// Replaces the contents with the starter scene of `mode` (or nothing, when `empty`). The new document is clean (nothing to
    /// save until it is edited) and has no file yet.
    public func newDocument(empty: Bool = false, mode: SceneMode = .threeD) {
        clearWorld()
        world.sceneMode = mode
        if !empty {
            switch mode {
            case .threeD: StarterScene.build(in: world)
            case .twoD: StarterScene.build2D(in: world)
            case .isometric2D: StarterScene.build2D(in: world, sortsSpritesByY: true)
            case .isometric: StarterScene.buildIsometric(in: world)
            }
        }
        url = nil
        region = nil
        finishReload()
    }

    /// The play host's copy of the editor's scene (EditorPlayHostChild.swift): `data` is the
    /// world as the editor saved it at Play (with its entity ids), `url` the file it belongs to.
    package func loadForPlayHost(_ data: Data, url: URL?) throws {
        clearWorld()
        _ = try world.load(data)
        world.sceneMode = SceneMode(sceneFile: data)
        self.url = url
        region = nil
        finishReload()
    }

    /// Replaces the contents with the scene file at `url`. Throws, leaving the current
    /// document untouched, if the file can't be read or isn't a valid scene.
    public func open(_ url: URL) throws {
        let data = try Data(contentsOf: url)
        // Validate in a scratch world first: loading is atomic, but clearing isn't undoable.
        let scratch = World()
        _ = try scratch.load(data)
        clearWorld()
        _ = try world.load(data)
        world.sceneMode = SceneMode(sceneFile: data)
        self.url = url
        region = nil
        finishReload()
    }

    /// Replaces the contents with a streamed world's region: `build` loads its cells' scenes
    /// into the (cleared) world. Throws, after clearing, if `build` does.
    public func openRegion(_ region: WorldRegionDocument, build: (World) throws -> Void) throws {
        clearWorld()
        self.region = region
        url = nil
        defer { finishReload() }
        try build(world)
    }

    /// The open region was saved (its cells' scenes written).
    public func markRegionSaved() { undo.markSaved() }

    /// Replaces the contents with recovered scene data (EditorRecovery.swift): the document
    /// then has `url` as its file (nil: never saved) and unsaved changes. Throws, leaving the
    /// document untouched, if the data isn't a valid scene.
    public func recover(_ data: Data, url: URL?) throws {
        let scratch = World()
        _ = try scratch.load(data)
        clearWorld()
        _ = try world.load(data)
        world.sceneMode = SceneMode(sceneFile: data)
        self.url = url
        region = nil
        finishReload()
        undo.markUnsaved()
    }

    /// Saves to the document's file. Throws `EditorError.noFile` for a never-saved document.
    public func save() throws {
        guard let url else { throw EditorError.noFile }
        try save(to: url)
    }

    /// Saves to `url` (creating its directory if needed); it becomes the document's file.
    public func save(to url: URL) throws {
        let data = try world.save()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        self.url = url
        region = nil
        undo.markSaved()
    }

    private func clearWorld() {
        for root in world.roots { world.despawn(root) }
        world.sceneMode = .threeD
    }

    private func finishReload() {
        world.propagateTransforms()
        undo.clear()
        onReload?()
    }
}

public enum EditorError: Error, Equatable, CustomStringConvertible {
    /// Save without a file: use Save As.
    case noFile
    /// The action isn't available while playing.
    case playing
    /// No component type is registered under this name.
    case unknownComponent(String)

    public var description: String {
        switch self {
        case .noFile: "The scene has no file yet: enter a path and use Save As"
        case .playing: "Not available in play mode: press Stop first"
        case .unknownComponent(let name): "Unknown component '\(name)'"
        }
    }
}

/// The scene New creates: a camera, a sun, an environment, a floor, a few named primitives
/// and a small hierarchy (a spinning group, which shows play mode working).
public enum StarterScene {
    /// Material keys the scene uses besides `default`; the host registers them with its renderer.
    public static let checkerMaterial = MaterialHandle("checker")
    public static let skyColor = Vec3(0.55, 0.62, 0.74)

    /// Where a 2D scene's camera sits in front of the XY plane, and how much of it it shows.
    public static let cameraDepth2D: Float = 10
    public static let cameraHeight2D: Float = 10

    /// The camera a 2D scene gets, looking at (x, y) of `position`.
    static func camera2D(at position: Vec3 = .zero, sortsSpritesByY: Bool = false) -> [any Component] {
        [Transform(position: Vec3(position.x, position.y, cameraDepth2D)),
         Camera(near: 0.1, far: 200, clearColor: Vec4(0.09, 0.12, 0.18, 1), isOrthographic: true, orthographicHeight: cameraHeight2D,
                sortsSpritesByY: sortsSpritesByY)]
    }

    /// How far an isometric camera stands back from the ground it looks at.
    public static let cameraDepthIsometric: Float = 50

    /// The camera an isometric scene gets, looking down at `position`.
    static func cameraIsometric(at position: Vec3 = .zero) -> [any Component] {
        [Transform(position: position - SceneMode.isometricForward * cameraDepthIsometric, rotation: .lookRotation(forward: SceneMode.isometricForward)),
         Camera(near: 0.1, far: 200, clearColor: Vec4(skyColor, 1), isOrthographic: true, orthographicHeight: 12)]
    }

    /// A new isometric scene: an orthographic camera looking down at the origin, and a sun.
    @MainActor
    public static func buildIsometric(in world: World) {
        let camera = world.spawn(Name("Main Camera"))
        for component in cameraIsometric() { world.add(component, to: camera) }
        _ = world.spawn(Name("Sun"), Transform(position: Vec3(-4, 6, -3), rotation: .lookRotation(forward: Vec3(-0.35, -0.8, -0.6))),
                        DirectionalLight(intensity: 1.3, shadowExtent: 60))
        _ = world.spawn(Name("Environment"), SceneEnvironment())
    }

    /// A new 2D scene: an orthographic camera looking at the origin of the XY plane.
    @MainActor
    public static func build2D(in world: World, sortsSpritesByY: Bool = false) {
        let camera = world.spawn(Name("Main Camera"))
        for component in camera2D(sortsSpritesByY: sortsSpritesByY) { world.add(component, to: camera) }
    }

    @MainActor
    public static func build(in world: World) {
        _ = world.spawn(Name("Main Camera"), Transform.looking(from: Vec3(7, 4.5, 9), at: Vec3(0, 1, 0)),
                        Camera(fovY: .pi / 3.4, near: 0.1, far: 200, clearColor: Vec4(skyColor, 1)))
        _ = world.spawn(Name("Sun"), Transform(position: Vec3(-4, 6, -3), rotation: .lookRotation(forward: -Vec3(0.45, 0.8, 0.35))),
                        DirectionalLight(intensity: 1.3, shadowExtent: 14))
        _ = world.spawn(Name("Environment"), SceneEnvironment(fogColor: skyColor, fogDensity: 0.01))
        _ = world.spawn(Name("Floor"), Transform(position: Vec3(0, -0.5, 0), scale: Vec3(20, 1, 20)),
                        MeshRenderer(mesh: .cube, material: checkerMaterial, tint: Vec3(0.8, 0.8, 0.78), castsShadows: false))

        let props = world.spawn(Name("Props"), Transform())
        let cube = world.spawn(Name("Red Cube"), Transform(position: Vec3(-2.5, 0.5, 0.5)),
                               MeshRenderer(mesh: .cube, tint: Vec3(0.85, 0.22, 0.18)))
        let sphere = world.spawn(Name("Blue Sphere"), Transform(position: Vec3(0, 0.75, 2), scale: Vec3(repeating: 1.5)),
                                 MeshRenderer(mesh: .sphere, tint: Vec3(0.2, 0.42, 0.9)))
        let pillar = world.spawn(Name("Green Pillar"), Transform(position: Vec3(-3, 1.25, -2.5), scale: Vec3(0.8, 2.5, 0.8)),
                                 MeshRenderer(mesh: .cube, tint: Vec3(0.25, 0.7, 0.35)))
        for child in [cube, sphere, pillar] { world.setParent(child, to: props) }

        let spinner = world.spawn(Name("Spinner"), Transform(position: Vec3(2.5, 1.2, -0.5)), Spin(speed: 1.2))
        let hub = world.spawn(Name("Hub"), Transform(scale: Vec3(repeating: 0.6)),
                              MeshRenderer(mesh: .sphere, tint: Vec3(0.95, 0.75, 0.25)))
        let armA = world.spawn(Name("Arm A"), Transform(position: Vec3(1.1, 0, 0), scale: Vec3(1.4, 0.3, 0.3)),
                               MeshRenderer(mesh: .cube, tint: Vec3(0.9, 0.55, 0.2)))
        let armB = world.spawn(Name("Arm B"), Transform(position: Vec3(-1.1, 0, 0), scale: Vec3(1.4, 0.3, 0.3)),
                               MeshRenderer(mesh: .cube, tint: Vec3(0.9, 0.55, 0.2)))
        for child in [hub, armA, armB] { world.setParent(child, to: spinner) }
    }
}
