import EditorCore
import Engine
import Foundation

// Zone maps (ACRO_NEEDS 30): baking `.mapzone` files from the open scene or a terrain, reading
// and editing them, and in play mode a player's discovered areas and map markers.
//
// ```
// map.bake {terrain: "Terrain/Vale.terrain", name: "Elmsbrook Vale", continent: "Eastlands", tileSize: 256, zooms: 3}
// map.bake {source: "scene", style: "realistic"}       // a top-down render of the open scene (needs the window)
// map.get {path: "Maps/Elmsbrook Vale.mapzone", tile: "1/0/1"}
// map.edit {path: "Maps/Elmsbrook Vale.mapzone", addLabels: [{text: "Elmsbrook", position: [10, -40]}]}
// map.discovery {entity: "<player>", op: "reveal", position: [0, 0], radius: 60}   // while playing
// map.markers {entity: "<player>", kinds: "all+mobs"}                              // while playing
// ```

public enum EditorMapCommands {
    public static let all: [any EditorCommand.Type] = [
        MapBakeCommand.self, MapGetCommand.self, MapEditCommand.self, MapListCommand.self, MapDiscoveryCommand.self, MapMarkersCommand.self,
    ]

    static let formatDoc = """
        A .mapzone file: name (the zone; fog of war and the world map key on it), continent (zones of one continent make the \
        world map's continent view), style (stylized | realistic), bounds {minX, minZ, maxX, maxZ} (world meters, square; north \
        is -Z, east +X), tileSize (pixels, a power of two 64…1024), zooms (levels: level 0 is the zone in one tile, level k has \
        2^k x 2^k), discoveryCells (the fog-of-war grid per side, 32), source (what it was baked from), waterLevel, labels \
        [{text, position [x, z], size}] (place names, shown where discovered), routes [{name, kind: flight, points [[x, z]…]}] \
        (flight routes: paths placed by an entity tagged route / flightPath / taxi), tiles {"z/x/y": base64 PNG}. The importer \
        makes each tile a texture (asset:<id>#tile_z_x_y) that the minimap and world map widgets draw on the GPU.
        """
}

/// What the map file tools return.
public struct MapFileResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// "Elmsbrook Vale: 3 zoom levels of 256 px tiles over 512 x 512 m (stylized), …"
    public var summary: String
    public var name: String
    public var continent: String
    public var style: String
    public var bounds: MapBounds
    public var tileSize: Int
    public var zooms: Int
    public var tiles: Int
    public var labels: [MapLabel]
    public var routes: [String]
    public var warnings: [String]
    /// A tile as a PNG (level 0 by default: the whole zone).
    public var image: CommandImage?
}

extension EditorSession {
    func resolveMapZone(_ asset: AssetReference?, _ path: String?, _ title: String) throws -> (AssetID, MapZone) {
        let id = try resolveAsset(asset, path: path, title)
        guard assets?.isMapZoneFile(id) == true, let zone = assets?.mapZone(of: id) else {
            let error = assets?.record(id)?.importError.map { " (\($0))" } ?? ""
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .mapzone file\(error)")
        }
        return (id, zone)
    }

    func mapResult(_ id: AssetID, _ zone: MapZone, tile: MapTileKey? = MapTileKey(zoom: 0, x: 0, y: 0), extraWarnings: [String] = []) -> MapFileResult {
        let warnings = zone.problems() + (assets?.record(id)?.importError.map { ["import failed: \($0)"] } ?? []) + extraWarnings
        return MapFileResult(asset: id, path: assets?.path(of: id) ?? "", summary: zone.summary, name: zone.name, continent: zone.continent,
                             style: zone.style.rawValue, bounds: zone.bounds, tileSize: zone.tileSize, zooms: zone.zooms, tiles: zone.tiles.count,
                             labels: zone.labels, routes: zone.routes.map { "\($0.name) (\($0.points.count) points)" }, warnings: warnings,
                             image: tile.flatMap { zone.image($0) }.map { CommandImage(png: $0) })
    }

