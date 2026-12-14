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

// meshBuild.query, the spatial checks measured on the meshes, meshBuild.preview's diagnostic
// modes and sections (drawn on the CPU), and meshBuild.compare's 3/4 scores and colors. All
// headless.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
private func newProject(_ session: EditorSession) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildQueryTests-\(UUID().uuidString)")
    try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return folder.appendingPathComponent("Game")
}

private func box(_ name: String, _ position: Vec3, _ size: Vec3 = Vec3(1, 1, 1), parent: String = "", rotation: Vec3 = .zero) -> MeshBuildPart {
    MeshBuildPart(name: name, shape: .box, parent: parent, position: position, rotation: rotation, size: size)
}

private func warnings(_ parts: [MeshBuildPart]) -> [String] {
    MeshBuildCheck.spatial(MeshBuild(parts: parts)).warnings
}

private func close(_ a: Vec3, _ b: Vec3, _ tolerance: Float = 0.002) -> Bool { length(a - b) <= tolerance }

/// A 1 m table top on a 0.2 m leg and a ball (radius 0.25) sunk 5 cm into the top's right end.
private let table = MeshBuild(parts: [
    box("Leg", Vec3(0, 0.4, 0), Vec3(0.2, 0.8, 0.2)),
    box("Top", Vec3(0, 0.85, 0), Vec3(1, 0.1, 0.6)),
    MeshBuildPart(name: "Ball", shape: .sphere, position: Vec3(0.3, 1.1, 0), size: Vec3(0.5, 0.5, 0.5)),
])

@MainActor
@Suite struct MeshBuildQueryTests {
    // MARK: The engine's surface queries

    @Test func surfaceAnswersRaysClosestPointsSectionsAndGaps() throws {
        let surface = MeshBuildSurface(table)
        #expect(surface.parts.map(\.name) == ["Leg", "Top", "Ball"])
        let top = try #require(surface.index(of: "Top")), ball = try #require(surface.index(of: "Ball"))
        #expect(surface.isClosed(top) && surface.isClosed(ball))
        // Straight down through the ball and the top: four crossings, nearest first, entering then leaving.
        let hits = surface.raycast(from: Vec3(0.3, 3, 0), direction: Vec3(0, -1, 0))
        #expect(hits.map(\.name) == ["Ball", "Top", "Ball", "Top"], "\(hits.map(\.name))")
        #expect(abs(hits[0].point.y - 1.35) < 0.01 && hits[0].entering && !hits[2].entering)
        #expect(close(hits[1].point, Vec3(0.3, 0.9, 0)) && close(hits[1].normal, Vec3(0, 1, 0), 1e-4))
        // The closest point of the top to a point above its corner.
        let c = try #require(surface.closestPoint(to: Vec3(0.6, 1.2, 0.4), only: [top]))
        #expect(close(c.point, Vec3(0.5, 0.9, 0.3)) && abs(c.distance - length(Vec3(0.1, 0.3, 0.1))) < 1e-3)
        // The top seen from the front, at its middle: its front face at z = -0.3.
        let front = try #require(surface.surfacePoint(part: top, toViewer: Vec3(0, 0, -1)))
        #expect(close(front.point, Vec3(0, 0.85, -0.3)) && close(front.normal, Vec3(0, 0, -1), 1e-4))
        // A horizontal cut through the top: one closed rectangle 1 x 0.6.
        let cut = surface.section(axis: 1, at: 0.82, only: [top])
        #expect(cut.count == 1 && cut[0].closed == [true])
        #expect(close(cut[0].hi - cut[0].lo, Vec3(1, 0, 0.6)))
        #expect(cut[0].polylines[0].count == 4, "simplified to the corners: \(cut[0].polylines[0].count)")
        // The ball sinks 5 cm into the top.
        let p = surface.proximity(ball, top)
        #expect(p.crossing && p.distance == 0)
        #expect(p.depth > 0.02 && p.depth < 0.06, "\(p.depth)")
        #expect(p.insideA > 0 && p.insideA < 0.2, "\(p.insideA)")
        // The leg and the ball are apart: the gap is between the leg's top corner region and the ball's bottom.
        let leg = try #require(surface.index(of: "Leg"))
        let apart = surface.proximity(leg, ball)
        #expect(!apart.crossing && apart.distance > 0.05 && apart.depth == 0)
        // Topology: a box is closed and doesn't cross itself.
        #expect(surface.parts[top].mesh.selfIntersections().isEmpty)
        #expect(surface.parts[top].mesh.edgeReport().open == 0 && surface.parts[top].mesh.edgeReport().nonManifold == 0)
    }

