import Engine
import Foundation

// 2D, isometric and 3D scenes. A scene's mode (`World.sceneMode`, saved in the scene file) decides how the
// Scene view looks at it (`EditorApp.syncSceneMode`): a 3D scene orbits and flies over a floor
// grid; a 2D scene is seen straight on without perspective over an XY grid, pans and zooms at
// the pointer, and gets orthographic cameras; an isometric scene does the same over the floor grid,
// from the isometric angle. A 2D isometric scene is a 2D scene on a grid of diamonds. `scene.setMode` changes the mode and the scene's
// main camera with it, as one undo step.

public enum SceneSetModeCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// "2d", "isometric2d" (flat art on a diamond grid), "isometric" (3D objects from the isometric angle) or "3d".
        public var mode: SceneMode
        /// Also change the scene's main camera (default true): orthographic and at the mode's angle for 2D and isometric, perspective for 3D.
        public var convertCamera: Bool?
        public init(mode: SceneMode, convertCamera: Bool? = nil) {
            self.mode = mode
            self.convertCamera = convertCamera
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var mode: SceneMode
        /// The camera that was changed.
        public var camera: EntityID?
    }

    public static let id: CommandID = "scene.setMode"
    public static let title = "Set Scene Mode"
    public static let doc = """
        Makes the scene 2D, 2D isometric, 3D isometric or 3D (the toolbar's mode button). The Scene view of a 2D scene looks straight at the XY plane \
        (x right, y up) without perspective, over an XY grid: drags pan, the wheel zooms at the pointer. An \
        "isometric2d" one is a 2D scene for flat isometric sprites and tilemaps: its grid is diamonds, one centered on the origin (the cells of the \
        first isometric tilemap placed, else 1 x 0.5 units), snapping moves to their centers, and its camera draws lower sprites in front (Camera.sortsSpritesByY). An \
        "isometric" one is for 3D objects: it works the same but looks down at the ground (XZ) along [-1, -1, -1]. The scene's main \
        camera changes too unless `convertCamera` is false: orthographic (Camera.isOrthographic, orthographicHeight) and \
        facing -Z for both 2D modes or [-1, -1, -1] for isometric, keeping what it looked at in the middle; perspective for 3D, showing as much. \
        Saved in the scene file; one undo step. Nothing else in the scene moves. Not while playing.
        """
    public static let isIdempotent = true
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { !session.isPlaying }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world, mode = arguments.mode
        guard world.sceneMode != mode else { return Result(mode: mode) }
        world.propagateTransforms()  // earlier edits of this call's batch
        var commands: [any UndoCommand] = [SetSceneModeCommand(mode)]
        var converted: EntityID?
        if arguments.convertCamera ?? true, let main = RenderPrep.findCamera(in: world) {
            let local = world.get(Transform.self, for: main.entity) ?? Transform()
            let parent = world.parent(of: main.entity).map { world.worldMatrix(of: $0) } ?? .identity
            let change = SceneCameraConversion.convert(main.camera, local: local, parent: parent, from: world.sceneMode, to: mode)
            if change.camera != main.camera { commands.append(try SetComponentCommand(main.entity, to: change.camera, in: world)) }
            if change.local != local, world.has(Transform.self, for: main.entity) {
                commands.append(try SetComponentCommand(main.entity, to: change.local, in: world))
            }
            if commands.count > 1 {
                converted = world.id(of: main.entity)
            }
        }
        try session.commands.check(session.perform(GroupCommand("Make Scene \(mode.title)", commands)), title)
        world.propagateTransforms()
        return Result(mode: mode, camera: converted)
    }
}

extension EditorSession {
    /// A diamond of the 2D isometric scene's grid (nil in other scenes): a cell of the first
    /// isometric tilemap placed in it, else `SceneMode.isometricCell`.
    var isometricCell: Vec2? {
        guard world.sceneMode == .isometric2D else { return nil }
        guard let assets else { return SceneMode.isometricCell }
        var found: (index: UInt32, cell: Vec2)?
        world.query(PrefabInstance.self) { entity, instance in
            let id = instance.prefab.asset
            guard found == nil || UInt32(entity.index) < found!.index, isTilemapAsset(id, in: assets),
                  let map = assets.tilemap(id), map.isIsometric else { return }
            let scale = Transform(matrix: world.worldMatrix(of: entity)).scale
            let cell = map.cellSize * Vec2(abs(scale.x), abs(scale.y))
            if cell.x > 1e-3, cell.y > 1e-3 { found = (UInt32(entity.index), cell) }
        }
        return found?.cell ?? SceneMode.isometricCell
    }

