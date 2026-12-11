import EditorCore
import Engine
import Foundation

// The Music Builder's two canvases: the arrangement timeline (each arrangement entry a block as
// long as its section, the playhead across them) and the piano roll of one track in one section
// (rows per pitch with the key's scale rows lit, or per drum; beats and bars; the chords along
// the top; generated notes dim, explicit notes bright). A click on an empty cell adds a note, a
// click on an explicit note removes it.

/// A stable color for a section name.
func musicSectionColor(_ name: String) -> UIColor {
    let palette: [UIColor] = [UIColor(0.33, 0.55, 0.85, 1), UIColor(0.85, 0.48, 0.32, 1), UIColor(0.42, 0.72, 0.45, 1),
                              UIColor(0.72, 0.45, 0.8, 1), UIColor(0.82, 0.72, 0.35, 1), UIColor(0.35, 0.75, 0.75, 1),
                              UIColor(0.8, 0.4, 0.55, 1)]
    switch name {
    case "intro": return palette[5]
    case "verse": return palette[0]
    case "preChorus": return palette[4]
    case "chorus": return palette[1]
    case "bridge": return palette[3]
    case "outro": return palette[2]
    default:
        let hash = name.unicodeScalars.reduce(UInt32(7)) { $0 &* 31 &+ $1.value }
        return palette[Int(hash % UInt32(palette.count))]
    }
}

/// The arrangement as a row of section blocks. Click selects a section; double-click plays from it.
@MainActor
public final class MusicTimelineView: Widget {
    public var build: MusicBuild? { didSet { setNeedsDisplay() } }
    /// The selected section's name.
    public var selected: String? { didSet { setNeedsDisplay() } }
    /// Beats into the song the preview is at (nil: not playing the song).
    public var playheadBeat: Float? { didSet { setNeedsDisplay() } }
    public var onSelect: ((String) -> Void)?
    public var onPlayFrom: ((Int) -> Void)?

    public override init(name: String = "musicTimeline") { super.init(name: name) }

    public override func measureContent(width: Float?) -> Vec2 { Vec2(width ?? 400, 54) }

    /// Each arrangement entry's rect.
    func blocks() -> [(index: Int, name: String, rect: UIRect)] {
        guard let build else { return [] }
        let total = max(build.totalBeats, 1)
        let rect = contentRect
        return build.timeline.enumerated().map { i, entry in
            let x = rect.x + rect.width * entry.start / total
            let w = rect.width * build.beats(of: entry.section) / total
            return (i, entry.section.name, UIRect(x: x, y: rect.y + 16, width: max(w - 2, 1), height: rect.height - 18))
        }
    }

    public override func handleEvent(_ event: UIEvent) -> Bool {
        guard case .pointerDown(let e) = event else { return false }
        guard let hit = blocks().first(where: { $0.rect.contains(e.position) }) else { return false }
        if e.clickCount >= 2 { onPlayFrom?(hit.index) } else { onSelect?(hit.name) }
        return true
    }

    public override func tooltip(at point: Vec2) -> String? {
        guard let build, let hit = blocks().first(where: { $0.rect.contains(point) }) else { return nil }
        let entry = build.timeline[hit.index]
        let seconds = Double(entry.start) * build.secondsPerBeat
        return "\(entry.section.name): \(entry.section.bars) bars, \(entry.section.progression) (at \(Int(seconds)) s). Double-click to play from here."
    }

    public override func draw(_ list: UIDrawList, theme: UITheme) {
        super.draw(list, theme: theme)
        let rect = contentRect
        list.fillRect(rect, color: UIColor(0.08, 0.09, 0.11, 1), radii: UICornerRadii(4))
        guard let build else { return }
        let seconds = build.duration
        list.drawText("Arrangement  \(build.playOrder.count) parts, \(Int(seconds) / 60):\(String(repeating: "0", count: Int(seconds) % 60 < 10 ? 1 : 0))\(Int(seconds) % 60)",
                      at: Vec2(rect.x + 6, rect.y + 2), size: 10, color: theme.secondaryTextColor)
        for block in blocks() {
            let color = musicSectionColor(block.name)
            let isSelected = block.name == selected
            list.fillRect(block.rect, color: color.withAlpha(isSelected ? 0.95 : 0.6), radii: UICornerRadii(3))
            if isSelected { list.strokeRect(block.rect, color: .white, width: 1.5, radii: UICornerRadii(3)) }
            if block.rect.width > 24 {
                list.pushClip(block.rect)
                list.drawText(block.name, at: Vec2(block.rect.x + 4, block.rect.y + 4), size: 11, color: .white)
                list.popClip()
            }
        }
        if let beat = playheadBeat, build.totalBeats > 0 {
            let x = rect.x + rect.width * min(beat / build.totalBeats, 1)
            list.drawLine(from: Vec2(x, rect.y + 14), to: Vec2(x, rect.maxY), width: 2, color: UIColor(1, 1, 1, 0.9))
        }
    }
}

