import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineGraphics
@testable import EngineAssets
@testable import EngineMeshBuild

// The light mesh builds are previewed in (MeshBuildPreviewEnvironment.swift): the studio map and
// the environments of the preview world and the Mesh Builder tab.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor private func environment(in world: World) -> SceneEnvironment? {
    var found: SceneEnvironment?
    world.query(SceneEnvironment.self) { _, e in if found == nil { found = e } }
    return found
}

@MainActor
@Suite struct MeshBuildPreviewEnvironmentTests {
    @Test func previewWorldsAreLitByTheStudio() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildPreviewEnvironmentTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        _ = try session.commands.run("project.new", json: JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path]))
        let build = MeshBuild(parts: [MeshBuildPart(name: "Ball", shape: .sphere, position: Vec3(0, 0.2, 0), size: Vec3(0.4, 0.4, 0.4), look: "gold")])
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Ball", build: build))
        let assets = try #require(session.assets)
        let prefab = try #require(assets.prefab(AssetReference(id)))
        let meshes: (MeshHandle) -> MeshGeometry? = { handle in handle.assetReference.flatMap { assets.mesh($0) } }

        // Default: the studio map, lighting the model (image-based lighting) and behind it.
        let scene = try MeshBuildPreviewScene(build: build, prefab: prefab, views: [.front], tileSize: 100, labels: false, highlight: [],
                                              animation: nil, time: nil, meshes: meshes)
        let studio = try #require(environment(in: scene.world))
        #expect(studio.sky == .map && studio.imageBasedLighting)
        #expect(studio.environmentMap == TextureHandle(MeshBuildPreviewEnvironment.studioTextureKey))
        // The other choices: the procedural sky, and the old flat ambient.
        for (choice, sky) in [(MeshBuildPreviewEnvironment.outdoor, SkyMode.procedural), (.flat, .color)] {
            let other = try MeshBuildPreviewScene(build: build, prefab: prefab, views: [.front], tileSize: 100, labels: false, highlight: [],
                                                  animation: nil, time: nil, environment: choice, meshes: meshes)
            #expect(environment(in: other.world)?.sky == sky, "\(choice)")
        }
        // The Mesh Builder tab's world has the studio too.
        let workspace = MeshBuilderWorkspace(session: session)
        #expect(environment(in: workspace.world) == MeshBuildPreviewEnvironment.studio.sceneEnvironment)
        // The tool takes the choice by name.
        let arguments = try JSONDecoder().decode(MeshBuildPreviewCommand.Arguments.self, from: Data(#"{"path": "Ball.meshbuild", "environment": "outdoor"}"#.utf8))
        #expect(arguments.environment == .outdoor)
    }

    @Test func studioIsNeutralWithBrightSoftboxesAndADarkerFloor() {
        let image = MeshBuildPreviewEnvironment.studioImage
        #expect(image.width == 512 && image.height == 256)
        #expect(stride(from: 0, to: image.pixels.count, by: 4).allSatisfy { image.pixels[$0] == image.pixels[$0 + 1] && image.pixels[$0] == image.pixels[$0 + 2] },
                "gray: colors read true")
        let radiance = MeshBuildPreviewEnvironment.studioRadiance
        let floor = radiance(Vec3(0, -1, 0)), horizon = radiance(normalize(Vec3(0, -0.01, 1))), ceiling = radiance(normalize(Vec3(0.3, 0.6, 1)))
        #expect(floor < horizon && horizon < ceiling, "\(floor) \(horizon) \(ceiling)")
        // The key softbox (front right, above) is many times brighter than the walls.
        let key = radiance(MeshBuildPreviewEnvironment.towardKey)
        #expect(key > ceiling * 6)
        // Both keys come from the front (-Z), right (+X) and high, not grazing.
        let toward = MeshBuildPreviewEnvironment.towardKey
        #expect(toward.z < -0.4 && toward.x > 0.2 && toward.y > 0.7, "\(toward)")
        // Diffuse light comes mostly from above and stays in the range of the old ambient (not washing out).
        let sh = EnvironmentMath.projectIrradianceSH(width: 64, height: 32, radiance: { Vec3(repeating: radiance($0)) })
        let up = EnvironmentMath.irradiance(sh, normal: Vec3(0, 1, 0)).x
        let side = EnvironmentMath.irradiance(sh, normal: Vec3(1, 0, 0)).x
        let down = EnvironmentMath.irradiance(sh, normal: Vec3(0, -1, 0)).x
        #expect(up > side && side > down, "\(up) \(side) \(down)")
        #expect(up > 0.35 && up < 0.8 && down < 0.15, "\(up) \(down)")
    }

    @Test func previewLightIsAFrontKeyWithShadowsFittedToTheModel() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildPreviewEnvironmentTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        _ = try session.commands.run("project.new", json: JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path]))
        let build = MeshBuild(parts: [MeshBuildPart(name: "Ball", shape: .sphere, position: Vec3(0, 0.2, 0), size: Vec3(0.4, 0.4, 0.4))])
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Ball", build: build))
        let assets = try #require(session.assets)
        let prefab = try #require(assets.prefab(AssetReference(id)))
        let scene = try MeshBuildPreviewScene(build: build, prefab: prefab, views: [.front], tileSize: 100, labels: false, highlight: [],
                                              animation: nil, time: nil) { handle in handle.assetReference.flatMap { assets.mesh($0) } }
        var lights: [DirectionalLight] = []
        scene.world.query(DirectionalLight.self) { _, light in lights.append(light) }
        let key = try #require(lights.first)
        #expect(lights.count == 1 && key.castsShadows)
        // It travels toward +Z (from the model's front), down and toward -X (from its right).
        let travel = try #require(key.direction)
        #expect(travel.z > 0.4 && travel.y < -0.7 && travel.x < -0.2, "\(travel)")
        // One shadow map around the 0.4 m ball, not cascades over 60 m.
        #expect(key.cascadeCount == 1 && key.shadowExtent < 0.5)
        #expect(length((key.shadowCenter ?? Vec3(repeating: 9)) - Vec3(0, 0.2, 0)) < 0.01)
        // The Mesh Builder tab has the same key.
        let workspace = MeshBuilderWorkspace(session: session)
        var tabLights: [DirectionalLight] = []
        workspace.world.query(DirectionalLight.self) { _, light in tabLights.append(light) }
        #expect(tabLights.first?.direction == key.direction)
    }

    @Test func previewCameraFocusZoomAndPartFilter() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildPreviewEnvironmentTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        _ = try session.commands.run("project.new", json: JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path]))
        let build = MeshBuild(parts: [
            MeshBuildPart(name: "Body", shape: .box, position: Vec3(0, 0.5, 0), size: Vec3(1, 1, 1)),
            MeshBuildPart(name: "Head", shape: .sphere, parent: "Body", position: Vec3(0, 0.7, 0), size: Vec3(0.4, 0.4, 0.4)),
            MeshBuildPart(name: "Nose", shape: .sphere, parent: "Head", position: Vec3(0, 0, -0.2), size: Vec3(0.05, 0.05, 0.05)),
            MeshBuildPart(name: "Tail", shape: .box, position: Vec3(0, 0.5, 1), size: Vec3(0.1, 0.1, 1)),
        ])
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Figure", build: build))
        let assets = try #require(session.assets)
        let prefab = try #require(assets.prefab(AssetReference(id)))
        func scene(_ camera: MeshBuildPreviewCamera, views: [MeshBuildPreviewView] = [.threeQuarter]) throws -> MeshBuildPreviewScene {
            try MeshBuildPreviewScene(build: build, prefab: prefab, views: views, tileSize: 100, labels: false, highlight: [],
                                      animation: nil, time: nil, camera: camera) { handle in handle.assetReference.flatMap { assets.mesh($0) } }
        }

        // Focus on a part: the camera looks at its center from yaw / pitch, close enough to fill the picture.
        let head = Vec3(0, 1.2, 0)
        let front = try scene(MeshBuildPreviewCamera(yaw: 0, pitch: 0, focus: .part("Head")))
        let eye = front.views[0].view.eye
        #expect(abs(eye.x) < 1e-3 && abs(eye.y - head.y) < 0.02 && eye.z < -0.5, "from the front, level: \(eye)")
        #expect(length(eye - head) < 2.5, "framed on the head, not the whole figure: \(length(eye - head))")
        #expect(front.views[0].title.hasPrefix("Yaw 0° pitch 0°"), "\(front.views[0].title)")
        let side = try scene(MeshBuildPreviewCamera(yaw: 90, pitch: 30, distance: 2, focus: .part("Head")))
        let sideEye = side.views[0].view.eye
        #expect(abs(length(sideEye - head) - 2) < 0.03 && sideEye.x > 1.5 && sideEye.y > head.y + 0.9, "\(sideEye)")
        // A point, and zoom (orthographic views frame half the size).
        let point = try scene(MeshBuildPreviewCamera(focus: .point(Vec3(0, 1, 0)), parts: nil), views: [.front])
        let whole = try scene(MeshBuildPreviewCamera(), views: [.front])
        let zoomed = try scene(MeshBuildPreviewCamera(zoom: 2), views: [.front])
        func halfWidth(_ s: MeshBuildPreviewScene) -> Float { 1 / s.views[0].view.projection.c0.x }
        #expect(abs(halfWidth(zoomed) - halfWidth(whole) / 2) < 0.02 * halfWidth(whole), "\(halfWidth(zoomed)) \(halfWidth(whole))")
        #expect(halfWidth(point) < 0.25)
        #expect(throws: (any Error).self) { try scene(MeshBuildPreviewCamera(focus: .part("Wing"))) }

        // Only some parts: the head and its child keep their meshes, the rest don't (and aren't framed).
        let onlyHead = try scene(MeshBuildPreviewCamera(parts: ["Head"]))
        let drawn = onlyHead.parts.filter { onlyHead.world.get(MeshRenderer.self, for: $0.value) != nil }.keys.sorted()
        #expect(drawn == ["Head", "Nose"], "\(drawn)")
        #expect(onlyHead.lo.y > 0.9 && onlyHead.hi.z < 0.25, "\(onlyHead.lo) \(onlyHead.hi)")
        #expect(throws: (any Error).self) { try scene(MeshBuildPreviewCamera(parts: ["Wing"])) }

        // The tool's arguments: focus is a name or a point.
        let named = try JSONDecoder().decode(MeshBuildPreviewCommand.Arguments.self,
                                             from: Data(#"{"path": "Figure.meshbuild", "focus": "Head", "yaw": 35, "parts": ["Head"]}"#.utf8))
        #expect(named.focus == .part("Head") && named.yaw == 35 && named.parts == ["Head"])
        let pointed = try JSONDecoder().decode(MeshBuildPreviewCommand.Arguments.self, from: Data(#"{"focus": [0, 1.5, 0], "zoom": 3}"#.utf8))
        #expect(pointed.focus == .point(Vec3(0, 1.5, 0)) && pointed.zoom == 3)
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode(MeshBuildPreviewCommand.Arguments.self, from: Data(#"{"focus": [0, 1]}"#.utf8))
        }
    }

    @Test func meshBuilderViewCameraIsSetAbsolutelyAndKeptPerFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildPreviewEnvironmentTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        _ = try session.commands.run("project.new", json: JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path]))
        let build = MeshBuild(parts: [
            MeshBuildPart(name: "Body", shape: .box, position: Vec3(0, 0.5, 0), size: Vec3(1, 1, 1)),
            MeshBuildPart(name: "Head", shape: .sphere, position: Vec3(0, 1.2, 0), size: Vec3(0.4, 0.4, 0.4)),
        ])
        let first = try #require(session.createMeshBuildAsset(in: "", name: "First", build: build))
        let second = try #require(session.createMeshBuildAsset(in: "", name: "Second", build: build))
        // Headless: the tool needs the tab.
        #expect(throws: (any Error).self) { try session.commands.run("meshBuild.viewCamera", json: Data(#"{"path": "First.meshbuild"}"#.utf8)) }

        let workspace = MeshBuilderWorkspace(session: session)
        session.onOpenMeshBuild = { [unowned workspace] id in workspace.open(id) }
        let data = try session.commands.run("meshBuild.viewCamera", json: Data(#"{"path": "First.meshbuild", "focus": "Head", "yaw": 90, "pitch": 20}"#.utf8))
        let result = try JSONDecoder().decode(MeshBuildViewCameraCommand.Result.self, from: data)
        #expect(workspace.asset == first)
        #expect(abs(result.yaw - 90) < 0.01 && abs(result.pitch - 20) < 0.01, "\(result)")
        #expect(length(result.pivot - Vec3(0, 1.2, 0)) < 0.02 && result.distance < 1.5, "framed on the head: \(result)")
        #expect(result.eye.x > result.pivot.x + 0.3, "yaw 90 looks from +X: \(result.eye)")
        // Absolute distance and a point.
        try workspace.setCamera(yaw: 0, pitch: 0, distance: 3, focus: .point(Vec3(0, 1, 0)))
        let angles = workspace.cameraAngles
        #expect(abs(angles.yaw) < 0.01 && abs(angles.distance - 3) < 1e-4 && workspace.viewport.camera.eye.z < -2.9, "from the front")
        let kept = workspace.viewport.camera

        // Another file frames itself; going back brings the first file's view back.
        #expect(workspace.open(second))
        workspace.viewport.camera.yaw += 1
        #expect(workspace.open(first))
        #expect(workspace.viewport.camera == kept)
        workspace.close()
        #expect(workspace.open(first))
        #expect(workspace.viewport.camera == kept, "also after closing it")
    }
}
