import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineMeshBuild
@testable import EngineUI

// The Mesh Builder's relation rows and drags (MeshBuildRelationEdits.swift,
// MeshBuilderView+Relations.swift, MeshBuilderWorkspace+Relations.swift): an attached part
// dragged over its target, Detach, anchors and the include picker's loop exclusion.

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
private func newProject(_ session: EditorSession) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildRelationsUITests-\(UUID().uuidString)")
    try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return folder.appendingPathComponent("Game")
}

private func near(_ a: Vec3, _ b: Vec3, _ tolerance: Float = 1e-3) -> Bool { length(a - b) <= tolerance }

/// A 1 x 0.5 x 1 base on the ground and a small post attached on its top.
private func baseAndPost(_ attach: MeshBuildAttach) -> MeshBuild {
    var post = MeshBuildPart(name: "Post", shape: .box, size: Vec3(0.2, 0.2, 0.2))
    post.attach = attach
    return MeshBuild(parts: [MeshBuildPart(name: "Base", shape: .box, position: Vec3(0, 0.25, 0), size: Vec3(1, 0.5, 1)), post])
}

private func surface(of name: String, in build: MeshBuild) throws -> MeshSurfaceBVH {
    let placed = try #require(build.placedParts().first { $0.name == name })
    let geometry = try #require(placed.geometry)
    return try #require(MeshSurfaceBVH(geometry, matrix: placed.matrix))
}

private func start(_ build: MeshBuild, _ part: String, anchored: Bool = false) throws -> MeshBuildRelationEdits.AttachDragStart {
    let report = try #require(build.expansion().attached.first { $0.part == part })
    let attach = try #require(build.parts.first { $0.name == part }?.attach)
    return .init(attach: attach, point: report.point, normal: report.normal, center: report.position, anchored: anchored)
}

