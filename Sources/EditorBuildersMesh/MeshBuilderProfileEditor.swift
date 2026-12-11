import EditorCore
import Engine
import Foundation

// The Mesh Builder's 2D profile panel: the selected lathe's profile (radius right, height up,
// with the axis and the mirrored silhouette drawn faintly), extrude's outline or sweep's section
// outline, on a grid fitted to it. Drag a point to move it; drag the small ring at an edge's
// middle to insert a point there and place it; Delete / Backspace (or the panel's Delete
// button) removes the selected point. Snap rounds dragged points to the grid's step. Each drag
// or insert is one undo step (MeshBuilderLiveEdit.swift) and the model follows while dragging.

@MainActor
final class MeshBuildProfileEditor: Widget, EditorShortcutClaiming {
    weak var builder: MeshBuilderView?
    /// The part being edited (a lathe, extrude or sweep with a profile).
    var partName: String? {
        didSet { if partName != oldValue { selectedPoint = nil; fit = nil } }
    }
    /// Round dragged points to the grid (off: to 0.1 mm).
    var snaps = false
    private(set) var selectedPoint: Int?
    /// Called when the selected point changes (the panel's buttons follow).
    var onSelectionChange: (() -> Void)?
    private var hovered: Target?
    private var dragging: (index: Int, offset: Vec2)?
    /// The view: profile point `center` at the middle of the panel, `scale` points per meter.
    /// Kept during a drag so the grid holds still.
    private var fit: (center: Vec2, scale: Float)?
    /// Pixels from a point that still grab it.
    var pickRadius: Float = 8

    enum Target: Equatable {
        case point(Int)
        /// The insert marker at the middle of edge `i` (point `i` to the next).
        case edge(Int)
    }

    override init(name: String = "meshBuilderProfileEditor") {
        super.init(name: name)
        clipsContent = true
    }

    override var acceptsFocus: Bool { true }
    override var showsFocusRing: Bool { false }
    override func measureContent(width: Float?) -> Vec2 { Vec2(width ?? 320, 220) }

    func claimsShortcut(_ event: KeyEvent) -> Bool {
        isFocused && selectedPoint != nil && (event.key == .delete || event.key == .backspace) && event.modifiers.isEmpty
    }

    /// The part as being edited.
    var part: MeshBuildPart? {
        guard let builder, let partName else { return nil }
        return builder.editingBuild.parts.first { $0.name == partName }
    }

    var points: [Vec2] { part.flatMap(MeshBuildHandleEdits.profilePoints(of:)) ?? [] }

    func select(_ index: Int?) {
        guard index != selectedPoint else { return }
        selectedPoint = index
        setNeedsDisplay()
        onSelectionChange?()
    }

    // MARK: View

    private func currentFit() -> (center: Vec2, scale: Float) {
        if let fit, dragging != nil { return fit }
        let rect = plotRect
        var points = self.points
        if part?.shape == .lathe { points += points.map { Vec2(-$0.x, $0.y) } + [.zero] }
        guard let first = points.first else { return (.zero, 100) }
        var lo = first, hi = first
        for p in points {
            lo = Vec2(min(lo.x, p.x), min(lo.y, p.y))
            hi = Vec2(max(hi.x, p.x), max(hi.y, p.y))
        }
        let extent = Vec2(max(hi.x - lo.x, 1e-3), max(hi.y - lo.y, 1e-3))
        let scale = max(min(rect.width / extent.x, rect.height / extent.y), 1)
        let fitted = ((lo + hi) / 2, scale)
        fit = fitted
        return fitted
    }

    /// Where the profile is fitted: the panel less a margin, and room for the caption below.
    private var plotRect: UIRect { contentRect.inset(by: EdgeInsets(top: 18, left: 24, bottom: 30, right: 24)) }

    /// Window point of profile point `p`.
    func screen(_ p: Vec2) -> Vec2 {
        let (center, scale) = currentFit()
        let r = plotRect
        return Vec2(r.x + r.width / 2 + (p.x - center.x) * scale, r.y + r.height / 2 - (p.y - center.y) * scale)
    }