/// One track in one section as a piano roll.
@MainActor
public final class MusicPianoRollView: Widget {
    public var build: MusicBuild? { didSet { reload() } }
    public var sectionName: String? { didSet { reload() } }
    public var trackName: String? { didSet { reload() } }
    /// Beats into the section the preview is at.
    public var playheadBeat: Float? { didSet { setNeedsDisplay() } }
    /// The grid new notes snap to, in beats (their length too).
    public var grid: Float = 0.5 { didSet { setNeedsDisplay() } }
    /// A click on an empty cell: the pitch (MIDI, or a drum's) and start beat.
    public var onAdd: ((_ midi: Int, _ drum: MusicDrum?, _ start: Float) -> Void)?
    /// A click on an explicit note: its index in the section's notes for the track.
    public var onRemove: ((Int) -> Void)?

    public private(set) var notes: [MusicPlayedNote] = []
    /// Rows from top to bottom: MIDI notes (high first) or drums.
    public private(set) var rows: [(midi: Int, drum: MusicDrum?)] = []
    let rowHeight: Float = 12
    let header: Float = 30
    let labelWidth: Float = 44

    public override init(name: String = "musicPianoRoll") { super.init(name: name) }

    var section: MusicSection? { sectionName.flatMap { build?.section(named: $0) } }
    var track: MusicTrack? { trackName.flatMap { build?.track(named: $0) } }

    private func reload() {
        defer { setNeedsLayout() }
        guard let build, let section, let track else {
            notes = []
            rows = []
            return
        }
        notes = build.notes(of: track, in: section)
        if track.isDrums {
            rows = MusicDrum.allCases.sorted { $0.midi > $1.midi }.map { ($0.midi, $0) }
            return
        }
        let center = 12 * (track.defaultOctave + 1) + build.key(of: section).root
        var low = center - 12, high = center + 14
        for n in notes {
            low = min(low, n.midi - 2)
            high = max(high, n.midi + 2)
        }
        low = max(low, 21)
        high = min(high, 108)
        rows = (low...high).reversed().map { ($0, nil) }
    }

    public override func measureContent(width: Float?) -> Vec2 { Vec2(width ?? 400, header + Float(max(rows.count, 8)) * rowHeight + 4) }

    private var beats: Float { (build.flatMap { b in section.map { b.beats(of: $0) } }) ?? 4 }
    private var gridRect: UIRect {
        let r = contentRect
        return UIRect(x: r.x + labelWidth, y: r.y + header, width: max(r.width - labelWidth, 1), height: Float(rows.count) * rowHeight)
    }

    private func x(_ beat: Float) -> Float { gridRect.x + gridRect.width * beat / max(beats, 1) }
    private func y(row: Int) -> Float { gridRect.y + Float(row) * rowHeight }
    private func row(of note: MusicPlayedNote) -> Int? { rows.firstIndex { $0.midi == note.midi } }

    /// The row and beat under `point` (nil outside the grid).
    func cell(at point: Vec2) -> (row: Int, beat: Float)? {
        let g = gridRect
        guard g.contains(point) else { return nil }
        let row = Int((point.y - g.y) / rowHeight)
        guard rows.indices.contains(row) else { return nil }
        return (row, (point.x - g.x) / g.width * beats)
    }

    /// The note drawn at `point`.
    func note(at point: Vec2) -> MusicPlayedNote? {
        guard let cell = cell(at: point) else { return nil }
        let midi = rows[cell.row].midi
        return notes.last { $0.midi == midi && cell.beat >= $0.start - 0.01 && cell.beat < $0.start + max($0.length, grid * 0.5) }
    }

    public override func handleEvent(_ event: UIEvent) -> Bool {
        guard case .pointerDown(let e) = event, let cell = cell(at: e.position) else { return false }
        if let hit = note(at: e.position) {
            if let index = hit.explicitIndex { onRemove?(index) }
            return true
        }
        let start = (cell.beat / grid).rounded(.down) * grid
        onAdd?(rows[cell.row].midi, rows[cell.row].drum, start)
        return true
    }

