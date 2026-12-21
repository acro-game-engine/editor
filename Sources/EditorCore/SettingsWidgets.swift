import Engine
import Foundation

// The pieces of the Settings window (SettingsDialog.swift) the toolkit doesn't have: the
// sidebar's page items, the rounded cards rows sit in, the theme tiles, the Updates page's
// version mark and its animated install progress, and release notes drawn from Markdown.

/// A page in the Settings sidebar: an icon and a title, highlighted when selected, with an
/// optional badge on the right (a dot, or a ring filling up while an update downloads).
@MainActor
final class SettingsNavItem: Widget {
    enum Badge: Equatable {
        case none
        case dot
        /// 0…1 (nil: busy without a known amount, drawn as a turning arc).
        case progress(Float?)
    }

    let title: String
    let icon: VectorIcon
    var isSelected = false { didSet { if isSelected != oldValue { setNeedsDisplay() } } }
    var badge = Badge.none { didSet { if badge != oldValue { setNeedsDisplay() } } }
    var action: (() -> Void)?
    private var layout: TextLayout?

    init(title: String, icon: VectorIcon, name: String, action: (() -> Void)? = nil) {
        self.title = title
        self.icon = icon
        self.action = action
        super.init(name: name)
    }

    override var acceptsFocus: Bool { true }
    override var accessibilityRole: UIAccessibilityRole { .tab }
    override var accessibilityText: String? { title }
    override var accessibilityValue: String? { isSelected ? "selected" : nil }

    override func measureContent(width: Float?) -> Vec2 { Vec2(160, 30) }

    override func handleEvent(_ event: UIEvent) -> Bool {
        switch event {
        case .pointerDown(let e) where e.button == .left: return true
        case .pointerUp(let e):
            if frame.contains(e.position), isEffectivelyEnabled { action?() }
            return true
        case .key(let e) where (e.key == .enter || e.key == .space) && !e.isRepeat:
            action?()
            return true
        default: return false
        }
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let enabled = isEffectivelyEnabled
        let radii = UICornerRadii(theme.cornerRadius + 1)
        if isSelected {
            list.fillRect(frame, color: theme.accent.withAlpha(0.22), radii: radii)
            list.fillRect(UIRect(x: frame.x, y: frame.y + 7, width: 3, height: frame.height - 14), color: theme.accent,
                          radii: UICornerRadii(1.5))
        } else if isHovered && enabled {
            list.fillRect(frame, color: theme.rowHover, radii: radii)
        }
        let color = !enabled ? theme.disabledTextColor : isSelected ? theme.textColor : theme.secondaryTextColor
        let edge = theme.iconSize
        list.drawIcon(icon, in: UIRect(x: frame.x + 12, y: frame.center.y - edge / 2, width: edge, height: edge),
                      color: isSelected && enabled ? theme.accent.mixed(with: theme.textColor, 0.35) : color)
        if layout == nil || layout?.size != theme.fontSize { layout = TextLayout(title, font: theme.font, size: theme.fontSize) }
        if let layout {
            list.drawText(layout, font: theme.font, at: Vec2(frame.x + 20 + edge, snap(frame.center.y - layout.height / 2)),
                          color: enabled ? (isSelected ? theme.textColor : theme.textColor.mixed(with: theme.secondaryTextColor, 0.35))
                              : theme.disabledTextColor)
        }
        let center = Vec2(frame.maxX - 16, frame.center.y)
        switch badge {
        case .none: break
        case .dot:
            list.fillRect(UIRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8), color: theme.accent, radii: UICornerRadii(4))
        case .progress(let fraction):
            SettingsDrawing.ring(list, center: center, radius: 6, width: 2, color: theme.trackBackground)
            let time = Float(context?.time ?? 0)
            if let fraction {
                SettingsDrawing.arc(list, center: center, radius: 6, width: 2, from: -.pi / 2, to: -.pi / 2 + 2 * .pi * fraction,
                                    color: theme.accent)
            } else {
                SettingsDrawing.arc(list, center: center, radius: 6, width: 2, from: time * 5, to: time * 5 + 1.8, color: theme.accent)
            }
            setNeedsDisplay()
        }
    }
}

