import Engine
import Foundation

// The Profiler and Memory panels.
//
// Profiler: a timeline of the last frames (`Engine.gpuProfiler`): GPU time per pass stacked per
// frame, then draws and triangles, then GPU memory, with a table of the passes over the newest
// 120 frames (median, p95, share) and a Capture button (`profiler.capture`). Pause freezes the
// view; hovering a frame shows its passes.
//
// While the game runs in its own process (out-of-process play), a line above the table gives that
// process's frame time, mirror cost, memory and its most expensive systems (`PlayHostProfile`,
// sent with the frames every half second): the timeline and passes are the editor's rendering.
//
// Memory: `memory.get` as a table (CPU and GPU MB per entry) with a bar per budgeted entry for the
// platform picked, and Check Project (`memory.check`) for the whole project's estimate.

/// Colors of the passes, by order of first appearance (stable while the panel lives).
@MainActor
final class ProfilerPassColors {
    private var colors: [String: UIColor] = [:]
    static let palette: [UInt32] = [0x4e79a7, 0xf28e2b, 0x59a14f, 0xe15759, 0x76b7b2, 0xedc948, 0xb07aa1, 0xff9da7, 0x9c755f, 0xbab0ac,
                                    0x86bcb6, 0xd37295]

    func color(_ pass: String) -> UIColor {
        if let color = colors[pass] { return color }
        let color = UIColor(hex: Self.palette[colors.count % Self.palette.count])
        colors[pass] = color
        return color
    }
}

/// The timeline: stacked GPU pass bars per frame, draws and triangles, GPU memory.
@MainActor
final class ProfilerTimelineView: Widget {
    var frames: [GPUProfileFrame] = [] { didSet { setNeedsDisplay() } }
    let colors: ProfilerPassColors
    /// Pixels per frame.
    var barWidth: Float = 3

    init(colors: ProfilerPassColors) {
        self.colors = colors
        super.init(name: "profilerTimeline")
    }

    override var acceptsFocus: Bool { false }
    override var accessibilityRole: UIAccessibilityRole { .image }
    override var accessibilityText: String? { "GPU profiler timeline" }

    override func measureContent(width: Float?) -> Vec2 { Vec2(200, 220) }

    /// The frames that fit, newest at the right.
    private var shown: ArraySlice<GPUProfileFrame> {
        let count = max(Int((frame.width - 8) / barWidth), 1)
        return frames.suffix(count)
    }

    private func frameAt(_ x: Float) -> GPUProfileFrame? {
        let shown = shown
        guard !shown.isEmpty else { return nil }
        let right = frame.x + frame.width - 4
        let fromRight = Int((right - x) / barWidth)
        guard fromRight >= 0, fromRight < shown.count else { return nil }
        return shown[shown.endIndex - 1 - fromRight]
    }

