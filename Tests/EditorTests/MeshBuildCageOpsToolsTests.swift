import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineMeshBuild

// meshBuild.cage: cage operations through the tool (EditorMeshBuildCageCommand.swift); the
// operations themselves are tested in the engine (MeshBuildCageOpsTests).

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

private func json(_ text: String) throws -> Any { try JSONSerialization.jsonObject(with: Data(text.utf8)) }

@MainActor
@Suite struct MeshBuildCageOpsToolsTests {
    /// An arm with a hand, four fingers and a thumb grown from a square tube with operations only.
    static let armOps = """
        [{"op": "rotate", "select": "all", "degrees": 45, "axis": "y"},
         {"op": "crease", "select": {"where": {"y": {"<": -0.02}}}},
         {"op": "extrude", "select": {"facing": "up"}, "distance": [0.3, 0.26], "scale": [0.85, 0.8], "as": "Wrist"},
         {"op": "extrude", "select": "Wrist", "distance": 0.09, "as": "Palm End"},
         {"op": "scale", "select": "Palm End", "by": [1.6, 1, 0.55]},
         {"op": "insertLoop", "select": {"group": "Palm End", "where": {"z": {"<": 0}}}, "cuts": 3},
         {"op": "extrude", "select": {"group": "Palm End", "where": {"x": {"<": -0.02}}}, "distance": [0.03, 0.025, 0.02], "scale": [0.9, 0.9, 0.7], "as": "Little"},
         {"op": "extrude", "select": {"group": "Palm End", "where": {"x": [-0.02, 0]}}, "distance": [0.035, 0.03, 0.022], "scale": [0.9, 0.9, 0.7], "as": "Ring"},
         {"op": "extrude", "select": {"group": "Palm End", "where": {"x": [0, 0.02]}}, "distance": [0.04, 0.03, 0.025], "scale": [0.9, 0.9, 0.7], "as": "Middle"},
         {"op": "extrude", "select": {"group": "Palm End", "where": {"x": {">": 0.02}}}, "distance": [0.035, 0.028, 0.022], "scale": [0.9, 0.9, 0.7], "as": "Index"},
         {"op": "group", "select": {"facing": {"direction": "right", "within": 30}, "where": {"y": [0.6, 0.675]}}, "as": "Thumb Base"},
         {"op": "extrude", "select": "Thumb Base", "distance": [0.03, 0.025], "scale": [0.8, 0.75], "offset": [0, 0.015, 0], "as": "Thumb"},
         {"op": "relax", "select": {"where": {"y": [0.05, 0.5]}}, "iterations": 2}]
        """

