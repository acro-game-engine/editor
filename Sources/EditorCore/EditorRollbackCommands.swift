import Engine
import Foundation

// Rollback tools (engine Roadmap 10C): check a scene for rollback netcode. `rollback.report` lists
// the world's systems by rollback safety (the engine's own are known: physics and the character
// controller are safe, ragdolls aren't; game systems are "unknown" until marked) and the state
// rollback snapshots save. `rollback.syncTest` runs the playing scene in deterministic mode for a
// while, rolling back and resimulating every tick: any nondeterminism (wall-clock time, unseeded
// random numbers, state kept outside the world, a presentation system writing simulation state)
// shows up as the first tick and the entities and components that differ.
//
// ```
// play.start
// rollback.syncTest {ticks: 240, distance: 2}   // {passed, checks, desync: {tick, differences…}}
// rollback.report                               // systems, safety, excluded, rollback states
// ```

@MainActor
public enum EditorRollbackCommands {
    public static let all: [any EditorCommand.Type] = [RollbackReportCommand.self, RollbackSyncTestCommand.self]
}

/// A system as the rollback tools report it.
public struct RollbackSystemInfo: Codable, Equatable, Sendable {
    public var name: String
    public var stage: String
    /// safe, unsafe, unknown (a game system nobody marked) or presentation (runs per frame).
    public var safety: String
    public var reason: String?
    /// Left out of ticks in deterministic mode.
    public var excluded: Bool
}

/// What `rollback.report` returns.
public struct RollbackReportResult: Codable, Equatable, Sendable {
    public var deterministic: Bool
    public var tick: Int
    public var systems: [RollbackSystemInfo]
    /// State saved with the components (physics, visual scripts).
    public var rollbackStates: [String]
    /// A running session's phase, numbers and desync (nil: none).
    public var session: RollbackSessionSummary?
}

public struct RollbackSessionSummary: Codable, Equatable, Sendable {
    public var phase: String
    public var players: Int
    public var confirmedTick: Int
    public var stats: RollbackStats
    public var desync: String?
}

/// What `rollback.syncTest` returns.
public struct RollbackSyncTestResult: Codable, Equatable, Sendable {
    public var passed: Bool
    public var ticks: Int
    public var distance: Int
    public var checks: Int
    /// Mean time of one rollback of `distance` ticks (restore and resimulate), ms.
    public var rollbackMilliseconds: Double
    public var desync: RollbackDesyncReport?
    public var summary: String
    /// Unsafe systems left out of the run, and game systems nobody classified.
    public var excluded: [String]
    public var unknown: [String]
}

public enum RollbackReportCommand: EditorCommand {
    public static let id: CommandID = "rollback.report"
    public static let title = "Rollback Report"
    public static let doc = "The open world's systems with their rollback safety (safe, unsafe, unknown: a game system nobody marked with "
        + "`markRollbackSafe`, presentation: runs per frame and mustn't write simulation state), which are left out of ticks in "
        + "deterministic mode, the state rollback snapshots save besides components (physics, visual scripts), and a running "
        + "rollback session's numbers. Read-only."
    public static let isReadOnly = true
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> RollbackReportResult {
        let world = session.world
        let rollback = world.rollbackSession
        return RollbackReportResult(
            deterministic: world.isDeterministic, tick: world.currentTick,
            systems: world.rollbackReport().map {
                RollbackSystemInfo(name: $0.name, stage: $0.stage, safety: $0.safety.rawValue, reason: $0.reason, excluded: $0.excluded)
            },
            rollbackStates: world.rollbackStateNames,
            session: rollback.map {
                RollbackSessionSummary(phase: "\($0.phase)", players: $0.playerCount, confirmedTick: $0.confirmedTick, stats: $0.stats,
                                       desync: $0.desync?.summary)
            })
    }
}

public enum RollbackSyncTestCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Ticks to run (default 180, at most 3600).
        public var ticks: Int?
        /// Ticks rolled back and resimulated after each tick (default 2, 1-8).
        public var distance: Int?
        /// `world.random`'s seed (default 1).
        public var seed: UInt64?
        public init(ticks: Int? = nil, distance: Int? = nil, seed: UInt64? = nil) {
            self.ticks = ticks
            self.distance = distance
            self.seed = seed
        }
    }

    public static let id: CommandID = "rollback.syncTest"
    public static let title = "Rollback Sync Test"
    public static let doc = "Play mode: runs the playing scene in deterministic mode for `ticks` ticks (default 180) with neutral inputs, "
        + "rolling back `distance` ticks (default 2) after every tick and resimulating them, and compares state hashes. `passed` false "
        + "names the first tick that differed and the entities and components (`desync.differences`): nondeterminism a rollback "
        + "match would desync on. Also times a rollback of `distance` ticks. The scene keeps playing afterwards, in normal mode."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { "not playing (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> RollbackSyncTestResult {
        let ticks = min(max(arguments.ticks ?? 180, 1), 3600)
        let distance = min(max(arguments.distance ?? 2, 1), 8)
        let world = session.world
        guard world.rollbackSession == nil else { throw CommandError.failed("a rollback session already runs this world") }
        var settings = RollbackSettings(seed: arguments.seed ?? 1)
        settings.tickRate = 1 / world.fixedTimestep
        settings.syncTest = distance
        let timestep = world.fixedTimestep
        let rollback = RollbackSession<PadInput>(world: world, players: [.local], settings: settings)
        let dt = world.fixedTimestep
        for _ in 0..<ticks {
            rollback.update(dt: dt)
            world.update(dt: dt)
        }
        let times = (0..<5).compactMap { _ in rollback.measureRollback(ticks: distance) }
        let report = world.rollbackReport()
        rollback.stop()
        world.fixedTimestep = timestep
        let desync = rollback.desync
        return RollbackSyncTestResult(
            passed: desync == nil, ticks: rollback.stats.ticks, distance: distance, checks: rollback.stats.syncTestChecks,
            rollbackMilliseconds: times.isEmpty ? 0 : times.reduce(0, +) / Double(times.count) * 1000, desync: desync,
            summary: desync?.summary ?? "deterministic over \(rollback.stats.ticks) ticks (\(rollback.stats.syncTestChecks) rollbacks of \(distance))",
            excluded: report.filter(\.excluded).map(\.name),
            unknown: report.filter { $0.safety == .unknown }.map(\.name))
    }
}
