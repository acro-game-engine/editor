import Engine
import Foundation

// Achievements and Steam (Roadmap 7C): `achievements.new` (the table), `achievements.get`
// (definitions, problems and, in play mode, progress), `achievements.unlock`, `achievements.setStat`
// and `achievements.reset` (play mode: the running game's `world.achievements`, with the unlock
// toast), and `steam.depots` (the depot layout for steamcmd from exported builds). Play mode keeps
// the record in memory, so trying achievements never touches a player's saves.

@MainActor
public enum EditorAchievementCommands {
    public static let all: [any EditorCommand.Type] = [
        AchievementsNewCommand.self, AchievementsGetCommand.self, AchievementsUnlockCommand.self,
        AchievementsSetStatCommand.self, AchievementsResetCommand.self, SteamDepotsCommand.self,
    ]
}

extension EditorSession {
    /// The project's achievements table path (`runtime.achievements.table`, default Data/achievements.table).
    var achievementTablePath: String {
        project?.settings.runtime?.achievements?.tablePath ?? AchievementTable.defaultPath
    }

    /// The running game's achievements (play mode).
    var playAchievements: Achievements? { isPlaying ? world.achievements : nil }

    /// Play mode's achievements: the project's table, kept in memory. Called when play starts.
    func addPlayAchievements(runtime: ProjectRuntimeSettings) {
        guard let assets, let definitions = try? assets.achievementDefinitions(path: achievementTablePath) else {
            world.achievements = nil
            return
        }
        let achievements = Achievements(definitions: definitions)
        achievements.store = MemoryAchievementStore()
        world.achievements = achievements
        world.gameUI?.achievementToasts.settings = runtime.achievements ?? AchievementSettings()
        world.gameUI?.achievementToasts.watch(achievements)
    }
}

/// One achievement as the tools report it.
public struct AchievementEntry: Codable, Equatable, Sendable {
    public var definition: AchievementDefinition
    /// The name and description in the editor's language.
    public var displayName: String
    public var displayDescription: String
    /// Play mode only.
    public var progress: AchievementProgress?
}

/// What the achievements tools return.
public struct AchievementsResult: Codable, Equatable, Sendable {
    /// The table (Assets/-relative).
    public var path: String
    public var achievements: [AchievementEntry]
    /// The stats the achievements read.
    public var stats: [AchievementStatDefinition]
    /// Play mode: every stat's value.
    public var statValues: [String: Double]?
    /// Whether these are the running game's (play mode) or the table's alone.
    public var playing: Bool
    /// Problems with the table (Data Table checks and the achievement ones) and, in play mode,
    /// the running achievements' warnings (unknown ids, stats nothing reads).
    public var warnings: [String]
    /// The toast showing now (play mode), and how many have shown.
    public var toast: String?
    public var toastsShown: Int?
}

@MainActor
func achievementsResult(in session: EditorSession) throws -> AchievementsResult {
    guard let assets = session.assets else { throw CommandError.failed("No project is open") }
    let path = session.achievementTablePath
    guard let id = assets.id(forPath: path), let table = assets.dataTableContents(of: id) else {
        throw CommandError.failed("No achievements table at \(path): make one with achievements.new")
    }
    var warnings = session.tableWarnings(table) + AchievementTable.validate(table, localization: Localization.current).map(\.description)
    let running = session.playAchievements
    let definitions = running?.definitions ?? AchievementTable.definitions(DataTableReader(table))
    let entries = definitions.map { definition in
        AchievementEntry(definition: definition, displayName: definition.displayName(), displayDescription: definition.displayDescription(),
                         progress: running?.progress(definition.id))
    }
    if let running { warnings += running.warnings }
    let toasts = running != nil ? session.world.gameUI?.achievementToasts : nil
    return AchievementsResult(path: path, achievements: entries, stats: (running ?? Achievements(definitions: definitions)).statDefinitions,
                              statValues: running?.record.stats, playing: running != nil, warnings: warnings,
                              toast: toasts?.current?.id, toastsShown: toasts?.shownCount)
}