    @Test func growsAnArmWithAHandFromATube() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildCageOpsToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let part: [String: Any] = ["name": "Arm", "shape": "cage", "from": ["shape": "cylinder", "segments": [4, 1]],
                                   "size": [0.13, 0.06, 0.13], "position": [0, 0.03, 0], "levels": 2, "look": "skin"]
        try call(session, "meshBuild.new", ["name": "Arm", "build": ["parts": [part]]])
        let result = try call(session, "meshBuild.cage", ["path": "Arm.meshbuild", "part": "Arm", "ops": try json(Self.armOps)])
        let warnings = result["warnings"] as? [String] ?? ["missing"]
        #expect(warnings.isEmpty, "\(warnings)")
        let ops = try #require(result["ops"] as? [[String: Any]])
        #expect(ops.count == 13 && ops.allSatisfy { ($0["warnings"] as? [String])?.isEmpty ?? false })
        // The groups the ops wrote.
        let faceGroups = try #require(result["faceGroups"] as? [String: [Int]])
        for name in ["Wrist", "Palm End", "Little", "Ring", "Middle", "Index", "Thumb", "Thumb Base"] {
            #expect(!(faceGroups[name] ?? []).isEmpty, "\(name)")
        }
        // Closed, and shaped like an arm: about 0.85 m from the ground to the fingertips, the
        // hand wider than deep, the thumb out to the side.
        let file = try call(session, "meshBuild.get", ["path": "Arm.meshbuild"])
        let parts = try JSONSerialization.data(withJSONObject: (file["build"] as? [String: Any])?["parts"] ?? [])
        let arm = try #require(try JSONDecoder().decode([MeshBuildPart].self, from: parts).first)
        let cage = try #require(MeshBuildCageEdit(part: arm))
        #expect(cage.isClosed)
        let bounds = try #require(result["bounds"] as? [String: Any])
        let size = try #require(bounds["size"] as? [Double])
        #expect(bounds["base"] as? Double == 0)
        #expect(size[1] > 0.7 && size[1] < 0.95, "\(size)")
        #expect(size[0] > size[2] && size[0] < 0.2, "\(size)")
        let tips: [[Vec3]] = ["Little", "Ring", "Middle", "Index"].map { name in
            cage.faceGroups[name]!.flatMap { cage.faces[$0] }.map { cage.points[$0] }
        }
        let heights: [Float] = tips.map { $0.map(\.y).max()! }
        #expect(heights.allSatisfy { $0 <= heights[2] + 1e-5 })
        let across: [Float] = tips.map { tip in tip.map(\.x).reduce(0, +) / Float(tip.count) }
        #expect(across == across.sorted())
        let thumb = cage.faceGroups["Thumb"]!.flatMap { cage.faces[$0] }.map { cage.points[$0] }
        #expect(thumb.map(\.x).min()! > tips[3].map(\.x).max()!)
        let triangles = try #require(result["triangles"] as? Int)
        #expect(triangles > 3000 && triangles < 20000, "\(triangles)")
        print("MeshBuildCageOpsToolsTests arm: size \(size), \(cage.points.count) points, \(cage.faces.count) faces, \(triangles) triangles")
        // One undo step brings back the tube.
        try call(session, "edit.undo")
        let undone = try call(session, "meshBuild.get", ["path": "Arm.meshbuild"])
        let back = ((undone["build"] as? [String: Any])?["parts"] as? [[String: Any]])?.first
        #expect((back?["points"] as? [[Double]])?.count == 8 && back?["faceGroups"] == nil)
    }

    @Test func errorsChangeNothing() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildCageOpsToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let parts: [[String: Any]] = [["name": "Body", "shape": "cage", "from": ["shape": "box", "segments": [1, 1, 1]], "size": [0.4, 0.4, 0.4], "position": [0, 0.2, 0]],
                                      ["name": "Base", "shape": "box", "size": [0.1, 0.1, 0.1], "position": [0, 0.05, 0]]]
        try call(session, "meshBuild.new", ["name": "Box", "build": ["parts": parts]])
        let before = try call(session, "meshBuild.get", ["path": "Box.meshbuild"])["build"] as? [String: Any]
        #expect(throws: (any Error).self) { try call(session, "meshBuild.cage", ["path": "Box.meshbuild", "part": "Nope", "ops": [["op": "relax"]]]) }
        #expect(throws: (any Error).self) { try call(session, "meshBuild.cage", ["path": "Box.meshbuild", "part": "Base", "ops": [["op": "relax"]]]) }
        do {
            try call(session, "meshBuild.cage", ["path": "Box.meshbuild", "part": "Body",
                                                  "ops": [["op": "relax"], ["op": "extrude", "select": "Missing", "distance": 0.1]]])
            Issue.record("expected an error")
        } catch {
            #expect("\(error)".contains("ops[1] (extrude): no group named 'Missing'"), "\(error)")
        }
        let after = try call(session, "meshBuild.get", ["path": "Box.meshbuild"])["build"] as? [String: Any]
        #expect(NSDictionary(dictionary: before ?? [:]).isEqual(to: after ?? [:]))
        // A select reads indices without writing the file.
        let selected = try call(session, "meshBuild.cage", ["path": "Box.meshbuild", "part": "Body",
                                                            "ops": [["op": "select", "select": ["facing": "up"]]]])
        let first = try #require((selected["ops"] as? [[String: Any]])?.first)
        #expect((first["faces"] as? [Int])?.count == 1 && (first["points"] as? [Int])?.count == 4)
        #expect(selected["points"] as? Int == 8 && selected["faces"] as? Int == 6)
        // The tool is listed and documented.
        #expect(EditorMeshBuildCommands.all.contains { $0 == MeshBuildCageCommand.self })
        #expect(session.commands.info("meshBuild.cage")?.isUndoable == true)
    }

    @Test func mirroredCageThroughTheTool() throws {
        // A welded half head: extrude a snout from the front faces on the seam.
        let full = MeshBuildCage.box(2, 2, 2)
        let keep = full.points.indices.filter { full.points[$0].x > -1e-6 }
        let remap = Dictionary(uniqueKeysWithValues: keep.enumerated().map { ($0.element, $0.offset) })
        var part = MeshBuildPart(name: "Head", shape: .cage, position: Vec3(0, 0.25, 0))
        part.points = keep.map { full.points[$0] * 0.5 }
        part.faces = full.faces.filter { f in f.allSatisfy { remap[$0] != nil } && !f.allSatisfy { abs(full.points[$0].x) < 1e-6 } }
            .map { $0.map { remap[$0]! } }
        part.mirror = [.x]
        let build = MeshBuild(parts: [part])
        let ops = try JSONDecoder().decode([MeshBuildCageOp].self, from: Data("""
            [{"op": "extrude", "select": {"facing": "front"}, "distance": 0.1, "scale": 0.6, "as": "Snout"},
             {"op": "move", "select": "Snout", "by": [0.05, -0.03, 0], "falloff": 0.1}]
            """.utf8))
        let (edited, results) = try MeshBuildCageCommand.edited(build, part: "Head", ops: ops)
        #expect(results.allSatisfy { $0.warnings.isEmpty })
        let head = edited.parts[0]
        let snout = try #require(head.pointGroups?["Snout"])
        #expect(snout.filter { head.points![$0].x == 0 }.count == 3)
        #expect(head.shapeWarnings.isEmpty && MeshBuildCheck.spatial(edited).warnings.isEmpty, "\(MeshBuildCheck.spatial(edited).warnings)")
        #expect(MeshBuild(parts: [head]).expansion().copies.isEmpty)
    }
}
