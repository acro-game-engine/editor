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

// The shape options (loft spines, sweep up/twist, extrude holes/bevel, lathe angle/wall) through
// the tools, and the guard that files without them build byte-identically.

/// FNV-1a over every vertex's position, normal and UV bits and every index.
private func digest(_ g: MeshGeometry?) -> UInt64 {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    func mix(_ x: UInt32) { h = (h ^ UInt64(x)) &* 0x100_0000_01b3 }
    guard let g else { mix(0xdead); return h }
    for v in g.vertices {
        for f in [v.position.x, v.position.y, v.position.z, v.normal.x, v.normal.y, v.normal.z, v.uv.x, v.uv.y] { mix(f.bitPattern) }
    }
    for i in g.indices { mix(i) }
    return h
}

/// Parts with the curve and profile shapes as old files wrote them.
private let oldShapeFixtures: [MeshBuildPart] = {
    var parts: [MeshBuildPart] = []
    parts.append(MeshBuildPart(name: "S1", shape: .sweep, path: [Vec3(0, 0, 0), Vec3(0, 0.5, 0), Vec3(0.4, 0.8, 0.1)], radius: 0.04))
    parts.append(MeshBuildPart(name: "S2", shape: .sweep, path: [Vec3(0, 0, 0), Vec3(0, 1, 0), Vec3(0, 2, 0.3)], radius: 0.05,
                               radii: [1, 0.6, 0]))
    parts.append(MeshBuildPart(name: "S3", shape: .sweep, path: [Vec3(0.5, 0, 0), Vec3(0, 0, 0.5), Vec3(-0.5, 0, 0), Vec3(0, 0, -0.5)],
                               radius: 0.03, closed: true))
    parts.append(MeshBuildPart(name: "S4", shape: .sweep, profile: [Vec2(-0.05, -0.02), Vec2(0.05, -0.02), Vec2(0.05, 0.02), Vec2(-0.05, 0.02)],
                               path: [Vec3(0, 0, 0), Vec3(1, 0, 0), Vec3(1, 0, 1)], straight: true))
    parts.append(MeshBuildPart(name: "S5", shape: .sweep, path: [Vec3(0, 0, 0), Vec3(0.1, 0.5, 0), Vec3(0.3, 1, 0.2), Vec3(0.2, 1.4, 0.5)]))
    var ribbon = MeshBuildPart(name: "R", shape: .sweep, path: [Vec3(0, 0, 0), Vec3(0, 0.4, 0.1), Vec3(0.1, 0.7, 0.3)])
    ribbon.ribbon = 0.06
    parts.append(ribbon)
    parts.append(MeshBuildPart(name: "L1", shape: .loft, sections: [
        MeshBuildSection(at: 0, size: Vec2(0.3, 0.2), roundness: 2), MeshBuildSection(at: 0.3, size: Vec2(0.32, 0.22), roundness: 2),
        MeshBuildSection(at: 0.4, size: Vec2(0.08, 0.08)), MeshBuildSection(at: 0.5, size: Vec2(0.08, 0.08))]))
    parts.append(MeshBuildPart(name: "L2", shape: .loft, sections: [
        MeshBuildSection(center: Vec3(0, 0.5, -2), size: Vec2(0, 0)), MeshBuildSection(at: -1, size: Vec2(1.4, 1), roundness: 1.5),
        MeshBuildSection(at: 2, size: Vec2(1.2, 0.9), roundness: 3)], axis: .z))
    parts.append(MeshBuildPart(name: "L3", shape: .loft, straight: true, sections: [
        MeshBuildSection(at: 0, profile: [Vec2(0, 0), Vec2(1, 0), Vec2(0.5, 1)]),
        MeshBuildSection(at: 1, size: Vec2(0.5, 0.5), profile: [Vec2(0, 0), Vec2(1, 0), Vec2(0.5, 1)])], axis: .x))
    parts.append(MeshBuildPart(name: "La", shape: .lathe, segments: 32,
                               profile: [Vec2(0, 0), Vec2(0.2, 0), Vec2(0.26, 0.3), Vec2(0.12, 0.6), Vec2(0.16, 0.7)]))
    parts.append(MeshBuildPart(name: "La2", shape: .lathe, size: Vec3(2, 1, 2), profile: [Vec2(0.1, 0), Vec2(0.3, 0.5), Vec2(0.1, 1)]))
    parts.append(MeshBuildPart(name: "E1", shape: .extrude, size: Vec3(1, 1, 0.1),
                               profile: [Vec2(0, 0), Vec2(0.6, 0), Vec2(0.6, 0.2), Vec2(0.2, 0.2), Vec2(0.2, 1), Vec2(0, 1)]))
    parts.append(MeshBuildPart(name: "E2", shape: .extrude, size: Vec3(1, 1, 0.3),
                               profile: [Vec2(0, 0), Vec2(0, 1), Vec2(1, 1), Vec2(1, 0)]))
    parts.append(MeshBuildPart(name: "B1", shape: .box, size: Vec3(1, 0.5, 0.3), bevel: 0.05))
    parts.append(MeshBuildPart(name: "B2", shape: .cylinder, size: Vec3(0.5, 0.2, 0.5), bevel: 0.03))
    parts.append(MeshBuildPart(name: "T", shape: .tube, size: Vec3(0.5, 0.4, 0.5)))
    return parts
}()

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
@Suite struct MeshBuildShapeOptionsToolsTests {
    /// Files without the new keys build exactly as before (the digest was taken before the change).
    @Test func oldShapesBuildByteIdentically() {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for part in oldShapeFixtures { h = (h ^ digest(part.geometry())) &* 0x100_0000_01b3 }
        let newExamples = Set((MeshBuildExamples.shapeOptionExamples + MeshBuildExamples.cageExamples + MeshBuildExamples.relationExamples + MeshBuildExamples.hardSurfaceExamples).map(\.name))
        for example in MeshBuildExamples.all where !newExamples.contains(example.name) {
            for part in example.build.expanded().parts where part.shape != .sculpt && part.shape != .foliage {
                h = (h ^ digest(part.geometry())) &* 0x100_0000_01b3
            }
        }
        print("MeshBuildShapeOptionsToolsTests digest: \(String(h, radix: 16))")
        // The digest hashes exact float bits, and Linux's libm rounds sin/cos differently from
        // Apple's, so the golden value is macOS's (taken before the shape options change, and
        // retaken when the potted fern's pot profile was fixed so its inner wall stays inside).
        #if os(macOS)
        #expect(String(h, radix: 16) == "a78c13d307bf7928")
        #endif
    }