    /// Writes `zone` to `path` (a new file) or over the `.mapzone` there (one undo step).
    func writeMapZone(_ zone: MapZone, path: String, title: String) throws -> (AssetID, [String]) {
        guard let assets else { throw CommandError.failed(noProjectReason) }
        let data = try zone.fileData()
        if let id = assets.id(forPath: path) {
            guard assets.isMapZoneFile(id) else { throw CommandError.failed("\(title): \(path) exists and isn't a .mapzone") }
            return (id, try applyGameplayFile(data, to: id, label: title))
        }
        let folder = path.split(separator: "/").dropLast().joined(separator: "/")
        let name = String((path.split(separator: "/").last ?? "Zone").dropLast(".mapzone".count))
        let id = try createGameplayFile(in: folder, name: name, ext: "mapzone", title: title) { try $0.createMapZone(zone, at: $1) }
        return (id, [])
    }
}

public enum MapBakeCommand: EditorDeferredCommand {
    public typealias Result = MapFileResult
    public struct Arguments: Codable, Equatable, Sendable {
        /// "scene" (the open scene: its placed terrains, paths, buildings, water, routes, labels) or "terrain" (one .terrain and the paths that follow it). Default: terrain when `terrain` is given, else scene.
        public var source: String?
        /// A .terrain (path under Assets/ or asset:<id>) for source terrain.
        public var terrain: String?
        /// The .mapzone to write (default Maps/<name>.mapzone); an existing one is baked over (one undo step).
        public var path: String?
        /// The zone's name (default: the scene's or terrain's name).
        public var name: String?
        public var continent: String?
        /// Pixels per tile edge (256).
        public var tileSize: Int?
        /// Levels (3).
        public var zooms: Int?
        /// stylized (default) or realistic.
        public var style: MapStyle?
        /// [minX, minZ, maxX, maxZ] world meters (default: the terrains, else everything; made square).
        public var bounds: [Float]?
        /// Ground below this height is water.
        public var waterLevel: Float?
        public var discoveryCells: Int?
        public init(source: String? = nil, terrain: String? = nil, path: String? = nil, name: String? = nil, continent: String? = nil,
                    tileSize: Int? = nil, zooms: Int? = nil, style: MapStyle? = nil, bounds: [Float]? = nil, waterLevel: Float? = nil,
                    discoveryCells: Int? = nil) {
            self.source = source
            self.terrain = terrain
            self.path = path
            self.name = name
            self.continent = continent
            self.tileSize = tileSize
            self.zooms = zooms
            self.style = style
            self.bounds = bounds
            self.waterLevel = waterLevel
            self.discoveryCells = discoveryCells
        }
    }

