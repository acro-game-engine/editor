import Engine

/// A builder tab's header row, laid out like a toolbar: the builder's icon and title on the left,
/// its controls, and Close pinned to the right edge.
///
/// When everything fits on one row, the controls sit right-aligned next to Close and the title
/// takes the rest (ellipsized when it is long, never narrower than `minimumTitleWidth`). When the
/// controls don't fit beside that much title, they move to rows of their own under the title and
/// Close, wrapping as a wrapping `HStack` does, so no control is ever cut off or pushed out of the
/// tab and Close stays in the top-right corner at any width.
///
/// The title's icon is the builder's own (its tab icon, `EditorIcons.panelIconNames`), the same
/// one the Inspector shows above the builder's side panel.
@MainActor
package final class BuilderToolbar: Widget {
    /// The builder's name or open file, with the builder's icon.
    package let title: Label
    /// The builder's controls (buttons, toggles, pickers…), in order; a horizontal stack that
    /// wraps when the toolbar gives it rows of its own.
    package let controls: HStack
    /// Close, always visible at the right end of the first row.
    package var closeButton: Button? {
        didSet {
            oldValue?.removeFromParent()
            if let closeButton { addChild(closeButton) }
            setNeedsLayout()
        }
    }
    /// Space between the title, the controls and Close, and between rows.
    package var spacing: Float { didSet { controls.spacing = spacing; setNeedsLayout() } }
    /// The narrowest the title gets before the controls move to a row of their own (points; a
    /// shorter title keeps its own width): the icon and several letters.
    package static let minimumTitleWidth: Float = 96
    /// False while the builder has no file open: every control and Close are disabled (there is
    /// nothing for them to act on) and enabled again once a file opens. Controls the builder
    /// disabled itself stay as it left them. `BuilderEmptyState` sets it every frame, which
    /// also catches controls the builder adds while nothing is open.
    package var hasDocument = true {
        didSet { applyDocumentState() }
    }
    /// The controls `hasDocument = false` disabled, to enable again.
    private var disabledForNoDocument: [Widget] = []

    /// Disables the controls and Close while there is no document (see `hasDocument`), or
    /// enables the ones it disabled.
    private func applyDocumentState() {
        if hasDocument {
            for widget in disabledForNoDocument where !widget.isEnabled { widget.isEnabled = true }
            disabledForNoDocument.removeAll()
            return
        }
        for widget in controls.children + [closeButton].compactMap({ $0 }) where widget.isEnabled {
            widget.isEnabled = false
            disabledForNoDocument.append(widget)
        }
    }

    /// `panelID` (an `EditorLayout` id) picks the title's icon.
    package init(panelID: String, title: Label, spacing: Float = 6, name: String) {
        self.title = title
        self.spacing = spacing
        controls = HStack(spacing: spacing, name: name + "Controls")
        controls.wraps = true
        super.init(name: name)
        padding = EdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        title.style.shrink = 1
        title.style.minWidth = 0
        if let icon = EditorIcons.panelIconNames[panelID] { title.icon = EditorIcons.named(icon) }
        addChildren([title, controls])
    }

    /// Where each part goes for a content `width`.
    private struct Arrangement {
        /// The controls share the first row (else they have rows of their own below it).
        var oneRow: Bool
        var titleWidth: Float
        var closeWidth: Float
        var controlsSize: Vec2
        var firstRowHeight: Float
        var height: Float { oneRow ? firstRowHeight : firstRowHeight + (controlsSize.y > 0 ? spacingBelow + controlsSize.y : 0) }
        var spacingBelow: Float
    }

    private var hasControls: Bool { controls.children.contains { !$0.isHidden && $0.style.position == .flow } }

    private func arrangement(width: Float?) -> Arrangement {
        let titleSize = title.measure(width: nil)
        let closeSize = closeButton.map { $0.isHidden ? .zero : $0.measure(width: nil) } ?? .zero
        let closeSpace = closeSize.x > 0 ? closeSize.x + spacing : 0
        let natural = hasControls ? controls.measure(width: nil) : .zero
        let controlsSpace = natural.x > 0 ? natural.x + spacing : 0
        let titleMinimum = min(titleSize.x, Self.minimumTitleWidth)
        guard let width else {
            return Arrangement(oneRow: true, titleWidth: titleSize.x, closeWidth: closeSize.x, controlsSize: natural,
                               firstRowHeight: max(titleSize.y, closeSize.y, natural.y), spacingBelow: spacing)
        }
        if titleMinimum + controlsSpace + closeSpace <= width + 0.5 {
            let titleWidth = max(0, min(titleSize.x, width - controlsSpace - closeSpace))
            var size = natural
            // Controls that grow (a filter field) take the room the title leaves.
            if controls.children.contains(where: { !$0.isHidden && $0.style.grow > 0 }) {
                size.x = max(natural.x, width - titleWidth - spacing - closeSpace)
            }
            return Arrangement(oneRow: true, titleWidth: titleWidth, closeWidth: closeSize.x, controlsSize: size,
                               firstRowHeight: max(titleSize.y, closeSize.y, natural.y), spacingBelow: spacing)
        }
        let wrapped = controls.measure(width: width)
        return Arrangement(oneRow: false, titleWidth: max(0, min(titleSize.x, width - closeSpace)), closeWidth: closeSize.x,
                           controlsSize: Vec2(width, wrapped.y), firstRowHeight: max(titleSize.y, closeSize.y), spacingBelow: spacing)
    }

    package override func measureContent(width: Float?) -> Vec2 {
        let a = arrangement(width: width)
        if let width { return Vec2(width, a.height) }
        let closeSpace = a.closeWidth > 0 ? a.closeWidth + spacing : 0
        let controlsSpace = a.controlsSize.x > 0 ? a.controlsSize.x + spacing : 0
        return Vec2(a.titleWidth + controlsSpace + closeSpace, a.height)
    }

    package override func layoutChildren() {
        let content = contentRect
        let a = arrangement(width: content.width)
        let rowHeight = a.firstRowHeight
        func centered(_ widget: Widget, x: Float, width: Float) {
            let h = min(widget.measure(width: width).y, rowHeight)
            widget.layout(in: UIRect(x: x, y: content.y + (rowHeight - h) / 2, width: width, height: h))
        }
        centered(title, x: content.x, width: a.titleWidth)
        if let closeButton, !closeButton.isHidden {
            centered(closeButton, x: content.maxX - a.closeWidth, width: a.closeWidth)
        }
        if !hasControls {
            controls.layout(in: UIRect(x: content.maxX, y: content.y, width: 0, height: 0))
        } else if a.oneRow {
            let closeSpace = a.closeWidth > 0 ? a.closeWidth + spacing : 0
            centered(controls, x: content.maxX - closeSpace - a.controlsSize.x, width: a.controlsSize.x)
        } else {
            controls.layout(in: UIRect(x: content.x, y: content.y + rowHeight + spacing, width: content.width, height: a.controlsSize.y))
        }
    }
}