    override func tooltip(at point: Vec2) -> String? {
        guard let f = frameAt(point.x) else { return nil }
        let passes = f.passes.sorted { $0.ms > $1.ms }.map { $0.name + String(format: " %.3f ms", $0.ms) }
        return "Frame \(f.index): GPU " + String(format: "%.3f ms", f.gpuMs) + "\n" + passes.joined(separator: "\n")
            + "\n\(f.draws) draws, \(f.triangles) triangles, " + String(format: "%.1f MB GPU memory", Double(f.gpuMemoryBytes) / 1_048_576)
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let radii = UICornerRadii(theme.smallCornerRadius)
        list.fillRect(frame, color: theme.fieldBackground, radii: radii)
        list.strokeRect(frame, color: theme.controlBorder, width: theme.borderWidth, radii: radii)
        let shown = shown
        let inner = UIRect(x: frame.x + 4, y: frame.y + 4, width: frame.width - 8, height: frame.height - 8)
        let gpuLane = UIRect(x: inner.x, y: inner.y, width: inner.width, height: inner.height * 0.6)
        let countLane = UIRect(x: inner.x, y: gpuLane.y + gpuLane.height + 4, width: inner.width, height: inner.height * 0.2 - 4)
        let memoryLane = UIRect(x: inner.x, y: countLane.y + countLane.height + 4, width: inner.width, height: inner.height * 0.2 - 4)
        let line = 1 / scale
        for lane in [countLane, memoryLane] {
            list.fillRect(UIRect(x: lane.x, y: lane.y - 2, width: lane.width, height: line), color: theme.controlBorder)
        }
        let size = theme.smallFontSize
        guard !shown.isEmpty else {
            list.drawText("No frames yet", at: Vec2(gpuLane.x + 4, gpuLane.y + 4), size: size, color: theme.secondaryTextColor, font: theme.font)
            return
        }
        // GPU: a scale that fits the slowest frame shown, in steps of 1, 2, 4, 8, 16, 33 ms.
        let peak = shown.map(\.gpuMs).max() ?? 0
        let scaleMs = [1.0, 2, 4, 8, 16.7, 33.3, 66.7, 133.3].first { $0 >= peak } ?? peak
        let right = inner.x + inner.width
        for (i, f) in shown.reversed().enumerated() {
            let x = right - Float(i + 1) * barWidth
            var y = gpuLane.y + gpuLane.height
            for pass in f.passes {
                let h = Float(pass.ms / scaleMs) * gpuLane.height
                guard h > 0 else { continue }
                y -= h
                list.fillRect(UIRect(x: x, y: y, width: max(barWidth - line, line), height: h), color: colors.color(pass.name))
            }
        }
        list.drawText(String(format: "GPU %.1f ms", scaleMs), at: Vec2(gpuLane.x + 4, gpuLane.y + 2), size: size,
                      color: theme.secondaryTextColor, font: theme.font)
        // Draws and triangles: two lines, each scaled to its own peak, under a legend strip (the
        // lines never run through their labels). With fewer frames recorded than the width
        // holds, the series start part-way across: the newest frame is always at the right.
        let legendHeight = (theme.lineHeight(size) + 2).rounded()
        func plotArea(_ lane: UIRect) -> UIRect {
            UIRect(x: lane.x, y: lane.y + legendHeight, width: lane.width, height: max(lane.height - legendHeight, 4))
        }
        func plot(_ values: [Double], in lane: UIRect, color: UIColor) {
            guard let top = values.max(), top > 0 else { return }
            let area = plotArea(lane)
            let thickness = max(2 * line, 1.5)
            for (i, value) in values.reversed().enumerated() {
                let y = area.y + (area.height - thickness) * (1 - Float(value / top))
                let x = right - Float(i + 1) * barWidth
                list.fillRect(UIRect(x: x, y: y, width: barWidth, height: thickness), color: color)
            }
        }
        let series = Self.seriesColors(theme)
        plot(shown.map { Double($0.draws) }, in: countLane, color: series.draws)
        plot(shown.map { Double($0.triangles) }, in: countLane, color: series.triangles)
        plot(shown.map { Double($0.gpuMemoryBytes) }, in: memoryLane, color: series.memory)
        let last = shown.last!
        // Legend: a swatch in the series' color, then its latest value.
        func legend(_ entries: [(String, UIColor)], in lane: UIRect) {
            var x = lane.x + 4
            for (text, color) in entries {
                let layout = context?.textLayout(text, size: size) ?? TextLayout(text, font: theme.font, size: size)
                let swatch = UIRect(x: x, y: lane.y + (legendHeight - 8) / 2, width: 8, height: 8)
                list.fillRect(swatch, color: color, radii: UICornerRadii(2))
                list.drawText(layout, font: theme.font, at: Vec2(snap(x + 12), snap(lane.y + (legendHeight - layout.height) / 2)),
                              color: theme.secondaryTextColor)
                x += 12 + layout.width + 14
            }
        }
        legend([("\(last.draws) draws", series.draws), ("\(last.triangles) triangles", series.triangles)], in: countLane)
        legend([(String(format: "GPU memory %.1f MB", Double(last.gpuMemoryBytes) / 1_048_576), series.memory)], in: memoryLane)
    }

    /// The colors of the draws, triangles and GPU memory lines (and their legend swatches).
    static func seriesColors(_ theme: UITheme) -> (draws: UIColor, triangles: UIColor, memory: UIColor) {
        (theme.accent, theme.warningTextColor, theme.axisColors[1])
    }
}

