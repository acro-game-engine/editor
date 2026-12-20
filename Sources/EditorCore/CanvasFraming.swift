import Engine

/// Keeps a node-graph canvas's opening framing while the canvas settles. A builder tab lays its
/// canvas out at a provisional size before its final one, so framing once when a file opens can
/// leave the graph off-center in a corner. After `request()`, the canvas frames at its next
/// layout with a size and again whenever its size changes, until the user pans or zooms
/// (`viewChanged()` from outside a framing).
///
/// ```swift
/// let framing = CanvasFraming()
/// var pan = Vec2.zero { didSet { framing.viewChanged() } }
/// override func layoutChildren() {
///     super.layoutChildren()
///     framing.layout(size: Vec2(frame.width, frame.height)) { frameAll() }
/// }
/// ```
///
/// A class, so the framing closure may set the pan and zoom whose observers call back into it.
@MainActor
package final class CanvasFraming {
    /// The size framed at; nil once the user moved the view (or before any request).
    private var framedSize: Vec2?
    private var isFraming = false

    package init() {}

    /// Frame at the next layout with a size, and keep framing on size changes.
    package func request() { framedSize = Vec2(-1, -1) }

    /// Whether the view still follows the canvas's size.
    package var isActive: Bool { framedSize != nil }

    /// Call from the canvas's layout: runs `frame` when a requested framing is due at `size`.
    package func layout(size: Vec2, _ frame: () -> Void) {
        guard let framedSize, size.x > 0, size.y > 0, framedSize != size else { return }
        isFraming = true
        frame()
        isFraming = false
        self.framedSize = size
    }

    /// Call when pan or zoom change: a change not made by framing ends it.
    package func viewChanged() {
        if !isFraming { framedSize = nil }
    }

    /// Ends the framing (the user pressed in the canvas: they're working with it as it is).
    package func stop() { framedSize = nil }
}
