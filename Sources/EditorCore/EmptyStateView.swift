import Engine

/// What a panel shows when it has nothing to show: an icon, one short sentence, the action that
/// fills it (a primary button) and optional secondary ones, and an optional caption, centered,
/// in the manner of the launcher's "Create your first project". An empty scene's Hierarchy, the
/// Game view without a camera, the Files and Assets panels without files, the Scripts tab with
/// no script open and every builder with no file open (`BuilderEmptyState`) use it, so they read
/// alike.
///
/// It fills the room it gets (`style.grow` in a stack, or `style.position = .absolute(.fill())`
/// over another view) and centers its content there; in a panel too short for it the content
/// scrolls rather than spilling past the panel. Only its icon, text and buttons take the
/// pointer, so a view under it still gets clicks and drops around them.
@MainActor
package final class EmptyStateView: Widget {
    /// The icon, the message, the buttons and the caption, in order (add more with `insertChild`).
    package let stack: VStack
    package let iconView: IconView
    package let messageLabel: Label
    /// The buttons, in a row that wraps in a narrow panel.
    package let buttons: HStack
    /// A smaller line under the buttons (another way to fill the panel); hidden when empty.
    package let detailLabel: Label
    private let scroll: ScrollView

    /// The sentence under the icon.
    package var message: String {
        get { messageLabel.text }
        set { if messageLabel.text != newValue { messageLabel.text = newValue } }
    }

    /// The caption under the buttons; nil hides it.
    package var detail: String? {
        get { detailLabel.isHidden ? nil : detailLabel.text }
        set {
            if detailLabel.text != (newValue ?? "") { detailLabel.text = newValue ?? "" }
            if detailLabel.isHidden != (newValue == nil) { detailLabel.isHidden = newValue == nil }
        }
    }

    /// The widest the message and caption get before they wrap (points).
    package static let textWidth: Float = 320

    /// `icon` is an `EditorIcons` name; `actions` go in a row, the first usually `.primary`.
    package init(icon: String, message: String, detail: String? = nil, actions: [Widget] = [], iconSize: Float = 36,
                 name: String) {
        iconView = IconView(EditorIcons.named(icon), size: iconSize, name: name + "Icon")
        messageLabel = Label(message, role: .body, name: name + "Message")
        messageLabel.wraps = true
        messageLabel.alignment = .center
        messageLabel.style.maxWidth = Self.textWidth
        buttons = HStack(spacing: 8, name: name + "Buttons", actions)
        buttons.wraps = true
        buttons.justify = .center  // wrapped rows stay centered under the message
        buttons.isHidden = actions.isEmpty
        detailLabel = Label(detail ?? "", role: .caption, name: name + "Detail")
        detailLabel.wraps = true
        detailLabel.alignment = .center
        detailLabel.style.maxWidth = Self.textWidth
        detailLabel.isHidden = detail == nil
        stack = VStack(spacing: 10, alignment: .center, padding: EdgeInsets(16), name: name + "Content",
                       [iconView, messageLabel, buttons, detailLabel])
        stack.justify = .center
        scroll = ScrollView(stack, name: name + "Scroll")
        super.init(name: name)
        for container in [scroll, stack, buttons] as [Widget] { container.isHitTestable = false }
        isHitTestable = false
        addChild(scroll)
    }

    /// A button for an empty state: titled (empty states say what their buttons do), with an
    /// icon, tagged with the command it runs.
    package static func button(_ title: String, icon: String? = nil, role: Button.Role = .normal, command: CommandID? = nil,
                               name: String, action: @escaping () -> Void) -> Button {
        let button = Button(title, role: role, name: name, action: action)
        button.icon = icon.map(EditorIcons.named)
        button.command = command?.rawValue
        return button
    }
}