/// The Profiler panel (see the notes at the top).
@MainActor
public final class ProfilerPanel {
    public let session: EditorSession
    public let view: VStack
    /// Seconds between refreshes of the table and the timeline.
    public var interval: Double = 0.2
    private let colors = ProfilerPassColors()
    let timeline: ProfilerTimelineView
    private let pause = Checkbox("Pause", name: "profilerPause")
    private let captureButton = Button("Capture 120 Frames", name: "profilerCapture")
    private let summary = Label("", role: .caption, name: "profilerSummary")
    /// The game process's timings (out-of-process play).
    private let gameLine = Label("", role: .caption, name: "profilerGameProcess")
    private let rows = VStack(spacing: 2, padding: EdgeInsets(top: 4, left: 8, bottom: 4, right: 8), name: "profilerRows")
    private var lastRefresh = -Double.infinity
    private var shownRevision = -1

    public init(session: EditorSession) {
        self.session = session
        timeline = ProfilerTimelineView(colors: colors)
        view = VStack(spacing: 4, padding: EdgeInsets(top: 4, left: 4, bottom: 0, right: 4), name: "profilerPanel")
        captureButton.command = ProfilerCaptureCommand.id.rawValue
        captureButton.tooltip = "Record the next 120 frames as a capture (saved in Library/Profiles, where two captures can be compared)"
        captureButton.icon = EditorIcons.named("circle-dot")
        captureButton.action = { [unowned session] in
            _ = try? session.commands.start(ProfilerCaptureCommand.self, .init(frames: 120)).onFinish { outcome in
                if case .success(let result) = outcome {
                    session.log.info("GPU profile \(result.capture.name): " + String(format: "GPU %.3f ms", result.capture.gpu.ms)
                                     + (result.capture.passes.first.map { ", slowest \($0.pass) " + String(format: "%.3f ms", $0.ms) } ?? ""))
                }
            }
        }
        pause.tooltip = "Freeze the timeline (recording goes on)"
        pause.command = ProfilerTopCommand.id.rawValue
        timeline.command = ProfilerTopCommand.id.rawValue
        let bar = HStack(spacing: 8, padding: EdgeInsets(horizontal: 4, vertical: 0), name: "profilerBar", [
            captureButton, pause, Spacer(), summary,
        ])
        bar.wraps = true
        let scroll = ScrollView(rows, name: "profilerScroll")
        scroll.style.grow = 1
        scroll.style.shrink = 1
        // At least three passes show; a short panel shrinks the timeline first.
        scroll.style.minHeight = 64
        timeline.style.shrink = 1
        timeline.style.minHeight = 120
        // The table's header stays put while its rows scroll.
        let header = Self.makeRow()
        header.padding = EdgeInsets(horizontal: 8, vertical: 0)
        for (cell, text) in zip(header.children.dropFirst(), ["Pass", "Median", "p95", "Share"]) { (cell as? Label)?.text = text }
        tableHeader = header
        gameLine.wraps = true
        gameLine.isHidden = true
        view.addChildren([bar, gameLine, timeline, header, scroll])
    }

    /// The game process's line: its frame, the mirror, memory and the top systems.
    static func gameProcessText(_ profile: PlayHostProfile, pid: Int32) -> String {
        var text = String(format: "Game process (pid %d): frame %.2f ms (max %.2f) · mirror %.2f ms · %d entities", pid, profile.frameMS,
                          profile.maxFrameMS, profile.mirrorMS, profile.entities)
        if let mb = profile.residentMB { text += String(format: " · %.0f MB", mb) }
        let top = profile.systems.prefix(5).map { String(format: "%@ %.3f", $0.name, $0.ms) }
        if !top.isEmpty { text += " · systems (ms): " + top.joined(separator: ", ") }
        return text
    }

    private var tableHeader: HStack?

