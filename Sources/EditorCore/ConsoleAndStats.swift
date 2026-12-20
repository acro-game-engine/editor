import Engine
import Foundation

/// The console panel: the `EditorLog` with a level filter, Copy and Clear buttons. Lines are
/// rebuilt only when the log or the filter changed, and the view follows new messages.
@MainActor
public final class ConsolePanel {
    public let log: EditorLog
    public let view: VStack
    /// Lines shown at most (the newest).
    public var maxLines = 300
    /// Whether lines start with the time stamp.
    public var showsTime = true
    /// What Clear does (the app runs `log.clear`); default: clears the log.
    public var onClear: (() -> Void)?

    public private(set) var minimumLevel: LogLevel = .info
    private let filter: Dropdown
    private let countLabel = Label("", role: .caption, name: "consoleCount")
    private let lines = VStack(spacing: 1, padding: EdgeInsets(top: 4, left: 8, bottom: 4, right: 8), name: "consoleLines")
    private let scroll: ScrollView
    private var shownChange = -1
    private var shownLevel: LogLevel?
    private var scrollToEnd = false

    static let levels: [(title: String, level: LogLevel)] = [("All", .info), ("Warnings", .warning), ("Errors", .error)]

    public init(log: EditorLog) {
        self.log = log
        filter = Dropdown(options: Self.levels.map(\.title), name: "consoleFilter")
        scroll = ScrollView(lines, name: "consoleScroll")
        scroll.scrollsHorizontally = true
        scroll.style.grow = 1
        scroll.style.shrink = 1
        view = VStack(spacing: 4, padding: EdgeInsets(top: 4, left: 4, bottom: 0, right: 4), name: "consolePanel")
        filter.style.width = 120
        filter.onChange = { [unowned self] index in minimumLevel = Self.levels[index].level }
        let copyButton = Button("Copy", name: "consoleCopy")
        copyButton.icon = EditorIcons.named("copy")
        copyButton.action = { [unowned self, unowned copyButton] in
            (copyButton.context?.clipboard ?? SystemClipboard()).string = copyText
        }
        copyButton.tooltip = "Copy the messages shown by the filter to the clipboard"
        let clearButton = Button("Clear", name: "consoleClear")
        clearButton.icon = EditorIcons.named("eraser")
        clearButton.action = { [unowned self] in if let onClear { onClear() } else { log.clear() } }
        clearButton.command = "log.clear"
        // An MCP client reads the same entries with log.read (there's no clipboard to copy to).
        copyButton.command = "log.read"
        filter.command = "log.read"
        filter.tooltip = "Show only messages at this level or above"
        clearButton.tooltip = "Clear the console"
        let bar = HStack(spacing: 8, padding: EdgeInsets(horizontal: 4, vertical: 0), [
            filter, copyButton, clearButton, Spacer(), countLabel,
        ])
        view.addChildren([bar, scroll])
        refresh()
    }

    /// Shows only entries at `level` or above.
    public func setMinimumLevel(_ level: LogLevel) {
        minimumLevel = level
        if let index = Self.levels.firstIndex(where: { $0.level == level }) { filter.select(index) }
    }

    /// The text of the lines shown (for tests).
    public var shownLines: [String] {
        lines.children.compactMap { ($0 as? Label)?.text }
    }

    /// What Copy puts on the clipboard: every entry at the filter's level or above (not only
    /// the `maxLines` shown), one per line, as shown plus the level tag.
    public var copyText: String {
        log.entries(atLeast: minimumLevel).map(copyLine).joined(separator: "\n")
    }

    /// Rebuilds the lines in the current theme's warning and error colors (after a theme change).
    func recolor() {
        shownChange = -1
        refresh()
    }