/// A rounded box of setting rows with hairlines between them (hidden rows are skipped).
@MainActor
final class SettingsCard: Stack {
    init(name: String = "settingsCard") {
        super.init(.vertical, spacing: 0, name: name)
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let radii = UICornerRadii(theme.dialogCornerRadius)
        list.fillRect(frame, color: SettingsDrawing.cardBackground(theme), radii: radii)
        list.strokeRect(frame, color: theme.panelBorder, width: theme.borderWidth, radii: radii)
        var first = true
        for child in children where !child.isHidden {
            if !first {
                list.fillRect(UIRect(x: frame.x + 14, y: snap(child.frame.y), width: frame.width - 28, height: 1 / scale),
                              color: theme.panelBorder)
            }
            first = false
        }
    }
}

/// A setting's row: its text (title and description) on the left and its control on the right,
/// centered vertically. Unlike an HStack it measures the text at the width it will get, so a
/// description that wraps makes the row taller instead of spilling into the next one.
@MainActor
final class SettingsRowLayout: Widget {
    let text: Widget
    let control: Widget?
    static let spacing: Float = 20

    init(text: Widget, control: Widget?, name: String = "settingsRow") {
        self.text = text
        self.control = control
        super.init(name: name)
        padding = EdgeInsets(horizontal: 16, vertical: 11)
        addChild(text)
        if let control { addChild(control) }
    }

    /// The control's width: its `style.width` (else its own), less when the row is narrow.
    private func controlWidth(in width: Float) -> Float {
        guard let control, !control.isHidden else { return 0 }
        let natural = control.measure(width: nil).x
        let wanted = control.style.width ?? natural
        return min(wanted, max(width * 0.45, min(natural, 120)))
    }

    private func textWidth(in width: Float) -> Float {
        let control = controlWidth(in: width)
        return max(width - control - (control > 0 ? Self.spacing : 0), 40)
    }

    override func measureContent(width: Float?) -> Vec2 {
        let width = width ?? 640
        let textHeight = text.measure(width: textWidth(in: width)).y
        let controlHeight = control.map { $0.isHidden ? 0 : $0.measure(width: controlWidth(in: width)).y } ?? 0
        return Vec2(width, max(textHeight, controlHeight))
    }

    override func layoutChildren() {
        let content = contentRect
        let textW = textWidth(in: content.width)
        let textH = text.measure(width: textW).y
        text.layout(in: UIRect(x: content.x, y: snap(content.center.y - textH / 2), width: textW, height: textH))
        if let control, !control.isHidden {
            let w = controlWidth(in: content.width)
            let h = control.measure(width: w).y
            control.layout(in: UIRect(x: content.maxX - w, y: snap(content.center.y - h / 2), width: w, height: h))
        }
    }
}

/// A theme to pick: a small picture of an editor window in the theme's colors, its name under it.
@MainActor
final class ThemeTile: Widget {
    let themeName: String
    var isSelected = false { didSet { if isSelected != oldValue { setNeedsDisplay() } } }
    var action: (() -> Void)?
    private var layout: TextLayout?

    init(themeName: String, name: String, action: (() -> Void)? = nil) {
        self.themeName = themeName
        self.action = action
        super.init(name: name)
    }

    override var acceptsFocus: Bool { true }
    override var accessibilityRole: UIAccessibilityRole { .radioButton }
    override var accessibilityText: String? { themeName }
    override var accessibilityValue: String? { isSelected ? "selected" : nil }

    override func measureContent(width: Float?) -> Vec2 { Vec2(120, 98) }

