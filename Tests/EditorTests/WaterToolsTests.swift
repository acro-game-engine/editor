import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene

// The water tools as an agent uses them (water.* tools, JSON in and out): profiles with undo and
// nested edits, placing a surface, the Terrain hook (water.lake) and the Path hook
// (water.river), and sampling the waves (Roadmap 5A).

@MainActor private func makeWaterSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func waterCall(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> Any {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
}

@MainActor private func waterProject(_ name: String) throws -> (EditorSession, URL) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WaterToolsTests-\(name)-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let session = makeWaterSession()
    try waterCall(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
    return (session, folder)
}

@MainActor
@Suite struct WaterToolsTests {
    @Test func water5ANewEditPlaceAndUndo() throws {
        let (session, folder) = try waterProject("edit")
        defer { try? FileManager.default.removeItem(at: folder) }

        let created = try #require(try waterCall(session, "water.new", ["name": "Harbor", "folder": "Water", "preset": "ocean",
                                                                        "settings": ["foam": ["crests": 0.8], "wind": 9]]) as? [String: Any])
        #expect(created["path"] as? String == "Water/Harbor.water")
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(session.isWaterFile(id))
        let profile = try #require(session.assets?.waterProfile(of: id))
        #expect(profile.foam.crests == 0.8 && profile.wind == 9)
        #expect(profile.color == WaterPreset.ocean.profile.color, "the preset's other keys")
        #expect((created["waves"] as? [Any])?.isEmpty == false, "the wind makes waves")
        #expect((created["crestHeight"] as? Double ?? 0) > 0.3)

        // Nested edits merge; unknown keys are refused; warnings come back; undo restores.
        try waterCall(session, "water.edit", ["path": "Water/Harbor.water", "changes": ["foam": ["shoreDepth": 2]]])
        #expect(session.assets?.waterProfile(of: id)?.foam.shoreDepth == 2)
        #expect(session.assets?.waterProfile(of: id)?.foam.crests == 0.8)
        #expect(throws: (any Error).self) { try waterCall(session, "water.edit", ["path": "Water/Harbor.water", "changes": ["nope": 1]]) }
        let warned = try #require(try waterCall(session, "water.edit", ["path": "Water/Harbor.water", "changes": ["roughness": 4]]) as? [String: Any])
        #expect((warned["warnings"] as? [String])?.contains { $0.contains("roughness") } == true)
        #expect(session.performUndo())
        #expect(session.assets?.waterProfile(of: id)?.roughness == profile.roughness)

        // set with a preset replaces everything.
        try waterCall(session, "water.set", ["path": "Water/Harbor.water", "preset": "swamp"])
        #expect(session.assets?.waterProfile(of: id) == WaterPreset.swamp.profile)
        #expect(session.performUndo())
        #expect(session.assets?.waterProfile(of: id)?.wind == 9)

        // Place: a new box surface at a height, then the same entity switched to an ocean.
        let placed = try #require(try waterCall(session, "water.place", ["path": "Water/Harbor.water", "position": [0, 2, 0], "size": [30, 20],
                                                                         "name": "Water5A Pool"]) as? [String: Any])
        let entityID = try #require(placed["entity"] as? String)
        let entity = try #require(EntityID(entityID).flatMap { session.world.entity(for: $0) })
        var body = try #require(session.world.get(WaterBody.self, for: entity))
        #expect(body.profile == AssetReference(id).description && body.shape == .box && body.size == Vec2(30, 20))
        #expect(placed["height"] as? Double == 2)
        try waterCall(session, "water.place", ["entity": entityID, "preset": "storm", "shape": "ocean"])
        body = try #require(session.world.get(WaterBody.self, for: entity))
        #expect(body.profile == "preset:storm" && body.shape == .ocean)
        #expect(session.performUndo())
        #expect(session.world.get(WaterBody.self, for: entity)?.shape == .box)

        // Sampling: the surface's height at the body, nothing beside it.
        let samples = try #require(try waterCall(session, "water.sample", ["points": [[0, 0, 0], [100, 0, 0]], "time": 1]) as? [[String: Any]])
        #expect(samples.count == 2)
        let height = try #require(samples[0]["surfaceHeight"] as? Double)
        #expect(abs(height - 2) < 2, "around the rest height: \(height)")
        #expect(samples[0]["entity"] as? String == entityID)
        #expect(samples[1]["surfaceHeight"] == nil || samples[1]["surfaceHeight"] is NSNull)

        // Examples.
        let examples = try #require(try waterCall(session, "water.examples") as? [[String: Any]])
        #expect(examples.map { $0["name"] as? String } == WaterPreset.allCases.map(\.rawValue))
        let ocean = try #require(try waterCall(session, "water.examples", ["preset": "ocean"]) as? [[String: Any]])
        #expect(ocean.first?["profile"] != nil)
        #expect(throws: (any Error).self) { try waterCall(session, "water.examples", ["preset": "lava"]) }
    }

    @Test func water5ALakeFillsATerrainBasinAndRiverFollowsAPath() throws {
        let (session, folder) = try waterProject("hooks")
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = try #require(session.assets)

        // A terrain with a bowl in the middle, placed 10 m east.
        try waterCall(session, "terrain.new", ["name": "Valley", "folder": "Maps", "size": [64, 64], "resolution": 33, "seed": 1])
        let terrainID = try #require(assets.id(forPath: "Maps/Valley.terrain"))
        var terrain = try #require(assets.terrain(of: terrainID))
        terrain.resolution = terrain.res
        terrain.normalizeData()
        for j in 0..<terrain.res {
            for i in 0..<terrain.res {
                let p = terrain.position(x: i, z: j)
                let r = (p.x * p.x + p.y * p.y).squareRoot()
                terrain.heightData[j * terrain.res + i] = UInt16(min(max((r / 32) * 0.8 + 0.1, 0), 1) * 65535)
            }
        }
        _ = try assets.writeTerrain(terrain, to: terrainID)
        let placed = try #require(try waterCall(session, "asset.instantiate", ["asset": AssetReference(terrainID).description, "position": [10, 0, 0]]) as? [String: Any])
        #expect(placed.isEmpty == false)
        let fresh = try #require(assets.terrain(of: terrainID))
        let bottom = fresh.heightAt(x: 0, z: 0)
        let level = bottom + 0.4 * fresh.heightRange * 0.8  // the bowl's rim is at r = 16 m

        let lake = try #require(try waterCall(session, "water.lake", ["level": level, "name": "Water5A Lake"]) as? [String: Any])
        let samples = try #require(lake["samples"] as? Int)
        #expect(samples > 20 && samples < 33 * 33 / 2, "the bowl, not the whole terrain: \(samples)")
        #expect(abs((lake["maxDepth"] as? Double ?? 0) - Double(level - bottom)) < 0.3)
        let lakeEntity = try #require((lake["entity"] as? String).flatMap { EntityID($0) }.flatMap { session.world.entity(for: $0) })
        let body = try #require(session.world.get(WaterBody.self, for: lakeEntity))
        let center = session.world.worldMatrix(of: lakeEntity).c3
        #expect(body.shape == .box && abs(center.x - 10) < 2 && abs(center.z) < 2, "centered on the bowl: \(center)")
        #expect(body.size.x > 20 && body.size.x < 44, "about the bowl's width: \(body.size)")
        #expect(abs(center.y - level) < 1e-4)
        // Above the terrain's highest point it refuses; the undo removes the lake.
        #expect(throws: (any Error).self) { try waterCall(session, "water.lake", ["level": bottom - 1]) }
        #expect(session.performUndo())
        #expect(session.world.count(of: WaterBody.self) == 0)

        // A river path, placed: the river follows its centerline at its water strip's height.
        try waterCall(session, "path.new", ["name": "Creek", "folder": "Paths", "kind": "river", "points": [[0, 1, 0], [20, 1, 5], [40, 1, 0]],
                                            "place": true])
        let river = try #require(try waterCall(session, "water.river", ["name": "Water5A River"]) as? [String: Any])
        let riverEntity = try #require((river["entity"] as? String).flatMap { EntityID($0) }.flatMap { session.world.entity(for: $0) })
        let riverBody = try #require(session.world.get(WaterBody.self, for: riverEntity))
        #expect(riverBody.shape == .river && riverBody.profile == "preset:river")
        #expect(riverBody.points.count >= 5)
        #expect(abs(riverBody.width - 8) < 0.01, "the river preset's water strip")
        let first = try #require(riverBody.points.first), last = try #require(riverBody.points.last)
        #expect(length(first - Vec3(0, 0.8, 0)) < 0.2 && length(last - Vec3(40, 0.8, 0)) < 0.2, "\(first) \(last)")
        // The current runs along it.
        let flow = try #require(try waterCall(session, "water.sample", ["points": [[20, 0, 5]]]) as? [[String: Any]])
        let current = try #require(flow.first?["flow"] as? [Double])
        #expect(current[0] > 0.3, "downstream: \(current)")
    }
}