    @Test func newExamplesBuildWithoutWarnings() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildShapeOptionsToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        #expect(MeshBuildExamples.all.map(\.name).contains("Fruit Bowl"))
        for example in MeshBuildExamples.shapeOptionExamples {
            let build = example.build
            #expect(build.parts.count >= 5, "\(example.name) reads")
            #expect(build.parts.allSatisfy { $0.shapeWarnings.isEmpty }, "\(example.name): \(build.parts.flatMap(\.shapeWarnings))")
            #expect(MeshBuildCheck.spatial(build).warnings.isEmpty, "\(example.name): \(MeshBuildCheck.spatial(build).warnings)")
            let compact = try MeshBuildExamplesCommand.compact(build)
            let created = try call(session, "meshBuild.new", ["name": example.name,
                                                              "build": try JSONSerialization.jsonObject(with: JSONEncoder().encode(compact))])
            #expect((created["warnings"] as? [String]) == [], "\(example.name): \(created["warnings"] ?? "")")
            let bounds = try #require(created["bounds"] as? [String: Any])
            #expect(bounds["base"] as? Double == 0, "\(example.name) stands on y=0")
            print("MeshBuildShapeOptionsToolsTests \(example.name): \(bounds["size"] ?? ""), \(created["triangles"] ?? "") triangles")
        }
        // The examples use every new key.
        let json = try String(decoding: JSONEncoder().encode(MeshBuildExamples.shapeOptionExamples.map(\.build)), as: UTF8.self)
        for key in ["\"wall\"", "\"angle\"", "\"holes\"", "\"chamfer\"", "\"twist\"", "\"rotate\""] { #expect(json.contains(key), "\(key)") }
        #expect(MeshBuildExamples.fruitBowl.build.parts.contains { $0.shape == .loft && $0.path != nil })
        // The shapes and curves topics of meshBuild.docs describe them.
        let doc = ["shapes", "curves"].compactMap { MeshBuildDocs.topic($0)?.text }.joined(separator: " ")
        for phrase in ["`holes`", "`wall`", "`angle`", "loft with a `path`", "`rotate`", "`up`", "`twist`", "`chamfer`"] {
            #expect(doc.contains(phrase), "\(phrase)")
        }
    }

