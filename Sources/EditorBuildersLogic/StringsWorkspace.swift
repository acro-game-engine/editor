import EditorCore
import Engine
import Foundation

// The Strings tab (roadmap 4C): a table for one `.strings` file, tabbed with the Scene view,
// with a sidebar.
//
// - The table shows one row per key: the key, then a cell per language (the base language
//   first). Untranslated cells are marked red and show the base text as a hint; plural cells
//   show their forms and are edited in the sidebar. The filter matches keys, comments and text;
//   "Untranslated" keeps the rows missing a language.
// - The sidebar edits the selected key (comment, each language's text or plural forms), the
//   languages (add, remove, fallback font, progress), the language previews and play mode show
//   (`strings.language`), CSV export / import for translators and the table's problems.
//
// Every change is one undo step (`session.applyStrings`); the table reimports and play mode
// shows the new text. Edits made by widget callbacks are applied on the next `update`.

@MainActor
public final class StringsWorkspace {
    public let session: EditorSession
    public let view: VStack
    /// The table being edited (nil: nothing open).
    public private(set) var asset: AssetID?
    /// What the tab shows while no string table is open.
    private lazy var emptyState = BuilderEmptyState(
        session: session, panelID: EditorLayout.stringsBuilder, thing: "string table", fileExtension: "strings", newTitle: "New String Table",
        newCommand: StringsNewCommand.id, name: "strings", hasDocument: { [unowned self] in asset != nil })
    public private(set) var table = StringTable()
    public private(set) var filterText = ""
    public private(set) var untranslatedOnly = false
    public private(set) var selectedKey: String?
    /// The most rows the table draws at once (filter to reach the others).
    public static let rowLimit = 300

    private let title = Label("Strings", role: .heading, name: "stringsTitle")
    private let filterField = TextField(text: "", placeholder: "Filter keys, comments and text", name: "stringsFilter")
    private let untranslatedToggle = Checkbox("Untranslated", name: "stringsUntranslatedOnly")
    private let countLabel = Label("", role: .caption, name: "stringsCount")
    private let gridHost = VStack(spacing: 2, name: "stringsGrid")
    private let sidebar = VStack(spacing: 6, padding: EdgeInsets(top: 8, left: 10, bottom: 8, right: 10), name: "stringsSidebar")
    private var shownRevision = -1
    private var dirty = true
    private var pending: (table: StringTable, label: String, select: String?)?
    private var newLanguage = ""
    private var csvFile = ""
    private var csvMode = StringTableCSV.Mode.merge
    /// The keys the table shows, in order.
    public private(set) var shownKeys: [String] = []

    public init(session: EditorSession) {
        self.session = session
        view = VStack(spacing: 0, name: "stringsWorkspace")
        layOutChrome()
        showEmpty()
    }

    // MARK: Opening

    /// Shows `id` (a `.strings` file); false if it isn't one. `language` previews in that language.
    @discardableResult
    public func open(_ id: AssetID, language: String? = nil) -> Bool {
        guard session.isStringsFile(id), let table = session.assets?.stringTableContents(of: id) else { return false }
        if asset != id {
            asset = id
            filterText = ""
            filterField.text = ""
            selectedKey = table.strings.first?.key
            let stem = ((session.assets?.path(of: id) ?? "strings") as NSString).deletingPathExtension
            csvFile = stem + ".csv"
        }
        if let language { session.run(StringsLanguageCommand.self, .init(language: language)) }
        self.table = table
        shownRevision = session.assets?.revision(of: id) ?? 0
        title.text = session.assets?.record(id)?.fileName ?? "Strings"
        dirty = true
        emptyState.sync()
        return true
    }

    public func close() {
        asset = nil
        pending = nil
        showEmpty()
    }

    // MARK: Chrome

    private func layOutChrome() {
        filterField.style.grow = 1
        filterField.onChange = { [unowned self] text in
            filterText = text
            dirty = true
        }
        untranslatedToggle.tooltip = "Show only keys missing a language"
        untranslatedToggle.onChange = { [unowned self] on in
            untranslatedOnly = on
            dirty = true
        }
        let addKey = Button("Add Key", role: .primary, name: "stringsAddKey") { [unowned self] in self.addKey() }
        addKey.command = StringsEditCommand.id.rawValue
        addKey.tooltip = "Add a key with empty text"
        let closeButton = Button("Close", name: "stringsClose") { [unowned self] in self.close() }
        let bar = BuilderToolbar(panelID: EditorLayout.stringsBuilder, title: title, name: "stringsToolbar")
        bar.controls.addChildren([filterField, untranslatedToggle, countLabel, addKey])
        bar.closeButton = closeButton
        let scroll = ScrollView(gridHost, name: "stringsScroll")
        scroll.scrollsHorizontally = true
        scroll.style.grow = 1
        scroll.style.shrink = 1
        let side = ScrollView(sidebar, name: "stringsSidebarScroll")
        side.style.width = 320
        let body = HStack(spacing: 0, alignment: .stretch, name: "stringsBody", [scroll, Separator(.vertical), side])
        body.style.grow = 1
        body.style.shrink = 1
        view.addChildren([bar, Separator(), body])
        emptyState.install(in: body, toolbar: bar)
    }

