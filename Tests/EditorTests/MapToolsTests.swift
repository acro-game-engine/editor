import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// ACRO_NEEDS 30: an agent bakes zone maps over MCP (`map.bake` from the open scene and from a
// terrain), reads, edits and lists them, and the files import as tile textures.

@MainActor
@Suite(.serialized) struct MapToolsTests {
    private func project() throws -> (EditorSession, URL) {
        EditorComponentCatalog.registerBuiltins()
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MapToolsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return (session, folder)
    }

    @discardableResult
    private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
        let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    @Test func agentBakesZoneMapsFromASceneAndATerrain() throws {
        let (session, folder) = try project()
        defer { try? FileManager.default.removeItem(at: folder) }
        try call(session, "terrain.new", ["folder": "Terrain", "name": "Vale", "resolution": 65, "seed": 3, "place": true])
        try call(session, "path.new", ["folder": "Paths", "name": "Road", "kind": "road", "terrain": "Terrain/Vale.terrain", "place": true])
        try call(session, "path.new", ["folder": "Paths", "name": "Gryphon", "kind": "cable", "place": true,
                                       "points": [[-40, 20, -40], [0, 30, 10], [40, 20, 40]]])
        let world = session.world
        var gryphon: Entity?
        world.query(PrefabInstance.self) { entity, instance in
            if session.assets?.path(of: instance.prefab.asset) == "Paths/Gryphon.path" { gryphon = entity }
        }
        world.add(Tags("route"), to: try #require(gryphon))
        // A house (8 x 6 x 8 m) and a place name.
        world.spawn(Transform(position: Vec3(20, 3, -20), scale: Vec3(8, 6, 8)), Name("House"), MeshRenderer(mesh: .cube))
        world.spawn(Transform(position: Vec3(-30, 0, 30)), Name("Elmsbrook"), MapIcon(kind: "label"))
        world.propagateTransforms()

        let baked = try call(session, "map.bake", ["source": "scene", "name": "Elmsbrook Vale", "continent": "Eastlands", "tileSize": 64, "zooms": 2,
                                                   "waterLevel": 6])
        #expect(baked["path"] as? String == "Maps/Elmsbrook Vale.mapzone")
        #expect(baked["tiles"] as? Int == 5)
        #expect((baked["warnings"] as? [String])?.isEmpty == true, "\(baked["warnings"] ?? "")")
        let summary = baked["summary"] as? String ?? ""
        #expect(summary.contains("1 terrain, 1 path, ") && summary.contains("footprints, 1 route"), "\(summary)")  // the house and a starter-scene prop
        #expect((baked["routes"] as? [String])?.first?.hasPrefix("Gryphon") == true)
        #expect(((baked["labels"] as? [[String: Any]])?.first?["text"] as? String) == "Elmsbrook")
        let image = try #require(baked["image"] as? [String: Any])
        #expect(image["width"] as? Int == 64 && image["mimeType"] as? String == "image/png")
        let bounds = try #require(baked["bounds"] as? [String: Any])
        #expect((bounds["minX"] as? Double) == -64 && (bounds["maxZ"] as? Double) == 64)

        // The file imported as tile textures.
        let assets = try #require(session.assets)
        let id = try #require(assets.id(forPath: "Maps/Elmsbrook Vale.mapzone"))
        #expect(assets.record(id)?.objects.map(\.id).sorted() == ["tile_0_0_0", "tile_1_0_0", "tile_1_0_1", "tile_1_1_0", "tile_1_1_1"])

        // From a terrain alone; realistic without a window is a shaded albedo (said in a warning).
        let terrainOnly = try call(session, "map.bake", ["terrain": "Terrain/Vale.terrain", "path": "Maps/Vale Shaded.mapzone", "tileSize": 64,
                                                         "zooms": 1, "style": "realistic"])
        #expect(terrainOnly["style"] as? String == "realistic" && terrainOnly["tiles"] as? Int == 1)
        #expect((terrainOnly["warnings"] as? [String])?.contains { $0.contains("shaded albedo") } == true)
        #expect((terrainOnly["summary"] as? String)?.contains("1 path") == true, "the road follows the terrain")

        // Read a tile, edit labels (one undo step), list.
        let got = try call(session, "map.get", ["path": "Maps/Elmsbrook Vale.mapzone", "tile": "1/1/0"])
        #expect((got["image"] as? [String: Any])?["width"] as? Int == 64)
        #expect(throws: (any Error).self) { try call(session, "map.get", ["path": "Maps/Elmsbrook Vale.mapzone", "tile": "3/0/0"]) }
        let edited = try call(session, "map.edit", ["path": "Maps/Elmsbrook Vale.mapzone", "addLabels": [["text": "Old Mill", "position": [10, 5]]]])
        #expect((edited["labels"] as? [[String: Any]])?.count == 2)
        try call(session, "edit.undo")
        #expect(assets.mapZone(of: id)?.labels.count == 1)
        let list = try call(session, "map.list")
        #expect((list["zones"] as? [[String: Any]])?.compactMap { $0["name"] as? String }.sorted() == ["Elmsbrook Vale", "Vale"])

        // Baking again over the file keeps its continent and labels.
        let again = try call(session, "map.bake", ["source": "scene", "path": "Maps/Elmsbrook Vale.mapzone", "name": "Elmsbrook Vale", "tileSize": 64, "zooms": 2])
        #expect(again["continent"] as? String == "Eastlands")
        #expect(throws: (any Error).self) { try call(session, "map.bake", ["source": "scene", "tileSize": 100]) }
        #expect(!session.commands.isAvailable("map.discovery"), "play mode only")
    }
}
