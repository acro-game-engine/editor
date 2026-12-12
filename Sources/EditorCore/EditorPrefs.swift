import Engine
import Foundation

/// Per-user editor settings that persist between launches: the dock layout, the last scene and
/// the last project (pre-filled in the project path field), the launcher's recent projects and
/// whether to skip it, the AI settings (read-only mode, confirmations, the HTTP server) and the
/// editor settings (snap steps, viewport camera).
public struct EditorPrefs: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    public var version = EditorPrefs.currentVersion
    public var layout: DockLayout?
    public var lastScenePath: String?
    public var lastProjectPath: String?
    /// What AI clients may do (nil: the defaults); see `AISettings`.
    public var ai: AISettings?
    /// The UI theme's name ("Dark", "Light", "High Contrast"; nil or anything else: Dark).
    public var theme: String?
    /// UI zoom on top of the display's backing scale (nil: 1; clamped to `EditorApp.uiScaleRange`).
    public var uiScale: Float?
    /// The launcher's recent projects (RecentProjects.swift), newest first, pinned ones on top.
    public var recentProjects: [RecentProject]?
    /// Start in the last project instead of the launcher (nil: false).
    public var reopenLastProject: Bool?
    /// The folder New Project last created a project in (nil: ~/Games).
    public var newProjectLocation: String?
    /// Snap steps and the viewport camera (nil: the defaults); see `EditorSettings`.
    public var editor: EditorSettings?
    /// When the editor last looked for an engine update by itself (EditorUpdater.swift).
    public var lastUpdateCheck: Date?
    /// A release the user chose to skip: the launcher doesn't offer it again (a later one is offered).
    public var skippedUpdateVersion: String?

    public init(layout: DockLayout? = nil, lastScenePath: String? = nil, lastProjectPath: String? = nil, ai: AISettings? = nil) {
        self.layout = layout
        self.lastScenePath = lastScenePath
        self.lastProjectPath = lastProjectPath
        self.ai = ai
    }
}

/// Reads and writes `EditorPrefs` as a small JSON file.
///
/// Location (`defaultURL`): `EDITOR_PREFS=<file>` if set; else on macOS
/// `~/Library/Application Support/Acro/Editor/prefs.json`, on Windows
/// `%APPDATA%\Acro\Editor\prefs.json`, elsewhere
/// `$XDG_CONFIG_HOME/acro/editor/prefs.json` (default `~/.config`). Prefs saved before the rename
/// (under `SwiftGameEngine` / `swift-game-engine`) are copied there the first time.
public struct EditorPrefsStore: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func defaultURL(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        if let path = environment["EDITOR_PREFS"], !path.isEmpty { return URL(fileURLWithPath: path) }
        let home = URL(fileURLWithPath: environment["HOME"] ?? NSHomeDirectory())
        #if os(macOS)
        let parent = home.appendingPathComponent("Library/Application Support")
        let (folder, legacyFolder) = ("Acro/Editor", "SwiftGameEngine/Editor")
        #elseif os(Windows)
        let parent = environment["APPDATA"].map { URL(fileURLWithPath: $0) } ?? home
        let (folder, legacyFolder) = ("Acro/Editor", "SwiftGameEngine/Editor")
        #else
        let parent = environment["XDG_CONFIG_HOME"].map { URL(fileURLWithPath: $0) } ?? home.appendingPathComponent(".config")
        let (folder, legacyFolder) = ("acro/editor", "swift-game-engine/editor")
        #endif
        let url = parent.appendingPathComponent(folder).appendingPathComponent("prefs.json")
        let legacy = parent.appendingPathComponent(legacyFolder).appendingPathComponent("prefs.json")
        let files = FileManager.default
        if !files.fileExists(atPath: url.path), files.fileExists(atPath: legacy.path) {
            try? files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? files.copyItem(at: legacy, to: url)
        }
        return url
    }

    /// The stored prefs, nil if there is no file. Throws for a file that can't be decoded.
    public func load() throws -> EditorPrefs? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(EditorPrefs.self, from: Data(contentsOf: url))
    }

    public func save(_ prefs: EditorPrefs) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(prefs).write(to: url, options: .atomic)
    }
}