    // MARK: meshBuild.query

    @Test func queryToolAnswersEachQuestion() throws {
        let session = makeSession()
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        let parts = try JSONSerialization.jsonObject(with: JSONEncoder().encode(table.parts))
        try call(session, "meshBuild.new", ["name": "Table", "build": ["parts": parts]])
        #expect(MeshBuildQueryCommand.isAvailable(in: session), "CPU only: no window needed")

        let rays = try call(session, "meshBuild.query", ["path": "Table.meshbuild",
                                                         "raycast": ["origin": [0.3, 3, 0], "direction": [0, -2, 0], "parts": ["Top"]]])
        let hits = try #require((rays["raycast"] as? [String: Any])?["hits"] as? [[String: Any]])
        #expect(hits.count == 2 && hits[0]["part"] as? String == "Top" && hits[0]["entering"] as? Bool == true)
        #expect(hits[0]["point"] as? [Double] == [0.3, 0.9, 0] && hits[0]["normal"] as? [Double] == [0, 1, 0], "\(hits[0])")
        #expect((rays["summary"] as? [String])?.first?.hasPrefix("raycast: 2 hits; first Top at [0.3, 0.9, 0]") == true, "\(rays["summary"] ?? "")")

        let points = try call(session, "meshBuild.query", ["path": "Table.meshbuild", "surfacePoints": [
            ["part": "Ball", "near": [0.3, 2, 0]],
            ["part": "Ball", "from": "front"],
            ["part": "Top", "from": "top", "at": [0.9, 0.1]],
            ["part": "Leg", "from": [0, 0, -1], "near": [5, 5, 0]],
        ]])
        let answers = try #require(points["surfacePoints"] as? [[String: Any]])
        #expect(answers.count == 4)
        let near = try #require((answers[0]["hit"] as? [String: Any])?["point"] as? [Double])
        #expect(abs(near[1] - 1.35) < 0.005 && abs(near[0] - 0.3) < 0.005, "the top of the ball: \(near)")
        let seen = try #require((answers[1]["hit"] as? [String: Any])?["point"] as? [Double])
        #expect(abs(seen[2] + 0.25) < 0.005 && abs(seen[1] - 1.1) < 0.005, "the ball's front: \(seen)")
        #expect((answers[2]["hit"] as? [String: Any])?["point"] as? [Double] == [0.4, 0.9, -0.24], "90% along x, 10% along z")
        #expect(answers[3]["hit"] == nil && (answers[3]["note"] as? String)?.contains("misses Leg") == true)

        let section = try call(session, "meshBuild.query", ["path": "Table.meshbuild", "section": ["axis": "y", "at": 0.82]])
        let cut = try #require(section["section"] as? [String: Any])
        #expect(cut["axes"] as? [String] == ["x", "z"])
        let cutParts = try #require(cut["parts"] as? [[String: Any]])
        #expect(cutParts.map { $0["part"] as? String } == ["Top"])
        #expect(cutParts[0]["size"] as? [Double] == [1, 0.6])
        let outline = try #require((cutParts[0]["outlines"] as? [[String: Any]])?.first)
        #expect(outline["closed"] as? Bool == true && abs((outline["area"] as? Double ?? 0) - 0.6) < 1e-3)

        let measure = try call(session, "meshBuild.query", ["path": "Table.meshbuild", "measure": ["a": "Leg", "b": "Top"]])
        let m = try #require(measure["measure"] as? [String: Any])
        #expect(m["distance"] as? Double == 0 && (m["depth"] as? Double ?? 0) < 0.002, "the leg stands against the top: \(m)")
        let gap = try call(session, "meshBuild.query", ["path": "Table.meshbuild", "measure": ["a": "Leg", "b": "Ball"]])
        #expect(((gap["summary"] as? [String])?.first ?? "").contains("m apart"), "\(gap["summary"] ?? "")")

        // Mistakes say what's wrong.
        #expect(throws: (any Error).self) { try call(session, "meshBuild.query", ["path": "Table.meshbuild"]) }
        #expect(throws: (any Error).self) {
            try call(session, "meshBuild.query", ["path": "Table.meshbuild", "surfacePoint": ["part": "Nope", "near": [0, 0, 0]]])
        }
        #expect(throws: (any Error).self) {
            try call(session, "meshBuild.query", ["path": "Table.meshbuild", "surfacePoint": ["part": "Top", "from": "under"]])
        }
    }

    /// `surfacePoint.at` from a side is [u, v] as seen, the order `attach.at` uses: [z, y] from the left or right.
    @Test func surfacePointFromASideUsesTheAsSeenOrderOfAttach() throws {
        let session = makeSession()
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        var parts = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(table.parts)) as? [Any])
        parts.append(["name": "Knob", "shape": "sphere", "parent": "Top", "size": [0.02, 0.02, 0.02],
                      "attach": ["to": "Top", "from": "right", "at": [0.9, 0.2]]])
        let created = try call(session, "meshBuild.new", ["name": "Table", "build": ["parts": parts]])
        let attached = try #require((created["attached"] as? [[String: Any]])?.first?["point"] as? [Double])
        // The top spans z -0.3…0.3 and y 0.8…0.9: 90% along z, 20% up, on its right face x = 0.5.
        #expect(attached == [0.5, 0.82, 0.24], "\(attached)")
        let answer = try call(session, "meshBuild.query", ["path": "Table.meshbuild", "surfacePoint": ["part": "Top", "from": "right", "at": [0.9, 0.2]]])
        let point = try #require(((answer["surfacePoints"] as? [[String: Any]])?.first?["hit"] as? [String: Any])?["point"] as? [Double])
        #expect(point == attached, "query and attach agree: \(point) vs \(attached)")
        let left = try call(session, "meshBuild.query", ["path": "Table.meshbuild", "surfacePoint": ["part": "Top", "from": "left", "at": [0.9, 0.2]]])
        #expect(((left["surfacePoints"] as? [[String: Any]])?.first?["hit"] as? [String: Any])?["point"] as? [Double] == [-0.5, 0.82, 0.24])
    }

    @Test func querySculptChildrenNameTheirSculpt() throws {
        let build = MeshBuild(parts: [
            MeshBuildPart(name: "Blob", shape: .sculpt, position: Vec3(0, 0.5, 0)),
            MeshBuildPart(name: "Core", shape: .sphere, parent: "Blob", size: Vec3(1, 1, 1)),
        ])
        let result = try MeshBuildQueryCommand.answer(.init(surfacePoint: .init(part: "Core", near: Vec3(0, 3, 0))), build: build)
        let hit = try #require(result.surfacePoints?.first?.hit)
        #expect(abs(hit.point.y - 1) < 0.02 && hit.part == "Core", "the sculpt's surface: \(hit.point)")
    }

    // MARK: Spatial checks on the meshes

    @Test func aRotatedPartsGapIsFoundOnItsTriangles() {
        // A block turned 45° about z beside the base's top edge: its box touches the edge, its surface stays 0.3 m off.
        let r = 0.3 * Float(2).squareRoot()
        let block = box("Block", Vec3(0.5 + r, 1 + r, 0), Vec3(0.6, 0.6, 0.6), rotation: Vec3(0, 0, 45))
        let w = warnings([box("Base", Vec3(0, 0.5, 0)), block])
        #expect(w.contains { $0.contains("part 'Block' floats") && $0.contains("nearest: 'Base', 0.3 m away") }, "\(w)")
        // Moved in until its face touches the edge: no warning.
        var touching = block
        touching.position -= Vec3(0.3, 0.3, 0) / Float(2).squareRoot()
        #expect(warnings([box("Base", Vec3(0, 0.5, 0)), touching]).isEmpty, "\(warnings([box("Base", Vec3(0, 0.5, 0)), touching]))")
    }

    @Test func partsSunkHalfwayIntoOthersAreReported() {
        // A hat centered on the head's top: half of it inside.
        let w = warnings([box("Head", Vec3(0, 0.5, 0)), box("Hat", Vec3(0, 1, 0), Vec3(0.5, 0.5, 0.5))])
        #expect(w.contains { $0.contains("part 'Hat' is half inside 'Head'") && $0.contains("move it about 0.25 m toward +y") }, "\(w)")
        // Resting on it, or slightly sunk (a join): nothing.
        #expect(warnings([box("Head", Vec3(0, 0.5, 0)), box("Hat", Vec3(0, 1.25, 0), Vec3(0.5, 0.5, 0.5))]).isEmpty)
        #expect(warnings([box("Head", Vec3(0, 0.5, 0)), box("Hat", Vec3(0, 1.2, 0), Vec3(0.5, 0.5, 0.5))]).isEmpty)
        // A child placed in its parent on purpose (a bulb in its shade), a sculpt's children and cages: nothing.
        #expect(warnings([box("Head", Vec3(0, 0.5, 0)), box("Hat", Vec3(0, 0.5, 0), Vec3(0.5, 0.5, 0.5), parent: "Head")]).isEmpty)
        #expect(warnings([MeshBuildPart(name: "Body", shape: .sculpt), box("Head", Vec3(0, 0.5, 0), parent: "Body"),
                          box("Hat", Vec3(0, 1, 0), Vec3(0.5, 0.5, 0.5), parent: "Body")]).isEmpty)
    }

    @Test func selfCrossingThinAndOpenMeshesAreReported() {
        // A lathe whose inner wall crosses the outer one.
        var pot = MeshBuildPart(name: "Pot", shape: .lathe)
        pot.profile = [Vec2(0, 0), Vec2(0.12, 0), Vec2(0.135, 0.015), Vec2(0.17, 0.25), Vec2(0.19, 0.29), Vec2(0.17, 0.29), Vec2(0.15, 0.04), Vec2(0, 0.04)]
        #expect(warnings([pot]).contains { $0.contains("part 'Pot' passes through itself") && $0.contains("profile crosses itself") })
        pot.profile![6] = Vec2(0.13, 0.04)
        #expect(warnings([pot]).isEmpty)
        // A sheet 0.05 mm thick.
        let sheet = warnings([box("Sheet", Vec3(0, 0.000025, 0), Vec3(1, 0.00005, 1))])
        #expect(sheet.contains { $0.contains("part 'Sheet' has a wall only 0.001 m or less thick") }, "\(sheet)")
        // A cage cube with a face left out, and one with an edge of three faces.
        var cage = MeshBuildPart(name: "Shell", shape: .cage, position: Vec3(0, 0.5, 0))
        cage.points = [Vec3(-0.5, -0.5, -0.5), Vec3(0.5, -0.5, -0.5), Vec3(0.5, -0.5, 0.5), Vec3(-0.5, -0.5, 0.5),
                       Vec3(-0.5, 0.5, -0.5), Vec3(0.5, 0.5, -0.5), Vec3(0.5, 0.5, 0.5), Vec3(-0.5, 0.5, 0.5)]
        cage.faces = [[1, 2, 3, 0], [7, 6, 5, 4], [4, 5, 1, 0], [5, 6, 2, 1], [6, 7, 3, 2], [7, 4, 0, 3]]
        cage.levels = 1
        func cageWarnings(_ part: MeshBuildPart) -> [String] { warnings([part]).filter { $0.contains("cage") || $0.contains("Shell") } }
        #expect(cageWarnings(cage).isEmpty, "\(cageWarnings(cage))")
        var open = cage
        open.faces!.removeLast()
        let hole = cageWarnings(open)
        #expect(hole.contains { $0.contains("cage 'Shell' has one hole the size of a face") && $0.contains("add the face [0, 3, 7, 4]") }, "\(hole)")
        var fin = cage
        fin.points!.append(Vec3(0, 1.2, 0))
        fin.faces!.append([4, 5, 8])
        #expect(cageWarnings(fin).contains { $0.contains("cage 'Shell' has 1 edge shared by three or more faces (points 4-5)") }, "\(cageWarnings(fin))")
    }

    // MARK: meshBuild.preview's diagnostic modes

    @Test func previewModesAndSectionsDrawOnTheCPU() throws {
        let session = makeSession()
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        // A red box with a box hidden inside it.
        var outer = box("Outer", Vec3(0, 0.5, 0))
        outer.color = Vec3(0.8, 0.1, 0.1)
        let build = MeshBuild(parts: [outer, box("Inner", Vec3(0, 0.5, 0), Vec3(0.4, 0.4, 0.4))])
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Boxes", build: build))
        let assets = try #require(session.assets)
        let prefab = try #require(assets.prefab(AssetReference(id)))
        let meshes: (MeshHandle) -> MeshGeometry? = { handle in handle.assetReference.flatMap { assets.mesh($0) } ?? MeshGeometry.builtin(handle) }
        let scene = try MeshBuildPreviewScene(build: build, prefab: prefab, views: [.front, .top], tileSize: 128, labels: false, highlight: [],
                                              animation: nil, time: nil, meshes: meshes)
        func pixel(_ image: Image, _ x: Int, _ y: Int) -> SIMD3<Int> {
            let k = (y * image.width + x) * 4
            return SIMD3(Int(image.pixels[k]), Int(image.pixels[k + 1]), Int(image.pixels[k + 2]))
        }
        // Normals: the front face (normal -z) is (127, 127, 0); the top face seen from above (+y) is (127, 255, 127).
        let normals = try MeshBuildPreviewRaster(scene: scene, build: build, mode: .normals, section: nil, highlight: [], meshes: meshes).render()
        #expect(normals.count == 2 && normals[0].width == 128)
        let n0 = pixel(normals[0], 64, 64), n1 = pixel(normals[1], 64, 64)
        #expect(abs(n0.x - 128) < 3 && abs(n0.y - 128) < 3 && n0.z < 3, "\(n0)")
        #expect(abs(n1.x - 128) < 3 && n1.y > 252 && abs(n1.z - 128) < 3, "\(n1)")
        // Shaded (the CPU's flat shading): the red box; cut in half along z, the cut shows (hatched, lighter).
        let shaded = try MeshBuildPreviewRaster(scene: scene, build: build, mode: .shaded, section: nil, highlight: [], meshes: meshes).render()
        let s0 = pixel(shaded[0], 64, 64)
        #expect(s0.x > 2 * s0.y && s0.x > 60, "red: \(s0)")
        let cut = try MeshBuildPreviewRaster(scene: scene, build: build, mode: .shaded, section: MeshBuildPreviewSection(axis: .z, at: 0),
                                             highlight: [], meshes: meshes).render()
        // In the middle: the inner box (gray), cut too; near the edge: the outer box's inside, hatched.
        let middle = pixel(cut[0], 64, 64), edge = (0..<6).map { pixel(cut[0], 30 + $0, 40) }
        #expect(abs(middle.x - middle.y) < 40, "the inner box, gray: \(middle)")
        #expect(Set(edge.map(\.x)).count > 1, "hatched: \(edge)")
        // X-ray: the inner box shows through (more layers in the middle than at the edge).
        let xray = try MeshBuildPreviewRaster(scene: scene, build: build, mode: .xray, section: nil, highlight: [], meshes: meshes).render()
        #expect(pixel(xray[0], 64, 64) != pixel(xray[0], 30, 40))
        // Density: a caption range; wireframe: dark edge lines over the faces.
        let density = try MeshBuildPreviewRaster(scene: scene, build: build, mode: .density, section: nil, highlight: [], meshes: meshes)
        #expect(density.caption.hasPrefix("triangles/m²: blue"))
        let wire = try MeshBuildPreviewRaster(scene: scene, build: build, mode: .wireframe, section: nil, highlight: [], meshes: meshes).render()
        #expect((20..<108).contains { y in pixel(wire[0], 64, y).x < 60 }, "a horizontal edge or diagonal crosses the middle column")

        // The tool: diagnostic modes and sections run headless, the section's numbers come back.
        let result = try call(session, "meshBuild.preview", ["path": "Boxes.meshbuild", "mode": "xray", "size": 96,
                                                             "section": ["axis": "y", "at": 0.5]])
        #expect(result["renderer"] as? String == "cpu" && result["mode"] as? String == "xray")
        #expect(result["views"] as? [String] == ["top", "threeQuarter"], "the view facing the cut and the 3/4")
        let section = try #require(result["section"] as? [String: Any])
        #expect(section["size"] as? [Double] == [1, 1])
        #expect((result["summary"] as? String)?.contains("cut at y=0.5: 1 m along x, 1 m along z") == true, "\(result["summary"] ?? "")")
        #expect(throws: (any Error).self) {
            try call(session, "meshBuild.preview", ["path": "Boxes.meshbuild", "section": ["axis": "y", "at": 0.5, "keep": "left"]])
        }
    }

    // MARK: meshBuild.compare: the 3/4 view and colors

    @Test func comparePerspScoresTheThreeQuarterView() throws {
        let session = makeSession()
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        let build = MeshBuild(parts: [box("Body", Vec3(0, 0.5, 0), Vec3(0.6, 1, 0.4)), box("Arm", Vec3(0.45, 0.7, 0), Vec3(0.3, 0.1, 0.1))])
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Figure", build: build))
        let assets = try #require(session.assets)
        let prefab = try #require(assets.prefab(AssetReference(id)))
        let meshes: (MeshHandle) -> MeshGeometry? = { handle in handle.assetReference.flatMap { assets.mesh($0) } ?? MeshGeometry.builtin(handle) }
        // The reference: the model's own 3/4 silhouette without the arm, drawn twice as big, dark on white.
        let scene = try MeshBuildPreviewScene(build: MeshBuild(parts: [build.parts[0]]), prefab: prefab, views: [.threeQuarter], tileSize: 320,
                                              labels: false, highlight: [], animation: nil, time: nil, meshes: meshes)
        let labels = PreviewProjector.labels(scene.labeledMeshes(meshes: meshes).filter { $0.name == "Body" }, view: scene.views[0].view,
                                             size: 320, perspective: true)
        var pixels = [UInt8](repeating: 255, count: 640 * 640 * 4)
        for y in 0..<640 {
            for x in 0..<640 where labels[(y / 2) * 320 + x / 2] >= 0 {
                let k = (y * 640 + x) * 4
                pixels[k] = 60; pixels[k + 1] = 60; pixels[k + 2] = 70
            }
        }
        let refs = root.appendingPathComponent("Assets/Refs")
        try FileManager.default.createDirectory(at: refs, withIntermediateDirectories: true)
        try Image(width: 640, height: 640, pixels: pixels).writePNG(to: refs.appendingPathComponent("persp.png"))

        let result = try call(session, "meshBuild.compare", ["path": "Figure.meshbuild", "references": ["persp": "Refs/persp.png"]])
        let views = try #require(result["views"] as? [[String: Any]])
        #expect(views.count == 1 && views[0]["view"] as? String == "persp")
        let iou = try #require(views[0]["iou"] as? Double)
        #expect(iou > 0.7 && iou < 0.98, "the arm is extra: \(iou)")
        let issues = try #require(views[0]["issues"] as? [String])
        #expect(issues.contains { $0.hasPrefix("persp: extra area") && $0.contains("drawn by Arm") }, "\(issues)")
        #expect(result["score"] as? Double == iou, "the 3/4 view counts in the mean")
        let tiles = try #require(views[0]["tiles"] as? [String: Any])
        #expect(tiles["difference"] != nil && tiles["render"] == nil, "headless: no render")
    }

    @Test func colorsAreComparedInOKLabPerPart() {
        // A 4 x 4 render: the left half part 0 (mid gray), the right half part 1 (pure red); the reference is all mid gray.
        let n = 16
        var render = [UInt8](repeating: 255, count: n * n * 4), reference = [UInt8](repeating: 255, count: n * n * 4)
        var labels = [Int32](repeating: -1, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                let k = (y * n + x) * 4
                labels[y * n + x] = x < n / 2 ? 0 : 1
                let red = x >= n / 2
                render[k] = red ? 200 : 128; render[k + 1] = red ? 40 : 128; render[k + 2] = red ? 40 : 128
                reference[k] = 128; reference[k + 1] = 128; reference[k + 2] = 128
            }
        }
        let subject = MeshBuildReferenceSubject(image: Image(width: n, height: n, pixels: reference), mask: [Bool](repeating: true, count: n * n),
                                                box: (0, 0, n - 1, n - 1), keyedBy: "alpha")
        let colors = MeshBuildColorComparison.compare(render: Image(width: n, height: n, pixels: render), labels: labels, names: ["Gray", "Red"],
                                                      subject: subject, referencePixel: { ($0, $1) },
                                                      colors: ["Red": Vec3(1, 0.2, 0.2)])
        #expect(colors.map(\.part) == ["Red", "Gray"], "worst first: \(colors)")
        #expect(colors[0].deltaE > 0.15 && colors[1].deltaE < 0.01)
        #expect(colors[0].model == "#c82828" && colors[0].reference == "#808080")
        let suggestion = colors[0].suggestion ?? .zero
        #expect(suggestion.x < 1 && suggestion.y > 0.2 && abs(suggestion.y - suggestion.z) < 0.01, "toward gray: \(suggestion)")
        let issues = MeshBuildColorComparison.issues(colors, view: "front")
        #expect(issues.count == 1 && issues[0].hasPrefix("front: 'Red' color is off (OKLab ΔE") && issues[0].contains("more saturated")
                && issues[0].contains("redder") && issues[0].contains("try color ["), "\(issues)")
    }
}
