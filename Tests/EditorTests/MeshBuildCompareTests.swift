import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineUI

// `meshBuild.compare` (MeshBuildCompare.swift, MeshBuildSilhouette.swift): silhouettes measured
// on the CPU, reference subjects (alpha or a backdrop color), alignment, scores and the issues in
// words; and the UI tools driving the Mesh Builder's own view (`viewport: "meshBuilder"`, held
// drags, Esc to cancel).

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
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildCompareTests-\(UUID().uuidString)")
    try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return folder.appendingPathComponent("Game")
}

/// A mug: a tapered body (radius 0.04 at the bottom, 0.046 at the top, 0.1 tall) and a ring
/// handle on the -x side (the image's right in the front view), as `MeshBuildCompareTests`
/// builds it.
private enum MeshBuildCompareTestsMug {
    static let height: Float = 0.1, bottom: Float = 0.04, top: Float = 0.046
    static let handle = (x: Float(-0.052), y: Float(0.051), major: Float(0.026), tube: Float(0.007))

    /// The front view's silhouette, 2000 px per meter, on white (or transparent) with the ground at y = 260.
    static func front(transparent: Bool = false) -> Image {
        draw(width: 400, height: 300, transparent: transparent) { x, y in
            let wx = -(x - 200) / 2000, wy = (260 - y) / 2000
            if wy >= 0, wy <= height, abs(wx) <= bottom + (top - bottom) * wy / height { return true }
            let d = hypotf(wx - handle.x, wy - handle.y)
            return abs(d - handle.major) <= handle.tube && wx < 0
        }
    }

    static func draw(width: Int, height: Int, transparent: Bool, inside: (Float, Float) -> Bool) -> Image {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let k = (y * width + x) * 4
                if inside(Float(x) + 0.5, Float(y) + 0.5) {
                    pixels[k] = 70; pixels[k + 1] = 72; pixels[k + 2] = 86
                } else if transparent {
                    pixels[k + 3] = 0
                }
            }
        }
        return Image(width: width, height: height, pixels: pixels)
    }

    static func parts(handleX: Float = handle.x, bodyHeight: Float = height) -> [[String: Any]] {
        [
            ["name": "Body", "shape": "lathe", "profile": [[0, 0], [bottom, 0], [top, bodyHeight]], "wall": 0.004],
            ["name": "Handle", "shape": "torus", "position": [handleX, handle.y, 0], "rotation": [90, 0, 0],
             "size": [2 * (handle.major + handle.tube), 2 * handle.tube, 2 * (handle.major + handle.tube)]],
        ]
    }
}

@MainActor
@Suite struct MeshBuildCompareTests {
    // MARK: Silhouettes

    @Test func masksRasterizeTrianglesAndOpenAwaySlivers() {
        var mask = SilhouetteMask(width: 10, height: 10)
        mask.fillTriangle(Vec2(0, 0), Vec2(10, 0), Vec2(0, 10))  // half the square, either winding
        #expect(mask.count == 55, "cell centers on the diagonal count")
        var other = SilhouetteMask(width: 10, height: 10)
        other.fillTriangle(Vec2(0, 10), Vec2(10, 0), Vec2(0, 0))
        #expect(other == mask)
        #expect(mask.intersectionCount(mask) == mask.unionCount(mask))
        let box = mask.box
        #expect(box?.x0 == 0 && box?.y0 == 0 && box?.x1 == 9 && box?.y1 == 9)
        // A two-cell strip vanishes when opened; a blob stays.
        var strip = SilhouetteMask(width: 12, height: 12)
        for j in 0..<12 { strip[3, j] = true; strip[4, j] = true }
        for j in 6..<11 { for i in 6..<11 { strip[i, j] = true } }
        let opened = strip.opened()
        #expect(opened.count == 25 && !opened[3, 5])
        #expect(strip.components().count == 2)
    }

    @Test func referenceSubjectsComeFromAlphaOrTheBackdrop() throws {
        let white = try MeshBuildReferenceSubject.extract(MeshBuildCompareTestsMug.front())
        #expect(white.keyedBy == "background #ffffff")
        // The body's bottom is at y 260 (exclusive), its top 200 px higher; the handle reaches furthest right.
        #expect(white.box.y1 == 259 && white.box.y0 == 60, "\(white.box)")
        #expect(white.box.x1 > 360 && white.box.x0 < 112)
        let clear = try MeshBuildReferenceSubject.extract(MeshBuildCompareTestsMug.front(transparent: true))
        #expect(clear.keyedBy == "alpha" && clear.box == white.box)
        // A backdrop given by color; specks far smaller than the subject are dropped.
        var speckled = MeshBuildCompareTestsMug.front()
        let k = (5 * 400 + 5) * 4
        speckled.pixels[k] = 0; speckled.pixels[k + 1] = 0; speckled.pixels[k + 2] = 0
        let keyed = try MeshBuildReferenceSubject.extract(speckled, background: Vec3(1, 1, 1))
        #expect(keyed.box == white.box)
        // An image with nothing on it, or nothing but subject, says what to do.
        let blank = Image(width: 20, height: 20, pixels: [UInt8](repeating: 255, count: 1600))
        #expect(throws: (any Error).self) { try MeshBuildReferenceSubject.extract(blank) }
    }