/// The editor's panels and their default arrangement.
public enum EditorLayout {
    /// The Scene view (the editor camera, gizmos) and the Game view (the scene's Camera entity).
    public static let viewport = "viewport"
    public static let game = "game"
    public static let hierarchy = "hierarchy"
    public static let inspector = "inspector"
    public static let console = "console"
    public static let stats = "stats"
    /// The GPU profiler timeline (ProfilerPanel.swift) and the Memory panel, tabbed after Stats.
    public static let profiler = "profiler"
    public static let memory = "memory"
    /// The network debugger during network play (NetworkDebuggerPanel.swift), tabbed after Memory.
    public static let network = "network"
    public static let assets = "assets"
    public static let activity = "activity"
    public static let scripts = "scripts"
    public static let files = "files"
    /// The Mesh Builder tab (opened with a mesh build, tabbed with the Scene view; not in the default layout).
    public static let meshBuilder = "meshBuilder"
    /// The VFX Builder tab (opened with a .vfx file, like the Mesh Builder).
    public static let vfxBuilder = "vfxBuilder"
    /// The Sound Builder tab (opened with a sound build, tabbed with the Scene view; not in the default layout).
    public static let soundBuilder = "soundBuilder"
    /// The Music Builder tab (opened with a `.music` file, tabbed with the Scene view; not in the default layout).
    public static let musicBuilder = "musicBuilder"
    /// The Post-FX tab (opened with a .postfx file, tabbed with the Scene view; not in the default layout).
    public static let postFXBuilder = "postFXBuilder"
    /// The Sky tab (opened with a `.sky` file, tabbed with the Scene view; not in the default layout).
    public static let skyBuilder = "skyBuilder"
    /// The Weather tab (opened with a `.weather` file, tabbed with the Scene view; not in the default layout).
    public static let weatherBuilder = "weatherBuilder"
    /// The Water tab (opened with a `.water` file, tabbed with the Scene view; not in the default layout).
    public static let waterBuilder = "waterBuilder"
    /// The Data Table tab (opened with a `.table` file, tabbed with the Scene view; not in the default layout).
    public static let dataTable = "dataTable"
    public static let terrainBuilder = "terrainBuilder"
    /// The Pixel Sprite Builder tab (opened with a `.sprite` file, tabbed with the Scene view; not in the default layout).
    public static let spriteBuilder = "spriteBuilder"
    /// The Tilemap Builder tab (opened with a tilemap, tabbed with the Scene view; not in the default layout).
    public static let tilemapBuilder = "tilemapBuilder"
    /// The GridMap Builder tab (opened with a `.gridmap` file, tabbed with the Scene view; not in the default layout).
    public static let gridMapBuilder = "gridMapBuilder"
    /// The Path Builder tab (opened with a `.path` file, tabbed with the Scene view; not in the default layout).
    public static let pathBuilder = "pathBuilder"
    /// The Behavior Tree tab (opened with a `.behavior` file, tabbed with the Scene view; not in the default layout).
    public static let behaviorTree = "behaviorTree"
    /// The UI Builder tab (opened with a `.ui` file, tabbed with the Scene view; not in the default layout).
    public static let uiBuilder = "uiBuilder"
    /// The Dialogue tab (opened with a `.dialogue` file, tabbed with the Scene view; not in the default layout).
    public static let dialogueBuilder = "dialogue"
    /// The Timeline tab (opened with a `.timeline` file, tabbed with the Scene view; not in the default layout).
    public static let timeline = "timeline"
    /// The Animation Graph Builder tab (opened with an `.animgraph` file, tabbed with the Scene view).
    public static let animationGraph = "animationGraph"
    /// The Character Builder tab (opened with a `.character` file, tabbed with the Scene view; not in the default layout).
    public static let characterBuilder = "characterBuilder"
    /// The Material Builder tab (opened with a .material file, tabbed with the Scene view).
    public static let materialBuilder = "materialBuilder"
    /// The Visual Script tab (opened with a `.vscript` file, tabbed with the Scene view; not in the default layout).
    public static let visualScript = "visualScript"
    /// The Groom Builder tab (opened with a `.groom` file, tabbed with the Scene view; not in the default layout).
    public static let groomBuilder = "groomBuilder"
    /// The Cloth tab (opened with a `.cloth` file, tabbed with the Scene view; not in the default layout).
    public static let clothBuilder = "clothBuilder"
    /// The Ability tab (opened with an `.ability` or `.aura` file, tabbed with the Scene view; not in the default layout).
    public static let abilityBuilder = "abilityBuilder"
    /// The Weapon tab (opened with a `.weapon` file, tabbed with the Scene view; not in the default layout).
    public static let weaponBuilder = "weaponBuilder"
    /// The Brain tab (opened with a `.brain` file, tabbed with the Scene view; not in the default layout).
    public static let brainBuilder = "brainBuilder"
    /// The Strings tab (opened with a `.strings` file, tabbed with the Scene view; not in the default layout).
    public static let stringsBuilder = "strings"
    public static let panelIDs = [viewport, game, hierarchy, inspector, console, stats, profiler, memory, network, assets, activity, scripts, files, meshBuilder, vfxBuilder,
                                  soundBuilder, postFXBuilder, skyBuilder, weatherBuilder, waterBuilder, dataTable, terrainBuilder, spriteBuilder, tilemapBuilder, gridMapBuilder, pathBuilder,
                                  behaviorTree, uiBuilder, dialogueBuilder, timeline, animationGraph, characterBuilder, materialBuilder, visualScript,
                                  groomBuilder, clothBuilder, musicBuilder, abilityBuilder, weaponBuilder, brainBuilder, stringsBuilder]

