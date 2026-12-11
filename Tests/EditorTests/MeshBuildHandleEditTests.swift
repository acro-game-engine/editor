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

// The Mesh Builder's viewport handles and 2D profile panel: the point / section / profile edits
// (MeshBuildHandleEdits), and that each insert, delete, reorder or drag is one undo step.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor
private func project(_ session: EditorSession) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildHandleEditTests-\(UUID().uuidString)")
    let data = try JSONSerialization.data(withJSONObject: ["path": folder.appendingPathComponent("Game").path])
    _ = try session.commands.run("project.new", json: data)
    return folder
}

private func near(_ a: Vec3, _ b: Vec3, _ tolerance: Float = 1e-4) -> Bool { length(a - b) <= tolerance }
private func near(_ a: Vec2, _ b: Vec2, _ tolerance: Float = 1e-4) -> Bool { length(Vec3(a - b, 0)) <= tolerance }

private let pipe = MeshBuildPart(name: "Pipe", shape: .sweep)
private func sweep(_ path: [Vec3], radii: [Float]? = nil, straight: Bool = false, closed: Bool = false) -> MeshBuildPart {
    var part = pipe
    part.path = path
    part.radii = radii
    part.straight = straight ? true : nil
    part.closed = closed ? true : nil
    return part
}

@Suite struct MeshBuildHandleEditTests {
    @Test func pathPointsInsertDeleteReorder() throws {
        let path = [Vec3(0, 0, 0), Vec3(0, 1, 0), Vec3(1, 1, 0)]
        // Straight: the midpoint of the segment; radii stay one per point.
        var part = sweep(path, radii: [1, 0.5, 0], straight: true)
        #expect(MeshBuildHandleEdits.insertPathPoint(after: 0, in: &part) == 1)
        #expect(part.path == [Vec3(0, 0, 0), Vec3(0, 0.5, 0), Vec3(0, 1, 0), Vec3(1, 1, 0)])
        #expect(part.radii == [1, 0.75, 0.5, 0])
        // Smooth: on the spline, between its neighbours.
        part = sweep(path)
        #expect(MeshBuildHandleEdits.insertPathPoint(after: 1, in: &part) == 2)
        let mid = try #require(part.path?[2])
        #expect(near(mid, MeshBuildHandleEdits.curvePoint(path, span: 1, t: 0.5, closed: false)))
        #expect(mid.x > 0.3 && mid.x < 0.7 && mid.y > 1, "the curve bows out past the corner: \(mid)")
        #expect(part.radii == nil, "no radii stay none")
        // After the last point of an open path: one more step the same way.
        part = sweep(path)
        #expect(MeshBuildHandleEdits.insertPathPoint(after: 2, in: &part) == 3)
        #expect(part.path?.last == Vec3(2, 1, 0))
        // A closed loop's last point inserts toward the first.
        part = sweep([Vec3(1, 0, 0), Vec3(0, 0, 1), Vec3(-1, 0, 0), Vec3(0, 0, -1)], straight: true, closed: true)
        MeshBuildHandleEdits.insertPathPoint(after: 3, in: &part)
        #expect(part.path?.last == Vec3(0.5, 0, -0.5))

        // Delete keeps two; reorder swaps (radii too).
        part = sweep(path, radii: [1, 0.5, 0])
        #expect(MeshBuildHandleEdits.removePathPoint(2, in: &part) == 1)
        #expect(part.path == [Vec3(0, 0, 0), Vec3(0, 1, 0)] && part.radii == [1, 0.5])
        #expect(MeshBuildHandleEdits.removePathPoint(0, in: &part) == nil, "a path keeps 2 points")
        part = sweep(path, radii: [1, 0.5, 0])
        #expect(MeshBuildHandleEdits.reorderPathPoint(0, by: 1, in: &part) == 1)
        #expect(part.path == [Vec3(0, 1, 0), Vec3(0, 0, 0), Vec3(1, 1, 0)] && part.radii == [0.5, 1, 0])
        #expect(MeshBuildHandleEdits.reorderPathPoint(2, by: 1, in: &part) == nil)
        MeshBuildHandleEdits.movePathPoint(1, to: Vec3(3, 3, 3), in: &part)
        #expect(part.path?[1] == Vec3(3, 3, 3))
        // Radii that end up all 1 are left out.
        part = sweep(path, radii: [1, 0.5, 1])
        MeshBuildHandleEdits.removePathPoint(1, in: &part)
        #expect(part.radii == nil)
        // Other shapes have no path to edit.
        var box = MeshBuildPart(name: "Box")
        #expect(MeshBuildHandleEdits.pathPoints(of: box) == nil && MeshBuildHandleEdits.insertPathPoint(after: 0, in: &box) == nil)
    }