    private func isTilemapAsset(_ id: AssetID, in assets: AssetDatabase) -> Bool { assets.record(id)?.importer == TilemapImporter().name }
}

extension SceneMode {
    /// `scene.new`'s template for a new scene of this mode (nil: the empty 3D one).
    var newSceneTemplate: String? { self == .threeD ? nil : rawValue }
}

/// A scene's camera changed to suit another mode, still looking at the same place and showing as much of it.
enum SceneCameraConversion {
    /// The point `pose` looks at: on the ground for an isometric scene, else on the XY plane. When
    /// it looks along or away from that plane, the nearest point of the plane.
    static func center(of pose: Transform, in mode: SceneMode, within reach: Float = .infinity) -> Vec3 {
        let axis = mode == .isometric ? 1 : 2
        var point = pose.position
        if let t = distance(from: pose, axis: axis, within: reach) { point += (pose.rotation * Vec3(0, 0, -1)) * t }
        point[axis] = 0
        return point
    }

    /// How far ahead `pose` meets the plane where coordinate `axis` is 0.
    private static func distance(from pose: Transform, axis: Int, within reach: Float) -> Float? {
        let forward = pose.rotation * Vec3(0, 0, -1)
        guard abs(forward[axis]) > 0.05 else { return nil }
        let t = -pose.position[axis] / forward[axis]
        return t > 0.1 && t < reach ? t : nil
    }

    static func convert(_ camera: Camera, local: Transform, parent: Mat4, from old: SceneMode, to mode: SceneMode) -> (camera: Camera, local: Transform) {
        let pose = Transform(matrix: parent * local.matrix)
        let halfTan = tanf(camera.fovY / 2)
        var camera = camera, local = local
        if mode == .isometric2D { camera.sortsSpritesByY = true } else if old == .isometric2D { camera.sortsSpritesByY = false }
        if mode == .threeD {
            // Back off (or in) along its own direction until perspective shows as much at the center.
            guard camera.isOrthographic else { return (camera, local) }
            camera.isOrthographic = false
            let depth = camera.orthographicHeight / (2 * halfTan)
            camera.far = max(camera.far, depth * 2)
            place(&local, at: center(of: pose, in: old, within: camera.far) - (pose.rotation * Vec3(0, 0, -1)) * depth, rotation: pose.rotation, parent: parent)
            return (camera, local)
        }
        // A camera that looks along the new mode's plane keeps the center it had on the other one.
        let axis = mode == .isometric ? 1 : 2, otherAxis = 3 - axis
        let own = distance(from: pose, axis: axis, within: camera.far), other = distance(from: pose, axis: otherAxis, within: camera.far)
        var middle = own != nil ? center(of: pose, in: mode, within: camera.far)
            : center(of: pose, in: mode == .isometric ? .twoD : .isometric, within: camera.far)
        middle[axis] = 0
        if !camera.isOrthographic {
            camera.isOrthographic = true
            camera.orthographicHeight = (own ?? other).map { min(max(2 * $0 * halfTan, 0.1), 10000) } ?? StarterScene.cameraHeight2D
        }
        if mode.isPlanar {
            place(&local, at: Vec3(middle.x, middle.y, max(pose.position.z, StarterScene.cameraDepth2D)), rotation: .identity, parent: parent)
        } else {
            // Far enough back that the ground at the bottom of the view is in front of it.
            let depth = max(StarterScene.cameraDepthIsometric, camera.orthographicHeight * 2)
            camera.far = max(camera.far, depth * 2)
            place(&local, at: middle - SceneMode.isometricForward * depth, rotation: .lookRotation(forward: SceneMode.isometricForward), parent: parent)
        }
        return (camera, local)
    }

    private static func place(_ local: inout Transform, at position: Vec3, rotation: Quat, parent: Mat4) {
        let p = parent.inverse * Vec4(position, 1)
        local.position = Vec3(p.x, p.y, p.z)
        local.rotation = (Transform(matrix: parent).rotation.inverse * rotation).normalized
    }
}