    /// Redraws from the engine's recorder a few times per second (not while paused).
    public func refresh(time: Double) {
        if let host = session.playHost, let profile = host.profile, !pause.isOn {
            let text = Self.gameProcessText(profile, pid: host.process.processIdentifier)
            if gameLine.text != text { gameLine.text = text }
            gameLine.isHidden = false
        } else if session.playHost == nil, !gameLine.isHidden {
            gameLine.isHidden = true
        }
        guard time - lastRefresh >= interval, !pause.isOn, let recorder = session.host?.gpuProfiler else {
            if session.host?.gpuProfiler == nil, summary.text.isEmpty { summary.text = "Needs the editor window" }
            return
        }
        lastRefresh = time
        guard recorder.revision != shownRevision else { return }
        shownRevision = recorder.revision
        let frames = recorder.frames
        timeline.frames = frames
        let capture = GPUProfileCapture(name: "recent", frames: Array(frames.suffix(120)), backend: recorder.backend, device: recorder.device)
        summary.text = capture.timed
            ? "GPU " + String(format: "%.2f", capture.gpu.ms) + " ms median · \(Int(capture.draws.ms)) draws · \(Int(capture.triangles.ms)) triangles · "
                + String(format: "%.0f", capture.gpuMemoryMB) + " MB GPU"
            : "\(recorder.backend): no per-pass GPU times on this backend"
        let lines = capture.passes.map {
            ($0.pass, String(format: "%.3f ms", $0.ms), String(format: "%.3f ms", $0.p95), String(format: "%.0f%%", $0.share * 100))
        }
        while rows.children.count < lines.count { rows.addChild(Self.makeRow()) }
        while rows.children.count > lines.count { rows.children.last?.removeFromParent() }
        for (row, line) in zip(rows.children, lines) {
            let cells = row.children
            guard cells.count == 5 else { continue }
            (cells[0] as? ColorSwatchDot)?.color = colors.color(line.0)
            for (cell, text) in zip(cells.dropFirst(), [line.0, line.1, line.2, line.3]) {
                if let label = cell as? Label, label.text != text { label.text = text }
            }
        }
    }

    private static func makeRow() -> HStack {
        let name = Label("", role: .secondary)
        name.style.width = 0
        name.style.grow = 1
        name.style.shrink = 1
        let cells: [Widget] = [ColorSwatchDot(), name] + (0..<3).map { _ in
            let label = Label("", role: .secondary)
            label.style.width = 80
            label.alignment = .right
            return label
        }
        return HStack(spacing: 6, padding: EdgeInsets(horizontal: 0, vertical: 0), cells)
    }
}

/// A small square of one color (the pass's in the timeline).
@MainActor
final class ColorSwatchDot: Widget {
    var color: UIColor = .clear { didSet { if color != oldValue { setNeedsDisplay() } } }

    init() { super.init(name: "profilerSwatch") }

    override var acceptsFocus: Bool { false }
    override func measureContent(width: Float?) -> Vec2 { Vec2(10, 10) }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        list.fillRect(UIRect(x: frame.x, y: frame.y + (frame.height - 10) / 2, width: 10, height: 10), color: color,
                      radii: UICornerRadii(2))
    }
}

// MARK: - Memory

/// One entry's use against its budget.
@MainActor
final class MemoryBudgetBar: Widget {
    var fraction: Double? { didSet { if fraction != oldValue { setNeedsDisplay() } } }

    init() { super.init(name: "memoryBudgetBar") }

    override var acceptsFocus: Bool { false }
    override func measureContent(width: Float?) -> Vec2 { Vec2(100, 10) }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        guard let fraction else { return }
        let rect = UIRect(x: frame.x, y: frame.y + (frame.height - 8) / 2, width: frame.width, height: 8)
        list.fillRect(rect, color: theme.fieldBackground, radii: UICornerRadii(3))
        list.strokeRect(rect, color: theme.controlBorder, width: theme.borderWidth, radii: UICornerRadii(3))
        let fill = UIRect(x: rect.x, y: rect.y, width: rect.width * Float(min(max(fraction, 0), 1)), height: rect.height)
        list.fillRect(fill, color: fraction > 1 ? theme.errorTextColor : fraction > 0.9 ? theme.warningTextColor : theme.accent,
                      radii: UICornerRadii(3))
    }
}

/// One row of the Memory panel's table.
struct MemoryRow: Equatable {
    var name: String
    var cpu: String
    var gpu: String
    /// Use against the budget (1 = all of it), nil without a budget.
    var budget: Double?
    /// A heading or a note rather than an entry.
    var isHeading = false
    /// Nesting under the row above ("gpu.buffer" under "gpu").
    var depth = 0

    /// "12.5 MB", or "—" for nothing.
    static func megabytes(_ mb: Double) -> String { mb > 0 ? String(format: "%.1f MB", mb) : "—" }

    /// How deep `id` sits under the ids before it: one level per dotted parent that is listed
    /// ("gpu.texture" is 1 under "gpu", "asset.mesh" 0 without an "asset" row).
    static func depth(of id: String, among ids: Set<String>) -> Int {
        let parts = id.split(separator: ".")
        guard parts.count > 1 else { return 0 }
        return (1..<parts.count).filter { ids.contains(parts[0..<$0].joined(separator: ".")) }.count
    }
}