public enum AchievementsNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Where the table goes, relative to Assets/ (default the project's `runtime.achievements.table`, else
        /// Data/achievements.table). Another path is written into `runtime.achievements.table`.
        public var path: String?
        /// Rows to start with instead of the three examples ({"id": "collector", "name": "Collector", "stat": "coins", "threshold": 100}).
        public var rows: [DataTableRow]?
        public init(path: String? = nil, rows: [DataTableRow]? = nil) {
            self.path = path
            self.rows = rows
        }
    }

    public static let id: CommandID = "achievements.new"
    public static let title = "New Achievements Table"
    public static let doc = """
        Writes the project's achievements table (Roadmap 7C): a Data Table with one row per achievement (the row id is \
        its id) and the columns name, description, nameKey, descriptionKey (Localization keys, which win over the text), \
        icon, lockedIcon (images), hidden (bool: lists hide it until unlocked), stat + threshold (the stat that unlocks \
        it; no stat: a manual unlock from code or the Unlock Achievement node), statType (int or float, as Steam keeps \
        it), steamName (its Steam API name; empty: the id) and order. Without `rows` it has three examples. Fails when \
        the file exists (edit it with table.edit). Exported games and play mode load it; unlocks show the \
        achievementToast `.ui` (runtime.achievements.toastLayout replaces it: uiLayout.new {preset: \
        "achievementToast"}) and are saved in the `_achievements` save slot, and synced to Steam when runtime.steam \
        is on. Returns what achievements.get does.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) && !session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.isPlaying ? EditorError.playing.description : noProjectReason
    }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AchievementsResult {
        guard let assets = session.assets, let project = session.project else { throw CommandError.failed("No project is open") }
        let path = (arguments.path ?? "").isEmpty ? session.achievementTablePath : arguments.path!
        guard path.hasSuffix(".table") else { throw CommandError.failed("\(title): '\(path)' must end in .table") }
        guard session.checkAssetPaths([path], title) else { throw CommandError.failed("\(title): '\(path)' is outside Assets/") }
        guard assets.id(forPath: path) == nil else {
            throw CommandError.failed("\(title): \(path) exists; edit it with table.edit {path: \"\(path)\"}")
        }
        var table = AchievementTable.starter
        if let rows = arguments.rows { table.rows = rows }
        do {
            _ = try assets.createDataTable(table, at: path)
        } catch {
            throw CommandError.failed("\(title): \(error)")
        }
        if path != session.achievementTablePath {
            var settings = project.settings
            var runtime = settings.runtime ?? ProjectRuntimeSettings()
            var achievements = runtime.achievements ?? AchievementSettings()
            achievements.table = path
            runtime.achievements = achievements
            settings.runtime = runtime
            try session.saveProjectSettings(settings)
        }
        session.log.info("Created achievements table \(path)")
        return try achievementsResult(in: session)
    }
}

public enum AchievementsGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public static let id: CommandID = "achievements.get"
    public static let title = "Get Achievements"
    public static let doc = """
        Reads the project's achievements (the table at runtime.achievements.table, default Data/achievements.table): each \
        definition, its name and description in the current language, the stats they read, and problems (a stat \
        without a threshold, a threshold without a stat, Steam names used twice or with characters Steam refuses, \
        localization keys no .strings file has, bad cells). In play mode also each one's progress (unlocked, when, the \
        stat's value against the threshold), every stat's value, the toast on screen and warnings from the running game.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AchievementsResult {
        try achievementsResult(in: session)
    }
}

/// Play-mode achievement commands need the running game's achievements.
@MainActor
private func requirePlayAchievements(_ session: EditorSession, _ title: String) throws -> Achievements {
    guard session.isPlaying else { throw CommandError.failed("\(title): not playing (play.start first)") }
    guard let achievements = session.playAchievements else {
        throw CommandError.failed("\(title): the project has no achievements table at \(session.achievementTablePath) (achievements.new)")
    }
    return achievements
}

public enum AchievementsUnlockCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The achievement's id.
        public var id: String
        public init(id: String) { self.id = id }
    }

    public static let id: CommandID = "achievements.unlock"
    public static let title = "Unlock Achievement"
    public static let doc = """
        Unlocks an achievement in the running game (play mode), as game code or the Unlock Achievement node would: \
        the unlock toast shows (look at it with view.screenshot {source: "game"}) and On Achievement Unlocked \
        nodes run. Play mode keeps the record in memory: stopping forgets it. Fails for an unknown id; unlocking \
        one twice changes nothing. Returns what achievements.get does.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.playAchievements != nil }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.isPlaying ? "the project has no achievements table (achievements.new)" : "not playing (play.start first)"
    }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AchievementsResult {
        let achievements = try requirePlayAchievements(session, title)
        guard achievements.definition(arguments.id) != nil else {
            throw CommandError.failed("\(title): no achievement '\(arguments.id)' (one of \(achievements.definitions.map(\.id).joined(separator: ", ")))")
        }
        achievements.unlock(arguments.id)
        return try achievementsResult(in: session)
    }
}

public enum AchievementsSetStatCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The stat's name.
        public var stat: String
        /// The new value.
        public var value: Double?
        /// Or an amount to add.
        public var add: Double?
        public init(stat: String, value: Double? = nil, add: Double? = nil) {
            self.stat = stat
            self.value = value
            self.add = add
        }
    }

    public static let id: CommandID = "achievements.setStat"
    public static let title = "Set Achievement Stat"
    public static let doc = """
        Sets (`value`) or adds to (`add`) a stat in the running game (play mode), unlocking the achievements whose \
        threshold it reaches (with their toasts) and raising progress events at a quarter, half and three quarters. \
        Returns what achievements.get does.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.playAchievements != nil }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.isPlaying ? "the project has no achievements table (achievements.new)" : "not playing (play.start first)"
    }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AchievementsResult {
        let achievements = try requirePlayAchievements(session, title)
        switch (arguments.value, arguments.add) {
        case (let value?, nil): achievements.setStat(arguments.stat, value)
        case (nil, let amount?): achievements.addStat(arguments.stat, amount)
        default: throw CommandError.failed("\(title): give `value` or `add`")
        }
        return try achievementsResult(in: session)
    }
}