    private func showEmpty() {
        title.text = "Strings"
        gridHost.removeAllChildren()
        sidebar.removeAllChildren()
        countLabel.text = ""
        sidebar.addChild(BuilderEmptyState.sidebarNote("string table"))
        emptyState.sync()
    }

    // MARK: Per frame

    /// Call every frame: applies the pending edit, follows the file (undo, MCP, CSV imports) and rebuilds what changed.
    public func update() {
        guard let asset, let assets = session.assets else { return }
        if let pending {
            self.pending = nil
            commit(pending.table, label: pending.label, select: pending.select)
        }
        let revision = assets.revision(of: asset)
        if revision != shownRevision, let fresh = assets.stringTableContents(of: asset) {
            shownRevision = revision
            if fresh != table { table = fresh }
            dirty = true
        }
        if dirty {
            dirty = false
            rebuild()
        }
    }

    public var hasPendingEdit: Bool { pending != nil }

    // MARK: Edits

    private func apply(_ edited: StringTable, label: String, select: String? = nil) {
        pending = (edited, label, select)
    }

    private func apply(_ edit: StringTableEdit, label: String, select: String? = nil) {
        do { apply(try table.applying(edit), label: label, select: select) } catch {
            session.log.warning("Strings: \(error)")
            dirty = true
        }
    }

    private func commit(_ edited: StringTable, label: String, select: String?) {
        guard let asset, session.applyStrings(edited, to: asset, label: label) != nil else { return }
        table = session.assets?.stringTableContents(of: asset) ?? edited
        shownRevision = session.assets?.revision(of: asset) ?? shownRevision
        session.assets?.updateLocalization()
        if let select { selectedKey = select }
        if let selectedKey, table.entry(selectedKey) == nil { self.selectedKey = table.strings.first?.key }
        dirty = true
    }

    /// Adds a key ("key", "key2"…) with empty text and selects it.
    public func addKey() {
        let key = table.uniqueKey(selectedKey.map { Self.prefix(of: $0) + "new" } ?? "key")
        apply(StringTableEdit(strings: [StringTableEntry(key: key)]), label: "Add Key", select: key)
    }

    /// "menu.play" → "menu.".
    static func prefix(of key: String) -> String {
        guard let dot = key.lastIndex(of: ".") else { return "" }
        return String(key[...dot])
    }

    func deleteKey(_ key: String) {
        apply(StringTableEdit(removeKeys: [key]), label: "Delete Key")
    }

    func renameKey(_ key: String, to new: String) {
        let new = new.trimmingCharacters(in: .whitespaces)
        guard new != key else { return }
        guard !new.isEmpty, table.entry(new) == nil else {
            session.log.warning("Strings: the key '\(new)' is empty or already used")
            dirty = true
            return
        }
        apply(StringTableEdit(renameKeys: [key: new]), label: "Rename Key", select: new)
    }

    /// Writes `text` into a cell ("" clears it).
    public func setText(key: String, language: String, text: String) {
        guard let entry = table.entry(key), entry.values[language]?.displayText != text || entry.values[language] == nil else { return }
        if entry.values[language] == nil, text.isEmpty { return }
        apply(StringTableEdit(set: [key: [language: .text(text)]]), label: "Edit Text")
    }

    func setPluralForm(key: String, language: String, category: PluralCategory, text: String) {
        guard let entry = table.entry(key) else { return }
        var forms: [PluralCategory: String] = [:]
        switch entry.values[language] {
        case .plural(let existing)?: forms = existing
        case .text(let plain)?: forms[.other] = plain
        case nil: break
        }
        guard forms[category] ?? "" != text else { return }
        forms[category] = text.isEmpty ? nil : text
        apply(StringTableEdit(set: [key: [language: .plural(forms)]]), label: "Edit Plural Form")
    }