    public static let id: CommandID = "map.bake"
    public static let title = "Bake Map"
    public static let doc = "Bakes a zone map (.mapzone) for the minimap and world map: a tile pyramid of `zooms` levels of `tileSize` px tiles over the zone's square `bounds`, in `style` stylized (height tints, hill shading, contour lines, water below `waterLevel`, roads, rivers, rails and walls from .path files, buildings from the scene's meshes; works headless) or realistic (a top-down orthographic render of the scene: its materials, lighting and water; needs the editor window, else a shaded albedo of the terrain). `source` scene (the open scene, its placed .terrain and .path files, footprints of meshes 1.5 m tall or more, meshes named or tagged water, flight routes from paths placed by entities tagged route / flightPath / taxi, MapIcon {kind: label} place names) or terrain (one `terrain` centered at the origin and the paths that follow it). Writes `path` (default Maps/<name>.mapzone; baking over an existing file keeps its labels and continent unless given, as one undo step). Returns the zone's summary, bounds, warnings and the level-0 tile as a PNG. " + EditorMapCommands.formatDoc
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<MapFileResult> {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let tileSize = arguments.tileSize ?? 256
        let zooms = arguments.zooms ?? 3
        guard tileSize >= MapZone.minTileSize, tileSize <= MapZone.maxTileSize, tileSize & (tileSize - 1) == 0 else {
            throw CommandError.failed("\(title): tileSize must be a power of two from \(MapZone.minTileSize) to \(MapZone.maxTileSize)")
        }
        guard zooms >= 1, zooms <= MapZone.maxZooms else { throw CommandError.failed("\(title): zooms must be 1 to \(MapZone.maxZooms)") }
        let side = MapBaker.finestSide(tileSize: tileSize, zooms: zooms)
        guard side <= MapZone.maxImageSide else {
            throw CommandError.failed("\(title): tileSize × 2^(zooms-1) = \(side) px is over \(MapZone.maxImageSide); use fewer zooms or smaller tiles")
        }
        let useTerrain = arguments.source == "terrain" || (arguments.source == nil && arguments.terrain != nil)
        var source: MapBakeSource
        var sourceText: String
        var defaultName: String
        if useTerrain {
            guard let text = arguments.terrain, let id = assets.assetID(forTableValue: text), let path = assets.path(of: id),
                  let s = assets.mapBakeSource(terrain: id) else {
                throw CommandError.failed("\(title): `terrain` must name a .terrain file")
            }
            source = s
            sourceText = path
            defaultName = String((path.split(separator: "/").last ?? "Zone").split(separator: ".").first ?? "Zone")
        } else {
            source = assets.mapBakeSource(world: session.world)
            sourceText = session.document.url.map { "scene:" + $0.lastPathComponent } ?? "scene"
            let scene = session.document.url.map { String($0.lastPathComponent.split(separator: ".").first ?? "") } ?? ""
            defaultName = scene.isEmpty ? "Zone" : scene
        }
        if let level = arguments.waterLevel { source.waterLevel = level }
        guard !source.isEmpty else {
            throw CommandError.failed("\(title): nothing to map: the \(useTerrain ? "terrain" : "scene") has no terrain, paths or buildings")
        }
        var bounds: MapBounds
        if let b = arguments.bounds {
            guard let given = MapBounds(array: b), given.isValid else { throw CommandError.failed("\(title): bounds is [minX, minZ, maxX, maxZ]") }
            bounds = given.squared()
        } else if let suggested = source.suggestedBounds() {
            bounds = suggested
        } else {
            throw CommandError.failed("\(title): couldn't work out the bounds; pass `bounds`")
        }
        let name = arguments.name ?? defaultName
        let outPath = arguments.path ?? "Maps/\(name).mapzone"
        guard outPath.lowercased().hasSuffix(".mapzone") else { throw CommandError.failed("\(title): `path` must end in .mapzone") }
        // Baking over a file keeps what was set by hand.
        let previous = assets.id(forPath: outPath).flatMap { assets.mapZone(of: $0) }
        let continent = arguments.continent ?? previous?.continent ?? ""
        let cells = arguments.discoveryCells ?? previous?.discoveryCells ?? 32
        var notes: [String] = []
        if source.labels.isEmpty, let labels = previous?.labels { source.labels = labels }
        let style = arguments.style ?? .stylized

        func finish(_ image: Image) throws -> MapFileResult {
            let zone = MapBaker.zone(image: image, bounds: bounds, tileSize: tileSize, zooms: zooms, style: style, name: name, continent: continent,
                                     source: source, sourceText: sourceText, discoveryCells: cells)
            let (id, warnings) = try session.writeMapZone(zone, path: outPath, title: title)
            session.log.info("Baked \(outPath): \(zone.summary)")
            var counts = "\(source.terrains.count) terrain\(source.terrains.count == 1 ? "" : "s"), \(source.strokes.count) path\(source.strokes.count == 1 ? "" : "s"), "
            counts += "\(source.footprints.count) footprint\(source.footprints.count == 1 ? "" : "s"), \(source.routes.count) route\(source.routes.count == 1 ? "" : "s")"
            var result = session.mapResult(id, zone, extraWarnings: warnings + notes)
            result.summary += " (from \(counts))"
            return result
        }

        if style == .realistic, let host = session.host, host.canRender, !useTerrain {
            // A top-down orthographic render of the scene, in chunks of up to 2048 px.
            let chunk = min(side, 2048), n = side / chunk
            let top = (source.terrains.map { $0.origin.y + $0.terrain.heightRange }.max() ?? 0) + 200
            var views: [WorldCaptureView] = []
            for y in 0..<n {
                for x in 0..<n {
                    let w = bounds.width / Float(n)
                    let part = MapBounds(minX: bounds.minX + Float(x) * w, minZ: bounds.minZ + Float(y) * w,
                                         maxX: bounds.minX + Float(x + 1) * w, maxZ: bounds.minZ + Float(y + 1) * w)
                    views.append(WorldCaptureView(view: GameplayHUDMap.topDownView(bounds: part, height: top, depth: top + 1000), width: chunk, height: chunk))
                }
            }
            guard let future = host.capture(world: session.world, views: views) else { throw CommandError.failed("\(title): this editor can't render") }
            return future.map { images in
                guard images.count == views.count else { throw CommandError.failed("\(title): a view didn't render") }
                var pixels = [UInt8](repeating: 255, count: side * side * 4)
                for (k, image) in images.enumerated() {
                    let ox = (k % n) * chunk, oy = (k / n) * chunk
                    for row in 0..<min(chunk, image.height) {
                        let src = row * image.width * 4, dst = ((oy + row) * side + ox) * 4
                        pixels.replaceSubrange(dst..<(dst + min(chunk, image.width) * 4), with: image.pixels[src..<(src + min(chunk, image.width) * 4)])
                    }
                }
                for i in stride(from: 3, to: pixels.count, by: 4) { pixels[i] = 255 }
                return try finish(Image(width: side, height: side, pixels: pixels))
            }
        }
        if style == .realistic {
            notes.append(useTerrain ? "realistic from a terrain alone is a shaded albedo of its layers (bake source scene in the editor window for a render)"
                         : "no GPU here: realistic is a shaded albedo of the terrain's layers, not a render of the scene")
        }
        let image = style == .stylized ? MapBaker.renderStylized(source, bounds: bounds, side: side) : MapBaker.renderShaded(source, bounds: bounds, side: side)
        let future = CommandFuture<MapFileResult>()
        do { future.resolve(try finish(image)) } catch { future.fail(error) }
        return future
    }
}

