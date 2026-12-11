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

// Subdivision cages through the tools, the editor's handle helpers and starter, and the examples.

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
@Suite struct MeshBuildCageToolsTests {
    @Test func examplesBuildWithoutWarnings() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildCageToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        for example in MeshBuildExamples.cageExamples {
            let build = example.build
            #expect(build.parts.contains { $0.shape == .cage && $0.points != nil })
            #expect(build.parts.allSatisfy { $0.shapeWarnings.isEmpty }, "\(example.name): \(build.parts.flatMap(\.shapeWarnings))")
            #expect(MeshBuildCheck.spatial(build).warnings.isEmpty, "\(example.name): \(MeshBuildCheck.spatial(build).warnings)")
            let compact = try MeshBuildExamplesCommand.compact(build)
            let created = try call(session, "meshBuild.new", ["name": example.name,
                                                              "build": try JSONSerialization.jsonObject(with: JSONEncoder().encode(compact))])
            #expect((created["warnings"] as? [String]) == [], "\(example.name): \(created["warnings"] ?? "")")
            let bounds = try #require(created["bounds"] as? [String: Any])
            #expect(bounds["base"] as? Double == 0, "\(example.name) stands on y=0")
            let triangles = try #require(created["triangles"] as? Int)
            // The Realistic Human is a full figure whose face and hands need levels 2 on dense cages
            // (levels 1 showed faceted fingers and cheek lumps), so it gets a larger allowance.
            let limit = example.name == "Realistic Human" ? 150_000 : 60_000
            #expect(triangles > 2000 && triangles < limit, "\(example.name): \(triangles)")
            print("MeshBuildCageToolsTests \(example.name): \(bounds["size"] ?? ""), \(triangles) triangles")
        }
        // The welded body makes no mirror copies; the wheels mirror on their own.
        let car = MeshBuildExamples.sportsCar.build.expansion()
        #expect(!car.copies.contains { $0.hasPrefix("Body") || $0.hasPrefix("Canopy") })
        #expect(car.copies.filter { $0.hasPrefix("Wheel") }.count == 3)
        #expect(EditorMeshBuildCommands.formatDoc.contains("shape `cage`") && EditorMeshBuildCommands.formatDoc.contains("|cage,"))
    }

    @Test func toolsWriteOutFromStarts() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildCageToolsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let part: [String: Any] = ["name": "Pebble", "shape": "cage", "from": ["shape": "sphere", "segments": [2, 2, 2]],
                                   "size": [0.4, 0.2, 0.3], "position": [0, 0.1, 0]]
        let created = try call(session, "meshBuild.new", ["name": "Pebble", "build": ["parts": [part]]])
        #expect(!((created["warnings"] as? [String]) ?? []).contains { $0.contains("cage") }, "\(created["warnings"] ?? "")")
        let got = try call(session, "meshBuild.get", ["path": "Pebble.meshbuild"])
        let parts = try #require((got["build"] as? [String: Any])?["parts"] as? [[String: Any]])
        let points = try #require(parts[0]["points"] as? [[Double]])
        #expect(points.count == 26 && parts[0]["from"] == nil)
        #expect(parts[0]["size"] as? [Double] == [1, 1, 1])
        #expect(points.map { abs($0[0]) }.max()! > 0.19 && points.map { abs($0[0]) }.max()! < 0.21)
        // meshBuild.edit writes out a `from` given in an update too.
        try call(session, "meshBuild.edit", ["path": "Pebble.meshbuild", "updateParts": ["Pebble": ["points": NSNull(), "from": "box", "faces": NSNull()]]])
        let edited = try call(session, "meshBuild.get", ["path": "Pebble.meshbuild"])
        let after = try #require(((edited["build"] as? [String: Any])?["parts"] as? [[String: Any]])?.first)
        #expect((after["points"] as? [[Double]])?.count == 26 && after["from"] == nil)
    }

    @Test func handleHelpersMoveCagePoints() throws {
        // A cage still on `from`: its points are the unit start's; moving one writes them out in meters.
        var part = MeshBuildPart(name: "MeshBuildCageToolsTests Blob", shape: .cage, size: Vec3(2, 1, 1))
        part.from = MeshBuildCageStart(.box, segments: [1, 1, 1])
        let raw = try #require(MeshBuildHandleEdits.cagePoints(of: part))
        #expect(raw.count == 8)
        let before = try #require(part.geometry()).bounds
        MeshBuildHandleEdits.moveCagePoint(0, to: raw[0], in: &part)
        #expect(part.from == nil && part.size == Vec3(1, 1, 1))
        #expect(part.points?[0] == raw[0] * Vec3(2, 1, 1))
        #expect(length(try #require(part.geometry()).bounds.halfExtent - before.halfExtent) < 1e-4)
        MeshBuildHandleEdits.moveCagePoint(1, to: Vec3(1.5, -0.5, -0.5), in: &part)
        #expect(part.points?[1] == Vec3(1.5, -0.5, -0.5))
        // A welded half keeps its seam points on the mirror plane.
        var half = MeshBuildPart(name: "MeshBuildCageToolsTests Half", shape: .cage, position: Vec3(0, 1, 0))
        half.points = [Vec3(0, 0, 0), Vec3(0.5, 0, 0), Vec3(0.5, 0.5, 0), Vec3(0, 0.5, 0)]
        half.faces = [[0, 1, 2, 3]]
        half.mirror = [.x]
        MeshBuildHandleEdits.moveCagePoint(3, to: Vec3(0.2, 0.7, 0.1), in: &half)
        #expect(half.points?[3] == Vec3(0, 0.7, 0.1))
        MeshBuildHandleEdits.moveCagePoint(2, to: Vec3(0.6, 0.6, 0), in: &half)
        #expect(half.points?[2] == Vec3(0.6, 0.6, 0))
        // The wireframe is the welded cage.
        let wire = try #require(MeshBuildHandleEdits.cageWireframe(of: half))
        #expect(wire.points.count == 6 && wire.edges.count == 7)
        // Corner points.
        MeshBuildHandleEdits.setCornerPoint(2, true, in: &half)
        MeshBuildHandleEdits.setCornerPoint(1, true, in: &half)
        #expect(half.cornerPoints == [1, 2] && MeshBuildHandleEdits.isCornerPoint(2, of: half))
        MeshBuildHandleEdits.setCornerPoint(1, false, in: &half)
        MeshBuildHandleEdits.setCornerPoint(2, false, in: &half)
        #expect(half.cornerPoints == nil)
        #expect(MeshBuildHandleEdits.pathPoints(of: half) == nil && MeshBuildHandleEdits.cagePoints(of: pipeLike) == nil)
    }

    private var pipeLike: MeshBuildPart { MeshBuildPart(name: "Pipe", shape: .sweep) }

    @Test func starterIsAWrittenOutRoundedBox() throws {
        var part = MeshBuildPart(name: "Cage", shape: .cage)
        MeshBuilderView.applyCageStarter(to: &part)
        #expect(part.points?.count == 26 && part.faces?.count == 24 && part.from == nil)
        var warnings: [String] = []
        let g = try #require(part.geometry(warnings: &warnings))
        #expect(warnings.isEmpty)
        #expect(g.bounds.halfExtent.x > 0.2 && g.bounds.halfExtent.x < 0.3)
        #expect(MeshBuilderView.shapeButtons.contains { $0.0 == .cage })
    }
}
