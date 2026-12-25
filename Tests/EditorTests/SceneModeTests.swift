import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineRendering
@testable import EngineScene
@testable import EngineUI
@testable import EngineViewport

// 2D and 3D scenes (EditorSceneMode.swift): the Scene view's camera, `scene.setMode`, New and Open.

private func close(_ a: Vec3, _ b: Vec3, _ tolerance: Float = 1e-3) -> Bool { length(a - b) < tolerance }

@MainActor private func makeApp() -> EditorApp {
    let app = EditorApp(options: EditorOptions(deterministic: true))
    app.setupWithoutWindow()
    app.syncPanels()
    return app
}

@MainActor private func mainCamera(_ session: EditorSession) throws -> (camera: Camera, transform: Transform) {
    let main = try #require(RenderPrep.findCamera(in: session.world))
    return (main.camera, try #require(session.world.get(Transform.self, for: main.entity)))
}

@MainActor @Suite struct SceneModeTests {
    @Test func flatCameraLooksStraightAtThePlane() {
        var camera = EditorCamera(pivot: Vec3(3, 2, 0), yaw: 1, pitch: 0.7, distance: 10)
        camera.mode = .twoD
        #expect(camera.forward == Vec3(0, 0, -1) && close(camera.eye, Vec3(3, 2, 10)))
        let view = ViewportProjection(camera.sceneView(aspect: 2, clearColor: .zero), size: Vec2(800, 400), pixelScale: 1)
        #expect(!view.isPerspective)
        // The view is `viewHeight` tall, whatever the depth.
        for z: Float in [-500, 0, 500] {
            let top = view.project(Vec3(3, 2 + camera.viewHeight / 2, z))
            #expect(top.map { abs($0.x - 400) < 0.01 && abs($0.y) < 0.05 } == true)
        }
        #expect(view.isInFront(Vec3(0, 0, 900)) && view.isInFront(Vec3(0, 0, -900)))
        camera.frame(Bounds(center: Vec3(5, 6, 0), halfExtent: Vec3(3, 4, 50)))
        #expect(camera.pivot == Vec3(5, 6, 0) && abs(camera.viewHeight - 11.5) < 1e-3, "depth doesn't count")
        camera.mode = .threeD
        #expect(camera.yaw == 1 && camera.pitch == 0.7, "the 3D angle comes back")
    }

    @Test func flatViewportPansAndZoomsAtThePointer() {
        let controller = ViewportController()
        controller.rect = UIRect(x: 100, y: 50, width: 800, height: 400)
        controller.camera.mode = .twoD
        controller.camera.pivot = .zero
        let session = EditorSession(document: EditorDocument(), log: EditorLog())
        func context(_ view: SceneView) -> ViewportToolContext {
            ViewportToolContext(world: session.world, selection: session.selection, undo: session.undo, view: view,
                                viewportRect: controller.rect, pixelScale: 1, toolMode: .move, isPlaying: false, meshBounds: { _ in nil })
        }
        func world(at window: Vec2) -> Vec3 {
            let p = ViewportProjection(controller.view(aspect: 2), size: Vec2(800, 400), pixelScale: 1).ray(through: window - Vec2(100, 50)).origin
            return Vec3(p.x, p.y, 0)
        }
        // Every camera button drags the plane along with the pointer.
        for button in [MouseButton.right, .middle] {
            var input = ViewportInput(mousePosition: Vec2(300, 150))
            input.pressed = [button]; input.down = [button]
            controller.update(input, context: context)
            #expect(controller.gesture == .pan && !controller.wantsMouseCapture)
            let grabbed = world(at: Vec2(300, 150))
            input = ViewportInput(mousePosition: Vec2(350, 120)); input.down = [button]; input.mouseDelta = Vec2(50, -30)
            controller.update(input, context: context)
            #expect(close(world(at: Vec2(350, 120)), grabbed, 0.01))
            input = ViewportInput(mousePosition: Vec2(350, 120)); input.released = [button]
            controller.update(input, context: context)
        }
        // The wheel keeps the point under the pointer.
        let pointer = Vec2(720, 90), under = world(at: pointer), height = controller.camera.viewHeight
        var wheel = ViewportInput(mousePosition: pointer)
        wheel.scroll = Vec2(0, 30)
        controller.update(wheel, context: context)
        #expect(controller.camera.viewHeight < height && close(world(at: pointer), under, 0.01))
        // WASD without a button; not as part of a shortcut.
        let before = controller.camera.pivot
        var keys = ViewportInput(mousePosition: pointer)
        keys.move = Vec3(1, 0, 1)
        keys.modifiers = .shortcut
        controller.update(keys, context: context)
        #expect(controller.camera.pivot == before)
        keys.modifiers = []
        controller.update(keys, context: context)
        #expect(controller.camera.pivot.x > before.x && controller.camera.pivot.y > before.y && controller.camera.pivot.z == before.z)
    }

    @Test func setModeConvertsTheCameraAndUndoes() throws {
        let app = makeApp()
        let session = app.session
        let original = try mainCamera(session)
        let view = app.viewport.camera
        let saved = try session.world.save()
        #expect(app.toolbar.sceneModeButton.role == .normal)

        let result = try session.commands.run(SceneSetModeCommand.self, .init(mode: .twoD))
        app.syncPanels()
        #expect(result.camera != nil && session.world.sceneMode == .twoD && session.document.isDirty)
        let flat = try mainCamera(session)
        #expect(flat.camera.isOrthographic && close(flat.transform.rotation * Vec3(0, 0, -1), Vec3(0, 0, -1)))
        // It looked at (0, 1, 0).
        #expect(close(flat.transform.position, Vec3(0, 1, 10), 0.01), "\(flat.transform.position)")
        #expect(app.viewport.camera.isFlat && app.transformTool.gizmo.is2D)
        #expect(close(app.viewport.camera.pivot, Vec3(0, 1, 0), 0.01), "starts on what the camera shows")
        #expect(app.toolbar.sceneModeButton.role == .primary)

        #expect(session.performUndo())
        app.syncPanels()
        #expect(try session.world.save() == saved, "one step takes all of it back")
        #expect(!app.viewport.camera.isFlat && app.viewport.camera.yaw == view.yaw)

        // There and back without undo: a perspective camera showing as much of the plane.
        #expect(session.performRedo())
        try session.commands.run(SceneSetModeCommand.self, .init(mode: .threeD))
        let back = try mainCamera(session)
        #expect(!back.camera.isOrthographic && back.camera.fovY == original.camera.fovY)
        #expect(abs(2 * back.transform.position.z * tanf(back.camera.fovY / 2) - flat.camera.orthographicHeight) < 1e-2)

        // The camera can be left alone.
        let kept = try session.commands.run(SceneSetModeCommand.self, .init(mode: .twoD, convertCamera: false))
        #expect(kept.camera == nil)
        #expect(try mainCamera(session).camera == back.camera)
    }

    @Test func aCameraUnderAParentStillFacesThePlane() throws {
        let parent = Transform(position: Vec3(4, 0, 2), rotation: Quat(angle: 0.8, axis: Vec3(0, 1, 0))).matrix
        let local = Transform(position: Vec3(0, 1, 6))
        let flat = SceneCameraConversion.convert(Camera(), local: local, parent: parent, from: .threeD, to: .twoD)
        let world = Transform(matrix: parent * flat.local.matrix)
        #expect(close(world.rotation * Vec3(0, 0, -1), Vec3(0, 0, -1)) && abs(world.position.z - 10) < 1e-3)
    }

    @Test func newOpenAndCreateFollowTheMode() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SceneModeTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let document = EditorDocument()
        document.newDocument(mode: .twoD)
        #expect(document.world.sceneMode == .twoD && !document.isDirty)
        #expect(RenderPrep.findCamera(in: document.world)?.camera.isOrthographic == true)
        let flat = folder.appendingPathComponent("Flat.scene"), deep = folder.appendingPathComponent("Deep.scene")
        try document.save(to: flat)
        document.newDocument()
        #expect(document.world.sceneMode == .threeD)
        try document.save(to: deep)
        try document.open(flat)
        #expect(document.world.sceneMode == .twoD)
        try document.open(deep)
        #expect(document.world.sceneMode == .threeD)
        try document.recover(try Data(contentsOf: flat), url: nil)
        #expect(document.world.sceneMode == .twoD, "crash recovery keeps it")

        // Through the app: cameras made in a 2D scene are flat, and things land on the plane.
        let app = makeApp()
        let session = app.session
        try session.commands.run(SceneNewCommand.self, .init(template: "2d"))
        app.syncPanels()
        #expect(app.viewport.camera.isFlat && app.viewport.camera.pivot == .zero)
        app.viewport.camera.pivot = Vec3(5, -3, 7)
        #expect(app.hierarchy.spawnPosition() == Vec3(5, -3, 0))
        let camera = try session.commands.run(EntityCreateCommand.self, .init(template: .camera, position: Vec3(5, -3, 0))).entity
        let entity = try session.world.require(camera)
        #expect(session.world.get(Camera.self, for: entity)?.isOrthographic == true)
        #expect(session.world.get(Transform.self, for: entity)?.position == Vec3(5, -3, 10))
        try session.commands.run(ViewHomeCommand.self, .init())
        #expect(app.viewport.camera.pivot == .zero)
        try session.commands.run(SceneNewCommand.self)
        app.syncPanels()
        #expect(!app.viewport.camera.isFlat)
    }

    @Test func gridSpacingFollowsTheZoom() {
        #expect(SceneGrid2D.spacing(unitsPerPoint: 0.02) == 1)
        #expect(abs(SceneGrid2D.spacing(unitsPerPoint: 0.002) - 0.1) < 1e-6)
        #expect(SceneGrid2D.spacing(unitsPerPoint: 1) == 10)
        var camera = EditorCamera()
        let draw = DebugDraw()
        func view() -> ViewportProjection { ViewportProjection(camera.sceneView(aspect: 2, clearColor: .zero), size: Vec2(800, 400), pixelScale: 1) }
        #expect(!SceneGrid2D.draw(into: draw, view: view()), "3D views keep the floor grid")
        camera.mode = .twoD
        for distance: Float in [0.2, 1, 15, 300, 2000] {
            draw.removeAll()
            camera.distance = distance
            #expect(SceneGrid2D.draw(into: draw, view: view()))
            let count = draw.segments.values.reduce(0) { $0 + $1.count }
            #expect((4...200).contains(count), "\(count) lines at \(distance)")
        }
    }

    @Test func isometricViewStaysOnTheGround() {
        var camera = EditorCamera(pivot: .zero, distance: 10)
        camera.mode = .isometric
        // The three axes look equally long.
        let view = ViewportProjection(camera.sceneView(aspect: 2, clearColor: .zero), size: Vec2(800, 400), pixelScale: 1)
        func size(_ axis: Vec3) -> Float { let d = view.project(axis)! - view.project(.zero)!; return (d * d).sum().squareRoot() }
        #expect(abs(size(Vec3(1, 0, 0)) - size(Vec3(0, 1, 0))) < 0.01 && abs(size(Vec3(1, 0, 0)) - size(Vec3(0, 0, 1))) < 0.01)
        func ground(_ point: Vec2) -> Vec3 {
            let ray = ViewportProjection(camera.sceneView(aspect: 2, clearColor: .zero), size: Vec2(800, 400), pixelScale: 1).ray(through: point)
            return ray.origin + ray.direction * (-ray.origin.y / ray.direction.y)
        }
        let grabbed = ground(Vec2(300, 150))
        camera.pan(by: Vec2(50, -30), viewportHeight: 400)
        #expect(close(ground(Vec2(350, 120)), grabbed, 0.02) && camera.pivot.y == 0)
        let under = ground(Vec2(700, 60))
        camera.zoom(scroll: 40, at: Vec2(300, -140), viewportHeight: 400)
        #expect(close(ground(Vec2(700, 60)), under, 0.02) && camera.pivot.y == 0)
    }

    @Test func isometricSceneAndCamera() throws {
        let app = makeApp()
        let session = app.session
        let saved = try session.world.save()
        try session.commands.run(SceneSetModeCommand.self, .init(mode: .isometric))
        app.syncPanels()
        let iso = try mainCamera(session)
        #expect(iso.camera.isOrthographic && close(iso.transform.rotation * Vec3(0, 0, -1), SceneMode.isometricForward))
        #expect(app.viewport.camera.mode == .isometric && app.viewport.camera.pivot.y == 0 && !app.transformTool.gizmo.is2D)
        #expect(app.toolbar.sceneModeButton.title == "3D Isometric" && app.toolbar.sceneModeButton.role == .primary)
        let center = SceneCameraConversion.center(of: iso.transform, in: .isometric)
        #expect(close(center, app.viewport.camera.pivot, 0.01))
        // To 3D: perspective from the same angle at the same place.
        try session.commands.run(SceneSetModeCommand.self, .init(mode: .threeD))
        let back = try mainCamera(session)
        #expect(!back.camera.isOrthographic && close(SceneCameraConversion.center(of: back.transform, in: .isometric), center, 0.01))
        #expect(session.performUndo() && session.performUndo())
        #expect(try session.world.save() == saved)

        // 2D to isometric turns the already orthographic camera.
        try session.commands.run(SceneNewCommand.self, .init(template: "2d"))
        try session.commands.run(SceneSetModeCommand.self, .init(mode: .isometric))
        #expect(close(try mainCamera(session).transform.rotation * Vec3(0, 0, -1), SceneMode.isometricForward))
        // New, saved and read back.
        try session.commands.run(SceneNewCommand.self, .init(template: "isometric"))
        #expect(SceneMode(sceneFile: try session.world.save()) == .isometric)
        #expect(close(SceneCameraConversion.center(of: try mainCamera(session).transform, in: .isometric), .zero, 0.01))
        #expect(app.toolbar.sceneModeEntries().map(\.title) == ["3D", "2D", "2D Isometric", "3D Isometric"])
    }

    @Test func flatIsometricScenes() throws {
        let app = makeApp()
        let session = app.session
        try session.commands.run(SceneNewCommand.self, .init(template: "isometric2d"))
        app.syncPanels()
        let made = try mainCamera(session)
        #expect(session.world.sceneMode == .isometric2D && made.camera.isOrthographic && made.camera.sortsSpritesByY)
        #expect(app.viewport.camera.forward == Vec3(0, 0, -1) && app.transformTool.gizmo.is2D)
        #expect(app.toolbar.sceneModeButton.title == "2D Isometric")
        // Things land on cells: always from the menu, dropped ones when snapping.
        app.viewport.camera.pivot = Vec3(0.6, 0.2, 4)
        #expect(app.hierarchy.spawnPosition() == Vec3(0.5, 0.25, 0))
        #expect(app.planarPosition(Vec3(0.6, 0.2, 4), snapping: false) == Vec3(0.6, 0.2, 0))
        // To 2D and back only the sorting changes.
        try session.commands.run(SceneSetModeCommand.self, .init(mode: .twoD))
        let flat = try mainCamera(session)
        #expect(!flat.camera.sortsSpritesByY && flat.camera.isOrthographic && flat.transform == made.transform)
        try session.commands.run(SceneSetModeCommand.self, .init(mode: .isometric2D))
        #expect(try mainCamera(session).camera == made.camera)
        #expect(SceneMode(sceneFile: try session.world.save()) == .isometric2D)
    }

    @Test func diamondGridFollowsTheZoom() {
        var camera = EditorCamera()
        camera.mode = .isometric2D
        let draw = DebugDraw()
        for distance: Float in [0.2, 1, 15, 300, 2000] {
            draw.removeAll()
            camera.distance = distance
            let view = ViewportProjection(camera.sceneView(aspect: 2, clearColor: .zero), size: Vec2(800, 400), pixelScale: 1)
            #expect(SceneGrid2D.draw(into: draw, view: view, diamond: SceneMode.isometricCell))
            let count = draw.segments.values.reduce(0) { $0 + $1.count }
            #expect((4...500).contains(count), "\(count) lines at \(distance)")
        }
    }
}