@Suite struct MeshBuildRelationEditTests {
    @Test func draggingOverTheTopWritesAtAndOffset() throws {
        let build = baseAndPost(MeshBuildAttach(to: "Base", offset: 0.1))
        let s = try start(build, "Post")
        #expect(near(s.center, Vec3(0, 0.6, 0)), "\(s.center)")
        let base = try surface(of: "Base", in: build)

        // Sideways: the point slides over the top; u is x, v is z seen from above.
        let slid = try #require(MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(0.25, 0, 0.1), target: base))
        #expect(slid.attach.at == .fractions(Vec2(0.75, 0.6)), "\(String(describing: slid.attach.at))")
        #expect(slid.attach.offset == 0.1 && near(slid.point, Vec3(0.25, 0.5, 0.1)) && near(slid.center, Vec3(0.25, 0.6, 0.1)))
        #expect(slid.turn == .identity)

        // Up along the normal: the offset grows, the spot stays.
        let raised = try #require(MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(0, 0.05, 0), target: base))
        #expect(raised.attach.offset == 0.15 && raised.attach.at == .fractions(Vec2(0.5, 0.5)) && near(raised.center, Vec3(0, 0.65, 0)))

        // The build agrees with where the drag showed it.
        var edited = build
        edited.parts[1].attach = slid.attach
        let placed = try #require(edited.expansion().attached.first { $0.part == "Post" })
        #expect(near(placed.position, slid.center), "\(placed.position) vs \(slid.center)")

        // Far off the side: clamped to the edge (or kept where it last met the target).
        if let edge = MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(3, 0, 0), target: base),
           case .fractions(let uv)? = edge.attach.at {
            #expect(uv.x == 1)
        }
    }

    @Test func sideAttachmentsNearPointsAndAnchors() throws {
        // From the right: the drag across is z and y; out along +X is the offset.
        var build = baseAndPost(MeshBuildAttach(to: "Base", from: .named("right")))
        var s = try start(build, "Post")
        #expect(near(s.normal, Vec3(1, 0, 0)))
        let base = try surface(of: "Base", in: build)
        var r = try #require(MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(0.02, 0.1, -0.2), target: base))
        #expect(r.attach.at == .fractions(Vec2(0.3, 0.7)) && r.attach.offset == 0.02, "\(r.attach)")
        #expect(near(r.point, Vec3(0.5, 0.35, -0.2)))

        // `near` alone: the closest surface point to the slid one becomes `near`.
        build = baseAndPost(MeshBuildAttach(to: "Base", near: Vec3(0, 0.6, 0)))
        s = try start(build, "Post")
        r = try #require(MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(0.2, 0, 0), target: base))
        #expect(r.attach.from == nil && near(r.attach.near ?? .zero, Vec3(0.2, 0.5, 0)) && near(r.center, Vec3(0.2, 0.5, 0)))

        // An anchor keeps its anchor: only the offset moves.
        build = baseAndPost(MeshBuildAttach(to: "Base.Corner"))
        build.parts[0].anchors = ["Corner": MeshBuildAnchor(position: Vec3(0.5, 0.25, 0.5), normal: Vec3(0, 1, 0))]
        s = try start(build, "Post", anchored: true)
        r = try #require(MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(0.3, 0.04, 0), target: nil))
        #expect(r.attach.to == "Base.Corner" && r.attach.at == nil && r.attach.offset == 0.04 && near(r.center, Vec3(0.5, 0.54, 0.5)))
        #expect(MeshBuildRelationEdits.target(of: build.parts[1], in: ["Base", "Post"]) == ("Base", "Corner"))
    }

    @Test func alignedPartsTurnWithTheSurfaceAndRotateInTheirFrame() throws {
        var sphere = MeshBuildPart(name: "Ball", shape: .sphere, position: Vec3(0, 1, 0), size: Vec3(1, 1, 1))
        sphere.segments = 48
        var pin = MeshBuildPart(name: "Pin", shape: .cylinder, size: Vec3(0.05, 0.2, 0.05))
        pin.attach = MeshBuildAttach(to: "Ball", from: .named("front"), align: "normal")
        let build = MeshBuild(parts: [sphere, pin])
        let s = try start(build, "Pin")
        let ball = try surface(of: "Ball", in: build)
        let r = try #require(MeshBuildRelationEdits.dragAttached(s, to: s.center + Vec3(0.3, 0, 0), target: ball))
        #expect(abs(r.normal.x) > 0.2, "the normal tilts toward +x: \(r.normal)")
        // The turn takes the pin's axis from the old normal to the new one.
        #expect(near(r.turn * s.normal, r.normal, 0.02))

        // Rotation is written in the turned frame: a 45° spin about the normal reads [0, 45, 0].
        let n = normalize(Vec3(0.3, 0.2, -1))
        let world = MeshBuildRelationEdits.arc(Vec3(0, 1, 0), n) * Quat(eulerDegrees: Vec3(0, 45, 0))
        let written = MeshBuildRelationEdits.alignedRotation(world: world, normal: n, axis: nil)
        #expect(near(written, Vec3(0, 45, 0), 0.05), "\(written)")
    }

    @Test func detachKeepsThePlace() throws {
        var build = baseAndPost(MeshBuildAttach(to: "Base", at: .fractions(Vec2(0.8, 0.2)), align: "normal", flush: true))
        build.parts[1].rotation = Vec3(0, 30, 0)
        let expansion = build.expansion()
        let report = try #require(expansion.attached.first { $0.part == "Post" })
        let placed = try #require(expansion.build.parts.first { $0.name == "Post" })
        let detached = MeshBuildRelationEdits.detached(build.parts[1], attachment: report)
        #expect(detached.attach == nil && detached.position == report.position && detached.rotation == report.rotation)
        build.parts[1] = detached
        let after = try #require(build.expansion().build.parts.first { $0.name == "Post" })
        #expect(near(after.position, placed.position) && near(after.rotation, placed.rotation, 0.01))
    }

    @Test func anchorsAddRemoveAndRename() {
        var lid = MeshBuildPart(name: "Lid", shape: .cylinder)
        #expect(MeshBuildRelationEdits.addAnchor(MeshBuildAnchor(position: Vec3(0, 0.5, 0)), to: &lid) == "Anchor")
        #expect(MeshBuildRelationEdits.addAnchor(MeshBuildAnchor(position: Vec3(0.5, 0, 0)), to: &lid) == "Anchor 2")
        #expect(MeshBuildRelationEdits.anchorNames(of: lid) == ["Anchor", "Anchor 2"])
        var knob = MeshBuildPart(name: "Knob", shape: .sphere, parent: "Lid")
        knob.attach = MeshBuildAttach(to: "Lid.Anchor")
        var handle = MeshBuildPart(name: "Handle", shape: .box, parent: "Lid")
        handle.attach = MeshBuildAttach(at: .anchor("Anchor 2"))
        var build = MeshBuild(parts: [lid, knob, handle])
        #expect(MeshBuildRelationEdits.renameAnchor("Anchor", to: "Top", of: "Lid", in: &build))
        #expect(MeshBuildRelationEdits.renameAnchor("Anchor 2", to: "Side", of: "Lid", in: &build))
        #expect(build.parts[1].attach?.to == "Lid.Top" && build.parts[2].attach?.at == .anchor("Side"))
        #expect(!MeshBuildRelationEdits.renameAnchor("Top", to: "Side", of: "Lid", in: &build), "taken")
        #expect(!MeshBuildRelationEdits.renameAnchor("Top", to: "A.B", of: "Lid", in: &build), "no dots")
        #expect(build.expansion().attached.count == 2 && build.expansion().warnings.isEmpty, "\(build.expansion().warnings)")
        MeshBuildRelationEdits.removeAnchor("Top", from: &build.parts[0])
        MeshBuildRelationEdits.removeAnchor("Side", from: &build.parts[0])
        #expect(build.parts[0].anchors == nil)
    }

    @Test func includeChoicesLeaveOutLoops() {
        let includes: [String: [String]] = [
            "Cart.meshbuild": ["Props/Wheel.meshbuild"],
            "Props/Wheel.meshbuild": ["Assets/Props/Hub.meshbuild"],
            "Props/Hub.meshbuild": [],
            "Lamp.meshbuild": [],
        ]
        // The hub can't include the wheel or the cart (they include it), nor itself.
        #expect(MeshBuildRelationEdits.includeChoices(current: "Props/Hub.meshbuild", includes: includes) == ["Lamp.meshbuild"])
        #expect(MeshBuildRelationEdits.includeChoices(current: "Props/Wheel.meshbuild", includes: includes)
                == ["Lamp.meshbuild", "Props/Hub.meshbuild"])
        #expect(MeshBuildRelationEdits.includeChoices(current: "Cart.meshbuild", includes: includes)
                == ["Lamp.meshbuild", "Props/Hub.meshbuild", "Props/Wheel.meshbuild"])
    }
}