    /// Profile point at window point `s`.
    func profile(at s: Vec2) -> Vec2 {
        let (center, scale) = currentFit()
        let r = plotRect
        return Vec2(center.x + (s.x - r.x - r.width / 2) / scale, center.y - (s.y - r.y - r.height / 2) / scale)
    }

    /// The grid's (and snap's) step in meters: a round number at least 14 points apart.
    var gridStep: Float { MeshBuildHandleEdits.niceStep(atLeast: 14 / currentFit().scale) }

    private func edges() -> [(Int, Int)] {
        guard let part else { return [] }
        return MeshBuildHandleEdits.profileEdges(count: points.count, closed: MeshBuildHandleEdits.profileIsClosed(part))
    }

    func hit(_ s: Vec2) -> Target? {
        let points = self.points
        var best: (Target, Float)?
        for (i, p) in points.enumerated() {
            let d = length(Vec3(screen(p) - s, 0))
            if d <= pickRadius, best == nil || d < best!.1 { best = (.point(i), d) }
        }
        if let best { return best.0 }
        for (i, (a, b)) in edges().enumerated() {
            let d = length(Vec3(screen((points[a] + points[b]) / 2) - s, 0))
            if d <= pickRadius - 2, best == nil || d < best!.1 { best = (.edge(i), d) }
        }
        return best?.0
    }

    // MARK: Events

    override func handleEvent(_ event: UIEvent) -> Bool {
        guard let builder, let partName, part != nil else { return false }
        switch event {
        case .pointerDown(let e):
            context?.focus(self)
            guard e.button == .left else { return false }
            _ = currentFit()
            switch hit(e.position) {
            case .point(let i)?:
                select(i)
                dragging = (i, points[i] - profile(at: e.position))
                builder.beginLiveEdit(label: "Move Profile Point")
            case .edge(let i)?:
                builder.beginLiveEdit(label: "Insert Profile Point")
                var inserted: Int?
                builder.liveEditPart(partName) { inserted = MeshBuildHandleEdits.insertProfilePoint(onEdge: i, in: &$0) }
                if let inserted {
                    select(inserted)
                    dragging = (inserted, points[inserted] - profile(at: e.position))
                }
            case nil:
                select(nil)
            }
            return true
        case .pointerDrag(let e):
            guard let dragging else { return true }
            var p = profile(at: e.position) + dragging.offset
            p = MeshBuildHandleEdits.snap(p, step: snaps ? gridStep : 0.0001)
            if part?.shape == .lathe { p.x = max(p.x, 0) }  // a lathe's radius
            builder.liveEditPart(partName) { MeshBuildHandleEdits.moveProfilePoint(dragging.index, to: p, in: &$0) }
            setNeedsDisplay()
            return true
        case .pointerUp:
            guard dragging != nil else { return true }
            dragging = nil
            builder.endLiveEdit()
            fit = nil
            return true
        case .pointerMove(let e):
            let target = hit(e.position)
            if target != hovered {
                hovered = target
                setNeedsDisplay()
            }
            return false
        case .key(let key):
            guard key.key == .delete || key.key == .backspace, selectedPoint != nil else { return false }
            removeSelected()
            return true
        default:
            return false
        }
    }

    override func cursor(at point: Vec2) -> UICursor? { hit(point) != nil ? .pointingHand : nil }

    // MARK: Buttons

    /// Inserts a point halfway along the edge after the selected point (or the last edge), as one undo step.
    func insertAfterSelected() {
        guard dragging == nil, let builder, let partName else { return }
        let edgeCount = edges().count
        guard edgeCount > 0 || points.count == 1 else { return }
        let edge = min(selectedPoint ?? (points.count - 1), max(points.count - 1, 0))
        var inserted: Int?
        builder.updatePart(partName, label: "Insert Profile Point") { inserted = MeshBuildHandleEdits.insertProfilePoint(onEdge: edge, in: &$0) }
        if let inserted { select(inserted) }
    }

    func removeSelected() {
        guard dragging == nil, let builder, let partName, let i = selectedPoint else { return }
        var next: Int?
        builder.updatePart(partName, label: "Remove Profile Point") { next = MeshBuildHandleEdits.removeProfilePoint(i, in: &$0) }
        if next != nil { select(next) }
    }

    var canRemove: Bool {
        guard let part, selectedPoint != nil else { return false }
        return points.count > MeshBuildHandleEdits.minimumProfilePoints(part)
    }