public enum MapGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        /// "z/x/y" of the tile to return as a PNG (default "0/0/0": the whole zone; "" for none).
        public var tile: String?
        public init(asset: AssetReference? = nil, path: String? = nil, tile: String? = nil) {
            self.asset = asset
            self.path = path
            self.tile = tile
        }
    }

    public static let id: CommandID = "map.get"
    public static let title = "Get Zone Map"
    public static let doc = "Reads a .mapzone: name, continent, style, bounds, tile size and levels, labels, routes, warnings (missing or unreadable tiles, bad sizes) and one tile as a PNG (`tile` \"z/x/y\", default the level-0 tile; \"\" for none). " + EditorMapCommands.formatDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MapFileResult {
        let (id, zone) = try session.resolveMapZone(arguments.asset, arguments.path, title)
        let tile: MapTileKey?
        if let text = arguments.tile {
            if text.isEmpty { tile = nil } else {
                guard let key = MapTileKey(text) else { throw CommandError.failed("\(title): tile is \"z/x/y\"") }
                guard zone.tiles[key.description] != nil else { throw CommandError.failed("\(title): no tile \(text) (levels 0…\(zone.zooms - 1))") }
                tile = key
            }
        } else {
            tile = MapTileKey(zoom: 0, x: 0, y: 0)
        }
        return session.mapResult(id, zone, tile: tile)
    }
}