@MainActor
@Suite struct MeshBuilderRelationsUITests {
    @Test func movingAnAttachedPartSlidesItOverItsTarget() throws {
        let app = EditorApp(options: EditorOptions(deterministic: true))
        app.setupWithoutWindow(size: Vec2(1600, 1000), scale: 1)
        let session = app.session
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        try call(session, "meshBuild.new", ["name": "Blocks"])
        try call(session, "meshBuild.set", ["path": "Blocks.meshbuild", "build": ["parts": [
            ["name": "Base", "shape": "box", "position": [0, 0.25, 0], "size": [1, 0.5, 1]],
            ["name": "Post", "shape": "box", "position": [0, 0.6, 0], "size": [0.2, 0.2, 0.2], "attach": ["to": "Base", "flush": true]],
        ]]])
        let workspace = try #require(app.builderWorkspace(MeshBuilderWorkspace.self))
        let id = try #require(session.assets?.id(forPath: "Blocks.meshbuild"))
        #expect(workspace.open(id))
        workspace.update(input: nil, dt: 1.0 / 60)
        func local(_ p: Vec3) throws -> Vec2 {
            let rect = try app.revealViewport("meshBuilder")
            let view = workspace.viewport.view(aspect: rect.width / rect.height)
            return try #require(ViewportProjection(view, size: Vec2(rect.width, rect.height)).project(p))
        }
        func point(_ p: Vec2) -> [Float] { [p.x, p.y] }
        func post() -> MeshBuildPart? { session.assets?.meshBuild(of: id)?.parts.first { $0.name == "Post" } }
        workspace.builder?.selectPart("Post")
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(workspace.builder?.view.descendant(named: "meshBuildAttachTo") is Dropdown)
        #expect(workspace.builder?.view.descendant(named: "meshBuildDetach") is Button)

        // A held drag cancelled with Esc writes nothing.
        let center = try local(Vec3(0, 0.6, 0))
        let before = try #require(post())
        try call(session, "ui.drag", ["from": ["viewport": "meshBuilder", "point": point(center)],
                                      "to": ["point": point(center + Vec2(60, 0))], "release": false])
        #expect(workspace.transformTool?.isDragging == true)
        try call(session, "ui.key", ["keys": ["escape"]])
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(post() == before)

        // Released: the post slides over the base's top (attach `at` changes, it stays on the surface), one undo step.
        let depth = session.undo.undoDepth
        try call(session, "ui.drag", ["from": ["viewport": "meshBuilder", "point": point(center)], "to": ["point": point(center + Vec2(60, 0))]])
        workspace.update(input: nil, dt: 1.0 / 60)
        workspace.update(input: nil, dt: 1.0 / 60)
        let moved = try #require(post())
        #expect(moved.attach != nil && moved.attach?.at != nil && moved.attach?.at != before.attach?.at, "\(String(describing: moved.attach))")
        #expect(session.undo.undoDepth == depth + 1 && session.undo.undoLabel == "Move Attached Part")
        let built = try #require(session.assets?.meshBuild(of: id)?.expansion().attached.first { $0.part == "Post" })
        #expect(abs(built.position.y - 0.6) < 1e-3, "still resting on the top: \(built.position)")
        #expect(length(built.position - Vec3(0, 0.6, 0)) > 0.03, "and moved over it: \(built.position)")
        #expect(near(moved.position, built.position), "the written position follows the result")
        #expect(session.performUndo())
        #expect(post()?.attach == before.attach)
    }

