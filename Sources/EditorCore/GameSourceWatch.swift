import Engine
import Foundation

// Reloading game code when its sources are saved (EditorGameModule, on by default: the editor
// setting `reloadGameOnSave`, a project's `game.watch`, `--game-watch` / `--no-game-watch`).
//
// The game target's folder and its library targets' are polled (`FileWatcher`, every 0.1 s:
// a few files, well under a millisecond). Only Swift files count, not `*.generated.swift`
// (written by the build itself; they change only when other sources do), nor editors' temp and
// backup files. A reload starts once the saves have been quiet for `quietPeriod` (editors
// often write a file more than once, and Save All writes several), never while a build runs:
// saves during one queue a single reload after it. Saves an already started build compiled
// (their files are older than its start, e.g. `script.new` reloading by itself) don't start
// another.

/// What saves there are to reload for, and when to (pure; EditorGameModule drives it).
struct GameSourceSaves {
    /// How long saves must have stopped before a reload starts.
    static let quietPeriod: TimeInterval = 0.15
    /// How often the folders are polled.
    static let pollInterval: TimeInterval = 0.1

    /// Saved files waiting for a reload (absolute paths), and when the last was seen.
    private(set) var pending: Set<String> = []
    private(set) var lastSeen: Date?

    var isPending: Bool { !pending.isEmpty }

    /// Whether a change to `path` is one to reload for.
    static func isGameSource(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent
        return name.hasSuffix(".swift") && !name.hasSuffix(".generated.swift") && !name.hasPrefix(".") && !name.hasPrefix("#")
    }

    /// Notes `changes` under `folder` seen at `now`; true when any counts.
    @discardableResult
    mutating func note(_ changes: [FileChange], in folder: URL, at now: Date) -> Bool {
        var paths: [String] = []
        for change in changes {
            paths.append(change.path)
            if case .renamed(let from) = change.kind { paths.append(from) }
        }
        let relevant = paths.filter(Self.isGameSource).map { folder.appendingPathComponent($0).path }
        guard !relevant.isEmpty else { return false }
        pending.formUnion(relevant)
        lastSeen = now
        return true
    }

    /// Whether to start a reload at `now`: saves are pending and quiet, and no build runs
    /// (`busy`). Saves whose files are all older than `lastBuildStart` were compiled by that
    /// build and are dropped instead. Clears what it answers for.
    mutating func shouldReload(at now: Date, busy: Bool, lastBuildStart: Date?,
                               modificationDate: (String) -> Date? = Self.modificationDate) -> Bool {
        guard let lastSeen, !pending.isEmpty, !busy, now.timeIntervalSince(lastSeen) >= Self.quietPeriod else { return false }
        let files = pending
        pending = []
        self.lastSeen = nil
        if let lastBuildStart, files.allSatisfy({ modificationDate($0).map { $0 < lastBuildStart } ?? false }) { return false }
        return true
    }

    /// Forgets pending saves (watching stopped).
    mutating func reset() {
        pending = []
        lastSeen = nil
    }

    static func modificationDate(_ path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
}
