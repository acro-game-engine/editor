import Engine
import Foundation

// The Network panel (the network debugger, Roadmap 4B), tabbed after Profiler and Memory: during
// network play (net.start, the toolbar's Network menu) what `net.stats` and the viewport overlay
// show, as tables refreshed a few times a second.
//
//   [Client 1 ▾]  [Record Desync] [Compare]                 3 clients · 41.2 kbit/s down
//   Client     RTT     Loss    Down kbit/s  Relevant  Budget drops  Last snapshot
//   Client 1   62 ms   1.0%    14.1         38        0             52 B
//   Component            B/s     ████░░  share    Total        ← net.bandwidth {client}
//   Entity               B/s     ████░░  share    Total
//   Desync: In sync: 240 frames compared …                     ← net.desync.report
//
// Everything comes from the tools (net.stats, net.bandwidth, net.desync.*), so an agent sees
// the same numbers. Without network play it offers Play with 2 Clients.

/// A table of label rows with fixed column widths, the first column stretching, and an
/// optional bar after it (the row's share).
@MainActor
final class NetDebuggerTable {
    let view: VStack
    let widths: [Float]
    let hasBar: Bool

    init(name: String, widths: [Float], bar: Bool = false) {
        view = VStack(spacing: 2, padding: EdgeInsets(top: 2, left: 8, bottom: 4, right: 8), name: name)
        self.widths = widths
        hasBar = bar
    }

    /// Shows `lines` (the first is the header): each a list of cells, and the bar's fraction.
    func show(_ lines: [(cells: [String], fraction: Double?)]) {
        while view.children.count < lines.count { view.addChild(makeRow()) }
        while view.children.count > lines.count { view.children.last?.removeFromParent() }
        for (row, line) in zip(view.children, lines) {
            let labels = row.children.compactMap { $0 as? Label }
            if let bar = row.children.first(where: { $0 is MemoryBudgetBar }) as? MemoryBudgetBar { bar.fraction = line.fraction }
            for (label, text) in zip(labels, line.cells) where label.text != text { label.text = text }
        }
    }

    var rowCount: Int { view.children.count }

    /// The text of row `index` (0: the header), for tests.
    func cells(_ index: Int) -> [String] {
        guard view.children.indices.contains(index) else { return [] }
        return view.children[index].children.compactMap { ($0 as? Label)?.text }
    }

    private func makeRow() -> HStack {
        var cells: [Widget] = []
        for (i, width) in widths.enumerated() {
            let label = Label("", role: .secondary)
            if i == 0 {
                label.style.width = 0
                label.style.grow = 1
                label.style.shrink = 1
            } else {
                label.style.width = width
            }
            cells.append(label)
            if i == 0, hasBar {
                let bar = MemoryBudgetBar()
                bar.style.width = 70
                cells.append(bar)
            }
        }
        return HStack(spacing: 6, padding: EdgeInsets(horizontal: 0, vertical: 0), cells)
    }
}