/// The Memory panel (see the notes at the top).
@MainActor
public final class MemoryPanel {
    public let session: EditorSession
    public let view: VStack
    /// Seconds between refreshes.
    public var interval: Double = 0.5
    private let platform: Dropdown
    private let checkButton = Button("Check Project", name: "memoryCheck")
    private let summary = Label("", role: .caption, name: "memorySummary")
    private let rows = VStack(spacing: 2, padding: EdgeInsets(top: 4, left: 8, bottom: 4, right: 8), name: "memoryRows")
    private var lastRefresh = -Double.infinity
    static let platforms = ["default"] + CookPlatform.allCases.map(\.rawValue)
    /// What the platform picker shows ("macOS", not "macos").
    static let platformTitles = ["Default"] + CookPlatform.allCases.map(\.title)
    /// The project check's result for the platform shown (cleared when the platform changes).
    private var checked: MemoryReportResult?
    /// The rows shown (for tests).
    private(set) var shownRows: [MemoryRow] = []
    static let nameWidth: Float = 220
    static let indent: Float = 14

    public init(session: EditorSession) {
        self.session = session
        platform = Dropdown(options: Self.platformTitles, name: "memoryPlatform")
        platform.style.width = 110
        platform.select(Self.platforms.firstIndex(of: CookPlatform.current.rawValue) ?? 0)
        platform.tooltip = "The platform whose budget the bars show (Project.json memory.budgets)"
        platform.command = MemoryGetCommand.id.rawValue
        view = VStack(spacing: 4, padding: EdgeInsets(top: 4, left: 4, bottom: 4, right: 4), name: "memoryPanel")
        checkButton.command = MemoryCheckCommand.id.rawValue
        checkButton.tooltip = "Estimate every asset of the project and check the budget (as Editor --memory-check does)"
        checkButton.icon = EditorIcons.named("layers")
        platform.onChange = { [unowned self] _ in
            checked = nil
            lastRefresh = -.infinity
        }
        checkButton.action = { [unowned self] in
            guard let result = try? session.commands.run(MemoryCheckCommand.self, .init(platform: selectedPlatform)),
                  let report = result.platforms.first else { return }
            checked = report
            for violation in report.overBudget { session.log.warning("Memory budget: " + violation.message) }
            if report.overBudget.isEmpty { session.log.info("Memory budget (\(Self.title(report.platform))): the project's assets fit") }
            lastRefresh = -.infinity
        }
        let bar = HStack(spacing: 8, padding: EdgeInsets(horizontal: 4, vertical: 0), name: "memoryBar", [
            platform, checkButton, Spacer(), summary,
        ])
        bar.wraps = true
        let scroll = ScrollView(rows, name: "memoryScroll")
        scroll.style.grow = 1
        scroll.style.shrink = 1
        view.addChildren([bar, scroll])
    }

    var selectedPlatform: String { Self.platforms[max(platform.selectedIndex, 0)] }

    /// "macOS" for "macos"; other names as they are.
    static func title(_ platform: String) -> String { CookPlatform(rawValue: platform)?.title ?? platform }