public enum MapEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var asset: AssetReference?
        public var path: String?
        public var name: String?
        public var continent: String?
        public var discoveryCells: Int?
        /// Replaces the place names.
        public var labels: [MapLabel]?
        public var addLabels: [MapLabel]?
        /// Label texts to remove.
        public var removeLabels: [String]?
        /// Replaces the routes.
        public var routes: [MapRoute]?
        /// Moves the map (no rebake: the tiles stay as they are).
        public var bounds: [Float]?
        public init(asset: AssetReference? = nil, path: String? = nil, name: String? = nil, continent: String? = nil, discoveryCells: Int? = nil,
                    labels: [MapLabel]? = nil, addLabels: [MapLabel]? = nil, removeLabels: [String]? = nil, routes: [MapRoute]? = nil,
                    bounds: [Float]? = nil) {
            self.asset = asset
            self.path = path
            self.name = name
            self.continent = continent
            self.discoveryCells = discoveryCells
            self.labels = labels
            self.addLabels = addLabels
            self.removeLabels = removeLabels
            self.routes = routes
            self.bounds = bounds
        }
    }

    public static let id: CommandID = "map.edit"
    public static let title = "Edit Zone Map"
    public static let doc = "Changes a .mapzone without baking it again (one undo step): name, continent, discoveryCells, place `labels` (replace) / `addLabels` / `removeLabels` (by text), flight `routes`, and `bounds` [minX, minZ, maxX, maxZ] (moves the tiles). Returns the result of map.get without the image. " + EditorMapCommands.formatDoc
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> MapFileResult {
        let (id, original) = try session.resolveMapZone(arguments.asset, arguments.path, title)
        var zone = original
        if let name = arguments.name { zone.name = name }
        if let continent = arguments.continent { zone.continent = continent }
        if let cells = arguments.discoveryCells { zone.discoveryCells = cells }
        if let labels = arguments.labels { zone.labels = labels }
        if let remove = arguments.removeLabels { zone.labels.removeAll { remove.contains($0.text) } }
        if let add = arguments.addLabels { zone.labels += add }
        if let routes = arguments.routes { zone.routes = routes }
        if let b = arguments.bounds {
            guard let bounds = MapBounds(array: b), bounds.isValid else { throw CommandError.failed("\(title): bounds is [minX, minZ, maxX, maxZ]") }
            zone.bounds = bounds
        }
        let warnings = try session.applyGameplayFile(try zone.fileData(), to: id, label: title)
        return session.mapResult(id, zone, tile: nil, extraWarnings: warnings)
    }
}

public enum MapListCommand: EditorCommand {
    public struct Zone: Codable, Equatable, Sendable {
        public var path: String
        public var name: String
        public var continent: String
        public var bounds: MapBounds
        public var tiles: Int
    }

    public struct Result: Codable, Equatable, Sendable {
        public var zones: [Zone]
    }

    public static let id: CommandID = "map.list"
    public static let title = "List Zone Maps"
    public static let doc = "Lists the project's .mapzone files: path, zone name, continent, world bounds and tile count. The world map's continent view puts a continent's zones together by their bounds."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let zones = assets.allRecords.filter { $0.importer == MapZoneImporter().name }.compactMap { record -> Zone? in
            guard let zone = assets.mapZone(of: record.id) else { return nil }
            return Zone(path: record.path, name: zone.name, continent: zone.continent, bounds: zone.bounds, tiles: zone.tiles.count)
        }
        return Result(zones: zones)
    }
}