    // MARK: Drawing

    override func draw(_ list: UIDrawList, theme: UITheme) {
        super.draw(list, theme: theme)
        let rect = contentRect
        list.fillRect(rect, color: UIColor(0.1, 0.11, 0.13, 1))
        guard let part else { return }
        let points = self.points
        let step = gridStep, scale = currentFit().scale
        // Grid: every step, stronger every 5, the axes strongest.
        let lo = profile(at: Vec2(rect.x, rect.maxY)), hi = profile(at: Vec2(rect.maxX, rect.y))
        let count = Int(((hi.x - lo.x) / step).rounded(.up)) + Int(((hi.y - lo.y) / step).rounded(.up))
        if count < 400 {
            var x = (lo.x / step).rounded(.down) * step
            while x <= hi.x {
                let sx = screen(Vec2(x, 0)).x, major = Int((x / step).rounded()) % 5 == 0
                list.drawLine(from: Vec2(sx, rect.y), to: Vec2(sx, rect.maxY), width: 1, color: UIColor(1, 1, 1, major ? 0.09 : 0.04))
                x += step
            }
            var y = (lo.y / step).rounded(.down) * step
            while y <= hi.y {
                let sy = screen(Vec2(0, y)).y, major = Int((y / step).rounded()) % 5 == 0
                list.drawLine(from: Vec2(rect.x, sy), to: Vec2(rect.maxX, sy), width: 1, color: UIColor(1, 1, 1, major ? 0.09 : 0.04))
                y += step
            }
        }
        let origin = screen(.zero)
        let isLathe = part.shape == .lathe
        list.drawLine(from: Vec2(rect.x, origin.y), to: Vec2(rect.maxX, origin.y), width: 1, color: UIColor(0.9, 0.3, 0.3, 0.45))
        list.drawLine(from: Vec2(origin.x, rect.y), to: Vec2(origin.x, rect.maxY), width: isLathe ? 2 : 1,
                      color: isLathe ? UIColor(0.4, 0.8, 0.4, 0.7) : UIColor(0.4, 0.8, 0.4, 0.45))

        let edges = self.edges()
        if isLathe {
            // The other side of the turned shape, faint.
            for (a, b) in edges {
                list.drawLine(from: screen(Vec2(-points[a].x, points[a].y)), to: screen(Vec2(-points[b].x, points[b].y)), width: 1,
                              color: UIColor(1, 1, 1, 0.18))
            }
        }
        let lineColor = UIColor(0.35, 0.85, 1, 1)
        for (a, b) in edges { list.drawLine(from: screen(points[a]), to: screen(points[b]), width: 2, color: lineColor, cap: .round) }
        // Insert markers at the edges' middles.
        for (i, (a, b)) in edges.enumerated() {
            let c = screen((points[a] + points[b]) / 2), r: Float = hovered == .edge(i) ? 5 : 3.5
            list.strokeRect(UIRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), color: UIColor(1, 1, 1, hovered == .edge(i) ? 0.9 : 0.45),
                            width: 1, radii: UICornerRadii(r))
        }
        for (i, p) in points.enumerated() {
            let c = screen(p)
            let isSelected = selectedPoint == i, isHovered = hovered == .point(i)
            let r: Float = isSelected || isHovered ? 6 : 5
            let color = isSelected ? UIColor(1, 0.85, 0.1, 1) : isHovered ? UIColor(1, 1, 1, 1) : lineColor
            let box = UIRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
            list.fillRect(box, color: color, radii: UICornerRadii(r))
            list.strokeRect(box, color: UIColor(0, 0, 0, 0.8), width: 1, radii: UICornerRadii(r))
        }
        var caption = String(format: "grid %g m", step) + (snaps ? " · snap" : "")
        if let i = selectedPoint, points.indices.contains(i) {
            caption += String(format: "   point %d: %@ %.3f, %@ %.3f", i + 1, isLathe ? "r" : "x", points[i].x, isLathe ? "h" : "y", points[i].y)
        }
        _ = scale
        list.drawText(caption, at: Vec2(rect.x + 8, rect.maxY - 18), size: 11, color: theme.secondaryTextColor)
    }
}