    public override func tooltip(at point: Vec2) -> String? {
        guard let cell = cell(at: point) else { return nil }
        let row = rows[cell.row]
        let name = row.drum?.rawValue ?? MusicPitch.name(row.midi, flats: build.map { b in section.map { b.key(of: $0).prefersFlats } ?? false } ?? false)
        if let hit = note(at: point) {
            return "\(name) at beat \(hit.start), \(hit.length) beats, velocity \(Int(hit.velocity * 100))%"
                + (hit.explicitIndex != nil ? " (click to remove)" : " (from the pattern)")
        }
        return "\(name), beat \((cell.beat / grid).rounded(.down) * grid): click to add a note"
    }

    public override func draw(_ list: UIDrawList, theme: UITheme) {
        super.draw(list, theme: theme)
        let rect = contentRect
        list.fillRect(rect, color: UIColor(0.07, 0.08, 0.1, 1), radii: UICornerRadii(4))
        guard let build, let section, let track, !rows.isEmpty else {
            list.drawText("Select a section and a track to see their notes.", at: Vec2(rect.x + 8, rect.y + 8), size: 11,
                          color: theme.secondaryTextColor)
            return
        }
        let key = build.key(of: section)
        let g = gridRect
        list.pushClip(rect)
        // Rows: scale notes lit, the root brighter.
        for (i, row) in rows.enumerated() {
            let r = UIRect(x: g.x, y: y(row: i), width: g.width, height: rowHeight)
            let color: UIColor
            if row.drum != nil { color = i % 2 == 0 ? UIColor(0.13, 0.14, 0.17, 1) : UIColor(0.11, 0.12, 0.15, 1) }
            else if ((row.midi % 12) + 12) % 12 == key.root { color = UIColor(0.2, 0.24, 0.3, 1) }
            else if key.contains(row.midi) { color = UIColor(0.15, 0.17, 0.21, 1) }
            else { color = UIColor(0.09, 0.1, 0.12, 1) }
            list.fillRect(r, color: color)
            let label = row.drum?.rawValue ?? (row.midi % 12 == 0 || ((row.midi % 12) + 12) % 12 == key.root
                ? MusicPitch.name(row.midi, flats: key.prefersFlats) : "")
            if !label.isEmpty { list.drawText(label, at: Vec2(rect.x + 3, r.y), size: 9, color: theme.secondaryTextColor) }
        }
        // Beats and bars.
        let bpb = build.beatsPerBar
        var beat: Float = 0
        while beat <= beats + 0.001 {
            let isBar = Int(beat) % bpb == 0 && beat == beat.rounded()
            list.drawLine(from: Vec2(x(beat), g.y), to: Vec2(x(beat), g.maxY), width: isBar ? 1.5 : 1,
                          color: UIColor(1, 1, 1, isBar ? 0.22 : 0.07))
            if isBar { list.drawText("\(Int(beat) / bpb + 1)", at: Vec2(x(beat) + 2, rect.y + 1), size: 9, color: theme.secondaryTextColor) }
            beat += 1
        }
        // Chords along the top.
        for span in build.chords(of: section) {
            let cx = x(span.start)
            list.fillRect(UIRect(x: cx + 1, y: rect.y + 13, width: max(x(span.start + span.beats) - cx - 2, 1), height: 15),
                          color: musicSectionColor(section.name).withAlpha(0.35), radii: UICornerRadii(2))
            list.drawText(span.chord.symbol, at: Vec2(cx + 4, rect.y + 14), size: 10, color: .white)
        }
        // Notes.
        for note in notes {
            guard let rowIndex = row(of: note) else { continue }
            let nx = x(note.start)
            let w = max(x(note.start + (track.isDrums ? min(note.length, 0.25) : note.length)) - nx - 1, 3)
            let r = UIRect(x: nx, y: y(row: rowIndex) + 1, width: w, height: rowHeight - 2)
            if note.explicitIndex != nil {
                list.fillRect(r, color: theme.accent.withAlpha(0.45 + 0.55 * note.velocity), radii: UICornerRadii(2))
                list.strokeRect(r, color: UIColor(1, 1, 1, 0.6), width: 1, radii: UICornerRadii(2))
            } else {
                list.fillRect(r, color: UIColor(0.75, 0.78, 0.85, 0.2 + 0.35 * note.velocity), radii: UICornerRadii(2))
            }
        }
        if let playheadBeat, playheadBeat >= 0, playheadBeat <= beats {
            list.drawLine(from: Vec2(x(playheadBeat), rect.y), to: Vec2(x(playheadBeat), g.maxY), width: 2, color: UIColor(1, 1, 1, 0.85))
        }
        list.popClip()
    }
}