public enum MapDiscoveryCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The player.
        public var entity: EntityID
        /// get (default), reveal (around `position` within `radius`), revealAll, reset.
        public var op: String?
        /// [x, z] for reveal.
        public var position: [Float]?
        public var radius: Float?
        /// Limit reveal / reset / revealAll to one zone.
        public var zone: String?
        public init(entity: EntityID, op: String? = nil, position: [Float]? = nil, radius: Float? = nil, zone: String? = nil) {
            self.entity = entity
            self.op = op
            self.position = position
            self.radius = radius
            self.zone = zone
        }
    }

    public struct ZoneState: Codable, Equatable, Sendable {
        public var zone: String
        /// 0…1 of the zone's cells.
        public var discovered: Float
        public var cells: Int
    }

    public struct Result: Codable, Equatable, Sendable {
        public var zones: [ZoneState]
        /// The zone the player stands in.
        public var current: String
    }

    public static let id: CommandID = "map.discovery"
    public static let title = "Map Discovery"
    public static let doc = "While playing: a player's discovered map areas (fog of war, the MapDiscovery component the \"map\" gameplay system fills as it explores; saved with the character, replicated to its owner only): per zone the share discovered. op reveal (around `position` [x, z] within `radius`, default the world's reveal radius), revealAll, reset (`zone` limits them to one zone)."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Discovery runs in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        if world.maps.loader == nil { world.useMapZones(from: { [weak session] in session?.assets }) }
        let player = try world.require(arguments.entity)
        let zones = world.maps.zones.filter { arguments.zone == nil || $0.name == arguments.zone }
        var discovery = world.get(MapDiscovery.self, for: player) ?? MapDiscovery()
        switch arguments.op ?? "get" {
        case "get": break
        case "reveal":
            guard let p = arguments.position, p.count == 2 else { throw CommandError.failed("\(title): reveal needs position [x, z]") }
            for zone in zones {
                var fog = discovery.zones[zone.name] ?? MapFog(cells: zone.discoveryCells)
                fog.reveal(around: Vec2(p[0], p[1]), radius: arguments.radius ?? world.maps.revealRadius, bounds: zone.bounds)
                discovery.zones[zone.name] = fog
            }
        case "revealAll":
            for zone in zones {
                var fog = MapFog(cells: zone.discoveryCells)
                for y in 0..<fog.cells { for x in 0..<fog.cells { fog.discover(x, y) } }
                discovery.zones[zone.name] = fog
            }
        case "reset":
            for zone in zones { discovery.zones[zone.name] = nil }
        default:
            throw CommandError.failed("\(title): op is get, reveal, revealAll or reset")
        }
        if arguments.op != nil, arguments.op != "get" { world.add(discovery, to: player) }
        let states = world.maps.zones.map { zone in
            ZoneState(zone: zone.name, discovered: discovery.zones[zone.name]?.fraction ?? 0, cells: zone.discoveryCells)
        }
        return Result(zones: states, current: world.maps.zone(at: world.mapPosition(of: player))?.name ?? "")
    }
}

public enum MapMarkersCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The player.
        public var entity: EntityID
        /// Marker kinds like a minimap's filter ("" or all: the defaults; all+mobs; party, questGiver, …).
        public var kinds: String?
        /// Meters around the player (default: everything).
        public var range: Float?
        public init(entity: EntityID, kinds: String? = nil, range: Float? = nil) {
            self.entity = entity
            self.kinds = kinds
            self.range = range
        }
    }

    public struct Marker: Codable, Equatable, Sendable {
        public var kind: String
        public var label: String
        public var state: String
        public var position: [Float]
        public var radius: Float
        public var quest: String
    }

    public struct Result: Codable, Equatable, Sendable {
        public var markers: [Marker]
    }

    public static let id: CommandID = "map.markers"
    public static let title = "Map Markers"
    public static let doc = "While playing: the markers a player's minimap and world map show: party members (its social group's, those beyond relevance or on other zone servers at their group frames' positions; else its loot group), quest givers with quests it can take (state available), turn-in NPCs (ready / active), quest areas of unfinished objectives, vendors, flight masters (Tag flightMaster / taxi), innkeepers, trainers, gathering nodes (Tag gather / herb / ore / node), mobs (kinds all+mobs) and MapIcon entities, filtered by the player's phase."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { session.isPlaying ? nil : "Markers are read in play mode (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        session.prepareQuests()
        let world = session.world
        let player = try world.require(arguments.entity)
        let markers = world.mapMarkers(for: player, options: MapMarkerOptions(kinds: MapMarkerKind.parse(arguments.kinds ?? ""), range: arguments.range))
        return Result(markers: markers.map {
            Marker(kind: $0.kind, label: $0.label, state: $0.state, position: [$0.position.x, $0.position.y, $0.position.z], radius: $0.radius, quest: $0.quest)
        })
    }
}