    @Test func handleHelpersFollowTheSpineAndTurns() throws {
        // A loft along a quarter circle in the XY plane: its spine is the editable path, and each
        // section's handle sits on the spine at its fraction, turned by its rotate.
        let path = (0...6).map { k -> Vec3 in
            let a = Float(k) / 6 * .pi / 2
            return Vec3(1 - cosf(a), sinf(a), 0)
        }
        var part = MeshBuildPart(name: "Horn", shape: .loft, path: path, sections: [
            MeshBuildSection(at: 0, size: Vec2(0.2, 0.1)), MeshBuildSection(at: 0.5, size: Vec2(0.2, 0.1)), MeshBuildSection(at: 1, size: Vec2(0.2, 0.1))])
        part.sections?[2].rotate = 90
        #expect(MeshBuildHandleEdits.pathPoints(of: part) == path)
        #expect(!MeshBuildHandleEdits.pathCurveIsStraight(part))
        let frames = MeshBuildHandleEdits.sectionFrames(of: part)
        #expect(frames.count == 3)
        #expect(length(frames[0].center - path[0]) < 1e-4 && length(frames[2].center - path[6]) < 1e-4)
        let middle = Vec3(1 - cosf(.pi / 4), sinf(.pi / 4), 0)
        #expect(length(frames[1].center - middle) < 0.01, "\(frames[1].center)")
        #expect(abs(frames[1].metersPerAt - .pi / 2) < 0.01, "the spine is a quarter circle long")
        // The start goes straight up: across is x, like an axis-y loft; the end turns to +x, and its
        // section is turned 90° about it, so its across runs along y... crossed with the travel.
        #expect(frames[0].across.x > 0.95 && length(frames[0].other - Vec3(0, 0, 1)) < 1e-3, "\(frames[0])")
        #expect(abs(dot(frames[2].forward, Vec3(1, 0, 0))) > 0.99)
        #expect(abs(dot(frames[2].across, frames[0].across)) < 0.05 && abs(dot(frames[2].across, frames[2].forward)) < 1e-3)
        // The frames match the mesh: the end ring's corners lie along across × 0.1 and other × 0.05.
        let g = try #require(part.geometry())
        let end = g.vertices.map(\.position).filter { abs(dot($0 - path[6], frames[2].forward)) < 1e-4 }
        let reach = end.map { abs(dot($0 - path[6], frames[2].across)) }.max() ?? 0
        #expect(abs(reach - 0.1) < 2e-3, "the rotated section's width runs along its frame's across: \(reach)")
        // Moving a path point moves the spine; a loft without a path has none to edit.
        MeshBuildHandleEdits.movePathPoint(6, to: Vec3(1, 1.2, 0), in: &part)
        #expect(part.path?.last == Vec3(1, 1.2, 0))
        #expect(MeshBuildHandleEdits.insertPathPoint(after: 2, in: &part) == 3 && part.path?.count == 8 && part.radii == nil)
        var plain = MeshBuildPart(name: "Bottle", shape: .loft, sections: [MeshBuildSection(at: 0, size: Vec2(0.3, 0.3)),
                                                                           MeshBuildSection(at: 0.6, size: Vec2(0.1, 0.1))])
        #expect(MeshBuildHandleEdits.pathPoints(of: plain) == nil)
        MeshBuildHandleEdits.setPathPoints([Vec3(0, 0, 0), Vec3(0, 1, 0)], in: &plain)
        #expect(plain.path == nil, "handles don't add a spine; the Spine toggle does")
        #expect(MeshBuildHandleEdits.sectionFrames(of: plain).map(\.center) == [Vec3(0, 0, 0), Vec3(0, 0.6, 0)])
        // The Spine toggle keeps the shape: a straight path through the end sections, `at` as fractions.
        let before = try #require(plain.geometry()).bounds
        MeshBuilderView.toggleSpine(true, of: &plain)
        #expect(plain.path?.count == 3 && plain.sections?.map(\.at) == [.along(0), .along(1)])
        let after = try #require(plain.geometry()).bounds
        #expect(length(before.center - after.center) < 1e-3 && length(before.halfExtent - after.halfExtent) < 1e-3)
        MeshBuilderView.toggleSpine(false, of: &plain)
        #expect(plain.path == nil && plain.sections?.map(\.at) == [.along(0), .along(0.6)])
    }

    @Test func handlesSitOnTheSpine() throws {
        let session = makeSession()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildShapeOptionsToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let path = [Vec3(0, 0, 0), Vec3(0, 0.5, 0), Vec3(0.4, 0.8, 0)]
        let part = MeshBuildPart(name: "Neck", shape: .loft, path: path, sections: [MeshBuildSection(at: 0, size: Vec2(0.2, 0.2)),
                                                                                  MeshBuildSection(at: 1, size: Vec2(0.1, 0.1))])
        let id = try #require(session.createMeshBuildAsset(in: "", name: "Spine", build: MeshBuild(parts: [part])))
        let workspace = MeshBuilderWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.update(input: nil, dt: 1.0 / 60)
        let tool = workspace.handleTool
        let target = try #require(tool.target())
        let handles = tool.handles(of: target)
        #expect(handles.map(\.kind) == [.pathPoint(0), .pathPoint(1), .pathPoint(2), .section(0), .sectionSize(0, 0), .sectionSize(0, 1),
                                        .section(1), .sectionSize(1, 0), .sectionSize(1, 1)])
        #expect(length(handles[6].position - path[2]) < 1e-3, "the last section's handle is at the spine's end: \(handles[6].position)")
        // Its size handle sits across the spine's end, not along the loft's Y axis.
        let frames = part.loftSectionFrames
        #expect(length(handles[7].position - (path[2] + frames[1].across * 0.05)) < 1e-3)
    }
}