    public func refresh(time: Double) {
        guard time - lastRefresh >= interval else { return }
        lastRefresh = time
        guard let live = try? session.commands.run(MemoryGetCommand.self, .init(platform: selectedPlatform)) else { return }
        var lines: [MemoryRow] = [MemoryRow(name: "Entry", cpu: "CPU", gpu: "GPU", budget: nil, isHeading: true)]
        func add(_ id: String, cpu: Double, gpu: Double, used: Double, budget: [String: Double], ids: Set<String>) {
            let limit = budget[id]
            lines.append(MemoryRow(name: id, cpu: MemoryRow.megabytes(cpu), gpu: MemoryRow.megabytes(gpu),
                                   budget: limit.map { $0 > 0 ? used / $0 : (used > 0 ? 2 : 0) }, depth: MemoryRow.depth(of: id, among: ids)))
        }
        let liveIDs = Set(["gpu", "cpu"] + live.entries.map(\.id))
        add("gpu", cpu: 0, gpu: live.gpuMB, used: live.gpuMB, budget: live.budget, ids: liveIDs)
        // Children right after their parent ("cpu.process" under "cpu", not after the gpu entries).
        let parents = ["gpu", "cpu"]
        let children = live.entries.filter { e in parents.contains { e.id.hasPrefix($0 + ".") } }
        for entry in children where entry.id.hasPrefix("gpu.") {
            add(entry.id, cpu: entry.cpuMB, gpu: entry.gpuMB, used: entry.cpuMB + entry.gpuMB, budget: live.budget, ids: liveIDs)
        }
        add("cpu", cpu: live.cpuMB, gpu: 0, used: live.cpuMB, budget: live.budget, ids: liveIDs)
        for entry in children where entry.id.hasPrefix("cpu.") {
            add(entry.id, cpu: entry.cpuMB, gpu: entry.gpuMB, used: entry.cpuMB + entry.gpuMB, budget: live.budget, ids: liveIDs)
        }
        for entry in live.entries where !children.contains(where: { $0.id == entry.id }) {
            add(entry.id, cpu: entry.cpuMB, gpu: entry.gpuMB, used: entry.cpuMB + entry.gpuMB, budget: live.budget, ids: liveIDs)
        }
        if let checked {
            lines.append(MemoryRow(name: "Project estimate (\(Self.title(checked.platform)))", cpu: "", gpu: "", budget: nil, isHeading: true))
            add("gpu (estimate)", cpu: 0, gpu: checked.gpuMB, used: checked.gpuMB, budget: [:], ids: [])
            for entry in checked.entries {
                add(entry.id + " (all)", cpu: entry.cpuMB, gpu: entry.gpuMB, used: entry.cpuMB + entry.gpuMB, budget: [:], ids: [])
            }
            for violation in checked.overBudget {
                lines.append(MemoryRow(name: "over: " + violation.message, cpu: "", gpu: "", budget: nil, isHeading: true))
            }
        }
        let over = live.overBudget.count + (checked?.overBudget.count ?? 0)
        summary.text = String(format: "GPU %.0f MB · CPU %.0f MB", live.gpuMB, live.cpuMB)
            + (live.driverGPUMB.map { String(format: " · driver %.0f MB", $0) } ?? "")
            + (live.budget.isEmpty ? " · no budget for \(Self.title(live.platform))" : over == 0 ? " · within budget" : " · \(over) over budget")
        shownRows = lines
        while rows.children.count < lines.count { rows.addChild(Self.makeRow()) }
        while rows.children.count > lines.count { rows.children.last?.removeFromParent() }
        for (row, line) in zip(rows.children, lines) {
            let cells = row.children
            guard cells.count == 5 else { continue }
            for (cell, text) in zip(cells.prefix(3), [line.name, line.cpu, line.gpu]) {
                if let label = cell as? Label, label.text != text { label.text = text }
            }
            (cells[3] as? MemoryBudgetBar)?.fraction = line.budget
            if let label = cells[0] as? Label {
                let over = (line.budget ?? 0) > 1 || line.name.hasPrefix("over: ")
                label.color = over ? view.theme.errorTextColor : nil
                label.role = line.isHeading && !over ? .body : .secondary
                let indent = Float(line.depth) * Self.indent
                if label.padding.left != indent { label.padding = EdgeInsets(top: 0, left: indent, bottom: 0, right: 0) }
                // Headings and notes run across the number columns.
                label.style.width = line.isHeading && line.cpu.isEmpty ? nil : Self.nameWidth
                label.style.grow = line.isHeading && line.cpu.isEmpty ? 1 : 0
            }
            for cell in cells[1..<3] { cell.isHidden = line.isHeading && line.cpu.isEmpty }
        }
    }

    /// Name, CPU and GPU (right-aligned, next to the name), the budget bar, then the rest of the width.
    private static func makeRow() -> HStack {
        let name = Label("", role: .secondary)
        name.style.width = nameWidth
        name.style.shrink = 1
        let cpu = Label("", role: .secondary), gpu = Label("", role: .secondary)
        for label in [cpu, gpu] {
            label.style.width = 80
            label.alignment = .right
        }
        let budget = MemoryBudgetBar()
        budget.style.width = 100
        return HStack(spacing: 10, padding: EdgeInsets(horizontal: 0, vertical: 0), [name, cpu, gpu, budget, Spacer()])
    }
}