    @Test func alignmentFitsHeightOrUsesTheRealSize() throws {
        let subject = try MeshBuildReferenceSubject.extract(MeshBuildCompareTestsMug.front())
        let view = try #require(SilhouetteView(.front))
        #expect(view.right == Vec3(-1, 0, 0), "+x is on the front view's left")
        // A model 0.09 tall: fitted, the reference's 200 px are 0.09 m; with the real 0.1 m they are 0.1 m.
        let fitted = SilhouetteAlignment.align(subject, modelLo: Vec2(-0.05, 0), modelHi: Vec2(0.05, 0.09), view: view,
                                               known: (nil, nil), fit: "height")
        #expect(abs(fitted.scale * 200 - 0.09) < 1e-5)
        let real = SilhouetteAlignment.align(subject, modelLo: Vec2(-0.05, 0), modelHi: Vec2(0.05, 0.09), view: view,
                                             known: (nil, 0.1), fit: "height")
        #expect(abs(real.scale * 200 - 0.1) < 1e-5 && real.how.contains("real size"))
        // The subject's bottom stands on the model's bottom; centers meet.
        let (lo, hi) = real.planeBox(subject)
        #expect(abs(lo.y) < 1e-5 && abs((lo.x + hi.x) / 2) < 1e-5)
        #expect(MeshBuildReferenceSize(width: 1, height: 2, depth: 3).known(in: try #require(SilhouetteView(.top))) == (1, 3))
    }

    // MARK: The tool

    @Test func compareScoresAMugAndSaysWhatToFix() throws {
        let session = makeSession()
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        let refs = root.appendingPathComponent("Assets/Refs")
        try FileManager.default.createDirectory(at: refs, withIntermediateDirectories: true)
        try MeshBuildCompareTestsMug.front().writePNG(to: refs.appendingPathComponent("mug.png"))
        try call(session, "meshBuild.new", ["name": "Mug"])
        try call(session, "meshBuild.set", ["path": "Mug.meshbuild", "build": ["parts": MeshBuildCompareTestsMug.parts()]])

        // Right: a near-perfect score, headless (no render tiles), with part boxes and a profile.
        var result = try call(session, "meshBuild.compare", ["path": "Mug.meshbuild", "reference": "Refs/mug.png",
                                                             "referenceSize": ["height": 0.1]])
        let score = try #require(result["score"] as? Double)
        #expect(score > 0.95, "\(result["feedback"] ?? "")")
        #expect(result["rendered"] as? Bool == false)
        let image = try #require(result["image"] as? [String: Any])
        #expect(image["width"] as? Int == 320 && image["height"] as? Int == 320, "a difference tile")
        var views = try #require(result["views"] as? [[String: Any]])
        #expect(views.count == 1 && views[0]["view"] as? String == "front")
        let parts = try #require(views[0]["parts"] as? [[String: Any]])
        #expect(Set(parts.compactMap { $0["name"] as? String }) == ["Body", "Handle"])
        let handleBox = try #require(parts.first { $0["name"] as? String == "Handle" }?["box"] as? [Int])
        let bodyBox = try #require(parts.first { $0["name"] as? String == "Body" }?["box"] as? [Int])
        #expect(handleBox[0] > bodyBox[0], "the handle (-x) is on the image's right")
        #expect((views[0]["profile"] as? String)?.contains("width along x") == true)

        // The handle on the wrong side: the first thing said is that the model is mirrored, and where the handle belongs.
        try call(session, "meshBuild.set", ["path": "Mug.meshbuild",
                                            "build": ["parts": MeshBuildCompareTestsMug.parts(handleX: 0.052)]])
        result = try call(session, "meshBuild.compare", ["path": "Mug.meshbuild", "reference": "Refs/mug.png", "layout": "sideBySide"])
        let summary = try #require(result["summary"] as? String)
        #expect(summary.contains("Fix first: front: the model looks mirrored left-right"), "\(summary)")
        #expect(summary.contains("mirror across x = 0: Handle at x 0.0") && summary.contains("m belongs at x -0.0"), "\(summary)")
        #expect((result["score"] as? Double ?? 1) < 0.8)
        views = try #require(result["views"] as? [[String: Any]])
        let tiles = try #require(views[0]["tiles"] as? [String: Any])
        #expect(tiles["reference"] as? [Int] == [0, 0, 320, 320] && tiles["difference"] as? [Int] == [322, 0, 320, 320])

        // Too short, with the real size: the top edge, and the bands under it, say by how much.
        try call(session, "meshBuild.set", ["path": "Mug.meshbuild",
                                            "build": ["parts": MeshBuildCompareTestsMug.parts(bodyHeight: 0.08)]])
        result = try call(session, "meshBuild.compare", ["path": "Mug.meshbuild", "reference": "Refs/mug.png",
                                                         "referenceSize": ["height": 0.1]])
        let feedback = try #require(result["feedback"] as? [String])
        #expect(feedback.contains { $0.contains("the model's top is at y 0.08") && $0.contains("the reference's at y 0.1") && $0.contains("m short)") },
                "\(feedback)")
        #expect(feedback.contains { $0.hasPrefix("front: model has nothing at y") || $0.contains("narrower at y") }, "\(feedback)")