    override func handleEvent(_ event: UIEvent) -> Bool {
        switch event {
        case .pointerDown(let e) where e.button == .left: return true
        case .pointerUp(let e):
            if frame.contains(e.position) { action?() }
            return true
        case .key(let e) where (e.key == .enter || e.key == .space) && !e.isRepeat:
            action?()
            return true
        default: return false
        }
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let preview = UITheme.named(themeName) ?? theme
        let picture = UIRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height - 22)
        let radii = UICornerRadii(theme.cornerRadius + 2)
        list.fillRect(picture, color: preview.panelBackground, radii: radii)
        // A toolbar, a side panel with rows, a viewport and an accent button.
        let inner = picture.inset(by: 6)
        list.fillRect(UIRect(x: inner.x, y: inner.y, width: inner.width, height: 7), color: preview.controlBackground, radii: UICornerRadii(2))
        list.fillRect(UIRect(x: inner.x + inner.width - 16, y: inner.y + 1, width: 14, height: 5), color: preview.accent, radii: UICornerRadii(2))
        let side = UIRect(x: inner.x, y: inner.y + 11, width: inner.width * 0.32, height: inner.height - 11)
        list.fillRect(side, color: preview.popupBackground, radii: UICornerRadii(2))
        for row in 0..<4 {
            let y = side.y + 5 + Float(row) * 8
            guard y + 3 < side.maxY else { break }
            list.fillRect(UIRect(x: side.x + 4, y: y, width: side.width * (row == 1 ? 0.5 : 0.7), height: 3),
                          color: row == 1 ? preview.accent : preview.secondaryTextColor.withAlpha(0.7), radii: UICornerRadii(1.5))
        }
        let view = UIRect(x: side.maxX + 4, y: side.y, width: inner.maxX - side.maxX - 4, height: side.height)
        list.fillRect(view, fill: .linearGradient(start: preview.fieldBackground, end: preview.controlBackground), radii: UICornerRadii(2))
        list.fillRect(UIRect(x: view.center.x - 7, y: view.center.y - 7, width: 14, height: 14), color: preview.textColor.withAlpha(0.8),
                      radii: UICornerRadii(3))
        // The selection ring, or a hairline.
        if isSelected {
            list.strokeRect(picture.inset(by: -3), color: theme.accent, width: 2, radii: UICornerRadii(theme.cornerRadius + 4))
        } else {
            list.strokeRect(picture, color: isHovered ? theme.focusRing : theme.panelBorder, width: theme.borderWidth, radii: radii)
        }
        if layout == nil || layout?.size != theme.smallFontSize + 1 { layout = TextLayout(themeName, font: theme.font, size: theme.smallFontSize + 1) }
        if let layout {
            list.drawText(layout, font: theme.font, at: Vec2(snap(frame.center.x - layout.width / 2), picture.maxY + 6),
                          color: isSelected ? theme.textColor : theme.secondaryTextColor)
        }
    }
}

/// The Updates page's mark: a rounded square in the accent's gradient with an "A", and a small
/// status disc on its corner (green when up to date, the accent with an arrow when an update is
/// waiting, a turning arc while busy).
@MainActor
final class UpdateMark: Widget {
    enum State: Equatable { case unknown, upToDate, available, busy, ready, failed }
    var state = State.unknown { didSet { if state != oldValue { setNeedsDisplay() } } }
    private var letter: TextLayout?

    override init(name: String = "settingsUpdateMark") { super.init(name: name) }

    override var accessibilityRole: UIAccessibilityRole { .image }
    override var accessibilityText: String? { "Acro" }

