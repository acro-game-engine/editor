import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineAssets
@testable import EngineMeshBuild

// Relative placement through the meshBuild.* tools: attach and anchors reported in results,
// pattern and relative edits (updateParts patterns, moveBy / rotateBy / scaleBy, transformParts),
// repeat along / on, and include parts reading other files of the project.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("MeshBuildRelationsToolsTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

private func close(_ a: Vec3, _ b: Vec3, _ tolerance: Float = 0.002) -> Bool { length(a - b) <= tolerance }

private func vec(_ any: Any?) -> Vec3? {
    guard let a = any as? [Double], a.count == 3 else { return nil }
    return Vec3(Float(a[0]), Float(a[1]), Float(a[2]))
}

private func part(_ build: MeshBuild, _ name: String) -> MeshBuildPart? { build.parts.first { $0.name == name } }

@MainActor
@Suite struct MeshBuildRelationsToolsTests {
    @Test func attachIsReportedAndFollowsTheTarget() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let created = try call(session, "meshBuild.new", [
            "name": "Mug",
            "build": ["parts": [
                ["name": "Body", "shape": "cylinder", "size": [0.08, 0.1, 0.08], "position": [0, 0.05, 0]],
                ["name": "Handle", "shape": "torus", "parent": "Body", "rotation": [90, 0, 0], "size": [0.05, 0.01, 0.05],
                 "attach": ["from": "right", "offset": -0.004]],
            ]],
        ])
        let attached = try #require(created["attached"] as? [[String: Any]])
        #expect(attached.count == 1 && attached[0]["part"] as? String == "Handle" && attached[0]["to"] as? String == "Body")
        let position = try #require(vec(attached[0]["position"]))
        #expect(abs(position.x - 0.036) < 0.002 && abs(position.y) < 0.002, "in the body's space, sunk 4 mm: \(position)")
        #expect((created["warnings"] as? [String] ?? []).allSatisfy { !$0.contains("Handle") }, "\(created["warnings"] ?? "")")