    @Test func anchorHandlesDetachAndIncludeRows() throws {
        let app = EditorApp(options: EditorOptions(deterministic: true))
        app.setupWithoutWindow(size: Vec2(1600, 1000), scale: 1)
        let session = app.session
        let root = try newProject(session)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        try call(session, "meshBuild.new", ["name": "Wheel", "folder": "Props", "build": ["parts": [
            ["name": "Tyre", "shape": "torus", "size": [1, 0.3, 1]],
        ]]])
        try call(session, "meshBuild.new", ["name": "Cart", "build": ["parts": [
            ["name": "Body", "shape": "box", "position": [0, 0.5, 0], "size": [1, 0.4, 2],
             "anchors": ["Hitch": ["position": [0, 0, -1], "normal": [0, 0, -1]]]],
            ["name": "Bar", "shape": "box", "size": [0.05, 0.05, 0.3], "attach": "Body.Hitch"],
            ["name": "Front Wheel", "shape": "include", "build": "Props/Wheel.meshbuild", "position": [0.6, 0.3, -0.7]],
        ]]])
        let workspace = try #require(app.builderWorkspace(MeshBuilderWorkspace.self))
        let id = try #require(session.assets?.id(forPath: "Cart.meshbuild"))
        #expect(workspace.open(id))
        workspace.update(input: nil, dt: 1.0 / 60)
        let builder = try #require(workspace.builder)
        func cart() -> MeshBuild? { session.assets?.meshBuild(of: id) }

        // The body's anchor is a handle at its place in the view.
        builder.selectPart("Body")
        workspace.update(input: nil, dt: 1.0 / 60)
        let tool = workspace.handleTool
        let target = try #require(tool.target())
        let anchor = try #require(tool.handles(of: target).first { $0.kind == .anchor(0) })
        #expect(near(anchor.position, Vec3(0, 0.5, -1)), "\(anchor.position)")
        tool.select(.anchor(0))
        #expect(tool.selectionTitle == "Anchor Hitch" && tool.canRemove() && !tool.canInsert())

        // Add Anchor, then rename it from its row: one undo step each.
        var depth = session.undo.undoDepth
        let add = try #require(builder.view.descendant(named: "meshBuildAnchorAdd") as? Button)
        add.action?()
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(cart()?.parts[0].anchors?["Anchor"]?.position == Vec3(0, 0.2, 0) && session.undo.undoDepth == depth + 1)
        let rename = try #require(workspace.builder?.view.descendant(named: "meshBuildAnchorName.0") as? TextField)
        rename.onEndEditing?("Top")
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(cart()?.parts[0].anchors?["Top"] != nil && cart()?.parts[0].anchors?["Anchor"] == nil)
        // Renaming Hitch keeps the bar on it.
        let hitch = try #require(workspace.builder?.view.descendant(named: "meshBuildAnchorName.0") as? TextField)
        #expect(hitch.text == "Hitch")
        hitch.onEndEditing?("Tow")
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(cart()?.parts[1].attach?.to == "Body.Tow")

        // Removing the selected anchor handle is one undo step.
        depth = session.undo.undoDepth
        workspace.handleTool.select(.anchor(0))  // sorted: Top, Tow
        #expect(workspace.handleTool.selectionTitle == "Anchor Top")
        workspace.handleTool.removeSelection()
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(cart()?.parts[0].anchors?.keys.sorted() == ["Tow"] && session.undo.undoDepth == depth + 1)

        // Detach bakes the bar's place in.
        workspace.builder?.selectPart("Bar")
        workspace.update(input: nil, dt: 1.0 / 60)
        let report = try #require(cart()?.expansion().attached.first { $0.part == "Bar" })
        let detach = try #require(workspace.builder?.view.descendant(named: "meshBuildDetach") as? Button)
        detach.action?()
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(cart()?.parts[1].attach == nil && cart()?.parts[1].position == report.position)
        #expect(session.undo.undoLabel == "Detach Part")

        // The include part: its file in the picker (not Cart itself), included parts listed under it.
        workspace.builder?.selectPart("Front Wheel")
        workspace.update(input: nil, dt: 1.0 / 60)
        let file = try #require(workspace.builder?.view.descendant(named: "meshBuildIncludeBuild") as? Dropdown)
        #expect(file.options == ["Props/Wheel.meshbuild"], "\(file.options)")
        #expect(workspace.builder?.includeChoices == ["Props/Wheel.meshbuild"])
        let items = workspace.builder?.partList.items ?? []
        #expect(items.contains { $0.contains("Tyre") && $0.contains("included") }, "\(items)")
        // The wheel can't include the cart (the cart includes it).
        let wheel = try #require(session.assets?.id(forPath: "Props/Wheel.meshbuild"))
        let wheelView = try #require(MeshBuilderView(session: session, asset: wheel))
        #expect(wheelView.includeChoices.isEmpty, "\(wheelView.includeChoices)")
        // Open shows the included file.
        let open = try #require(workspace.builder?.view.descendant(named: "meshBuildIncludeOpen") as? Button)
        open.action?()
        #expect(session.openMeshBuild == wheel)
    }
}