    /// Turns the selected key's values into plural forms (each text becomes `other`) or back to plain text (`other`).
    func setPlural(_ plural: Bool, key: String) {
        guard let entry = table.entry(key) else { return }
        var cells: [String: LocalizedValue] = [:]
        for (language, value) in entry.values {
            switch (value, plural) {
            case (.text(let text), true): cells[language] = .plural([.other: text])
            case (.plural, false): cells[language] = .text(value.displayText)
            default: break
            }
        }
        guard !cells.isEmpty else { return }
        apply(StringTableEdit(set: [key: cells]), label: plural ? "Make Plural" : "Make Plain Text")
    }

    func setComment(key: String, comment: String) {
        guard let i = table.index(of: key), table.strings[i].comment != comment else { return }
        var edited = table
        edited.strings[i].comment = comment
        apply(edited, label: "Edit Comment")
    }

    func addLanguage(_ code: String) {
        let code = code.trimmingCharacters(in: .whitespaces)
        guard StringTable.isLanguageCode(code) else {
            session.log.warning("Strings: '\(code)' isn't a language code (en, fr, pt-BR, zh-Hans)")
            return
        }
        newLanguage = ""
        apply(StringTableEdit(addLanguages: [code]), label: "Add Language")
    }

    func removeLanguage(_ code: String) { apply(StringTableEdit(removeLanguages: [code]), label: "Remove Language") }

    func setFont(_ language: String, _ font: String) {
        guard (table.fonts[language] ?? "") != font else { return }
        apply(StringTableEdit(fonts: [language: font]), label: "Set Fallback Font")
    }

    // MARK: Layout

    /// The keys the filter and the Untranslated toggle keep, in file order.
    func filteredKeys() -> [String] {
        let words = filterText.lowercased().split(separator: " ").map(String.init)
        let languages = table.allLanguages
        return table.strings.filter { entry in
            if untranslatedOnly, languages.allSatisfy({ entry.isTranslated($0) }) { return false }
            guard !words.isEmpty else { return true }
            let haystack = ([entry.key, entry.comment] + entry.values.values.flatMap(\.allTexts)).joined(separator: "\n").lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }.map(\.key)
    }

    private func rebuild() {
        gridHost.removeAllChildren()
        sidebar.removeAllChildren()
        shownKeys = filteredKeys()
        countLabel.text = "\(shownKeys.count) of \(table.strings.count) keys"
        let languages = table.allLanguages
        gridHost.addChild(headerRow(languages))
        for key in shownKeys.prefix(Self.rowLimit) { if let entry = table.entry(key) { gridHost.addChild(gridRow(entry, languages)) } }
        if shownKeys.count > Self.rowLimit {
            gridHost.addChild(Label("Showing the first \(Self.rowLimit) keys; filter to see others.", role: .caption))
        }
        if table.strings.isEmpty { gridHost.addChild(Label("No keys yet: Add Key, or import a CSV in the sidebar.", role: .caption)) }
        layOutSidebar()
    }

    private static let keyWidth: Float = 170
    private static let cellWidth: Float = 190

    /// The grid's columns: the rows' Delete and Edit buttons, the key, then a column per language.
    private func gridColumns(_ languages: [String]) -> BuilderGridColumns {
        BuilderGridColumns([BuilderGridColumns.rowButtonWidth, BuilderGridColumns.rowButtonWidth, Self.keyWidth]
                           + languages.map { _ in Self.cellWidth })
    }

    private func headerRow(_ languages: [String]) -> Widget {
        let delete = BuilderGridColumns.blankHeader(tooltip: "Delete a key with its button")
        let edit = BuilderGridColumns.blankHeader(tooltip: "Edit a key's comment and plural forms in the sidebar with its button")
        var widgets: [Widget] = [delete, edit, Label("key", role: .secondary)]
        for (language, done) in zip(languages, table.progress.map(\.translated)) {
            let isBase = language == table.baseLanguage
            widgets.append(Label("\(language)\(isBase ? " (base)" : "")  \(done)/\(table.strings.count)", role: .secondary,
                                 name: "stringsHeader.\(language)"))
        }
        return gridColumns(languages).row(widgets, name: "stringsHeader")
    }