    override func measureContent(width: Float?) -> Vec2 { Vec2(72, 72) }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let box = UIRect(x: frame.x, y: frame.y, width: 64, height: 64)
        let top = theme.accent.mixed(with: UIColor(hex: 0x8b5cf6), 0.45)
        list.fillRect(box.offsetBy(Vec2(0, 3)), color: theme.shadow, radii: UICornerRadii(16))
        list.fillRect(box, fill: .linearGradient(start: top.mixed(with: .white, 0.1), end: theme.accent.mixed(with: .black, 0.15), angle: .pi / 3),
                      radii: UICornerRadii(16))
        list.fillRect(UIRect(x: box.x + 1, y: box.y + 1, width: box.width - 2, height: box.height / 2), color: UIColor(1, 1, 1, 0.07),
                      radii: UICornerRadii(topLeft: 15, topRight: 15, bottomRight: 4, bottomLeft: 4))
        if letter == nil { letter = TextLayout("A", font: theme.font, size: 36) }
        if let letter {
            list.drawText(letter, font: theme.font, at: Vec2(snap(box.center.x - letter.width / 2), snap(box.center.y - letter.height / 2)),
                          color: .white)
        }
        let center = Vec2(box.maxX - 4, box.maxY - 4)
        let disc = UIRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22)
        let fill: UIColor
        switch state {
        case .unknown: return
        case .upToDate: fill = theme.healthColor
        case .available, .busy, .ready: fill = theme.accent
        case .failed: fill = theme.dangerColor
        }
        list.fillRect(disc.inset(by: -2), color: theme.popupBackground, radii: UICornerRadii(13))
        list.fillRect(disc, color: fill, radii: UICornerRadii(11))
        let white = UIColor.white
        switch state {
        case .upToDate, .ready:
            SettingsDrawing.check(list, center: center, size: 9, color: white)
        case .available:
            list.drawLine(from: center + Vec2(0, -5), to: center + Vec2(0, 4), width: 2, color: white, cap: .round)
            list.drawLine(from: center + Vec2(-4, 0.5), to: center + Vec2(0, 4.5), width: 2, color: white, cap: .round)
            list.drawLine(from: center + Vec2(4, 0.5), to: center + Vec2(0, 4.5), width: 2, color: white, cap: .round)
        case .busy:
            // A down arrow bobbing: something is on its way.
            let bob = Vec2(0, 1.5 * sin(Float(context?.time ?? 0) * 6))
            list.drawLine(from: center + Vec2(0, -5) + bob, to: center + Vec2(0, 4) + bob, width: 2, color: white, cap: .round)
            list.drawLine(from: center + Vec2(-4, 0.5) + bob, to: center + Vec2(0, 4.5) + bob, width: 2, color: white, cap: .round)
            list.drawLine(from: center + Vec2(4, 0.5) + bob, to: center + Vec2(0, 4.5) + bob, width: 2, color: white, cap: .round)
            setNeedsDisplay()
        case .failed:
            list.drawLine(from: center + Vec2(0, -5), to: center + Vec2(0, 1.5), width: 2, color: white, cap: .round)
            list.fillRect(UIRect(x: center.x - 1.2, y: center.y + 3.3, width: 2.4, height: 2.4), color: white, radii: UICornerRadii(1.2))
        case .unknown: break
        }
    }
}

/// The install's progress on the Updates page: four steps (Download, Verify, Unpack, Ready)
/// joined by a line, the current one pulsing; a bar with moving stripes while bytes arrive; and
/// the bytes, speed and time left. Reads `snapshot` every frame while it runs, so it animates
/// without the window refreshing it.
@MainActor
final class UpdateProgressView: Widget {
    struct Snapshot: Equatable {
        var progress: EngineUpdateProgress?
        /// The version being installed.
        var version: String?
        /// Downloaded, checked and waiting for the editor to quit.
        var isStaged = false
        var error: String?
    }

    static let steps = ["Download", "Verify", "Unpack", "Ready"]

    var snapshot: () -> Snapshot
    private var shown = Snapshot()

    init(name: String = "settingsUpdateProgress", snapshot: @escaping () -> Snapshot) {
        self.snapshot = snapshot
        super.init(name: name)
        isHitTestable = false
    }

    override var accessibilityRole: UIAccessibilityRole { .progressBar }
    override var accessibilityText: String? { Self.detail(shown) }
    override var accessibilityValue: String? { shown.progress?.fraction.map { String(format: "%.3f", $0) } }

    override func measureContent(width: Float?) -> Vec2 { Vec2(320, 118) }

    /// The step under way: 0 download (also while looking up the release), 1 verify, 2 unpack, 3 ready.
    static func stepIndex(_ snapshot: Snapshot) -> Int {
        if snapshot.isStaged { return 3 }
        switch snapshot.progress?.step {
        case .verifying?: return 1
        case .unpacking?: return 2
        default: return 0
        }
    }

