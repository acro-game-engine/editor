import Engine
import Foundation

/// The viewport's camera, separate from the scene's `Camera` entities: an orbit camera around
/// `pivot` (yaw / pitch / distance) that can also fly (look around from the eye, move the eye).
/// For a 2D or isometric scene (`mode`) it has no perspective and a fixed direction, straight at
/// the XY plane or down at the ground: it pans and zooms, and keeps `yaw` and `pitch` for when the
/// scene is 3D again.
public struct EditorCamera: Equatable, Sendable {
    public var pivot: Vec3
    /// Radians about +Y; 0 looks down -Z.
    public var yaw: Float
    /// Radians; positive looks down at the pivot.
    public var pitch: Float
    public var distance: Float
    public var fovY: Float = .pi / 3.4
    public var near: Float = 0.05
    /// Reversed-Z keeps depth precise out to here, so a large far plane costs nothing.
    public var far: Float = 20000
    /// How it looks at the scene: 2D and isometric are orthographic, showing `viewHeight` world units.
    public var mode: SceneMode = .threeD
    /// 2D or isometric: no perspective, and nothing turns the view.
    public var isFlat: Bool { mode != .threeD }
    /// How far in front of and behind the pivot a flat view reaches.
    public static let flatDepthRange: Float = 1000

    public static let pitchLimit: Float = 1.54
    public static let distanceRange: ClosedRange<Float> = 0.2...2000

    public init(pivot: Vec3 = Vec3(0, 0.5, 0), yaw: Float = -0.6, pitch: Float = 0.5, distance: Float = 15) {
        self.pivot = pivot
        self.yaw = yaw
        self.pitch = pitch
        self.distance = distance
    }

    /// The view a new Scene view starts with: the origin from the default angle and distance.
    public static let home = EditorCamera()

    /// Return to Origin (`view.home`): the default yaw, pitch and distance around `pivot`
    /// (default: the home pivot), at `distance` when given. Lens settings stay.
    public mutating func returnHome(pivot: Vec3? = nil, distance: Float? = nil) {
        let home = Self.home
        self.pivot = pivot ?? (isFlat ? .zero : home.pivot)
        yaw = home.yaw
        pitch = home.pitch
        self.distance = min(max(distance ?? home.distance, Self.distanceRange.lowerBound), Self.distanceRange.upperBound)
    }

    /// The camera position.
    public var eye: Vec3 { pivot - forward * distance }

    /// The view direction (unit length).
    public var forward: Vec3 {
        switch mode {
        case .twoD, .isometric2D: Vec3(0, 0, -1)
        case .isometric: SceneMode.isometricForward
        case .threeD: -Vec3(cosf(pitch) * sinf(yaw), sinf(pitch), cosf(pitch) * cosf(yaw))
        }
    }

    public var right: Vec3 { normalize(cross(forward, Vec3(0, 1, 0))) }
    public var up: Vec3 { cross(right, forward) }

    public var viewMatrix: Mat4 { Mat4.lookAt(eye: eye, target: pivot) }

    /// Reversed-Z (near → 1, far → 0): with a float depth buffer this keeps surfaces a few
    /// centimeters apart distinct kilometers away; standard depth z-fights them past ~100 m.
    public func projection(aspect: Float) -> Mat4 {
        if isFlat {
            // The near plane is behind the eye, so zooming in never cuts off what is in front of the pivot.
            let halfHeight = viewHeight / 2, halfWidth = halfHeight * aspect
            return Mat4.orthographic(left: -halfWidth, right: halfWidth, bottom: -halfHeight, top: halfHeight,
                                     near: distance + Self.flatDepthRange, far: distance - Self.flatDepthRange)
        }
        return Mat4.perspective(fovY: fovY, aspect: aspect, near: far, far: near)
    }

    public func sceneView(aspect: Float, clearColor: Vec4) -> SceneView {
        SceneView(view: viewMatrix, projection: projection(aspect: aspect), reversedZ: true, clearColor: clearColor)
    }

    /// World units from the bottom to the top of the view, at the pivot.
    public var viewHeight: Float {
        get { 2 * distance * tanf(fovY / 2) }
        set { distance = min(max(newValue / (2 * tanf(fovY / 2)), Self.distanceRange.lowerBound), Self.distanceRange.upperBound) }
    }

    /// Orbits around the pivot by a pointer movement in points.
    public mutating func orbit(by delta: Vec2) {
        yaw -= delta.x * 0.008
        pitch = min(max(pitch + delta.y * 0.008, -Self.pitchLimit), Self.pitchLimit)
    }

    /// Slides the camera and pivot so the point under the pointer follows it (`viewportHeight` in points).
    public mutating func pan(by delta: Vec2, viewportHeight: Float) {
        let worldPerPoint = viewHeight / max(viewportHeight, 1)
        pivot += (-right * delta.x + up * delta.y) * worldPerPoint
        groundPivot()
    }

    /// Wheel zoom: positive `scroll` (wheel up) moves in, proportionally to the distance.
    public mutating func zoom(scroll: Float) {
        distance = min(max(distance * expf(-scroll * 0.01), Self.distanceRange.lowerBound), Self.distanceRange.upperBound)
    }

    /// Wheel zoom that keeps the world point under the pointer in place (2D, isometric). `offset`: the
    /// pointer from the middle of the view, in points, y down.
    public mutating func zoom(scroll: Float, at offset: Vec2, viewportHeight: Float) {
        let before = viewHeight
        zoom(scroll: scroll)
        let moved = (before - viewHeight) / max(viewportHeight, 1)
        pivot += (right * offset.x - up * offset.y) * moved
        groundPivot()
    }

    /// 2D, isometric: moves the view by `move` (x right, y up), `viewsPerSecond` view heights a second.
    public mutating func slide(_ move: Vec2, viewsPerSecond: Float, dt: Float) {
        pivot += (right * move.x + up * move.y) * (viewHeight * viewsPerSecond * dt)
        groundPivot()
    }

    /// Isometric: puts the pivot back on the ground along the view direction (the picture stays
    /// the same), so panning doesn't sink it.
    private mutating func groundPivot() {
        guard mode == .isometric else { return }
        pivot = pivot + forward * (-pivot.y / forward.y)
        pivot.y = 0
    }

    /// Fly mode: turns the view around the eye (the pivot moves, the eye stays) by a raw mouse delta.
    public mutating func look(by delta: Vec2) {
        let eye = self.eye
        yaw -= delta.x * 0.004
        pitch = min(max(pitch - delta.y * 0.004, -Self.pitchLimit), Self.pitchLimit)
        pivot = eye + forward * distance
    }

    /// Fly mode: moves eye and pivot by `move` (x right, y world up, z forward) * `speed` * `dt`.
    public mutating func fly(_ move: Vec3, speed: Float, dt: Float) {
        guard move != .zero else { return }
        pivot += (right * move.x + Vec3(0, 1, 0) * move.y + forward * move.z) * (speed * dt)
    }

    /// Moves the pivot to `bounds`' center and backs off until the box fits the view.
    public mutating func frame(_ bounds: Bounds) {
        if isFlat {
            pivot = bounds.center
            let extent = Vec3(bounds.halfExtent.x, bounds.halfExtent.y, mode.isPlanar ? 0 : bounds.halfExtent.z)
            viewHeight = max(length(extent), 0.25) * 2 * 1.15
            return
        }
        let radius = max(length(bounds.halfExtent), 0.25)
        pivot = bounds.center
        distance = min(max(radius / sinf(fovY / 2) * 1.15, Self.distanceRange.lowerBound), Self.distanceRange.upperBound)
    }
}
