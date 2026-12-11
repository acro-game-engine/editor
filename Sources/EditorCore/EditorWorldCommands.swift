import Engine
import Foundation

/// The World tools (ACRO_NEEDS item 19, streamed worlds): `world.new`, `world.get`, `world.set`,
/// `world.edit`, `world.generate`, `world.open` (a region in the Scene view), `world.save`,
/// `world.preview` (a map), `world.examples` and `world.state` (streaming while playing).
///
/// A `.world` is a grid of cells (default 256 m) whose scenes stream in around the player; the
/// editor edits one region (default 4 x 4 cells) at a time: `world.open` loads its cells' scenes
/// into the Scene view, each under a "Cell x_z" entity, and saving writes each cell's scene back,
/// putting every top-level entity in the scene of the cell it now stands in.
@MainActor
public enum EditorWorldCommands {
    public static let all: [any EditorCommand.Type] = [
        WorldNewCommand.self, WorldGetCommand.self, WorldSetCommand.self, WorldEditCommand.self, WorldGenerateCommand.self,
        WorldOpenCommand.self, WorldSaveCommand.self, WorldPreviewCommand.self, WorldExamplesCommand.self, WorldStateCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .world file: cellSize (m, default 256), origin [x, z] (the corner of cell 0,0), regionSize (cells per region side, \
        default 4: a region is what the editor opens and what an export packs together), streaming {levels [{name, loadRadius, unloadRadius}] \
        (default main 640 m, detail 320 m: a cell's scenes at a level load within that distance of the player), proxyRadius \
        (default 2048: proxies show where the main level isn't loaded), hysteresis (m, default 64: cells unload that much \
        farther out), entitiesPerFrame (256), removalsPerFrame (1024), timeBudget (s per frame, 0.003), concurrentLoads (2)}, \
        folder (where new cell scenes go; default "<world name> Cells" next to it), bounds {min [x,z], max [x,z]} (cells \
        that stream), cells [{cell [x, z], levels {"main": ["<scene path>"], "detail": [...]}, terrain ("<.terrain or \
        prefab path>", instantiated as the cell's ground), proxy {scene ("<a low-detail scene>"), boxes [[minx,miny,minz, \
        maxx,maxy,maxz, r,g,b]]}}], generator {kind "test", seed, cells [x, z], density} (what world.generate made). Scenes \
        are in world coordinates. A scene streams it with a WorldStreaming entity (world: path or asset:<id>) and \
        optionally a WorldStreamingSource on the player (else the active camera).
        """
}

/// The streamed world's region open in the Scene view in place of a scene file.
public struct WorldRegionDocument: Equatable, Sendable {
    public var world: AssetID
    public var worldPath: String
    public var region: WorldCell
    public var level: String

    public var displayName: String { "\(worldPath.pathLastComponent) region \(region.fileName) (\(level))" }
}

/// The name of a cell's root entity in an open region.
let worldCellRootPrefix = "Cell "

extension EditorSession {
    public func isWorldFile(_ id: AssetID) -> Bool { assets?.isWorldFile(id) == true }

    /// Writes `world` to "`name`.world" (or "… 2") in `folder`. Returns its id and path.
    func createWorldAsset(in folder: String, name: String, world: WorldAsset) throws -> (AssetID, String) {
        guard let assets, checkAssetPaths([folder, name], "New World") else { throw CommandError.failed("New World: no project is open") }
        let path = assets.uniquePath(Self.join(folder, name + ".world"))
        let id = try assets.createWorld(world, at: path)
        log.info("Created world \(path)")
        return (id, path)
    }

    /// Replaces the contents of the world `id` as one undo step. Returns the import's warnings, nil on failure.
    @discardableResult
    public func applyWorld(_ world: WorldAsset, to id: AssetID, label: String = "Edit World") -> [String]? {
        guard let assets, let old = assets.worldAsset(of: id) else {
            log.error("\(label): \(id) isn't a readable .world file")
            return nil
        }
        guard old != world else { return [] }
        let command = WorldFileEditCommand(asset: id, old: old, new: world, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    func resolveWorld(_ target: some WorldTarget, _ title: String) throws -> (AssetID, WorldAsset) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isWorldFile(id), let world = assets?.worldAsset(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .world file")
        }
        return (id, world)
    }

    /// Writes the generated cell scenes of `world` (at `worldPath`) for `settings`, in `cells`
    /// (default all of them). Returns the files written.
    func writeGeneratedCells(_ world: WorldAsset, worldPath: String, settings: WorldGeneratorSettings, cells: [WorldCell]? = nil) throws -> Int {
        guard let assets else { throw CommandError.failed("no project is open") }
        let size = settings.size
        let all = (0..<size.z).flatMap { z in (0..<size.x).map { WorldCell($0, z) } }
        var written = 0
        for cell in cells ?? all {
            guard let entry = world.entry(cell) else { continue }
            for (level, paths) in entry.levels where ["main", "detail"].contains(level) {
                guard let path = paths.first.map(WorldAsset.normalized) else { continue }
                let data = try WorldGenerator.preparedScene(cell, level: level, layout: world.layout, settings: settings).fileData()
                let url = assets.project.url(forAssetPath: path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
                written += 1
            }
        }
        assets.refresh()
        return written
    }

    // MARK: Regions

    /// Opens `region` of the world `id` in the Scene view (see `EditorWorldCommands`).
    func openWorldRegion(_ id: AssetID, region: WorldCell, level: String) throws -> Int {
        guard !refuseWhilePlaying("Open Region") else { throw CommandError.failed(EditorError.playing.description) }
        guard let assets, let world = assets.worldAsset(of: id), let worldPath = assets.path(of: id) else {
            throw CommandError.failed("not a readable .world file")
        }
        let cells = world.layout.cells(inRegion: region)
        let entries = world.entriesByCell
        // Read every file first: a missing or broken one leaves the open scene as it is.
        var scenes: [(WorldCell, [Data])] = []
        for cell in cells {
            let paths = entries[cell]?.levels[level] ?? []
            let data = try paths.map { path -> Data in
                let url = assets.project.url(forAssetPath: WorldAsset.normalized(path))
                guard let data = try? Data(contentsOf: url) else { throw CommandError.failed("cell \(cell): can't read \(path)") }
                _ = try World().load(data)
                return data
            }
            scenes.append((cell, data))
        }
        onWillReplaceWorld?()
        var count = 0
        try document.openRegion(WorldRegionDocument(world: id, worldPath: worldPath, region: region, level: level)) { target in
            for (cell, files) in scenes {
                let root = target.spawn(Transform(), Name(worldCellRootPrefix + cell.fileName))
                for data in files { count += try target.load(data, under: root).count }
            }
        }
        log.info("Opened \(document.displayName): \(cells.count) cells, \(count) top-level entities")
        changed()
        return count
    }

    /// Writes the open region's cells (see `EditorWorldCommands`). Returns false (logged) on failure.
    @discardableResult
    public func saveWorldRegion() -> Bool {
        do {
            _ = try writeWorldRegion()
            document.markRegionSaved()
            changed()
            return true
        } catch {
            log.error("Couldn't save the region: \(error)")
            return false
        }
    }

    /// The files written and the entities moved to another cell.
    func writeWorldRegion() throws -> (files: [String], moved: Int) {
        guard let region = document.region else { throw CommandError.failed("no world region is open (world.open)") }
        guard let assets, var world = assets.worldAsset(of: region.world) else {
            throw CommandError.failed("\(region.worldPath) can't be read")
        }
        let scene = document.world
        let cells = Set(world.layout.cells(inRegion: region.region))
        // The cell roots, and each top-level entity's cell: where it stands now (else the cell it was in).
        var roots: [WorldCell: Entity] = [:]
        for root in scene.roots {
            guard let name = scene.get(Name.self, for: root)?.value, name.hasPrefix(worldCellRootPrefix),
                  let cell = WorldCell(fileName: String(name.dropFirst(worldCellRootPrefix.count))), cells.contains(cell) else { continue }
            roots[cell] = root
        }
        var members: [WorldCell: [Entity]] = [:]
        var moved = 0
        func place(_ entity: Entity, from: WorldCell?) {
            let m = scene.worldMatrix(of: entity)
            var cell = world.layout.cell(containing: Vec3(m.c3.x, m.c3.y, m.c3.z))
            if !cells.contains(cell) { cell = from ?? cell }
            guard cells.contains(cell) else { return }
            if let from, cell != from { moved += 1 }
            members[cell, default: []].append(entity)
        }
        for (cell, root) in roots.sorted(by: { $0.key < $1.key }) {
            for child in scene.children(of: root) { place(child, from: cell) }
        }
        for root in scene.roots where !roots.values.contains(root) { place(root, from: nil) }

        var written: [String] = []
        var entries = world.entriesByCell
        for cell in cells.sorted() {
            let entities = members[cell] ?? []
            var entry = entries[cell] ?? WorldCellEntry(cell: cell)
            let paths = entry.levels[region.level] ?? []
            if entities.isEmpty && paths.isEmpty { continue }
            let path = paths.first.map(WorldAsset.normalized)
                ?? world.defaultScenePath(cell, level: region.level, worldPath: region.worldPath)
            let data = try scene.save(entities)
            let url = assets.project.url(forAssetPath: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            written.append(path)
            // A cell's other scenes at this level are merged into the first.
            if paths.count > 1 {
                for extra in paths.dropFirst() { try? FileManager.default.removeItem(at: assets.project.url(forAssetPath: WorldAsset.normalized(extra))) }
            }
            if paths.count != 1 {
                entry.levels[region.level] = [path]
                entries[cell] = entry
            }
        }
        let listed = Set(world.cells.map(\.cell))
        let changedCells = entries.filter { !listed.contains($0.key) || world.entry($0.key) != $0.value }
        if !changedCells.isEmpty {
            world.cells = world.cells.map { entries[$0.cell] ?? $0 } + changedCells.keys.filter { !listed.contains($0) }.sorted().map { entries[$0]! }
            try assets.writeWorld(world, to: region.world)
        }
        assets.refresh()
        log.info("Saved \(document.displayName): \(written.count) cell scenes\(moved > 0 ? ", \(moved) entities moved to another cell" : "")")
        return (written, moved)
    }
}

extension WorldCell {
    /// The cell a `fileName` ("3_m2") names.
    init?(fileName: String) {
        let parts = fileName.split(separator: "_")
        func value(_ s: Substring) -> Int? { s.hasPrefix("m") ? Int(s.dropFirst()).map { -$0 } : Int(s) }
        guard parts.count == 2, let x = value(parts[0]), let z = value(parts[1]) else { return nil }
        self.init(x, z)
    }
}

/// Makes world edits undoable: performing writes `new`, reverting writes `old` back.
public struct WorldFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: WorldAsset
    public let new: WorldAsset
    let warnings = PostFXFileEditCommand.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: WorldAsset, new: WorldAsset, in database: AssetDatabase, label: String = "Edit World") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ value: WorldAsset) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeWorld(value, to: asset)
    }
}

/// Arguments naming a `.world` file.
public protocol WorldTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct WorldResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    /// Every key, defaults included; `cells` only with `cells: true` (else empty).
    public var world: WorldAsset
    public var cellCount: Int
    /// The regions that hold cells ([x, z], sorted).
    public var regions: [WorldCell]
    public var warnings: [String]
}

extension WorldResult {
    @MainActor init(_ id: AssetID, _ world: WorldAsset, includeCells: Bool = false, warnings: [String] = [], in session: EditorSession) {
        let record = session.assets?.record(id)
        var shown = world
        if !includeCells { shown.cells = [] }
        let exists: ((String) -> Bool)? = session.assets.map { assets in { assets.id(forPath: $0) != nil } }
        self.init(asset: id, path: session.assets?.path(of: id) ?? "", world: shown, cellCount: world.cells.count, regions: world.regions,
                  warnings: Array(Set(world.validationWarnings(exists: exists) + warnings)).sorted()
                    + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

public enum WorldNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New World" (the file gets ".world").
        public var name: String?
        public var cellSize: Float?
        public var regionSize: Int?
        public var streaming: WorldStreamingSettings?
        /// Generate cell scenes (forests, meadows, villages of built-in meshes; `cells` [x, z],
        /// default [16, 16]: 4 x 4 km at 256 m) and inline proxies.
        public var generate: WorldGeneratorSettings?
        public init(folder: String? = nil, name: String? = nil, cellSize: Float? = nil, regionSize: Int? = nil,
                    streaming: WorldStreamingSettings? = nil, generate: WorldGeneratorSettings? = nil) {
            self.folder = folder
            self.name = name
            self.cellSize = cellSize
            self.regionSize = regionSize
            self.streaming = streaming
            self.generate = generate
        }
    }

    public static let id: CommandID = "world.new"
    public static let title = "New World"
    public static let doc = "Writes a .world in `folder` (default: the Assets root): an empty grid of cells, or with `generate` {seed, cells [x, z], density} a generated test world (cell scenes for the main and detail levels in \"<name> Cells/\", inline proxies). Returns the world (without its cell list) and warnings. Open a region with world.open; stream it in a scene with a WorldStreaming entity. " + EditorWorldCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WorldResult {
        guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
        let name = arguments.name ?? "New World"
        let layout = WorldGridLayout(cellSize: arguments.cellSize ?? 256, regionSize: arguments.regionSize ?? 4)
        let streaming = arguments.streaming ?? WorldStreamingSettings()
        let path = assets.uniquePath(EditorSession.join(arguments.folder ?? "", name + ".world"))
        var world = WorldAsset(layout: layout, streaming: streaming)
        if let settings = arguments.generate {
            world = WorldGenerator.world(settings: settings, layout: layout, streaming: streaming, worldPath: path)
        }
        let (id, _) = try session.createWorldAsset(in: arguments.folder ?? "", name: path.pathLastComponent.replacingOccurrences(of: ".world", with: ""),
                                                   world: world)
        if let settings = arguments.generate {
            let files = try session.writeGeneratedCells(world, worldPath: path, settings: settings)
            session.log.info("Generated \(files) cell scenes for \(path)")
        }
        return WorldResult(id, world, in: session)
    }
}

public enum WorldGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WorldTarget {
        public var asset: AssetReference?
        /// Or the path relative to `Assets/`.
        public var path: String?
        /// Include the cell list (it can be long).
        public var cells: Bool?
        /// Or only these cells' entries.
        public var only: [WorldCell]?
        public init(asset: AssetReference? = nil, path: String? = nil, cells: Bool? = nil, only: [WorldCell]? = nil) {
            self.asset = asset
            self.path = path
            self.cells = cells
            self.only = only
        }
    }

    public static let id: CommandID = "world.get"
    public static let title = "Get World"
    public static let doc = "Reads a .world: its layout, streaming settings, bounds and generator, the cell count and regions, and warnings (unknown levels, missing cell scenes, cells outside the bounds); the cell list with `cells: true`, or only the cells in `only` ([[x, z], ...])."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WorldResult {
        let (id, world) = try session.resolveWorld(arguments, title)
        var result = WorldResult(id, world, includeCells: arguments.cells == true, in: session)
        if let only = arguments.only { result.world.cells = world.cells.filter { only.contains($0.cell) } }
        return result
    }
}

public enum WorldSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WorldTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents (omitted keys take their defaults; omitted `cells`: none).
        public var world: WorldAsset
        public init(asset: AssetReference? = nil, path: String? = nil, world: WorldAsset) {
            self.asset = asset
            self.path = path
            self.world = world
        }
    }

    public static let id: CommandID = "world.set"
    public static let title = "Set World"
    public static let doc = "Replaces a .world's whole contents and reimports it. Undoable (the cell scenes aren't touched). " + EditorWorldCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WorldResult {
        let (id, _) = try session.resolveWorld(arguments, title)
        let warnings = try session.commands.require(session.applyWorld(arguments.world, to: id, label: title), title)
        return WorldResult(id, arguments.world, warnings: warnings, in: session)
    }
}

public enum WorldEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WorldTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Top-level keys to change: cellSize, origin, regionSize, folder, bounds (null: none), streaming (merged key by key).
        public var changes: JSONValue?
        /// Cell entries to add or replace (by `cell`).
        public var setCells: [WorldCellEntry]?
        /// Cells to take out of the list (their scenes stay on disk).
        public var removeCells: [WorldCell]?
        public init(asset: AssetReference? = nil, path: String? = nil, changes: JSONValue? = nil, setCells: [WorldCellEntry]? = nil,
                    removeCells: [WorldCell]? = nil) {
            self.asset = asset
            self.path = path
            self.changes = changes
            self.setCells = setCells
            self.removeCells = removeCells
        }
    }

    public static let id: CommandID = "world.edit"
    public static let title = "Edit World"
    public static let doc = "Changes a .world in one undoable step: merge top-level `changes` (cellSize, origin, regionSize, folder, bounds, streaming {levels, proxyRadius, hysteresis, entitiesPerFrame, removalsPerFrame, timeBudget, concurrentLoads}), add or replace cell entries (`setCells` [{cell [x, z], levels {\"main\": [scene paths]}, terrain, proxy}]) and `removeCells`. Returns the world (without its cell list) and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WorldResult {
        let (id, original) = try session.resolveWorld(arguments, title)
        let world = try edited(original, with: arguments)
        let warnings = try session.commands.require(session.applyWorld(world, to: id, label: title), title)
        return WorldResult(id, world, warnings: warnings, in: session)
    }

    static let streamingKeys: Set<String> = ["levels", "proxyRadius", "hysteresis", "entitiesPerFrame", "removalsPerFrame", "timeBudget",
                                             "concurrentLoads"]

    public static func edited(_ world: WorldAsset, with arguments: Arguments) throws -> WorldAsset {
        var result = world
        if let changes = arguments.changes {
            guard case .object(let fields) = changes else { throw CommandError.failed("changes must be an object of keys") }
            let allowed: Set<String> = ["cellSize", "origin", "regionSize", "folder", "bounds", "streaming"]
            for key in fields.keys.sorted() where !allowed.contains(key) {
                throw CommandError.failed("Unknown world key '\(key)' (use \(allowed.sorted().joined(separator: ", ")); cells change with setCells/removeCells)")
            }
            var current = try JSONDecoder().decode(JSONValue.self, from: result.fileData())
            guard case .object(var top) = current else { return result }
            for (key, value) in fields {
                if key == "streaming", case .object(let edits) = value, case .object(var old)? = top[key] {
                    for (k, v) in edits {
                        guard old[k] != nil || streamingKeys.contains(k) else {
                            throw CommandError.failed("Unknown streaming key '\(k)'")
                        }
                        old[k] = v
                    }
                    top[key] = .object(old)
                } else {
                    top[key] = value
                }
            }
            current = .object(top)
            do { result = try WorldAsset.decode(JSONEncoder().encode(current)) } catch {
                throw CommandError.failed("Invalid world value: \(error)")
            }
        }
        if let remove = arguments.removeCells { result.cells.removeAll { remove.contains($0.cell) } }
        for entry in arguments.setCells ?? [] {
            if let index = result.cells.firstIndex(where: { $0.cell == entry.cell }) { result.cells[index] = entry } else { result.cells.append(entry) }
        }
        return result
    }
}

public enum WorldGenerateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WorldTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Default: the world's `generator`, else seed 1, 16 x 16 cells.
        public var settings: WorldGeneratorSettings?
        /// Only these regions' cells ([x, z] of regions).
        public var regions: [WorldCell]?
        public init(asset: AssetReference? = nil, path: String? = nil, settings: WorldGeneratorSettings? = nil, regions: [WorldCell]? = nil) {
            self.asset = asset
            self.path = path
            self.settings = settings
            self.regions = regions
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var world: WorldResult
        /// Cell scenes written.
        public var files: Int
    }

    public static let id: CommandID = "world.generate"
    public static let title = "Generate World"
    public static let doc = "Fills a .world with a generated test world: cell scenes (main: ground, roads, trees, houses; detail: bushes, rocks, fence posts) written over the cells' scene files, and proxies; `regions` limits it to some regions. Overwrites those cell scenes (not undoable); the .world change is undoable."
    public static let isDestructive = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) && !session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { hasProject(session) ? "not while playing" : noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, original) = try session.resolveWorld(arguments, title)
        let settings = arguments.settings ?? original.generator ?? WorldGeneratorSettings()
        let path = session.assets?.path(of: id) ?? ""
        var world = WorldGenerator.world(settings: settings, layout: original.layout, streaming: original.streaming, worldPath: path)
        world.folder = original.folder
        var cells: [WorldCell]?
        if let regions = arguments.regions {
            let wanted = Set(regions.flatMap { original.layout.cells(inRegion: $0) })
            cells = wanted.sorted()
            // Other cells keep their entries.
            let generated = world.entriesByCell
            var merged = original
            merged.generator = settings
            merged.bounds = world.bounds
            for cell in wanted.sorted() {
                guard let entry = generated[cell] else { continue }
                if let index = merged.cells.firstIndex(where: { $0.cell == cell }) { merged.cells[index] = entry } else { merged.cells.append(entry) }
            }
            world = merged
        } else {
            // Keep the regenerated paths where a cell already had scenes.
            for (i, entry) in world.cells.enumerated() {
                if let old = original.entry(entry.cell) { world.cells[i].levels.merge(old.levels) { new, _ in new } }
            }
        }
        let files = try session.writeGeneratedCells(world, worldPath: path, settings: settings, cells: cells)
        let warnings = try session.commands.require(session.applyWorld(world, to: id, label: title), title)
        return Result(world: WorldResult(id, world, warnings: warnings, in: session), files: files)
    }
}

public enum WorldOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WorldTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The region [x, z] (default: the one holding `cell`, `position`, else the world's first).
        public var region: WorldCell?
        public var cell: WorldCell?
        public var position: Vec3?
        /// The streaming level whose scenes to edit (default "main").
        public var level: String?
        public init(asset: AssetReference? = nil, path: String? = nil, region: WorldCell? = nil, cell: WorldCell? = nil,
                    position: Vec3? = nil, level: String? = nil) {
            self.asset = asset
            self.path = path
            self.region = region
            self.cell = cell
            self.position = position
            self.level = level
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var region: WorldCell
        public var level: String
        public var cells: [WorldCell]
        /// Top-level entities loaded (under the "Cell x_z" entities).
        public var entities: Int
    }

    public static let id: CommandID = "world.open"
    public static let title = "Open World Region"
    public static let doc = "Opens one region of a .world in the Scene view in place of the open scene (clears the undo history; not while playing): each cell's scenes at `level` (default main) load under a \"Cell x_z\" entity, and the Scene view draws the region's cell borders. Edit as usual; scene.save (or world.save) writes each cell's scene, putting every top-level entity in the cell it stands in. Pick the region with `region` [x, z], `cell` or `position`."
    public static let isDestructive = true
    public static let confirmsOnlyWhen: String? = "when the open scene has unsaved changes"
    public static func needsConfirmation(_ arguments: Arguments, in session: EditorSession) -> Bool { session.document.isDirty }
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) && !session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { hasProject(session) ? "not while playing" : noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, world) = try session.resolveWorld(arguments, title)
        let level = arguments.level ?? world.streaming.levels.first?.name ?? "main"
        guard world.streaming.levels.contains(where: { $0.name == level }) else {
            throw CommandError.failed("\(title): no level '\(level)' (\(world.streaming.levels.map(\.name).joined(separator: ", ")))")
        }
        let region = arguments.region
            ?? arguments.cell.map { world.layout.region(of: $0) }
            ?? arguments.position.map { world.layout.region(of: world.layout.cell(containing: $0)) }
            ?? world.regions.first ?? WorldCell(0, 0)
        let entities = try session.openWorldRegion(id, region: region, level: level)
        return Result(region: region, level: level, cells: world.layout.cells(inRegion: region), entities: entities)
    }
}

public enum WorldSaveCommand: EditorCommand {
    public struct Result: Codable, Equatable, Sendable {
        /// Cell scenes written (under `Assets/`).
        public var files: [String]
        /// Entities that now stand in another cell than the one they were in.
        public var moved: Int
    }

    public static let id: CommandID = "world.save"
    public static let title = "Save World Region"
    public static let doc = "Saves the region open in the Scene view (world.open): writes each cell's scene at the open level, each top-level entity going to the cell it stands in (entities outside the region stay in their cell), and lists new cell scenes in the .world. scene.save does the same while a region is open."
    public static let isDestructive = true
    public static let confirmsOnlyWhen: String? = "never (it writes the region's own cell scenes)"
    public static func needsConfirmation(_ arguments: NoArguments, in session: EditorSession) -> Bool { false }
    public static func isAvailable(in session: EditorSession) -> Bool { session.document.region != nil && !session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.isPlaying ? "not while playing" : "no world region is open (run world.open first)"
    }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> Result {
        let (files, moved) = try session.writeWorldRegion()
        session.document.markRegionSaved()
        session.changed()
        return Result(files: files, moved: moved)
    }
}

public enum WorldPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, WorldTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Pixels per cell (default 16).
        public var cellPixels: Int?
        public init(asset: AssetReference? = nil, path: String? = nil, cellPixels: Int? = nil) {
            self.asset = asset
            self.path = path
            self.cellPixels = cellPixels
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        public var summary: String
        public var warnings: [String]
    }

    public static let id: CommandID = "world.preview"
    public static let title = "Preview World"
    public static let doc = "Returns a top-down map of a .world as a PNG: each cell filled with its proxy boxes' colors (grey: scenes without a proxy, dark: empty), region borders in white, the region open in the Scene view outlined in yellow, the streamed area while playing in green. Works headless."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, world) = try session.resolveWorld(arguments, title)
        guard let bounds = world.effectiveBounds else { throw CommandError.failed("\(title): the world has no cells") }
        let px = max(2, min(arguments.cellPixels ?? 16, 64))
        let size = bounds.size
        guard size.x * size.z <= 1 << 16 else { throw CommandError.failed("\(title): the world is too big to draw (\(size.x) x \(size.z) cells)") }
        let width = size.x * px, height = size.z * px
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        func fill(_ x0: Int, _ y0: Int, _ w: Int, _ h: Int, _ c: Vec3) {
            for y in max(0, y0)..<min(height, y0 + h) {
                for x in max(0, x0)..<min(width, x0 + w) {
                    let i = (y * width + x) * 4
                    pixels[i] = UInt8(max(0, min(255, c.x * 255)))
                    pixels[i + 1] = UInt8(max(0, min(255, c.y * 255)))
                    pixels[i + 2] = UInt8(max(0, min(255, c.z * 255)))
                    pixels[i + 3] = 255
                }
            }
        }
        func outline(_ x0: Int, _ y0: Int, _ w: Int, _ h: Int, _ c: Vec3) {
            fill(x0, y0, w, 1, c); fill(x0, y0 + h - 1, w, 1, c); fill(x0, y0, 1, h, c); fill(x0 + w - 1, y0, 1, h, c)
        }
        fill(0, 0, width, height, Vec3(0.08, 0.08, 0.09))
        let entries = world.entriesByCell
        let cellSize = world.layout.cellSize, sub = Float(px) / cellSize
        for cell in bounds.cells {
            let cx = (cell.x - bounds.min.x) * px, cy = (cell.z - bounds.min.z) * px
            guard let entry = entries[cell], !entry.isEmpty else { continue }
            fill(cx, cy, px, px, Vec3(0.35, 0.35, 0.35))
            let corner = world.layout.minCorner(of: cell)
            // Biggest boxes first, so small ones (houses) show on top of the ground.
            for box in (entry.proxy?.boxes ?? []).sorted(by: { ($0.max.x - $0.min.x) * ($0.max.z - $0.min.z) > ($1.max.x - $1.min.x) * ($1.max.z - $1.min.z) }) {
                let x0 = Int(((box.min.x - corner.x) * sub).rounded(.down)), y0 = Int(((box.min.z - corner.y) * sub).rounded(.down))
                let x1 = Int(((box.max.x - corner.x) * sub).rounded(.up)), y1 = Int(((box.max.z - corner.y) * sub).rounded(.up))
                fill(cx + max(0, x0), cy + max(0, y0), max(1, min(px, x1) - max(0, x0)), max(1, min(px, y1) - max(0, y0)), box.color)
            }
        }
        let r = world.layout.regionSize
        for region in Set(bounds.cells.map { world.layout.region(of: $0) }).sorted() {
            let first = WorldCell(region.x * r, region.z * r)
            outline((first.x - bounds.min.x) * px, (first.z - bounds.min.z) * px, r * px, r * px, Vec3(0.9, 0.9, 0.9))
        }
        if let open = session.document.region, open.world == id {
            let first = WorldCell(open.region.x * r, open.region.z * r)
            outline((first.x - bounds.min.x) * px + 1, (first.z - bounds.min.z) * px + 1, r * px - 2, r * px - 2, Vec3(1, 0.85, 0.2))
        }
        if let streaming = session.gameWorld.worldStreaming, streaming.cells.world == world {
            for (cell, level, state) in streaming.streamer.tracked where state == .loaded && level == 0 {
                outline((cell.x - bounds.min.x) * px + 2, (cell.z - bounds.min.z) * px + 2, px - 4, px - 4, Vec3(0.3, 1, 0.4))
            }
        }
        let image = Image(width: width, height: height, pixels: pixels)
        let summary = "\(size.x) x \(size.z) cells of \(Int(cellSize)) m (\(Int(Float(size.x) * cellSize)) x \(Int(Float(size.z) * cellSize)) m), "
            + "\(world.cells.count) listed, \(world.regions.count) regions of \(r) x \(r)"
        return Result(image: CommandImage(png: image), summary: summary, warnings: WorldResult(id, world, in: session).warnings)
    }
}

public enum WorldExamplesCommand: EditorCommand {
    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var summary: String
        public var arguments: WorldNewCommand.Arguments
    }

    public static let id: CommandID = "world.examples"
    public static let title = "World Examples"
    public static let doc = "Lists starting points for world.new: generated test worlds (the Demo's 4 x 4 km ride world, a small 1 km one, a dense one) and an empty grid, with their arguments."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> [Example] {
        [Example(name: "Ride", summary: "4 x 4 km (16 x 16 cells of 256 m): the Demo's `world` scene, 14 m/s rides",
                 arguments: .init(name: "Ride", generate: WorldGeneratorSettings(seed: 7, cells: [16, 16]))),
         Example(name: "Small", summary: "1 x 1 km (4 x 4 cells, one region): quick to cook and open",
                 arguments: .init(name: "Small", generate: WorldGeneratorSettings(seed: 1, cells: [4, 4]))),
         Example(name: "Dense", summary: "2 x 2 km at double density: a stress test for the per-frame budgets",
                 arguments: .init(name: "Dense", generate: WorldGeneratorSettings(seed: 3, cells: [8, 8], density: 2))),
         Example(name: "Empty", summary: "An empty grid of 128 m cells in regions of 8 x 8: fill it region by region with world.open",
                 arguments: .init(name: "Empty", cellSize: 128, regionSize: 8))]
    }
}

public enum WorldStateCommand: EditorCommand {
    public struct Result: Codable, Equatable, Sendable {
        /// The streamed world's path, or nil when the playing scene streams none.
        public var world: String?
        public var stats: WorldStreamingStats?
        /// Where it streams around.
        public var sources: [Vec3]
        /// Loaded cells per level ("main", "detail", "proxy").
        public var loaded: [String: [WorldCell]]
        /// The region open in the Scene view.
        public var openRegion: WorldCell?
    }

    public static let id: CommandID = "world.state"
    public static let title = "World Streaming State"
    public static let doc = "Reads world streaming while playing: the streamed .world, the streamer's numbers (cells per state, entities, loads in flight, the main-thread ms of the last and the slowest update, totals), where it streams around and the loaded cells per level; and the region open in the Scene view."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> Result {
        guard let streaming = session.gameWorld.worldStreaming else {
            return Result(world: nil, stats: nil, sources: [], loaded: [:], openRegion: session.document.region?.region)
        }
        var loaded: [String: [WorldCell]] = [:]
        let levels = streaming.streamer.settings.levels
        for (i, level) in levels.enumerated() { loaded[level.name] = streaming.streamer.loadedCells(level: i).sorted() }
        loaded["proxy"] = streaming.streamer.loadedCells(level: WorldStreamer.proxyLevel).sorted()
        return Result(world: streaming.worldPath, stats: streaming.streamer.stats, sources: streaming.sources(), loaded: loaded,
                      openRegion: session.document.region?.region)
    }
}