    /// "84.2 MB of 212.0 MB", "Checking the SHA-256…", "Ready: restart to finish".
    static func detail(_ snapshot: Snapshot) -> String {
        if let error = snapshot.error { return "Failed: \(error)" }
        if snapshot.isStaged { return "Acro \(snapshot.version ?? "") is ready. Restart to finish installing it." }
        guard let progress = snapshot.progress else { return "" }
        switch progress.step {
        case .checking: return "Looking up the latest release…"
        case .downloading:
            let received = formatBytes(progress.received)
            return progress.expected.map { "\(received) of \(formatBytes($0))" } ?? received
        case .verifying: return "Checking the download against the release's SHA-256 sums…"
        case .unpacking: return "Unpacking next to this install…"
        }
    }

    /// "12.4 MB/s · about 10 s left" while downloading.
    static func speed(_ snapshot: Snapshot) -> String? {
        guard snapshot.error == nil, !snapshot.isStaged, let progress = snapshot.progress, progress.step == .downloading,
              let speed = progress.bytesPerSecond, speed > 0 else { return nil }
        var text = "\(formatBytes(Int(speed)))/s"
        if let left = progress.secondsLeft { text += " · " + formatDuration(left) }
        return text
    }

    static func formatBytes(_ bytes: Int) -> String {
        let value = Double(bytes)
        if value >= 1_000_000_000 { return String(format: "%.2f GB", value / 1_000_000_000) }
        if value >= 1_000_000 { return String(format: "%.1f MB", value / 1_000_000) }
        if value >= 1_000 { return String(format: "%.0f KB", value / 1_000) }
        return "\(bytes) B"
    }