    private func gridRow(_ entry: StringTableEntry, _ languages: [String]) -> Widget {
        let key = entry.key
        let remove = BuilderGridColumns.rowButton("Delete Key", icon: "trash-2", name: "stringsDelete.\(key)",
                                                  tooltip: "Delete this key") { [unowned self] in deleteKey(key) }
        let keyField = TextField(text: key, name: "stringsKey.\(key)")
        keyField.tooltip = entry.comment.isEmpty ? "The key (rename it here; Dialogue, UI and Timeline files aren't updated)" : entry.comment
        keyField.onEndEditing = { [unowned self] text in renameKey(key, to: text) }
        keyField.onSubmit = { [unowned self] text in renameKey(key, to: text) }
        let select = BuilderGridColumns.rowButton("Edit Key", icon: "pencil", name: "stringsSelect.\(key)",
                                                  tooltip: "Edit this key in the sidebar (comment, plural forms)") { [unowned self] in
            selectedKey = key
            dirty = true
        }
        var widgets: [Widget] = [remove, select, keyField]
        let base = entry.values[table.baseLanguage]?.displayText ?? ""
        for language in languages {
            let name = "stringsCell.\(key).\(language)"
            let translated = entry.isTranslated(language)
            let cell: Widget
            if case .plural(let forms)? = entry.values[language] {
                let summary = forms.sorted { $0.key < $1.key }.map { "\($0.key.rawValue): \($0.value)" }.joined(separator: " · ")
                let button = Button(summary.isEmpty ? "(plural)" : summary, name: name) { [unowned self] in
                    selectedKey = key
                    dirty = true
                }
                button.tooltip = "Plural forms: edit them in the sidebar"
                cell = button
            } else {
                let shown = entry.values[language]?.displayText ?? ""
                let field = TextField(text: shown, placeholder: language == table.baseLanguage ? "" : base, name: name)
                let commitText: (String) -> Void = { [unowned self] text in
                    guard text != shown else { return }
                    setText(key: key, language: language, text: text)
                }
                field.onEndEditing = commitText
                field.onSubmit = commitText
                field.tooltip = translated ? language : "Not translated into \(language): the game shows the \(table.baseLanguage) text"
                cell = field
            }
            if !translated { cell.borderColor = UIColor(0.85, 0.3, 0.3, 1) }
            widgets.append(cell)
        }
        let row = gridColumns(languages).row(widgets, name: "stringsRow.\(key)")
        if key == selectedKey { row.background = UIColor(1, 1, 1, 0.05) }
        return row
    }

    private func layOutSidebar() {
        if let key = selectedKey, let entry = table.entry(key) { addKeyForm(entry) }
        sidebar.addChild(Separator())
        addLanguagesSection()
        sidebar.addChild(Separator())
        addCSVSection()
        sidebar.addChild(Separator())
        let issues = session.assets?.stringTableIssues(table) ?? table.validate()
        sidebar.addChild(Label(issues.isEmpty ? "No problems" : "Problems (\(issues.count))", role: .secondary))
        for issue in issues.prefix(30) { sidebar.addChild(note(issue.description)) }
        if issues.count > 30 { sidebar.addChild(note("…and \(issues.count - 30) more (strings.get lists all)")) }
    }

    private func addKeyForm(_ entry: StringTableEntry) {
        let key = entry.key
        sidebar.addChild(Label("Key \(key)", role: .secondary))
        let comment = TextField(text: entry.comment, placeholder: "Note for translators", name: "stringsComment")
        comment.onEndEditing = { [unowned self] text in setComment(key: key, comment: text) }
        comment.onSubmit = { [unowned self] text in setComment(key: key, comment: text) }
        sidebar.addChild(comment)
        let plural = Checkbox("Plural (one text per count form)", isOn: entry.isPlural, name: "stringsPlural")
        plural.onChange = { [unowned self] on in setPlural(on, key: key) }
        sidebar.addChild(plural)
        for language in table.allLanguages {
            let caption = Label(language, role: .caption)
            caption.style.width = 60
            if entry.isPlural {
                sidebar.addChild(note("\(language): \(PluralRules.categories(for: language).map(\.rawValue).joined(separator: ", "))"))
                let forms: [PluralCategory: String]
                if case .plural(let existing)? = entry.values[language] { forms = existing } else { forms = [:] }
                for category in PluralRules.categories(for: language) {
                    let field = TextField(text: forms[category] ?? "", placeholder: "{count} …", name: "stringsForm.\(language).\(category.rawValue)")
                    field.style.grow = 1
                    let set: (String) -> Void = { [unowned self] text in setPluralForm(key: key, language: language, category: category, text: text) }
                    field.onEndEditing = set
                    field.onSubmit = set
                    let label = Label(category.rawValue, role: .caption)
                    label.style.width = 60
                    sidebar.addChild(HStack(spacing: 6, [label, field]))
                }
            } else {
                let shown = entry.values[language]?.displayText ?? ""
                let field = TextField(text: shown, name: "stringsText.\(language)")
                field.style.grow = 1
                let set: (String) -> Void = { [unowned self] text in if text != shown { setText(key: key, language: language, text: text) } }
                field.onEndEditing = set
                field.onSubmit = set
                sidebar.addChild(HStack(spacing: 6, [caption, field]))
            }
        }
    }