    /// Hierarchy above Files on the left, inspector right, the Scene view (tabbed with the Game
    /// view and Scripts, so scripts open where the Scene view is) in the middle above an Assets / Console / Activity /
    /// Stats / Profiler / Memory / Network tab group.
    public static let defaultLayout = DockLayout(
        root: .split(axis: .horizontal, fractions: [0.19, 0.57, 0.24], children: [
            .split(axis: .vertical, fractions: [0.55, 0.45], children: [
                .tabs(panels: [hierarchy], active: hierarchy),
                .tabs(panels: [files], active: files),
            ]),
            .split(axis: .vertical, fractions: [0.64, 0.36], children: [
                .tabs(panels: [viewport, game, scripts], active: viewport),
                .tabs(panels: [assets, console, activity, stats, profiler, memory, network], active: assets),
            ]),
            .tabs(panels: [inspector], active: inspector),
        ]))

    /// The selected panel of the tab group showing `id`, if it is docked.
    public static func activePanel(in layout: DockLayout, groupOf id: String) -> String? {
        func visit(_ node: DockLayout.Node) -> String?? {
            switch node {
            case .split(_, _, let children):
                for child in children { if let found = visit(child) { return found } }
                return nil
            case .tabs(let panels, let active):
                return panels.contains(id) ? .some(active) : nil
            }
        }
        if let found = layout.root.flatMap(visit) { return found }
        return layout.floating.first { $0.panels.contains(id) }?.active
    }

    /// Whether `a` and `b` are tabs of the same group.
    /// The panels of the tab group holding `id` (empty when it isn't open).
    public static func groupPanels(in layout: DockLayout, containing id: String) -> [String] {
        func visit(_ node: DockLayout.Node) -> [String]? {
            switch node {
            case .split(_, _, let children): return children.lazy.compactMap(visit).first
            case .tabs(let panels, _): return panels.contains(id) ? panels : nil
            }
        }
        return layout.root.flatMap(visit) ?? layout.floating.first { $0.panels.contains(id) }?.panels ?? []
    }

    public static func shareGroup(in layout: DockLayout, _ a: String, _ b: String) -> Bool {
        func visit(_ node: DockLayout.Node) -> Bool {
            switch node {
            case .split(_, _, let children): return children.contains(where: visit)
            case .tabs(let panels, _): return panels.contains(a) && panels.contains(b)
            }
        }
        return layout.root.map(visit) ?? false || layout.floating.contains { $0.panels.contains(a) && $0.panels.contains(b) }
    }

    /// The layout to start with: the stored one if it still shows the viewport, else the default.
    public static func initialLayout(stored: DockLayout?) -> DockLayout {
        guard let stored, stored.panelIDs.contains(viewport) else { return defaultLayout }
        return stored
    }
}