public enum AchievementsResetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One achievement (default: all).
        public var id: String?
        /// Set the stats back to 0 too.
        public var stats: Bool?
        public init(id: String? = nil, stats: Bool? = nil) {
            self.id = id
            self.stats = stats
        }
    }

    public static let id: CommandID = "achievements.reset"
    public static let title = "Reset Achievements"
    public static let doc = """
        Locks achievements again in the running game (play mode): one (`id`) or all, and with `stats` sets their stats \
        back to 0. Returns what achievements.get does.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.playAchievements != nil }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.isPlaying ? "the project has no achievements table (achievements.new)" : "not playing (play.start first)"
    }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> AchievementsResult {
        let achievements = try requirePlayAchievements(session, title)
        if let id = arguments.id, achievements.definition(id) == nil { throw CommandError.failed("\(title): no achievement '\(id)'") }
        achievements.reset(arguments.id, stats: arguments.stats ?? false)
        return try achievementsResult(in: session)
    }
}

public enum SteamDepotsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Platforms to lay out ("windows", "macos", "linux"; default every platform build.steam.depots names that has a build).
        public var platforms: [String]?
        /// Use the debug exports (default release).
        public var configuration: BuildConfiguration?
        public init(platforms: [String]? = nil, configuration: BuildConfiguration? = nil) {
            self.platforms = platforms
            self.configuration = configuration
        }
    }

    public typealias Result = SteamDepotReport

    public static let id: CommandID = "steam.depots"
    public static let title = "Lay Out Steam Depots"
    public static let doc = """
        Lays out the project's exported builds as Steam depots for steamcmd (Roadmap 7C), without running it or \
        uploading: under build.steam.output (default Build/steam) scripts/app_build_<app>.vdf (AppID, Desc, SetLive \
        for build.steam.branch unless it is default, the depots), scripts/depot_build_<depot>.vdf per platform \
        (ContentRoot, a recursive FileMapping, FileExclusions for steam_appid.txt and debug symbols), content/<platform>/ \
        (a copy of Build/<platform>-<arch>/ from game.build) and README.txt with the steamcmd command. Set \
        build.steam {appID, depots: {windows, macos, linux}, description, branch} with settings.setProject first (IDs \
        from the Steamworks partner site; never commit real ones to a public repository). The Steamworks \
        redistributable is copied into each depot from STEAMWORKS_SDK when the editor has it set; otherwise a warning \
        says the game will run without Steam. Exported builds of projects with runtime.steam on carry \
        steam_appid.txt for development runs; depots leave it out. Returns the scripts, content folders, file counts, \
        warnings and the upload command.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.project != nil && !session.gameExport.isBusy }
    public static func unavailableReason(in session: EditorSession) -> String? {
        session.project == nil ? noProjectReason : "a build is running"
    }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SteamDepotReport {
        guard let project = session.project else { throw CommandError.failed("No project is open") }
        let output = GameExporter.steamProjectURL(project.settings.build?.steam?.output ?? SteamDepots.defaultOutput, in: project)
        guard session.checkFileAccess(output, title) else { throw CommandError.failed("\(title): the output is outside the project folder") }
        do {
            let report = try GameExporter.layOutSteamDepots(for: project, platforms: arguments.platforms,
                                                            configuration: arguments.configuration ?? .release)
            session.log.info("Steam depots: \(report.appBuildScript)")
            for warning in report.warnings { session.log.warning("Steam depots: \(warning)") }
            return report
        } catch {
            throw CommandError.failed("\(title): \(error)")
        }
    }
}