    @Test func loftSectionsInsertDeleteReorderAndDrag() throws {
        var part = MeshBuildPart(name: "Bottle", shape: .loft)
        part.sections = [MeshBuildSection(at: 0, size: Vec2(0.4, 0.2), roundness: 3), MeshBuildSection(at: 0.4, size: Vec2(0.2, 0.2)),
                         MeshBuildSection(center: Vec3(0, 0.6, 0.1), size: Vec2(0.1, 0.1))]
        #expect(MeshBuildHandleEdits.insertSection(after: 0, in: &part) == 1)
        let new = try #require(part.sections?[1])
        #expect(new.at == .along(0.2) && new.size == Vec2(0.3, 0.2) && new.roundness == 2)
        // Between an `along` section and a centered one: a centered one halfway.
        MeshBuildHandleEdits.insertSection(after: 2, in: &part)
        #expect(part.sections?[3].at == .point(Vec3(0, 0.5, 0.05)))
        // After the last: one more step along the axis, keeping its offset.
        MeshBuildHandleEdits.insertSection(after: 4, in: &part)
        #expect(part.sections?.count == 6)
        if case .point(let p)? = part.sections?[5].at { #expect(near(p, Vec3(0, 0.7, 0.1))) } else { Issue.record("a centered section") }

        // Reorder trades shapes, keeping the positions on the axis.
        part.sections = [MeshBuildSection(at: 0, size: Vec2(0.4, 0.2)), MeshBuildSection(at: 0.5, size: Vec2(0.1, 0.1), roundness: 4)]
        #expect(MeshBuildHandleEdits.reorderSection(0, by: 1, in: &part) == 1)
        #expect(part.sections == [MeshBuildSection(at: 0, size: Vec2(0.1, 0.1), roundness: 4), MeshBuildSection(at: 0.5, size: Vec2(0.4, 0.2))])
        #expect(MeshBuildHandleEdits.removeSection(0, in: &part) == nil, "a loft keeps 2 sections")

        // Dragging a center along the axis and a ring's edge.
        MeshBuildHandleEdits.moveSection(1, along: 0.8, in: &part)
        MeshBuildHandleEdits.resizeSection(0, component: 1, to: 0.3, in: &part)
        MeshBuildHandleEdits.resizeSection(1, component: 0, to: -1, in: &part)
        #expect(part.sections?[1].at == .along(0.8) && part.sections?[0].size == Vec2(0.1, 0.3) && part.sections?[1].size == Vec2(0, 0.2))
        part.sections?[1].at = .point(Vec3(0.2, 0.3, 0))
        MeshBuildHandleEdits.moveSection(1, along: 1, in: &part)
        #expect(part.sections?[1].at == .point(Vec3(0.2, 1, 0)), "a centered section keeps its offset")
        // The drawn outline: the superellipse reaches size / 2.
        let outline = MeshBuildHandleEdits.sectionOutline(MeshBuildSection(at: 0, size: Vec2(0.4, 0.2), roundness: 2))
        #expect(abs((outline.map(\.x).max() ?? 0) - 0.2) < 1e-4 && abs((outline.map(\.y).max() ?? 0) - 0.1) < 1e-4)
    }

    @Test func profilePointsInsertDeleteAndSnap() {
        var lathe = MeshBuildPart(name: "Vase", shape: .lathe)
        lathe.profile = [Vec2(0, 0), Vec2(0.2, 0), Vec2(0.2, 0.4)]
        #expect(MeshBuildHandleEdits.profileEdges(count: 3, closed: MeshBuildHandleEdits.profileIsClosed(lathe)).count == 2)
        #expect(MeshBuildHandleEdits.insertProfilePoint(onEdge: 1, in: &lathe) == 2)
        #expect(lathe.profile == [Vec2(0, 0), Vec2(0.2, 0), Vec2(0.2, 0.2), Vec2(0.2, 0.4)])
        MeshBuildHandleEdits.removeProfilePoint(0, in: &lathe)
        MeshBuildHandleEdits.removeProfilePoint(0, in: &lathe)
        #expect(lathe.profile?.count == 2 && MeshBuildHandleEdits.removeProfilePoint(0, in: &lathe) == nil, "a lathe keeps 2")

        var slab = MeshBuildPart(name: "Slab", shape: .extrude)
        slab.profile = [Vec2(0, 0), Vec2(1, 0), Vec2(0, 1)]
        #expect(MeshBuildHandleEdits.profileEdges(count: 3, closed: MeshBuildHandleEdits.profileIsClosed(slab)).count == 3)
        #expect(MeshBuildHandleEdits.insertProfilePoint(onEdge: 2, in: &slab) == 3, "the closing edge")
        #expect(slab.profile?.last == Vec2(0, 0.5))
        MeshBuildHandleEdits.removeProfilePoint(3, in: &slab)
        #expect(MeshBuildHandleEdits.removeProfilePoint(0, in: &slab) == nil, "an extrude keeps 3")
        #expect(MeshBuildHandleEdits.reorderProfilePoint(0, by: 1, in: &slab) == 1 && slab.profile?.first == Vec2(1, 0))

        #expect(near(MeshBuildHandleEdits.snap(Vec2(0.123, -0.048), step: 0.05), Vec2(0.1, -0.05)))
        #expect(MeshBuildHandleEdits.snap(0.37, step: 0) == 0.37)
        #expect(MeshBuildHandleEdits.niceStep(atLeast: 0.013) == 0.02 && MeshBuildHandleEdits.niceStep(atLeast: 0.3) == 0.5
                && MeshBuildHandleEdits.niceStep(atLeast: 0.001) == 0.001)
        // A sweep's section outline is a profile too (when it has one).
        #expect(MeshBuildHandleEdits.profilePoints(of: pipe) == nil && MeshBuildHandleEdits.profilePoints(of: MeshBuildPart(name: "Box")) == nil)
    }
}