/// The Network panel (see the notes at the top).
@MainActor
public final class NetworkDebuggerPanel {
    public let session: EditorSession
    public let view: VStack
    /// Seconds between refreshes.
    public var interval: Double = 0.25
    /// Entities listed, most bytes first.
    public var entityLimit = 20
    let clientPicker = Dropdown(options: ["Client 1"], name: "networkClient")
    let recordButton = Button("Record Desync", name: "networkDesyncRecord")
    let compareButton = Button("Compare", name: "networkDesyncCompare")
    let startButton = Button("Play with 2 Clients", name: "networkStart")
    let summary = Label("", role: .caption, name: "networkSummary")
    let idle = Label("Network play isn't running: start it here or from the Network button in the toolbar.", role: .secondary,
                     name: "networkIdle")
    let desyncLabel = Label("", role: .secondary, name: "networkDesync")
    let clientsTable = NetDebuggerTable(name: "networkClients", widths: [0, 60, 50, 80, 60, 80, 90])
    let componentsTable = NetDebuggerTable(name: "networkComponents", widths: [0, 70, 50, 80], bar: true)
    let entitiesTable = NetDebuggerTable(name: "networkEntities", widths: [0, 70, 50, 80], bar: true)
    let desyncTable = NetDebuggerTable(name: "networkDesyncTimeline", widths: [0, 280, 280])
    private let body = VStack(spacing: 2, name: "networkBody")
    private var lastRefresh = -Double.infinity
    /// The last report net.desync.report gave (Compare).
    private(set) var lastDesync: NetDesyncReportResult?

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 4, padding: EdgeInsets(top: 4, left: 4, bottom: 0, right: 4), name: "networkPanel")
        clientPicker.style.width = 100
        clientPicker.tooltip = "The client whose bandwidth the tables show and whose desync is recorded"
        clientPicker.command = NetBandwidthCommand.id.rawValue
        clientPicker.onChange = { [unowned self] _ in lastRefresh = -.infinity }
        recordButton.command = NetDesyncStartCommand.id.rawValue
        recordButton.icon = EditorIcons.named("circle-dot")
        recordButton.tooltip = "Record the server's and this client's replicated state frame by frame"
        recordButton.action = { [unowned self] in toggleRecording() }
        compareButton.command = NetDesyncReportCommand.id.rawValue
        compareButton.icon = EditorIcons.named("search")
        compareButton.tooltip = "Compare the recordings and show the first tick where the client differs"
        compareButton.action = { [unowned self] in compare() }
        startButton.command = NetStartCommand.id.rawValue
        startButton.icon = EditorIcons.named("play")
        startButton.action = { [unowned session] in session.run(NetStartCommand.self, .init(clients: 2)) }
        let bar = HStack(spacing: 8, padding: EdgeInsets(horizontal: 4, vertical: 0), name: "networkBar", [
            clientPicker, recordButton, compareButton, Spacer(), summary,
        ])
        bar.wraps = true
        func heading(_ text: String, _ name: String) -> Widget {
            HStack(spacing: 0, padding: EdgeInsets(top: 6, left: 8, bottom: 0, right: 8), [Label(text, role: .caption, name: name)])
        }
        body.addChildren([
            bar, clientsTable.view,
            heading("Bandwidth by component (selected client)", "networkComponentsTitle"), componentsTable.view,
            heading("Bandwidth by entity (selected client)", "networkEntitiesTitle"), entitiesTable.view,
            heading("Desync replay", "networkDesyncTitle"), desyncLabel, desyncTable.view,
        ])
        let idleRow = HStack(spacing: 8, alignment: .center, padding: EdgeInsets(horizontal: 4, vertical: 4), name: "networkIdleRow",
                             [idle, startButton])
        idleRow.wraps = true
        let scroll = ScrollView(VStack(spacing: 4, [idleRow, body]), name: "networkScroll")
        scroll.style.grow = 1
        scroll.style.shrink = 1
        view.addChildren([scroll])
        idleRow.isHidden = false
        body.isHidden = true
    }

    /// The client the tables show (1...).
    var selectedClient: Int {
        let clients = session.netPlayState.clients
        guard clients.indices.contains(clientPicker.selectedIndex) else { return 1 }
        return clients[clientPicker.selectedIndex].index
    }

    private func toggleRecording() {
        if desyncState?.recording == true {
            session.run(NetDesyncStopCommand.self)
        } else {
            session.run(NetDesyncStartCommand.self, .init(client: selectedClient))
            lastDesync = nil
        }
        lastRefresh = -.infinity
    }

    private func compare() {
        lastDesync = try? session.commands.run(NetDesyncReportCommand.self, .init())
        if let lastDesync { session.log.info("Desync replay: " + lastDesync.summary) }
        lastRefresh = -.infinity
    }

    /// Desync replay's state: here, or as the game's process reported it (out-of-process play).
    private var desyncState: NetDesyncStateResult? {
        if let net = session.netPlay { return net.desync.map { NetDesyncStateResult($0) } }
        return session.playHost?.net?.desync
    }

    /// Re-reads the tools' numbers (every `interval` seconds; `force` now).
    public func refresh(time: Double, force: Bool = false) {
        guard force || time - lastRefresh >= interval else { return }
        lastRefresh = time
        guard session.isNetPlaying, let stats = try? session.commands.run(NetStatsCommand.self) else {
            if body.isHidden == false { body.isHidden = true }
            idle.parent?.isHidden = false
            lastDesync = nil
            return
        }
        idle.parent?.isHidden = true
        body.isHidden = false
        let clients = session.netPlayState.clients.map(\.index)
        let options = clients.map { "Client \($0)" }
        if clientPicker.options != options {
            let keep = clientPicker.selectedIndex
            clientPicker.options = options
            clientPicker.select(min(max(keep, 0), max(options.count - 1, 0)))
        }
        let down = stats.server.reduce(0) { $0 + $1.bytesOutPerSecond } * 8 / 1000
        let relevance = session.netPlay.map { $0.server.relevance?.radius } ?? session.playHost?.net?.relevanceRadius
        let budget = session.netPlay.map { $0.server.bandwidthLimit } ?? session.playHost?.net?.bandwidthLimit
        summary.text = "\(clients.count) client\(clients.count == 1 ? "" : "s") · " + String(format: "%.1f kbit/s down", down)
            + (relevance.map { String(format: " · relevance %.0f m", $0) } ?? "")
            + (budget.map { " · budget \($0) B/s" } ?? "")
        var clientLines: [(cells: [String], fraction: Double?)] = [(["Client", "RTT", "Loss", "Down kbit/s", "Relevant", "Budget drops", "Last snapshot"], nil)]
        for index in clients {
            // net.stats names them "server → client N" and "client N".
            let server = stats.server.first { $0.name == "server → client \(index)" }
            guard let own = stats.clients.first(where: { $0.name == "client \(index)" }) else { continue }
            clientLines.append(([
                "Client \(index)" + (own.connected ? "" : " (connecting)"),
                own.rttMs.map { String(format: "%.0f ms", $0) } ?? "-",
                String(format: "%.1f%%", own.lossPercent),
                String(format: "%.1f", (server?.bytesOutPerSecond ?? 0) * 8 / 1000),
                server?.relevantEntities.map(String.init) ?? "-",
                server?.droppedByBudget.map(String.init) ?? "-",
                server?.lastSnapshotBytes.map { "\($0) B" } ?? "-",
            ], nil))
        }
        clientsTable.show(clientLines)

        if let bandwidth = try? session.commands.run(NetBandwidthCommand.self, .init(client: selectedClient, limit: entityLimit)) {
            let total = max(bandwidth.snapshotBytesPerSecond, 1)
            componentsTable.show([(["Component", "B/s", "Share", "Total"], nil)] + bandwidth.components.map { c in
                ([c.component, String(format: "%.0f", c.bytesPerSecond), String(format: "%.0f%%", c.bytesPerSecond / total * 100), Self.bytes(c.bytes)],
                 c.bytesPerSecond / total)
            })
            entitiesTable.show([(["Entity", "B/s", "Share", "Total"], nil)] + bandwidth.entities.map { e in
                ([e.name.map { "\($0) (\(e.id.prefix(8)))" } ?? String(e.id.prefix(8)), String(format: "%.0f", e.bytesPerSecond),
                  String(format: "%.0f%%", e.bytesPerSecond / total * 100), Self.bytes(e.bytes)], e.bytesPerSecond / total)
            } + (bandwidth.truncated ? [(["… more", "", "", ""], nil)] : []))
        } else {
            componentsTable.show([(["Waiting for the client to connect", "", "", ""], nil)])
            entitiesTable.show([])
        }

        let desync = desyncState.flatMap { $0.client == nil ? nil : $0 }
        recordButton.title = desync?.recording == true ? "Stop Recording" : "Record Desync"
        compareButton.isEnabled = desync != nil
        var text = desync.map { d in
            (d.recording ? "Recording client \(d.client ?? 0): " : "Recorded client \(d.client ?? 0): ")
                + "\(d.serverFrames) server and \(d.clientFrames) client frames"
        } ?? "Not recording: Record Desync, play, then Compare."
        if let lastDesync { text += "\n" + lastDesync.summary }
        if desyncLabel.text != text { desyncLabel.text = text }
        if let d = lastDesync?.report.divergence {
            desyncTable.show([(["Tick", "Server", "Client"], nil)] + d.timeline.map { step in
                (["\(step.tick)" + (step.tick == d.tick ? " ◀" : ""), step.server ?? "(none)", step.client ?? "(none)"], nil)
            })
        } else {
            desyncTable.show([])
        }
    }

    static func bytes(_ count: Int) -> String {
        count >= 1_048_576 ? String(format: "%.1f MB", Double(count) / 1_048_576)
            : count >= 1024 ? String(format: "%.1f kB", Double(count) / 1024) : "\(count) B"
    }
}