/// The grid of a view that looks straight at the XY plane without perspective (a 2D scene's):
/// lines in x and y behind everything, spaced by powers of ten to suit the zoom, with the x and
/// y axes in their colors.
enum SceneGrid2D {
    /// Cells are at least this many points; finer lines fade in from there.
    static let minimumCell: Float = 8

    /// World units between the finest lines at `unitsPerPoint`.
    static func spacing(unitsPerPoint: Float) -> Float {
        powf(10, ceilf(log10f(max(unitsPerPoint, 1e-6) * minimumCell) - 1e-4))
    }

    /// Adds the lines for `view`; false (adding nothing) when it isn't such a view. With `diamond`
    /// they are the edges of a 2D isometric scene's cells of that size, the one at the origin marked.
    @MainActor static func draw(into draw: DebugDraw, view: ViewportProjection, diamond: Vec2? = nil) -> Bool {
        guard !view.isPerspective, view.forward.z < -0.999, view.size.x > 0, view.size.y > 0,
              let a = view.unproject(Vec2(0, view.size.y), depth: 0.5), let b = view.unproject(Vec2(view.size.x, 0), depth: 0.5) else { return false }
        let unitsPerPoint = (b.y - a.y) / view.size.y
        let step = spacing(unitsPerPoint: unitsPerPoint)
        // Just inside the far plane: behind whatever the scene has.
        guard let back = view.unproject(.zero, depth: view.reversedZ ? 0.001 : 0.999) else { return false }
        let fade = min(max((step / unitsPerPoint - minimumCell) / (minimumCell * 3), 0), 1)
        let minor = Vec4(0.2, 0.21, 0.25, 0.15 + 0.35 * fade), major = Vec4(0.28, 0.3, 0.36, 0.85)
        if let diamond {
            // Whole cells when they are big enough, else every tenth line, hundredth...
            let every = max(step / diamond.x, 1).rounded()
            func edges(_ slope: Float) {
                // Lines x / w + slope * y / h = n + 1/2.
                let c = [a.y, b.y].flatMap { y in [a.x, b.x].map { $0 / diamond.x + slope * y / diamond.y } }
                let lo = Int(((c.min()! - 0.5) / every).rounded(.up)), hi = Int(((c.max()! - 0.5) / every).rounded(.down))
                guard lo <= hi else { return }
                for k in lo...hi {
                    let value = Float(k) * every + 0.5
                    func point(_ x: Float) -> Vec3 { Vec3(x, (value - x / diamond.x) * slope * diamond.y, back.z) }
                    draw.line(point(a.x), point(b.x), color: k % 10 == 0 ? major : minor, style: DebugDraw.Style(width: 1))
                }
            }
            edges(1)
            edges(-1)
            let w = diamond.x / 2, h = diamond.y / 2
            let corners = [Vec3(0, h, back.z), Vec3(w, 0, back.z), Vec3(0, -h, back.z), Vec3(-w, 0, back.z)]
            for i in 0..<4 { draw.line(corners[i], corners[(i + 1) % 4], color: Vec4(0.9, 0.65, 0.1, 0.9), style: DebugDraw.Style(width: 2)) }
            return true
        }
        func lines(from lo: Float, to hi: Float, axis: Vec4, _ segment: (Float) -> (Vec3, Vec3)) {
            for k in Int((lo / step).rounded(.up))...max(Int((hi / step).rounded(.down)), Int((lo / step).rounded(.up))) where k != 0 {
                let (p, q) = segment(Float(k) * step)
                draw.line(p, q, color: k % 10 == 0 ? major : minor, style: DebugDraw.Style(width: 1))
            }
            if lo <= 0, hi >= 0 {
                let (p, q) = segment(0)
                draw.line(p, q, color: axis, style: DebugDraw.Style(width: 2))
            }
        }
        lines(from: a.x, to: b.x, axis: Vec4(0.2, 0.8, 0.1, 0.9)) { (Vec3($0, a.y, back.z), Vec3($0, b.y, back.z)) }
        lines(from: a.y, to: b.y, axis: Vec4(0.9, 0.12, 0.1, 0.9)) { (Vec3(a.x, $0, back.z), Vec3(b.x, $0, back.z)) }
        return true
    }
}
