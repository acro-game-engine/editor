import Engine

/// The columns of a builder's table (Data Table, Strings): one width per column, shared by the
/// header row and every data row, so each header sits exactly over its cells whatever the
/// table's width (the rows don't stretch their cells; a scroll view shows what doesn't fit).
@MainActor
package struct BuilderGridColumns {
    /// Each column's width (points), left to right.
    package var widths: [Float]
    /// Space between columns.
    package var spacing: Float

    package init(_ widths: [Float], spacing: Float = 2) {
        self.widths = widths
        self.spacing = spacing
    }

    /// A row of `cells`, one per column, each set to its column's width (neither growing nor
    /// shrinking). Use it for the header row and every data row.
    package func row(_ cells: [Widget], name: String = "") -> HStack {
        precondition(cells.count == widths.count, "a cell per column")
        for (cell, width) in zip(cells, widths) {
            cell.style.width = width
            cell.style.grow = 0
            cell.style.shrink = 0
        }
        return HStack(spacing: spacing, name: name, cells)
    }

    /// The header cell over a column without a title (a row's buttons): blank, `tooltip` saying
    /// what the column's buttons do.
    package static func blankHeader(tooltip: String) -> Widget {
        let cell = Widget(name: "gridBlankHeader")
        cell.tooltip = tooltip
        return cell
    }

    /// A small icon-only button for a row (delete, edit…); `title` is its accessibility label.
    package static func rowButton(_ title: String, icon: String, name: String, tooltip: String,
                                  action: @escaping () -> Void) -> Button {
        let button = Button(title, name: name, action: action)
        button.icon = EditorIcons.named(icon)
        button.showsTitle = false
        button.tooltip = tooltip
        return button
    }

    /// The width of a `rowButton` column.
    package static let rowButtonWidth: Float = 28
}