    static func formatDuration(_ seconds: Double) -> String {
        if seconds < 1 { return "almost done" }
        if seconds < 60 { return "about \(Int(seconds.rounded(.up))) s left" }
        let minutes = Int((seconds / 60).rounded(.up))
        return "about \(minutes) min left"
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let state = snapshot()
        shown = state
        let time = Float(context?.time ?? 0)
        let active = state.error == nil && !state.isStaged && state.progress != nil
        let current = Self.stepIndex(state)
        let font = theme.font

        // Steps.
        let count = Self.steps.count
        let left = frame.x + 22, right = frame.maxX - 22
        let y = frame.y + 18
        let gap = (right - left) / Float(count - 1)
        for index in 0..<(count - 1) {
            let a = Vec2(left + gap * Float(index) + 13, y), b = Vec2(left + gap * Float(index + 1) - 13, y)
            list.drawLine(from: a, to: b, width: 2, color: theme.trackBackground, cap: .round)
            let done: Float = index < current ? 1 : index == current && current == 0 ? Float(state.progress?.fraction ?? 0) : 0
            if done > 0 { list.drawLine(from: a, to: a + (b - a) * done, width: 2, color: theme.accent, cap: .round) }
        }
        for index in 0..<count {
            let center = Vec2(left + gap * Float(index), y)
            let finished = index < current || (index == current && state.isStaged)
            let failed = state.error != nil && index == current
            let node = UIRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22)
            if failed {
                list.fillRect(node, color: theme.dangerColor, radii: UICornerRadii(11))
                list.drawLine(from: center + Vec2(-4, -4), to: center + Vec2(4, 4), width: 2, color: .white, cap: .round)
                list.drawLine(from: center + Vec2(4, -4), to: center + Vec2(-4, 4), width: 2, color: .white, cap: .round)
            } else if finished {
                list.fillRect(node, color: index == 3 ? theme.healthColor : theme.accent, radii: UICornerRadii(11))
                SettingsDrawing.check(list, center: center, size: 10, color: .white)
            } else if index == current && active {
                let pulse = 0.5 + 0.5 * sin(time * 4)
                list.fillRect(node.inset(by: -4 - 2 * pulse), color: theme.accent.withAlpha(0.18 * (1 - pulse) + 0.06), radii: UICornerRadii(17))
                list.fillRect(node, color: SettingsDrawing.cardBackground(theme), radii: UICornerRadii(11))
                SettingsDrawing.ring(list, center: center, radius: 10, width: 2, color: theme.accent)
                list.fillRect(UIRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8), color: theme.accent, radii: UICornerRadii(4))
            } else {
                list.fillRect(node, color: SettingsDrawing.cardBackground(theme), radii: UICornerRadii(11))
                SettingsDrawing.ring(list, center: center, radius: 10, width: 2, color: theme.trackBackground)
            }
            let label = TextLayout(Self.steps[index], font: font, size: theme.smallFontSize + 1)
            let x = min(max(center.x - label.width / 2, frame.x), frame.maxX - label.width)
            list.drawText(label, font: font, at: Vec2(snap(x), y + 17),
                          color: index <= current ? theme.textColor : theme.secondaryTextColor)
        }

        // The bar.
        let bar = UIRect(x: frame.x, y: frame.y + 64, width: frame.width, height: 12)
        let radii = UICornerRadii(6)
        list.fillRect(bar, color: theme.trackBackground.withAlpha(0.7), radii: radii)
        var fraction: Float
        switch current {
        case 0: fraction = Float(state.progress?.fraction ?? 0)
        default: fraction = 1
        }
        if state.isStaged { fraction = 1 }
        let indeterminate = active && current == 0 && state.progress?.fraction == nil
        let fillColor = state.error != nil ? theme.dangerColor : state.isStaged ? theme.healthColor : theme.accent
        let filled: UIRect
        if indeterminate {
            // A segment sweeping across while the size isn't known yet.
            let phase = (time * 0.7).truncatingRemainder(dividingBy: 1)
            let width = bar.width * 0.28
            let x = bar.x - width + (bar.width + width) * phase
            let start = max(x, bar.x), end = min(x + width, bar.maxX)
            filled = UIRect(x: start, y: bar.y, width: max(end - start, 0), height: bar.height)
        } else {
            filled = UIRect(x: bar.x, y: bar.y, width: snap(bar.width * fraction), height: bar.height)
        }
        if filled.width > 0 {
            list.fillRect(filled, fill: .linearGradient(start: fillColor.mixed(with: .white, 0.25), end: fillColor, angle: 0), radii: radii)
            if active {
                // Stripes moving to the right: the download (or the check) is alive.
                list.withClip(filled) {
                    let step: Float = 14
                    let offset = (time * 28).truncatingRemainder(dividingBy: step)
                    var x = filled.x - bar.height - step + offset
                    while x < filled.maxX {
                        list.fillConvexPolygon([Vec2(x, bar.maxY), Vec2(x + 6, bar.maxY), Vec2(x + 6 + bar.height, bar.y), Vec2(x + bar.height, bar.y)],
                                               color: UIColor(1, 1, 1, 0.16))
                        x += step
                    }
                }
                // A soft glow at the leading edge.
                if !indeterminate, fraction < 1 {
                    list.fillRect(UIRect(x: filled.maxX - 3, y: bar.y - 2, width: 6, height: bar.height + 4), color: fillColor.withAlpha(0.35),
                                  radii: UICornerRadii(3))
                }
            }
        }

        // The numbers.
        let size = theme.fontSize
        let detail = TextLayout(Self.detail(state), font: font, size: size, maxWidth: frame.width * 0.62)
        list.drawText(detail, font: font, at: Vec2(frame.x, bar.maxY + 10), color: state.error != nil ? theme.errorTextColor : theme.textColor)
        if current == 0, let fraction = state.progress?.fraction, active {
            let percent = TextLayout("\(Int((fraction * 100).rounded(.down)))%", font: font, size: size + 5)
            list.drawText(percent, font: font, at: Vec2(snap(frame.maxX - percent.width), bar.maxY + 7), color: theme.textColor)
            if let speed = Self.speed(state) {
                let line = TextLayout(speed, font: font, size: theme.smallFontSize + 1)
                list.drawText(line, font: font, at: Vec2(snap(frame.maxX - line.width), bar.maxY + 32), color: theme.secondaryTextColor)
            }
        } else if let speed = Self.speed(state) {
            let line = TextLayout(speed, font: font, size: theme.smallFontSize + 1)
            list.drawText(line, font: font, at: Vec2(snap(frame.maxX - line.width), bar.maxY + 10), color: theme.secondaryTextColor)
        }
        if active { setNeedsDisplay() }
    }
}