@MainActor
@Suite struct MeshBuilderHandleUndoTests {
    /// A workspace showing one build, its first part selected.
    private func open(_ build: MeshBuild, _ session: EditorSession) throws -> (MeshBuilderWorkspace, AssetID) {
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Handles", build: build))
        let workspace = MeshBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.update(input: nil, dt: 1.0 / 60)
        return (workspace, id)
    }

    @Test func buttonsAreOneUndoStepEach() throws {
        let session = makeSession()
        let folder = try project(session)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = [Vec3(0, 0, 0), Vec3(0, 0.3, 0), Vec3(0.2, 0.5, 0)]
        var part = sweep(path)
        part.radius = 0.03
        part.position = Vec3(0, 0, 0)
        let (workspace, id) = try open(MeshBuild(parts: [part]), session)
        let tool = workspace.handleTool
        tool.select(.pathPoint(0))
        #expect(tool.selectionTitle == "Point 1 of 3")
        #expect(!tool.canReorder(by: -1) && tool.canReorder(by: 1) && tool.canRemove())

        let depth = session.undo.undoDepth
        tool.insertAfterSelection()
        workspace.update(input: nil, dt: 1.0 / 60)
        var saved = try #require(session.assets?.meshBuild(of: id)?.parts.first?.path)
        #expect(saved.count == 4 && near(saved[1], MeshBuildHandleEdits.curvePoint(path, span: 0, t: 0.5, closed: false)))
        #expect(session.undo.undoDepth == depth + 1 && session.undo.undoLabel == "Insert Path Point")
        #expect(tool.selected?.kind == .pathPoint(1), "the new point is selected")
        // The number rows follow.
        #expect(workspace.builder?.view.descendant(named: "meshBuildPath.3.0") is NumberField)

        tool.reorderSelection(by: 1)
        workspace.update(input: nil, dt: 1.0 / 60)
        saved = try #require(session.assets?.meshBuild(of: id)?.parts.first?.path)
        #expect(saved[1] == path[1] && tool.selected?.kind == .pathPoint(2) && session.undo.undoDepth == depth + 2, "\(saved)")

        tool.removeSelection()
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(session.assets?.meshBuild(of: id)?.parts.first?.path?.count == 3 && session.undo.undoDepth == depth + 3)
        #expect(session.undo.undoLabel == "Remove Path Point")

        // Undo walks back one button at a time.
        for _ in 0..<3 { #expect(session.performUndo()) }
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(session.assets?.meshBuild(of: id)?.parts.first?.path == path)
        workspace.close()
    }

    @Test func handleDragIsOneUndoStepAndPreviewsLive() throws {
        let session = makeSession()
        let folder = try project(session)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = [Vec3(0, 0, 0), Vec3(0, 0.5, 0), Vec3(0.4, 0.8, 0)]
        var part = sweep(path)
        part.position = Vec3(0.5, 0, 0)
        part.size = Vec3(2, 2, 2)  // handles sit at the points times size, through the part's place
        let (workspace, id) = try open(MeshBuild(parts: [part]), session)
        workspace.viewport.rect = UIRect(x: 0, y: 0, width: 800, height: 600)
        let context = workspace.toolContext(view: workspace.viewport.view(aspect: 800 / 600))
        let tool = workspace.handleTool
        let target = try #require(tool.target())
        let handles = tool.handles(of: target)
        #expect(handles.count == 3 && near(handles[1].position, Vec3(0.5, 1, 0)))

        let view = ViewportProjection(context.view, size: context.viewportSize)
        let start = try #require(view.project(handles[1].position))
        func event(_ phase: ViewportPointerPhase, _ p: Vec2) -> ViewportPointerEvent {
            ViewportPointerEvent(position: p, viewportSize: context.viewportSize, phase: phase, button: phase == .moved ? nil : .left)
        }
        let depth = session.undo.undoDepth
        #expect(tool.handlePointer(event(.pressed, start), context: context))
        #expect(tool.selected?.kind == .pathPoint(1) && tool.isDragging)
        let revision = session.assets?.revision(of: id)
        #expect(tool.handlePointer(event(.dragged, start + Vec2(40, 0)), context: context))
        workspace.builder?.flushLiveEdit(force: true)
        #expect(session.assets?.revision(of: id) != revision, "the file follows the drag (the model reimports)")
        #expect(session.undo.undoDepth == depth, "no undo step while dragging")
        #expect(tool.handlePointer(event(.dragged, start + Vec2(80, -20)), context: context))
        #expect(tool.handlePointer(event(.released, start + Vec2(80, -20)), context: context))
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(session.undo.undoDepth == depth + 1 && session.undo.undoLabel == "Move Path Point")
        let moved = try #require(session.assets?.meshBuild(of: id)?.parts.first?.path?[1])
        #expect(length(moved - path[1]) > 0.05, "the point moved: \(moved)")
        // It stayed in the camera's plane through where it was.
        let world = target.matrix * Vec4(moved, 1)
        #expect(abs(dot(Vec3(world.x, world.y, world.z) - handles[1].position, view.forward)) < 1e-3)
        let after = try #require(view.project(Vec3(world.x, world.y, world.z)))
        #expect(length(Vec3(after - (start + Vec2(80, -20)), 0)) < 0.5, "under the pointer")
        // One undo puts it back.
        #expect(session.performUndo())
        #expect(session.assets?.meshBuild(of: id)?.parts.first?.path == path)

        // A click that misses every handle drops the selection and leaves the pointer to picking.
        workspace.update(input: nil, dt: 1.0 / 60)
        tool.select(.pathPoint(0))
        #expect(!tool.handlePointer(event(.pressed, Vec2(5, 5)), context: context))
        #expect(tool.selected == nil)
        workspace.close()
    }

    @Test func loftSectionDragAndProfilePanel() throws {
        let session = makeSession()
        let folder = try project(session)
        defer { try? FileManager.default.removeItem(at: folder) }
        var loft = MeshBuildPart(name: "Bottle", shape: .loft)
        loft.sections = [MeshBuildSection(at: 0, size: Vec2(0.4, 0.4)), MeshBuildSection(at: 0.5, size: Vec2(0.2, 0.2))]
        var vase = MeshBuildPart(name: "Vase", shape: .lathe, position: Vec3(1, 0, 0))
        vase.profile = [Vec2(0, 0), Vec2(0.2, 0), Vec2(0.25, 0.3), Vec2(0.1, 0.5)]
        let (workspace, id) = try open(MeshBuild(parts: [loft, vase]), session)
        workspace.viewport.rect = UIRect(x: 0, y: 0, width: 800, height: 600)
        let context = workspace.toolContext(view: workspace.viewport.view(aspect: 800 / 600))
        let view = ViewportProjection(context.view, size: context.viewportSize)
        let tool = workspace.handleTool
        let target = try #require(tool.target())
        let handles = tool.handles(of: target)
        #expect(handles.map(\.kind) == [.section(0), .sectionSize(0, 0), .sectionSize(0, 1), .section(1), .sectionSize(1, 0), .sectionSize(1, 1)])
        #expect(near(handles[4].position, Vec3(0.1, 0.5, 0)), "the ring's edge across x")
        func event(_ phase: ViewportPointerPhase, _ p: Vec2) -> ViewportPointerEvent {
            ViewportPointerEvent(position: p, viewportSize: context.viewportSize, phase: phase, button: .left)
        }
        // Drag the top section's x edge outward: its width grows, nothing else changes.
        let depth = session.undo.undoDepth
        let edge = try #require(view.project(handles[4].position))
        let further = try #require(view.project(Vec3(0.2, 0.5, 0)))
        #expect(tool.handlePointer(event(.pressed, edge), context: context))
        _ = tool.handlePointer(event(.dragged, further), context: context)
        _ = tool.handlePointer(event(.released, further), context: context)
        workspace.update(input: nil, dt: 1.0 / 60)
        var sections = try #require(session.assets?.meshBuild(of: id)?.parts.first?.sections)
        #expect(abs((sections[1].size?.x ?? 0) - 0.4) < 2e-3 && sections[1].size?.y == 0.2 && sections[1].at == .along(0.5), "\(sections[1])")
        #expect(session.undo.undoDepth == depth + 1 && session.undo.undoLabel == "Size Section")
        // Drag the center up the axis.
        let center = try #require(view.project(Vec3(0, 0.5, 0)))
        let higher = try #require(view.project(Vec3(0, 0.7, 0)))
        #expect(tool.handlePointer(event(.pressed, center), context: context))
        _ = tool.handlePointer(event(.dragged, higher), context: context)
        _ = tool.handlePointer(event(.released, higher), context: context)
        workspace.update(input: nil, dt: 1.0 / 60)
        sections = try #require(session.assets?.meshBuild(of: id)?.parts.first?.sections)
        if case .along(let a) = sections[1].at { #expect(abs(a - 0.7) < 2e-3) } else { Issue.record("still along") }
        #expect(session.undo.undoDepth == depth + 2)
        // Insert after the first section: halfway.
        tool.select(.section(0))
        tool.insertAfterSelection()
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(session.assets?.meshBuild(of: id)?.parts.first?.sections?.count == 3 && session.undo.undoDepth == depth + 3)

        // The lathe opens the profile panel; inserting on an edge by dragging its middle is one step.
        workspace.builder?.selectPart("Vase")
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(tool.target() == nil && tool.selected == nil, "a lathe has no viewport handles")
        let editor = workspace.profileEditor
        #expect(editor.partName == "Vase")
        #expect(workspace.view.descendant(named: "meshBuilderProfilePanel")?.isHidden == false)
        editor.frame = UIRect(x: 0, y: 0, width: 300, height: 220)
        editor.snaps = false
        let middle = editor.screen((vase.profile![1] + vase.profile![2]) / 2)
        #expect(editor.hit(middle) == .edge(1))
        #expect(editor.handleEvent(.pointerDown(PointerEvent(position: middle))))
        #expect(editor.selectedPoint == 2)
        let target2D = Vec2(0.3, 0.2)
        let to = editor.screen(target2D)
        _ = editor.handleEvent(.pointerDrag(PointerEvent(position: to)))
        _ = editor.handleEvent(.pointerUp(PointerEvent(position: to)))
        workspace.update(input: nil, dt: 1.0 / 60)
        let profile = try #require(session.assets?.meshBuild(of: id)?.parts.last?.profile)
        #expect(profile.count == 5 && near(profile[2], target2D, 1e-3), "\(profile)")
        #expect(session.undo.undoDepth == depth + 4 && session.undo.undoLabel == "Insert Profile Point")
        // Snap rounds to the grid's step; Delete removes the selected point (one step).
        editor.snaps = true
        let point = editor.screen(profile[3])
        _ = editor.handleEvent(.pointerDown(PointerEvent(position: point)))
        _ = editor.handleEvent(.pointerDrag(PointerEvent(position: point + Vec2(27, -13))))
        _ = editor.handleEvent(.pointerUp(PointerEvent(position: point + Vec2(27, -13))))
        workspace.update(input: nil, dt: 1.0 / 60)
        let snapped = try #require(session.assets?.meshBuild(of: id)?.parts.last?.profile?[3])
        let step = editor.gridStep
        #expect(near(snapped, MeshBuildHandleEdits.snap(snapped, step: step)) && snapped != profile[3], "\(snapped) on the \(step) grid")
        #expect(editor.handleEvent(.key(KeyEvent(key: .delete))))
        workspace.update(input: nil, dt: 1.0 / 60)
        #expect(session.assets?.meshBuild(of: id)?.parts.last?.profile?.count == 4 && session.undo.undoDepth == depth + 6,
                "\(session.undo.undoHistory)")
        workspace.close()
    }
}