    public func refresh() {
        if scrollToEnd {
            scrollToEnd = false
            scroll.scroll(to: .greatestFiniteMagnitude)
        }
        guard log.changeCount != shownChange || minimumLevel != shownLevel else { return }
        let grew = log.changeCount != shownChange
        shownChange = log.changeCount
        shownLevel = minimumLevel
        let entries = log.entries(atLeast: minimumLevel).suffix(maxLines)
        lines.removeAllChildren()
        let theme = view.theme
        for entry in entries {
            let label = Label(format(entry), role: entry.level == .info ? .secondary : .body)
            label.icon = EditorIcons.log(entry.level)
            label.padding = EdgeInsets(top: 1, left: 4, bottom: 1, right: 4)
            label.cornerRadius = theme.rowCornerRadius
            label.accessibilityLabel = copyLine(entry)
            switch entry.level {
            case .info: break
            case .warning:
                // Colored text and icon on a tinted row: found at a glance when scrolling.
                label.color = theme.warningTextColor
                label.background = theme.warningTextColor.withAlpha(0.12)
            case .error:
                label.color = theme.errorTextColor
                label.background = theme.errorTextColor.withAlpha(0.12)
            }
            lines.addChild(label)
        }
        countLabel.text = Self.countText(messages: log.entries.count, warnings: log.count(of: .warning), errors: log.count(of: .error))
        if grew { scrollToEnd = true }
    }

    /// "82 messages · 1 warning · 2 errors".
    static func countText(messages: Int, warnings: Int, errors: Int) -> String {
        func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }
        return [count(messages, "message"), count(warnings, "warning"), count(errors, "error")].joined(separator: " · ")
    }

    /// A log time (seconds since the editor started) as "m:ss.s", "h:mm:ss" past an hour.
    static func timestamp(_ seconds: Double) -> String {
        let seconds = max(seconds, 0)
        let whole = Int(seconds)
        if whole >= 3600 { return String(format: "%d:%02d:%02d", whole / 3600, whole / 60 % 60, whole % 60) }
        return String(format: "%d:%04.1f", whole / 60, seconds.truncatingRemainder(dividingBy: 60))
    }

    func format(_ entry: LogEntry) -> String {
        // The level shows as the row's icon and color; copied text keeps it as a tag.
        guard showsTime else { return entry.message }
        return Self.timestamp(entry.time).leftPadded(to: 7) + "  " + entry.message
    }

    /// One copied line: time, level tag and message.
    func copyLine(_ entry: LogEntry) -> String {
        let tag = "[\(entry.level.tag)]".padding(toLength: 8, withPad: " ", startingAt: 0)
        return (showsTime ? Self.timestamp(entry.time).leftPadded(to: 7) + "  " : "") + tag + entry.message
    }
}

private extension String {
    func leftPadded(to width: Int) -> String { count >= width ? self : String(repeating: " ", count: width - count) + self }
}

/// Numbers for the stats panel, gathered by the host each frame.
public struct EditorStatsSnapshot: Sendable {
    public var frame = FrameStats()
    public var entityCount = 0
    public var viewportSize = (width: 0, height: 0)
    public var viewportDrawn = 0
    public var viewportCulled = 0
    public var undoDepth = 0
    public var redoDepth = 0
    public var isPlaying = false
    public var uiPaintTime: Double = 0
    /// The graphics backend ("metal", "vulkan") and the GPU's name.
    public var backend = ""
    public var deviceName = ""
    /// Out-of-process play: the game process's numbers (its pid and `PlayHostProfile`).
    public var gameProcess: (pid: Int32, profile: PlayHostProfile)?

    public init() {}