    private func addLanguagesSection() {
        sidebar.addChild(Label("Languages", role: .secondary))
        for (language, done, total) in table.progress {
            let isBase = language == table.baseLanguage
            let caption = Label("\(language)\(isBase ? " (base)" : "")  \(done)/\(total)", role: .caption)
            caption.style.width = 110
            let font = TextField(text: table.fonts[language] ?? "", placeholder: "fallback font", name: "stringsFont.\(language)")
            font.style.grow = 1
            font.tooltip = "A font file under Assets/ (or an absolute path) tried first for this language's scripts the main font lacks"
            let set: (String) -> Void = { [unowned self] text in setFont(language, text.trimmingCharacters(in: .whitespaces)) }
            font.onEndEditing = set
            font.onSubmit = set
            let remove = Button("×", name: "stringsRemoveLanguage.\(language)") { [unowned self] in removeLanguage(language) }
            remove.isEnabled = !isBase
            remove.tooltip = "Remove \(language) and its text"
            sidebar.addChild(HStack(spacing: 6, [caption, font, remove]))
        }
        let code = TextField(text: newLanguage, placeholder: "de, ja, pt-BR…", name: "stringsNewLanguage")
        code.style.grow = 1
        code.onChange = { [unowned self] text in newLanguage = text }
        code.onSubmit = { [unowned self] text in addLanguage(text) }
        let add = Button("Add Language", name: "stringsAddLanguage") { [unowned self] in addLanguage(newLanguage) }
        add.command = StringsEditCommand.id.rawValue
        sidebar.addChild(HStack(spacing: 6, [code, add]))
        // The language play mode and the previews show.
        let current = Localization.current.language
        let options = table.allLanguages.contains(current) ? table.allLanguages : table.allLanguages + [current]
        let preview = Dropdown(options: options, selectedIndex: options.firstIndex(of: current) ?? 0, name: "stringsPreviewLanguage")
        preview.onChange = { [unowned self] k in
            session.run(StringsLanguageCommand.self, .init(language: options[k]))
            dirty = true
        }
        let caption = Label("Play in", role: .caption)
        caption.style.width = 60
        preview.tooltip = "The language play mode, the Game view and the builder previews show (strings.language)"
        sidebar.addChild(HStack(spacing: 6, [caption, preview, Spacer()]))
    }

    private func addCSVSection() {
        sidebar.addChild(Label("CSV for translators", role: .secondary))
        let file = TextField(text: csvFile, placeholder: "Text/menu.csv", name: "stringsCSVFile")
        file.onChange = { [unowned self] text in csvFile = text }
        sidebar.addChild(file)
        let mode = Dropdown(options: StringTableCSV.Mode.allCases.map(\.rawValue),
                            selectedIndex: StringTableCSV.Mode.allCases.firstIndex(of: csvMode) ?? 0, name: "stringsCSVMode")
        mode.tooltip = "merge: the CSV's cells replace those cells (empty cells keep the text); replace: the CSV becomes the table"
        mode.onChange = { [unowned self] k in csvMode = StringTableCSV.Mode.allCases[k] }
        let importButton = Button("Import", name: "stringsCSVImport") { [unowned self] in importCSV() }
        importButton.command = StringsImportCommand.id.rawValue
        let export = Button("Export", name: "stringsCSVExport") { [unowned self] in exportCSV() }
        export.command = StringsExportCommand.id.rawValue
        export.tooltip = "Write key, comment and every language (plurals as key#one, key#other…) to the file"
        sidebar.addChild(HStack(spacing: 6, [mode, importButton, export, Spacer()]))
    }

    public func importCSV() {
        guard let asset, !csvFile.isEmpty else { return }
        session.run(StringsImportCommand.self, .init(asset: AssetReference(asset), file: csvFile, mode: csvMode))
        dirty = true
    }

    public func exportCSV() {
        guard let asset, !csvFile.isEmpty else { return }
        session.run(StringsExportCommand.self, .init(asset: AssetReference(asset), file: csvFile))
    }

    private func note(_ text: String) -> Label {
        let label = Label(text, role: .caption, name: "stringsNote")
        label.wraps = true
        return label
    }
}