        // Errors: no reference, a missing file, a path outside the project, a bad fit.
        #expect(throws: (any Error).self) { try call(session, "meshBuild.compare", ["path": "Mug.meshbuild"]) }
        #expect(throws: (any Error).self) { try call(session, "meshBuild.compare", ["path": "Mug.meshbuild", "reference": "Refs/nope.png"]) }
        #expect(throws: (any Error).self) { try call(session, "meshBuild.compare", ["path": "Mug.meshbuild", "reference": "../../etc/x.png"]) }
        #expect(throws: (any Error).self) {
            try call(session, "meshBuild.compare", ["path": "Mug.meshbuild", "reference": "Refs/mug.png", "fit": "depth"])
        }
        #expect(MeshBuildCompareCommand.isAvailable(in: session), "scores need no window")
    }

    // MARK: UI tools in the Mesh Builder's view

    @Test func uiToolsClickDragAndCancelInTheMeshBuilderView() throws {
        let app = EditorApp(options: EditorOptions(deterministic: true))
        app.setupWithoutWindow(size: Vec2(1600, 1000), scale: 1)
        let session = app.session
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        try call(session, "meshBuild.new", ["name": "Blocks"])
        try call(session, "meshBuild.set", ["path": "Blocks.meshbuild", "build": ["parts": [
            ["name": "Base", "shape": "box", "position": [0, 0.25, 0], "size": [1, 0.5, 1]],
            ["name": "Post", "shape": "box", "position": [0.8, 0.5, 0], "size": [0.2, 1, 0.2]],
        ]]])
        let workspace = try #require(app.builderWorkspace(MeshBuilderWorkspace.self))
        // Without a window the app isn't connected to the session's "open" (a project opened through the app is): open it directly.
        let id = try #require(session.assets?.id(forPath: "Blocks.meshbuild"))
        #expect(workspace.open(id))
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(app.builderViewportIDs.contains("meshBuilder"))

        // Where a world point is in the view, in points from its top-left.
        func local(_ p: Vec3) throws -> Vec2 {
            let rect = try app.revealViewport("meshBuilder")
            let view = workspace.viewport.view(aspect: rect.width / rect.height)
            return try #require(ViewportProjection(view, size: Vec2(rect.width, rect.height)).project(p))
        }
        func point(_ p: Vec2) -> [Float] { [p.x, p.y] }
        func postPosition() -> Vec3? { session.assets?.meshBuild(of: workspace.asset!)?.parts.first { $0.name == "Post" }?.position }

        // A click on the post selects it (the form follows).
        let clicked = try call(session, "ui.click", ["viewport": "meshBuilder", "point": point(try local(Vec3(0.8, 0.7, 0)))])
        #expect(clicked["viewportName"] as? String == "meshBuilder")
        #expect(workspace.builder?.selectedPart == "Post")

        // Zooming moves the camera in.
        let distance = workspace.viewport.camera.distance
        try call(session, "ui.scroll", ["viewport": "meshBuilder", "dy": 50])
        #expect(workspace.viewport.camera.distance < distance * 0.7)

        // A held drag of the gizmo's center, cancelled with Esc: the post goes back, nothing is written.
        let center = try local(Vec3(0.8, 0.5, 0))
        let before = try #require(postPosition())
        let held = try call(session, "ui.drag", ["from": ["viewport": "meshBuilder", "point": point(center)],
                                                 "to": ["point": point(center + Vec2(60, 0))], "release": false])
        #expect(held["held"] as? Bool == true)
        #expect(workspace.transformTool?.isDragging == true)
        try call(session, "ui.key", ["keys": ["escape"]])
        #expect(workspace.transformTool?.isDragging != true)
        #expect(app.heldViewportPointer == nil, "Esc lets go of the held button too")
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(postPosition() == before)
        #expect(workspace.builder?.selectedPart == "Post", "letting go after a cancel doesn't pick")

        // The same drag released moves the post, written to the file as one undo step.
        try call(session, "ui.click", ["viewport": "meshBuilder", "point": point(try local(Vec3(0.8, 0.7, 0)))])
        #expect(workspace.builder?.selectedPart == "Post")
        let start = try local(Vec3(0.8, 0.5, 0))
        let depth = session.undo.undoDepth
        try call(session, "ui.drag", ["from": ["viewport": "meshBuilder", "point": point(start)], "to": ["point": point(start + Vec2(60, 0))]])
        workspace.update(input: nil, dt: 1.0 / 60)
        let after = try #require(postPosition())
        #expect(length(after - before) > 0.05, "\(before) → \(after)")
        #expect(session.undo.undoDepth == depth + 1)

        // Unknown views and points outside the view are refused.
        #expect(throws: (any Error).self) { try call(session, "ui.click", ["viewport": "nowhere"]) }
        #expect(throws: (any Error).self) { try call(session, "ui.click", ["viewport": "meshBuilder", "point": [-5, 10]]) }
    }
}