    /// The panel's rows: a label, its value, and whether it is a detail of the row above (indented).
    public var rows: [(label: String, value: String, isDetail: Bool)] {
        func ms(_ seconds: Double) -> String { String(format: "%.2f ms", seconds * 1000) }
        // The editor redraws on demand, so the redraw rate says how busy the UI is, not how fast
        // a frame is: the frame time (between the last two frames) gives the rate it could run at.
        let capacity = frame.frameTime > 0 ? String(format: " (≈%.0f FPS while redrawing)", 1 / frame.frameTime) : ""
        var rows: [(String, String, Bool)] = [
            ("Redraws", String(format: "%.0f per second", frame.fps) + (isPlaying ? "" : " (on demand while editing)"), false),
            ("Last frame", ms(frame.frameTime) + capacity, false),
            ("CPU", "update \(ms(frame.updateTime)) · render \(ms(frame.renderTime)) · UI paint \(ms(uiPaintTime))", false),
            ("GPU", frame.gpuTime.map(ms) ?? "n/a", false),
        ]
        for pass in frame.gpuPassTimes { rows.append((pass.name, ms(pass.seconds), true)) }
        rows += [
            ("Draw calls", "\(frame.drawCalls) · \(frame.triangles) triangles", false),
            ("Entities", "\(entityCount)", false),
            ("Viewport", "\(viewportSize.width)×\(viewportSize.height) px · \(viewportDrawn) drawn, \(viewportCulled) culled", false),
            ("Undo", "\(undoDepth) steps · redo \(redoDepth)", false),
            ("Mode", isPlaying ? (gameProcess == nil ? "Playing" : "Playing (separate process)") : "Editing", false),
        ]
        if let (pid, game) = gameProcess {
            rows.append(("Game process", String(format: "pid %d · frame %.2f ms (max %.2f) · mirror %.2f ms", pid, game.frameMS, game.maxFrameMS, game.mirrorMS)
                         + (game.residentMB.map { String(format: " · %.0f MB", $0) } ?? ""), false))
            for system in game.systems.prefix(5) { rows.append((system.name, String(format: "%.3f ms", system.ms), true)) }
        }
        if !backend.isEmpty { rows.append(("GPU device", deviceName.isEmpty ? backend : "\(deviceName) (\(backend))", false)) }
        return rows.map { (label: $0.0, value: $0.1, isDetail: $0.2) }
    }

    /// The rows as text, one line each ("Label: value"; details indented).
    public var lines: [String] {
        rows.map { ($0.isDetail ? "    " : "") + "\($0.label): \($0.value)" }
    }
}

/// The stats panel: `EditorStatsSnapshot.rows` as label / value rows, refreshed a few times per second.
@MainActor
public final class StatsPanel {
    /// The rows, in a scroll view so a short panel can still show them all.
    public let view: ScrollView
    private let lines: VStack
    /// Seconds between refreshes (text changes relayout the panel).
    public var interval: Double = 0.25
    private var lastRefresh = -Double.infinity
    /// Width of the label column.
    static let labelWidth: Float = 110

    public init() {
        lines = VStack(spacing: 3, padding: EdgeInsets(10), name: "statsLines")
        view = ScrollView(lines, name: "statsPanel")
        view.scrollsHorizontally = true
    }

    /// The rows' text as shown ("Label: value"), for tests.
    var shownLines: [String] {
        lines.children.compactMap { row in
            let labels = row.children.compactMap { $0 as? Label }
            return labels.count == 2 ? "\(labels[0].text): \(labels[1].text)" : nil
        }
    }

    public func refresh(_ stats: EditorStatsSnapshot, time: Double) {
        guard time - lastRefresh >= interval else { return }
        lastRefresh = time
        let rows = stats.rows
        let view = self.lines
        while view.children.count < rows.count {
            let label = Label("", role: .secondary)
            label.style.width = Self.labelWidth
            label.style.shrink = 0
            let value = Label("", role: .body)
            view.addChild(HStack(spacing: 8, [label, value]))
        }
        while view.children.count > rows.count { view.children.last?.removeFromParent() }
        for (row, line) in zip(view.children, rows) {
            let labels = row.children.compactMap { $0 as? Label }
            guard labels.count == 2 else { continue }
            if labels[0].text != line.label { labels[0].text = line.label }
            if labels[1].text != line.value { labels[1].text = line.value }
            let indent: Float = line.isDetail ? 14 : 0
            if labels[0].padding.left != indent { labels[0].padding = EdgeInsets(top: 0, left: indent, bottom: 0, right: 0) }
            let role: LabelRole = line.isDetail ? .secondary : .body
            if labels[1].role != role { labels[1].role = role }
        }
    }
}
