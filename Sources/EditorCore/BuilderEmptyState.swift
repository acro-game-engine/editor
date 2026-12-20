import Engine

/// A builder tab's view while no file is open, the same in every builder: "No terrain open"
/// centered where the builder's view goes, a blue "New Terrain" button, and how to open a file
/// that exists ("or double-click a .terrain file in the Assets panel"). Without a project it says
/// "Open or create a project to make a terrain" and New is disabled.
///
/// `install(in:toolbar:)` puts it in the builder's body row in place of its main view (a 3D view,
/// a canvas, a table), which hides while nothing is open, so no placeholder content (an empty
/// node graph, a ruler, a canvas rectangle) shows. `sync()` (every frame, from
/// `EditorApp.syncPanels` through `EditorBuilderTab.emptyState`; a builder may call it when it
/// opens or closes a file) shows whichever fits and sets the toolbar's no-document switch
/// (`BuilderToolbar.hasDocument`), which disables its controls while nothing is open.
@MainActor
package final class BuilderEmptyState: Widget {
    package unowned let session: EditorSession
    package let content: EmptyStateView
    /// New <thing>: runs `onNew`; enabled while `newCommand` is available (a project is open).
    package let newButton: Button
    /// "terrain", "mesh build": what the builder edits, in a sentence.
    package let thing: String
    /// The builder's file extension without the dot ("terrain").
    package let fileExtension: String
    private let newCommand: CommandID?
    private let hasDocument: @MainActor () -> Bool
    private weak var toolbar: BuilderToolbar?
    /// The body's views it stands in for, and which of them were visible before it hid them.
    private var replaced: [Widget] = []
    private var hiddenByEmptyState: [Widget] = []
    private var showsEmpty: Bool?

    /// `newTitle` ("New Terrain") is the button's title; `newCommand` the command it runs (its
    /// availability enables it); `onNew` what it does (default: what the Assets panel's New entry
    /// for the builder does, then open the file); `name` prefixes the widgets' names ("terrainBuilder" names the
    /// button "terrainBuilderNew").
    /// `panelID` (an `EditorLayout` id) picks the icon, the builder's own.
    package init(session: EditorSession, panelID: String, thing: String, fileExtension: String, newTitle: String, newCommand: CommandID?,
                 name: String, hasDocument: @escaping @MainActor () -> Bool, onNew: (@MainActor () -> Void)? = nil) {
        self.session = session
        self.thing = thing
        self.fileExtension = fileExtension
        self.newCommand = newCommand
        self.hasDocument = hasDocument
        newButton = EmptyStateView.button(newTitle, icon: "plus", role: .primary, command: newCommand, name: name + "New") { [unowned session] in
            if let onNew { onNew() } else { Self.createAndOpen(panelID: panelID, in: session) }
        }
        newButton.tooltip = "Create a .\(fileExtension) file in the project and open it here"
        content = EmptyStateView(icon: EditorIcons.panelIconNames[panelID] ?? "file-plus", message: "No \(thing) open", actions: [newButton], name: name + "Empty")
        super.init(name: name + "EmptyState")
        style.grow = 1
        style.shrink = 1
        style.minWidth = 0
        addChild(content)
        isHidden = true
    }

    /// New without a builder's own action: makes a file the way the Assets panel's New entry for
    /// the builder does (`EditorBuilderAsset.create`, in the Assets panel's folder) and opens it.
    private static func createAndOpen(panelID: String, in session: EditorSession) {
        guard let asset = EditorBuilderRegistry.modules.first(where: { $0.panelID == panelID })?.asset else { return }
        let folder = session.uiApp?.assetBrowser.model.folder ?? ""
        if let id = asset.create(session, folder) { asset.open(session, id) }
    }

    /// "a terrain", "an animation graph".
    package static func withArticle(_ thing: String) -> String {
        guard let first = thing.lowercased().first else { return thing }
        return ("aeio".contains(first) ? "an " : "a ") + thing
    }

    /// The message: "No terrain open", or without a project "Open or create a project to make a terrain".
    package static func message(thing: String, hasProject: Bool) -> String {
        hasProject ? "No \(thing) open" : "Open or create a project to make \(withArticle(thing))"
    }

    /// The side panel's line while nothing is open (the empty state in the view says how to
    /// open or make a file).
    package static func sidebarNote(_ thing: String) -> Label {
        let note = Label("Open \(withArticle(thing)) to see its settings here.", role: .caption, name: "builderSidebarEmptyNote")
        note.wraps = true
        return note
    }

    /// Takes the place of the views in `body` (a builder's "…Body" row: `[main…, Separator,
    /// side panel]`) before its side panel, and drives `toolbar`'s no-document switch.
    package func install(in body: Widget, toolbar: BuilderToolbar) {
        self.toolbar = toolbar
        let children = body.children
        let sideStart = children.count >= 3 && children[children.count - 2] is Separator ? children.count - 2 : children.count
        replaced = Array(children[..<sideStart])
        body.insertChild(self, at: 0)
        sync()
    }

    /// Shows the empty state or the builder's views, whichever fits, and updates the message and
    /// New for whether a project is open.
    package func sync() {
        let open = hasDocument()
        toolbar?.hasDocument = open
        if showsEmpty != !open {
            showsEmpty = !open
            if open {
                for widget in hiddenByEmptyState { widget.isHidden = false }
                hiddenByEmptyState.removeAll()
            } else {
                hiddenByEmptyState = replaced.filter { !$0.isHidden }
                for widget in hiddenByEmptyState { widget.isHidden = true }
            }
            isHidden = open
        }
        guard !open else { return }
        let hasProject = session.project != nil
        content.message = Self.message(thing: thing, hasProject: hasProject)
        content.detail = hasProject ? "or double-click a .\(fileExtension) file in the Assets panel" : nil
        let canCreate = hasProject && (newCommand.map { session.commands.isAvailable($0) } ?? true)
        if newButton.isEnabled != canCreate { newButton.isEnabled = canCreate }
    }
}