/// Small shapes the Settings widgets draw.
@MainActor
enum SettingsDrawing {
    /// The fill of setting cards: a step off the window's background.
    static func cardBackground(_ theme: UITheme) -> UIColor {
        theme.popupBackground
    }

    static func ring(_ list: UIDrawList, center: Vec2, radius: Float, width: Float, color: UIColor) {
        arc(list, center: center, radius: radius, width: width, from: 0, to: 2 * .pi, color: color)
    }

    /// An arc from `from` to `to` radians (0 points right, growing clockwise on screen).
    static func arc(_ list: UIDrawList, center: Vec2, radius: Float, width: Float, from: Float, to: Float, color: UIColor) {
        let segments = max(Int(abs(to - from) / (2 * .pi) * 48), 4)
        var previous = center + Vec2(cos(from), sin(from)) * radius
        for index in 1...segments {
            let angle = from + (to - from) * Float(index) / Float(segments)
            let point = center + Vec2(cos(angle), sin(angle)) * radius
            list.drawLine(from: previous, to: point, width: width, color: color, cap: .round)
            previous = point
        }
    }

    static func check(_ list: UIDrawList, center: Vec2, size: Float, color: UIColor) {
        let s = size / 10
        list.drawLine(from: center + Vec2(-4.5, 0.2) * s, to: center + Vec2(-1.3, 3.4) * s, width: 2, color: color, cap: .round)
        list.drawLine(from: center + Vec2(-1.3, 3.4) * s, to: center + Vec2(4.6, -3.4) * s, width: 2, color: color, cap: .round)
    }
}

/// Release notes (GitHub Markdown) as labels: headings, bullets and paragraphs, with inline
/// marks (`code`, **bold**, [links](url)) reduced to their text. Long notes stop at `maxLines`.
@MainActor
enum ReleaseNotesView {
    static func widgets(_ markdown: String, maxLines: Int = 60) -> [Widget] {
        var widgets: [Widget] = []
        var paragraph: [String] = []
        var used = 0
        func flush() {
            guard !paragraph.isEmpty else { return }
            let label = Label(plain(paragraph.joined(separator: " ")), role: .secondary, name: "releaseNotesText")
            label.wraps = true
            widgets.append(label)
            paragraph = []
        }
        for raw in markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if used >= maxLines {
                flush()
                let more = Label("…and more on the release page.", role: .caption, name: "releaseNotesMore")
                widgets.append(more)
                return widgets
            }
            if line.isEmpty { flush(); continue }
            used += 1
            if line.hasPrefix("#") {
                flush()
                let text = plain(String(line.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces))
                let heading = Label(text, role: .body, name: "releaseNotesHeading")
                heading.fontSize = line.hasPrefix("###") ? 13 : 14
                if !widgets.isEmpty { widgets.append(Spacer(grow: 0, minLength: 4)) }
                widgets.append(heading)
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flush()
                let text = Label(plain(String(line.dropFirst(2))), role: .secondary, name: "releaseNotesItem")
                text.wraps = true
                text.style.grow = 1
                text.style.shrink = 1
                text.style.minWidth = 0
                let bullet = Label("•", role: .secondary)
                widgets.append(HStack(spacing: 8, alignment: .start, name: "releaseNotesBullet", [bullet, text]))
            } else {
                paragraph.append(line)
            }
        }
        flush()
        return widgets
    }

    /// `text` without Markdown's inline marks.
    static func plain(_ text: String) -> String {
        var out = text
        // [title](url) -> title
        while let open = out.range(of: "["), let close = out.range(of: "](", range: open.upperBound..<out.endIndex),
              let end = out.range(of: ")", range: close.upperBound..<out.endIndex) {
            let title = out[open.upperBound..<close.lowerBound]
            out.replaceSubrange(open.lowerBound..<end.upperBound, with: title)
        }
        for mark in ["**", "__", "`"] { out = out.replacingOccurrences(of: mark, with: "") }
        return out
    }
}