        // Widen the body: the handle follows.
        let edited = try call(session, "meshBuild.edit", ["path": "Mug.meshbuild", "updateParts": ["Body": ["size": [0.12, 0.1, 0.12]]]])
        let moved = try #require(vec((edited["attached"] as? [[String: Any]])?.first?["position"]))
        #expect(abs(moved.x - 0.056) < 0.002, "\(moved)")
        // meshBuild.query sees the attached place too.
        let query = try call(session, "meshBuild.query", ["path": "Mug.meshbuild", "measure": ["a": "Body", "b": "Handle"]])
        #expect(query["measure"] != nil)
    }

    @Test func patternsAndRelativeEdits() throws {
        let build = MeshBuild(parts: [
            MeshBuildPart(name: "Top", position: Vec3(0, 1, 0), size: Vec3(2, 0.1, 1)),
            MeshBuildPart(name: "Leg Front Left", parent: "Top", position: Vec3(-0.9, -0.5, -0.4), size: Vec3(0.1, 1, 0.1)),
            MeshBuildPart(name: "Leg Front Right", parent: "Top", position: Vec3(0.9, -0.5, -0.4), size: Vec3(0.1, 1, 0.1)),
            MeshBuildPart(name: "Leg Back Left", parent: "Top", position: Vec3(-0.9, -0.5, 0.4), size: Vec3(0.1, 1, 0.1)),
            MeshBuildPart(name: "Lamp", position: Vec3(1, 0, 0)),
        ])
        typealias Args = MeshBuildEditCommand.Arguments
        // A glob key changes every match.
        let colored = try MeshBuildEditCommand.edited(build, with: Args(updateParts: ["Leg*": .object(["color": .array([.int(1), .int(0), .int(0)])])]))
        #expect(colored.parts.filter { $0.name.hasPrefix("Leg") }.allSatisfy { $0.color == Vec3(1, 0, 0) } && colored.parts[0].color != Vec3(1, 0, 0))
        // A list key and moveBy.
        let moved = try MeshBuildEditCommand.edited(build, with: Args(updateParts: ["Leg Front Left, * Right": .object(["moveBy": .array([.int(0), .double(0.1), .int(0)])])]))
        #expect(close(part(moved, "Leg Front Left")!.position, Vec3(-0.9, -0.4, -0.4)) && close(part(moved, "Leg Front Right")!.position, Vec3(0.9, -0.4, -0.4)))
        #expect(part(moved, "Leg Back Left")!.position == Vec3(-0.9, -0.5, 0.4))
        // rotateBy about a point: Lamp at x=1 turned 90° about y round the origin goes to z=-1.
        let turned = try MeshBuildEditCommand.edited(build, with: Args(updateParts: ["Lamp": .object(["rotateBy": .array([.int(0), .int(90), .int(0)]), "about": .array([.int(0), .int(0), .int(0)])])]))
        #expect(close(part(turned, "Lamp")!.position, Vec3(0, 0, -1)) && close(part(turned, "Lamp")!.rotation, Vec3(0, 90, 0)))
        // transformParts: scale the table about its top; legs follow their parent and grow.
        let scaled = try MeshBuildEditCommand.edited(build, with: Args(transformParts: [
            MeshBuildPartTransform(parts: MeshBuildPartSelector(["Top", "Leg*"]), scaleBy: MeshBuildScaleBy(Vec3(2, 2, 2)), about: .point(Vec3(0, 0, 0))),
        ]))
        #expect(close(part(scaled, "Top")!.position, Vec3(0, 2, 0)) && close(part(scaled, "Top")!.size, Vec3(4, 0.2, 2)))
        #expect(close(part(scaled, "Leg Front Left")!.position, Vec3(-1.8, -1, -0.8)) && close(part(scaled, "Leg Front Left")!.size, Vec3(0.2, 2, 0.2)))
        // A move of a parent and its child moves the child once.
        let both = try MeshBuildEditCommand.edited(build, with: Args(transformParts: [
            MeshBuildPartTransform(parts: MeshBuildPartSelector(["Top", "Leg Back Left"]), moveBy: Vec3(1, 0, 0)),
        ]))
        #expect(part(both, "Leg Back Left")!.position == Vec3(-0.9, -0.5, 0.4) && close(part(both, "Top")!.position, Vec3(1, 1, 0)))
        // Unknown patterns name close parts.
        #expect(throws: CommandError.self) { try MeshBuildEditCommand.edited(build, with: Args(updateParts: ["Legg*": .object(["color": .array([.int(0), .int(0), .int(0)])])])) }
        do {
            _ = try MeshBuildEditCommand.edited(build, with: Args(updateParts: ["Lam": .object(["moveBy": .array([.int(0), .int(1), .int(0)])])]))
            Issue.record("expected an error")
        } catch {
            #expect("\(error)".contains("'Lamp'"), "\(error)")
        }
        #expect(MeshBuildEditTransforms.glob("* Left", "Leg Front Left") && !MeshBuildEditTransforms.glob("Leg ?", "Leg 12"))
    }

    @Test func includePartsReadTheProjectsFiles() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        try call(session, "meshBuild.new", ["name": "Wheel", "folder": "Props", "build": ["parts": [
            ["name": "Tyre", "shape": "cylinder", "rotation": [0, 0, 90], "size": [0.6, 0.2, 0.6], "position": [0, 0.3, 0]],
        ]]])
        let cart = try call(session, "meshBuild.new", ["name": "Cart", "build": ["parts": [
            ["name": "Bed", "size": [1, 0.1, 2], "position": [0, 0.6, 0]],
            ["name": "Wheel Left", "shape": "include", "build": "Props/Wheel.meshbuild", "parent": "Bed", "position": [-0.6, -0.6, -0.6],
             "mirror": "x", "repeat": ["count": 2, "offset": [0, 0, 1.2]]],
        ]]])
        #expect((cart["includes"] as? [String: String])?["Wheel Left"] == "Props/Wheel.meshbuild")
        #expect((cart["warnings"] as? [String] ?? []).allSatisfy { !$0.contains("include") }, "\(cart["warnings"] ?? "")")
        let bounds = try #require(cart["bounds"] as? [String: Any])
        let size = try #require(vec(bounds["size"]))
        #expect(abs(size.x - 1.4) < 0.01 && abs(size.y - 0.65) < 0.01, "the wheels are drawn: \(size)")
        // The importer drew them too.
        let id = try #require(session.assets?.id(forPath: "Cart.meshbuild"))
        let prefab = try #require(session.assets?.prefab(AssetReference(id)))
        var names: [String] = []
        func walk(_ node: PrefabNode) { names.append(node.name); node.children.forEach(walk) }
        prefab.roots.forEach(walk)
        #expect(names.contains("Wheel Right/Tyre 2"), "\(names)")
    }

    @Test func repeatOnAndAlongThroughTheTools() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        let result = try call(session, "meshBuild.new", ["name": "Panel", "build": ["parts": [
            ["name": "Plate", "size": [1, 1, 0.02], "position": [0, 0.5, 0]],
            ["name": "Bolt", "shape": "cylinder", "parent": "Plate", "size": [0.03, 0.01, 0.03],
             "repeat": ["count": 8, "on": ["part": "Plate", "facing": "front", "seed": 5, "flush": true, "axis": "y"]]],
            ["name": "Rivet", "shape": "sphere", "parent": "Plate", "size": [0.01, 0.01, 0.01],
             "repeat": ["along": ["path": [[-0.45, 0.45, -0.01], [0.45, 0.45, -0.01]], "spacing": 0.1]]],
        ]]])
        let patterns = try #require(result["patterns"] as? [[String: Any]])
        #expect(patterns.count == 2 && patterns.contains { $0["kind"] as? String == "on" && $0["count"] as? Int == 8 }
                && patterns.contains { $0["kind"] as? String == "along" && $0["count"] as? Int == 10 }, "\(patterns)")
        #expect((result["copies"] as? [String])?.contains("Bolt 8") == true && (result["copies"] as? [String])?.contains("Rivet 10") == true)
    }

    @Test func examplesShowingRelationsBuildWithoutWarnings() throws {
        let example = MeshBuildExamples.mugOnTray
        let expansion = example.build.expansion()
        #expect(expansion.warnings.isEmpty, "\(expansion.warnings)")
        #expect(expansion.attached.map(\.part).sorted() == ["Handle", "Mug", "Tag"] && expansion.patterns.first?.count ?? 0 >= 16)
    }
}