// MARK: Inspector

/// The Inspector's section for a `.mapzone`: its summary, warnings, and Rebake.
@MainActor
func mapZoneInspectorWidgets(session: EditorSession, asset id: AssetID, note: @escaping (String) -> Label) -> [Widget]? {
    guard session.assets?.isMapZoneFile(id) == true else { return nil }
    guard let zone = session.assets?.mapZone(of: id), let path = session.assets?.path(of: id) else {
        return [note("This zone map doesn't import (see the Console).")]
    }
    var widgets: [Widget] = [note("A zone map: \(zone.summary). Bounds x \(Int(zone.bounds.minX))…\(Int(zone.bounds.maxX)), z \(Int(zone.bounds.minZ))…\(Int(zone.bounds.maxZ)) m; baked from \(zone.source.isEmpty ? "?" : zone.source).")]
    let problems = zone.problems(checkImages: false)
    if !problems.isEmpty { widgets.append(note("Warnings:\n" + problems.joined(separator: "\n"))) }
    let status = note("")
    let rebake = Button("Rebake", role: .primary, name: "mapRebake") { [unowned session] in
        var arguments = MapBakeCommand.Arguments(path: path, name: zone.name, tileSize: zone.tileSize, zooms: zone.zooms, style: zone.style,
                                                 bounds: zone.bounds.array, waterLevel: zone.waterLevel)
        if zone.source.hasPrefix("scene") { arguments.source = "scene" } else if !zone.source.isEmpty { arguments.terrain = zone.source }
        status.text = "Baking…"
        if let future = try? session.commands.start(MapBakeCommand.self, arguments) {
            future.onFinish { result in
                switch result {
                case .success(let r): status.text = "Baked: \(r.summary)"
                case .failure(let error): status.text = "Bake failed: \(error)"
                }
            }
        } else {
            status.text = "Bake failed (see the Console)"
        }
    }
    rebake.command = MapBakeCommand.id.rawValue
    rebake.tooltip = "Bake the map again from \(zone.source.hasPrefix("scene") ? "the open scene" : zone.source) with the same bounds, tiles and style"
    widgets += [HStack(spacing: 6, [rebake, Spacer()]), status]
    return widgets
}

/// The Bake Map button in a `.terrain` file's inspector.
@MainActor
func terrainMapInspectorWidgets(session: EditorSession, asset id: AssetID, note: @escaping (String) -> Label) -> [Widget]? {
    guard session.assets?.record(id)?.importer == BuiltInImporterName.terrain, let path = session.assets?.path(of: id) else { return nil }
    let status = note("")
    let bake = Button("Bake Map", name: "terrainBakeMap") { [unowned session] in
        status.text = "Baking…"
        if let future = try? session.commands.start(MapBakeCommand.self, .init(terrain: path)) {
            future.onFinish { result in
                switch result {
                case .success(let r): status.text = "Wrote \(r.path): \(r.summary)"
                case .failure(let error): status.text = "Bake failed: \(error)"
                }
            }
        } else {
            status.text = "Bake failed (see the Console)"
        }
    }
    bake.command = MapBakeCommand.id.rawValue
    bake.tooltip = "Bake a stylized zone map (.mapzone in Maps/) of this terrain and the paths that follow it, for the minimap and world map"
    return [HStack(spacing: 6, [bake, Spacer()]), status]
}
