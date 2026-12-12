import EditorCore
import Engine
import Foundation

/// The localization tools (roadmap 4C): `strings.new`, `strings.get`, `strings.set`,
/// `strings.edit`, `strings.open`, `strings.preview`, `strings.examples`, `strings.export` and
/// `strings.import` (CSV for translators), `strings.language` (the language previews and play
/// mode show) and `strings.check` (every Dialogue line, UI text and Timeline subtitle key).
@MainActor
public enum EditorStringsCommands {
    public static let all: [any EditorCommand.Type] = [
        StringsNewCommand.self,
        StringsGetCommand.self,
        StringsSetCommand.self,
        StringsEditCommand.self,
        StringsOpenCommand.self,
        StringsPreviewCommand.self,
        StringsExamplesCommand.self,
        StringsExportCommand.self,
        StringsImportCommand.self,
        StringsLanguageCommand.self,
        StringsCheckCommand.self,
    ]

    /// What the tool docs say about the file format, shared by the tools.
    static let formatDoc = """
        A .strings file is a localization string table (every key optional): baseLanguage ("en": every key should \
        have it; lookups fall back to it), languages ["en", "fr", "ja", "pt-BR"...] (BCP 47 codes), fonts {language: \
        font file under Assets/ or absolute path} (a fallback font searched first for that language's scripts the main \
        font lacks: CJK, Thai...), strings [{key, comment (for translators), values {language: "text" | plural forms \
        {"one": "{count} item", "other": "{count} items"}}}]. Plural categories are CLDR's (zero one two few many \
        other); each language needs the ones it uses (en: one other; fr: one many other; ru/pl: one few many other; \
        ar: all six; ja/zh/ko: other). {name} placeholders are filled by game code (Localization.current.text(key, \
        count:arguments:)), {count} by the count. Lookup falls back language -> parent ("pt-BR" -> "pt") -> base \
        language -> the text written in the builder (or the key). Dialogue lines/options (`key`), UI widgets \
        (`textKey`) and Timeline subtitle keys (`key`) name keys instead of text. Every .strings file in the project is \
        merged (first file by path wins a duplicate key). Warnings: untranslated strings per language, missing plural \
        forms, placeholders a translation drops, duplicate keys, missing fonts.
        """
}

extension EditorSession {
    /// Writes a string table to "`name`.strings" (or "… 2") in `folder`. Returns its id.
    @discardableResult
    public func createStringsAsset(in folder: String, name: String = "New Strings", table: StringTable = .starter) -> AssetID? {
        guard let assets, checkAssetPaths([folder, name], "New String Table") else {
            log.error("New String Table: no project is open")
            return nil
        }
        let path = assets.uniquePath(Self.join(folder, name + ".strings"))
        do {
            let id = try assets.createStringTable(table, at: path)
            log.info("Created string table \(path)")
            return id
        } catch {
            log.error("New String Table failed: \(error)")
            return nil
        }
    }

    /// Whether `id` is a `.strings` file.
    public func isStringsFile(_ id: AssetID) -> Bool { assets?.isStringTable(id) ?? false }

    /// Replaces the contents of the string table `id` as one undo step. Returns the import's
    /// warnings, nil on failure.
    @discardableResult
    public func applyStrings(_ table: StringTable, to id: AssetID, label: String = "Edit Strings") -> [String]? {
        guard let assets, let old = assets.stringTableContents(of: id) else {
            log.error("\(label): \(id) isn't a readable .strings file")
            return nil
        }
        guard old != table else { return [] }
        let command = StringsFileEditCommand(asset: id, old: old, new: table, in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value
    }

    /// The string table named by `target` and its contents.
    func resolveStrings(_ target: some StringsTarget, _ title: String) throws -> (AssetID, StringTable) {
        let id = try resolveAsset(target.asset, path: target.path, title)
        guard isStringsFile(id), let table = assets?.stringTableContents(of: id) else {
            throw CommandError.failed("\(title): \(assets?.path(of: id) ?? id.description) isn't a readable .strings file")
        }
        return (id, table)
    }

    /// Problems with `table` as the project sees it (fonts checked).
    func stringsWarnings(_ table: StringTable) -> [String] {
        (assets?.stringTableIssues(table) ?? table.validate()).map(\.description)
    }

    /// A CSV file: absolute as given, else relative to `Assets/`.
    func stringsCSVURL(_ file: String) -> URL {
        file.hasPrefix("/") ? URL(fileURLWithPath: file) : (assets?.project.url(forAssetPath: file) ?? URL(fileURLWithPath: file))
    }

    /// Loads the project's string tables into `Localization.current` (the editor's previews and
    /// play mode read it) when one changed.
    func refreshLocalization() {
        assets?.updateLocalization()
    }
}

/// Makes string table edits undoable: performing writes `new` to the file, reverting writes `old` back.
public struct StringsFileEditCommand: UndoCommand {
    public var label: String
    public let asset: AssetID
    public let old: StringTable
    public let new: StringTable
    let warnings = EditorBuilderSupport.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(asset: AssetID, old: StringTable, new: StringTable, in database: AssetDatabase, label: String = "Edit Strings") {
        self.asset = asset
        self.old = old
        self.new = new
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(new) }
    public mutating func revert(in world: World) throws { try write(old) }

    private func write(_ table: StringTable) throws {
        guard let database else { throw AssetError.noSuchAsset(asset.description) }
        warnings.value = try database.writeStringTable(table, to: asset)
    }
}

/// Arguments naming a `.strings` file.
public protocol StringsTarget {
    var asset: AssetReference? { get }
    var path: String? { get }
}

/// What the editing tools return.
public struct StringsResult: Codable, Equatable, Sendable {
    public var asset: AssetID
    public var path: String
    public var baseLanguage: String
    public var languages: [String]
    public var keyCount: Int
    /// "fr: 12/14" per language: keys with a value / all keys.
    public var progress: [String]
    /// Problems: untranslated strings, missing plural forms, dropped placeholders, duplicate keys, missing fonts, import failures.
    public var warnings: [String]
}

extension StringsResult {
    @MainActor init(_ id: AssetID, _ table: StringTable, in session: EditorSession) {
        let record = session.assets?.record(id)
        self.init(asset: id, path: record?.path ?? "", baseLanguage: table.baseLanguage, languages: table.allLanguages,
                  keyCount: table.strings.count, progress: table.progress.map { "\($0.language): \($0.translated)/\($0.total)" },
                  warnings: session.stringsWarnings(table) + (record?.importError.map { ["import failed: \($0)"] } ?? []))
    }
}

public enum StringsNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "New Strings" (the file gets ".strings").
        public var name: String?
        /// Start from a `strings.examples` table (menu, plurals, dialogue) instead of the starter.
        public var example: String?
        public var baseLanguage: String?
        public var languages: [String]?
        public var fonts: [String: String]?
        /// The strings (replacing the starter's or the example's).
        public var strings: [StringTableEntry]?
        public init(folder: String? = nil, name: String? = nil, example: String? = nil, baseLanguage: String? = nil, languages: [String]? = nil,
                    fonts: [String: String]? = nil, strings: [StringTableEntry]? = nil) {
            self.folder = folder
            self.name = name
            self.example = example
            self.baseLanguage = baseLanguage
            self.languages = languages
            self.fonts = fonts
            self.strings = strings
        }
    }

    public static let id: CommandID = "strings.new"
    public static let title = "New String Table"
    public static let doc = "Writes a .strings file in `folder` (default: the Assets root) from the starter (English and French, one key), an `example`, or the given baseLanguage / languages / fonts / strings, and imports it. Returns the languages, translation progress and warnings. Change it with strings.edit, strings.set or strings.import (CSV). " + EditorStringsCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> StringsResult {
        var table = StringTable.starter
        if let name = arguments.example {
            guard let example = StringsExamples.named(name) else {
                throw CommandError.failed("\(title): no example '\(name)' (\(StringsExamples.all.map(\.name).joined(separator: ", ")))")
            }
            table = example.table
        }
        if let base = arguments.baseLanguage { table.baseLanguage = base }
        if let languages = arguments.languages { table.languages = languages }
        if let fonts = arguments.fonts { table.fonts = fonts }
        if let strings = arguments.strings { table.strings = strings }
        if !table.languages.contains(table.baseLanguage) { table.languages.insert(table.baseLanguage, at: 0) }
        let id = try session.commands.require(session.createStringsAsset(in: arguments.folder ?? "", name: arguments.name ?? "New Strings", table: table), title)
        session.refreshLocalization()
        return StringsResult(id, table, in: session)
    }
}

public enum StringsGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        /// The .strings file.
        public var asset: AssetReference?
        /// Or its path relative to `Assets/`.
        public var path: String?
        /// Only keys starting with this ("menu.").
        public var prefix: String?
        /// Only keys missing a value in this language.
        public var untranslatedIn: String?
        public init(asset: AssetReference? = nil, path: String? = nil, prefix: String? = nil, untranslatedIn: String? = nil) {
            self.asset = asset
            self.path = path
            self.prefix = prefix
            self.untranslatedIn = untranslatedIn
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var asset: AssetID
        public var path: String
        /// The table as stored (strings filtered by `prefix` / `untranslatedIn` when given).
        public var table: StringTable
        public var progress: [String]
        public var warnings: [String]
    }

    public static let id: CommandID = "strings.get"
    public static let title = "Get String Table"
    public static let doc = "Reads a .strings file: languages, fonts and strings as stored (optionally only keys with a `prefix`, or `untranslatedIn` a language), translation progress per language and warnings."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, table) = try session.resolveStrings(arguments, title)
        let summary = StringsResult(id, table, in: session)
        var shown = table
        if let prefix = arguments.prefix, !prefix.isEmpty { shown.strings = shown.strings.filter { $0.key.hasPrefix(prefix) } }
        if let language = arguments.untranslatedIn { shown.strings = shown.strings.filter { !$0.isTranslated(language) } }
        return Result(asset: id, path: summary.path, table: shown, progress: summary.progress, warnings: summary.warnings)
    }
}

public enum StringsSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The new contents. Omitted keys take their defaults, not the file's old values.
        public var table: StringTable
        public init(asset: AssetReference? = nil, path: String? = nil, table: StringTable) {
            self.asset = asset
            self.path = path
            self.table = table
        }
    }

    public static let id: CommandID = "strings.set"
    public static let title = "Set String Table"
    public static let doc = "Replaces a .strings file's whole contents and reimports it (running games and play mode show the new text). Undoable. For a few changes, strings.edit is shorter. " + EditorStringsCommands.formatDoc
    public static let isUndoable = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> StringsResult {
        let (id, _) = try session.resolveStrings(arguments, title)
        _ = try session.commands.require(session.applyStrings(arguments.table, to: id, label: title), title)
        session.refreshLocalization()
        return StringsResult(id, arguments.table, in: session)
    }
}

public enum StringsEditCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        public var asset: AssetReference?
        public var path: String?
        public var baseLanguage: String?
        public var addLanguages: [String]?
        /// Their values go too; the base language can't be removed.
        public var removeLanguages: [String]?
        /// Language → font file ("" clears).
        public var fonts: [String: String]?
        /// Old key → new key.
        public var renameKeys: [String: String]?
        public var removeKeys: [String]?
        /// Entries to add, or to merge into the entry with the same key (their languages replace those values).
        public var strings: [StringTableEntry]?
        /// Key → language → text (or plural forms), e.g. {"menu.play": {"de": "Spielen"}}; "" clears a cell; unknown keys are added.
        public var set: [String: [String: LocalizedValue]]?
        public init(asset: AssetReference? = nil, path: String? = nil, baseLanguage: String? = nil, addLanguages: [String]? = nil,
                    removeLanguages: [String]? = nil, fonts: [String: String]? = nil, renameKeys: [String: String]? = nil,
                    removeKeys: [String]? = nil, strings: [StringTableEntry]? = nil, set: [String: [String: LocalizedValue]]? = nil) {
            self.asset = asset
            self.path = path
            self.baseLanguage = baseLanguage
            self.addLanguages = addLanguages
            self.removeLanguages = removeLanguages
            self.fonts = fonts
            self.renameKeys = renameKeys
            self.removeKeys = removeKeys
            self.strings = strings
            self.set = set
        }

        var edit: StringTableEdit {
            StringTableEdit(baseLanguage: baseLanguage, addLanguages: addLanguages, removeLanguages: removeLanguages, fonts: fonts,
                            renameKeys: renameKeys, removeKeys: removeKeys, strings: strings, set: set)
        }
    }

    public static let id: CommandID = "strings.edit"
    public static let title = "Edit String Table"
    public static let doc = "Changes part of a .strings file in one undoable step, in this order: baseLanguage, addLanguages, removeLanguages, fonts, renameKeys, removeKeys, strings (add or merge by key), set (key → language → text; \"\" clears; unknown keys are added). Languages that values are written in join `languages`. Returns progress and warnings."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> StringsResult {
        let (id, original) = try session.resolveStrings(arguments, title)
        let table: StringTable
        do { table = try original.applying(arguments.edit) } catch { throw CommandError.failed("\(title): \(error)") }
        _ = try session.commands.require(session.applyStrings(table, to: id, label: title), title)
        session.refreshLocalization()
        return StringsResult(id, table, in: session)
    }
}

public enum StringsOpenCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The language column to show next to the base language (default: the first other one).
        public var language: String?
        public init(asset: AssetReference? = nil, path: String? = nil, language: String? = nil) {
            self.asset = asset
            self.path = path
            self.language = language
        }
    }

    public static let id: CommandID = "strings.open"
    public static let title = "Open in Strings"
    public static let doc = "Opens a .strings file in the editor's Strings tab (a table: one row per key, one column per language, untranslated cells marked; filter, add keys and languages, CSV import/export) and brings the tab to the front. view.screenshot {source: \"panel\", panel: \"strings\"} shows it."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> PathResult {
        let (id, _) = try session.resolveStrings(arguments, title)
        session.openStrings = id
        session.onOpenStrings?(id, arguments.language)
        return PathResult(path: session.assets?.path(of: id) ?? "")
    }
}

public enum StringsExportCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Also write the CSV to this file (absolute, or relative to `Assets/`).
        public var file: String?
        /// The language columns (default all; the base language always comes first, as the source text).
        public var languages: [String]?
        /// Only keys missing a value in one of those languages (what translators still have to do).
        public var untranslatedOnly: Bool?
        public init(asset: AssetReference? = nil, path: String? = nil, file: String? = nil, languages: [String]? = nil, untranslatedOnly: Bool? = nil) {
            self.asset = asset
            self.path = path
            self.file = file
            self.languages = languages
            self.untranslatedOnly = untranslatedOnly
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var csv: String
        public var file: String?
        /// Data rows (a plural takes one per form).
        public var rows: Int
    }

    public static let id: CommandID = "strings.export"
    public static let title = "Export Strings as CSV"
    public static let doc = "Returns a .strings file as CSV for translators (RFC 4180: header key,comment,<base language>,<other languages>; fields with commas, quotes or line breaks are quoted with quotes doubled; a plural takes one row per form, keyed \"key#one\", \"key#few\"…), and writes it to `file` when given. `languages` picks columns; `untranslatedOnly` keeps keys still missing one of them. Bring the translation back with strings.import."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (_, table) = try session.resolveStrings(arguments, title)
        let csv = StringTableCSV.export(table, languages: arguments.languages, untranslatedOnly: arguments.untranslatedOnly ?? false)
        if let file = arguments.file {
            let url = session.stringsCSVURL(file)
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try csv.write(to: url, atomically: true, encoding: .utf8)
            } catch { throw CommandError.failed("\(title): can't write \(file): \(error)") }
        }
        let rows = ((try? DataTableCSV.parse(csv).count) ?? 1) - 1
        return Result(csv: csv, file: arguments.file, rows: max(rows, 0))
    }
}

public enum StringsImportCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        public var asset: AssetReference?
        public var path: String?
        /// The CSV text.
        public var csv: String?
        /// Or a CSV file (absolute, or relative to `Assets/`).
        public var file: String?
        /// merge (default: cells in the CSV replace those cells; empty cells and keys it lacks stay) or replace (the CSV's strings become the table's).
        public var mode: StringTableCSV.Mode?
        public init(asset: AssetReference? = nil, path: String? = nil, csv: String? = nil, file: String? = nil, mode: StringTableCSV.Mode? = nil) {
            self.asset = asset
            self.path = path
            self.csv = csv
            self.file = file
            self.mode = mode
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var strings: StringsResult
        /// Keys the CSV added.
        public var added: [String]
        public var updatedCells: Int
        public var addedLanguages: [String]
        /// Problems with the CSV itself (wrong field counts, columns that aren't languages, rows without a key).
        public var importWarnings: [String]
    }

    public static let id: CommandID = "strings.import"
    public static let title = "Import CSV into Strings"
    public static let doc = "Reads a translator's CSV (from `csv` or `file`) into a .strings file as one undoable step: a `key` column, an optional `comment` column and one column per language code (new languages are added); \"key#one\" rows are plural forms. RFC 4180 quoting (commas, doubled quotes, line breaks inside quotes; \\r\\n or \\n; a byte order mark is skipped). Mode merge (default: empty cells keep the old text) or replace."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, original) = try session.resolveStrings(arguments, title)
        let text: String
        if let csv = arguments.csv {
            text = csv
        } else if let file = arguments.file {
            do { text = try String(contentsOf: session.stringsCSVURL(file), encoding: .utf8) } catch { throw CommandError.failed("\(title): can't read \(file): \(error)") }
        } else {
            throw CommandError.failed("\(title): give `csv` or `file`")
        }
        let imported: (table: StringTable, report: StringTableCSV.Report)
        do { imported = try StringTableCSV.importing(text, into: original, mode: arguments.mode ?? .merge) } catch {
            throw CommandError.failed("\(title): \(error)")
        }
        _ = try session.commands.require(session.applyStrings(imported.table, to: id, label: title), title)
        session.refreshLocalization()
        let r = imported.report
        return Result(strings: StringsResult(id, imported.table, in: session), added: r.added, updatedCells: r.updatedCells,
                      addedLanguages: r.addedLanguages, importWarnings: r.warnings)
    }
}

public enum StringsLanguageCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The language to show ("fr", "pt-BR"); "system" goes back to the system's. Omitted: only reads.
        public var language: String?
        public init(language: String? = nil) { self.language = language }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The language shown now.
        public var language: String
        public var baseLanguage: String
        /// Languages with strings in the project.
        public var languages: [String]
        /// The system's preferred languages (`ACRO_LANGUAGE` overrides).
        public var systemLanguages: [String]
        public var keyCount: Int
    }

    public static let id: CommandID = "strings.language"
    public static let title = "Preview Language"
    public static let doc = "Reads or sets the language the editor shows game text in (Localization.current: play mode, the Game view's UI layouts, dialogue boxes, subtitles, the UI Builder and Dialogue previews). Games pick the system's language at startup (the best match among the project's languages) unless game code calls Localization.current.setLanguage. `language: \"system\"` goes back to the system's choice."
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let loc = Localization.current
        session.assets?.loadLocalization(into: loc)
        if let language = arguments.language {
            if language.lowercased() == "system" {
                loc.setLanguage(Localization.bestMatch(preferred: Localization.systemLanguages, available: loc.languages) ?? loc.baseLanguage)
            } else {
                guard StringTable.isLanguageCode(language) else { throw CommandError.failed("\(title): '\(language)' isn't a language code") }
                loc.setLanguage(language)
            }
        }
        return Result(language: loc.language, baseLanguage: loc.baseLanguage, languages: loc.languages,
                      systemLanguages: Localization.systemLanguages, keyCount: loc.keys.count)
    }
}

public enum StringsCheckCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public struct FileReport: Codable, Equatable, Sendable {
        public var path: String
        /// The localization keys the file names.
        public var keys: Int
        public var warnings: [String]
    }

    public struct Result: Codable, Equatable, Sendable {
        /// Keys builder content names that no .strings file has.
        public var missingKeys: [String]
        /// Language → keys the content names that it doesn't translate.
        public var untranslated: [String: [String]]
        /// Keys in the tables nothing in a .dialogue, .ui or .timeline names (game code may still use them).
        public var unusedKeys: [String]
        /// Per .strings, .dialogue, .ui and .timeline file with something to say.
        public var files: [FileReport]
        /// "fr: 120/124" over every key of every table.
        public var progress: [String]
    }

    public static let id: CommandID = "strings.check"
    public static let title = "Check Localization"
    public static let doc = "Checks the project's localization: every Dialogue line/option key, UI widget textKey and Timeline subtitle key against the .strings files. Returns the keys no table has (missingKeys), the ones each language doesn't translate, table keys nothing names (unusedKeys; game code may use them), each file's warnings (the string tables' own included) and translation progress per language."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let assets = session.assets else { throw CommandError.failed("\(title): \(noProjectReason)") }
        let merged = assets.mergedStringTables()
        var languages = Set(merged.tables.keys)
        languages.insert(merged.baseLanguage)
        for id in assets.stringTableIDs { for language in assets.stringTableContents(of: id)?.languages ?? [] { languages.insert(Localization.normalize(language)) } }
        var files: [FileReport] = []
        var used: [String] = []
        for id in assets.stringTableIDs {
            guard let table = assets.stringTableContents(of: id) else { continue }
            let warnings = assets.stringTableIssues(table).map(\.description)
            if !warnings.isEmpty { files.append(FileReport(path: assets.path(of: id) ?? "", keys: table.strings.count, warnings: warnings)) }
        }
        for warning in merged.warnings { files.append(FileReport(path: String(warning.prefix { $0 != ":" }), keys: 0, warnings: [warning])) }
        for record in assets.records.values.sorted(by: { $0.path < $1.path }) {
            let keys: [String]
            if assets.isDialogue(record.id), let dialogue = assets.dialogueContents(of: record.id) {
                keys = dialogue.localizationEntries.map(\.key)
            } else if let build = assets.uiBuild(of: record.id) {
                keys = build.localizationKeys
            } else if let timeline = assets.timeline(of: record.id) {
                keys = timeline.localizationKeys
            } else {
                continue
            }
            guard !keys.isEmpty else { continue }
            used += keys
            let warnings = assets.localizationIssues(keys: keys)
            if !warnings.isEmpty { files.append(FileReport(path: record.path, keys: Set(keys).count, warnings: warnings)) }
        }
        let usedSet = Set(used)
        let known = Set(merged.tables.values.flatMap(\.keys))
        var untranslated: [String: [String]] = [:]
        for key in usedSet.sorted() where known.contains(key) {
            for language in languages.sorted() where merged.tables[language]?[key].map({ $0.isEmpty }) ?? true {
                untranslated[language, default: []].append(key)
            }
        }
        let progress = ([merged.baseLanguage] + languages.filter { $0 != merged.baseLanguage }.sorted()).map { language in
            "\(language): \(known.filter { merged.tables[language]?[$0].map { !$0.isEmpty } ?? false }.count)/\(known.count)"
        }
        return Result(missingKeys: usedSet.subtracting(known).sorted(), untranslated: untranslated,
                      unusedKeys: assets.stringTableIDs.isEmpty ? [] : known.subtracting(usedSet).sorted(), files: files, progress: progress)
    }
}

public enum StringsExamplesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One example's whole table (else every example's name and summary).
        public var name: String?
        public init(name: String? = nil) { self.name = name }
    }

    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var summary: String
        public var table: StringTable?
    }

    public static let id: CommandID = "strings.examples"
    public static let title = "String Table Examples"
    public static let doc = "Lists example .strings tables to copy or adapt: menu (a main menu in English, French, German and Japanese, with a Japanese fallback font), plurals (counts in English, French, Russian, Polish, Arabic and Japanese, showing each language's plural forms), dialogue (keys for the starter dialogue's lines, as Make Keys names them). With `name`, returns that table; strings.new {example} writes one."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> [Example] {
        if let name = arguments.name {
            guard let example = StringsExamples.named(name) else {
                throw CommandError.failed("\(title): no example '\(name)' (\(StringsExamples.all.map(\.name).joined(separator: ", ")))")
            }
            return [Example(name: example.name, summary: example.summary, table: example.table)]
        }
        return StringsExamples.all.map { Example(name: $0.name, summary: $0.summary, table: nil) }
    }
}

/// Example string tables (`strings.examples`).
public enum StringsExamples {
    public struct Example: Sendable {
        public var name: String
        public var summary: String
        public var table: StringTable
    }

    public static func named(_ name: String) -> Example? { all.first { $0.name.lowercased() == name.lowercased() } }

    public static var all: [Example] {
        [
            Example(name: "menu", summary: "A main menu in en, fr, de and ja; ja names a fallback font (Fonts/NotoSansJP-Regular.ttf: add the file)",
                    table: StringTable(baseLanguage: "en", languages: ["en", "fr", "de", "ja"], fonts: ["ja": "Fonts/NotoSansJP-Regular.ttf"], strings: [
                        StringTableEntry(key: "menu.play", comment: "Main menu button", texts: ["en": "Play", "fr": "Jouer", "de": "Spielen", "ja": "プレイ"]),
                        StringTableEntry(key: "menu.options", comment: "Main menu button", texts: ["en": "Options", "fr": "Options", "de": "Optionen", "ja": "オプション"]),
                        StringTableEntry(key: "menu.quit", comment: "Main menu button", texts: ["en": "Quit", "fr": "Quitter", "de": "Beenden", "ja": "終了"]),
                        StringTableEntry(key: "menu.welcome", comment: "Title screen; {name} is the player's name",
                                         texts: ["en": "Welcome back, {name}!", "fr": "Bon retour, {name} !", "de": "Willkommen zurück, {name}!", "ja": "おかえりなさい、{name}！"]),
                    ])),
            Example(name: "plurals", summary: "Item and enemy counts in en, fr, ru, pl, ar and ja: each language with the plural forms it uses",
                    table: StringTable(baseLanguage: "en", languages: ["en", "fr", "ru", "pl", "ar", "ja"], strings: [
                        StringTableEntry(key: "inventory.items", comment: "{count} is how many items the bag holds", values: [
                            "en": .plural([.one: "{count} item", .other: "{count} items"]),
                            "fr": .plural([.one: "{count} objet", .many: "{count} d'objets", .other: "{count} objets"]),
                            "ru": .plural([.one: "{count} предмет", .few: "{count} предмета", .many: "{count} предметов", .other: "{count} предмета"]),
                            "pl": .plural([.one: "{count} przedmiot", .few: "{count} przedmioty", .many: "{count} przedmiotów", .other: "{count} przedmiotu"]),
                            "ar": .plural([.zero: "لا عناصر", .one: "عنصر واحد", .two: "عنصران", .few: "{count} عناصر", .many: "{count} عنصرًا", .other: "{count} عنصر"]),
                            "ja": .plural([.other: "アイテム{count}個"]),
                        ]),
                        StringTableEntry(key: "quest.enemiesLeft", comment: "Quest tracker", values: [
                            "en": .plural([.one: "{count} enemy left", .other: "{count} enemies left"]),
                            "fr": .plural([.one: "{count} ennemi restant", .many: "{count} d'ennemis restants", .other: "{count} ennemis restants"]),
                            "ru": .plural([.one: "Остался {count} враг", .few: "Осталось {count} врага", .many: "Осталось {count} врагов", .other: "Осталось {count} врага"]),
                            "ja": .plural([.other: "残りの敵：{count}"]),
                        ]),
                    ])),
            Example(name: "dialogue", summary: "Keys for a short dialogue (dialogue.edit {generateKeys: \"intro\"} names them so); set Dialogue lines' key to show these",
                    table: StringTable(baseLanguage: "en", languages: ["en", "es"], strings: [
                        StringTableEntry(key: "intro.hello", comment: "Gate guard greets the player", texts: ["en": "Halt! Who goes there?", "es": "¡Alto! ¿Quién va?"]),
                        StringTableEntry(key: "intro.ask.0", comment: "Player option", texts: ["en": "A friend.", "es": "Un amigo."]),
                        StringTableEntry(key: "intro.ask.1", comment: "Player option", texts: ["en": "None of your business.", "es": "No es asunto tuyo."]),
                        StringTableEntry(key: "intro.bye", texts: ["en": "Move along, then.", "es": "Entonces, sigue tu camino."]),
                    ])),
        ]
    }
}

public enum StringsPreviewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, StringsTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Only these keys (default: the first `limit`).
        public var keys: [String]?
        /// The language columns (default every language of the table, the base language first).
        public var languages: [String]?
        /// At most this many rows (default 12, at most 60).
        public var limit: Int?
        /// A count for plural strings (default 1; their row shows the form it picks in each language).
        public var count: Double?
        public init(asset: AssetReference? = nil, path: String? = nil, keys: [String]? = nil, languages: [String]? = nil,
                    limit: Int? = nil, count: Double? = nil) {
            self.asset = asset
            self.path = path
            self.keys = keys
            self.languages = languages
            self.limit = limit
            self.count = count
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        /// The text of each shown key per language, as the game shows it ("" untranslated: the image shows the fallback in grey).
        public var rows: [String: [String: String]]
        public var warnings: [String]
    }

    public static let id: CommandID = "strings.preview"
    public static let title = "Preview Strings"
    public static let doc = "Returns a PNG of a .strings file as players see it: one row per key, one column per language, each drawn with the engine's UI font and that language's fallback font (`fonts`), so missing glyphs (boxes) and overlong translations show. Untranslated cells show the fallback text in grey on red. Plurals show the form for `count` (default 1). Works without the editor window."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (_, table) = try session.resolveStrings(arguments, title)
        var languages = [table.baseLanguage]
        for language in arguments.languages ?? table.allLanguages where !languages.contains(language) { languages.append(language) }
        let limit = min(max(arguments.limit ?? 12, 1), 60)
        let entries: [StringTableEntry]
        if let keys = arguments.keys {
            let missing = keys.filter { table.entry($0) == nil }
            guard missing.isEmpty else { throw CommandError.failed("\(title): no key \(missing.joined(separator: ", "))") }
            entries = keys.compactMap(table.entry).prefix(limit).map { $0 }
        } else {
            entries = Array(table.strings.filter { !$0.key.isEmpty }.prefix(limit))
        }
        // One localization per column, so each language draws with its own fallback font.
        var fonts: [String: [String]] = [:]
        for (language, font) in table.fonts { if let url = session.assets?.fontFileURL(font) { fonts[Localization.normalize(language), default: []].append(url.path) } }
        let localization = Localization(baseLanguage: table.baseLanguage, language: table.baseLanguage)
        localization.replaceAll(table.localizationTables, baseLanguage: table.baseLanguage, fallbackFonts: fonts)
        let image: Image
        var rows: [String: [String: String]] = [:]
        do {
            let rendered = try render(entries, languages: languages, localization: localization, count: arguments.count ?? 1)
            image = rendered.image
            rows = rendered.rows
        } catch { throw CommandError.failed("\(title): \(error)") }
        return Result(image: CommandImage(png: image), rows: rows, warnings: session.stringsWarnings(table))
    }

    static let keyWidth = 220, columnWidth = 260, rowHeight = 30, headerHeight = 34

    /// The table picture (pure apart from the fonts it loads; for tests).
    static func render(_ entries: [StringTableEntry], languages: [String], localization: Localization, count: Double) throws -> (image: Image, rows: [String: [String: String]]) {
        let width = keyWidth + columnWidth * languages.count, height = headerHeight + rowHeight * max(entries.count, 1)
        var image = Image(width: width, height: height, pixels: [UInt8](repeating: 0, count: width * height * 4))
        TextImage.fill(&image, x: 0, y: 0, width: width, height: height, color: Vec4(0.11, 0.12, 0.14, 1))
        TextImage.fill(&image, x: 0, y: 0, width: width, height: headerHeight, color: Vec4(0.18, 0.2, 0.24, 1))
        let atlas = GlyphAtlas(pageSize: 1024)
        let keyFont = try Font.bundledUI()
        keyFont.localization = localization
        TextImage.draw("key", into: &image, x: 10, y: 8, size: 15, color: Vec4(0.7, 0.75, 0.8, 1), font: keyFont, atlas: atlas)
        var columnFonts: [Font] = []
        for (c, language) in languages.enumerated() {
            let font = try Font.bundledUI()
            // A localization showing this language, so its fallback font is searched first.
            let column = Localization(baseLanguage: localization.baseLanguage, language: language)
            column.fallbackFonts = localization.fallbackFonts
            font.localization = column
            columnFonts.append(font)
            let x = Float(keyWidth + c * columnWidth + 10)
            let isBase = language == localization.baseLanguage
            TextImage.draw(language + (isBase ? " (base)" : ""), into: &image, x: x, y: 8, size: 15, color: Vec4(0.7, 0.75, 0.8, 1), font: keyFont, atlas: atlas)
        }
        var rows: [String: [String: String]] = [:]
        for (r, entry) in entries.enumerated() {
            let y = headerHeight + r * rowHeight
            if r % 2 == 1 { TextImage.fill(&image, x: 0, y: y, width: width, height: rowHeight, color: Vec4(1, 1, 1, 0.03)) }
            TextImage.draw(fit(entry.key, 26), into: &image, x: 10, y: Float(y) + 6, size: 14, color: Vec4(0.55, 0.8, 1, 1), font: keyFont, atlas: atlas)
            for (c, language) in languages.enumerated() {
                let x = keyWidth + c * columnWidth
                let translated = entry.isTranslated(language)
                let text = localization.text(entry.key, count: count, language: language) ?? ""
                rows[entry.key, default: [:]][language] = translated ? text : ""
                if !translated { TextImage.fill(&image, x: x + 2, y: y + 2, width: columnWidth - 4, height: rowHeight - 4, color: Vec4(0.55, 0.15, 0.15, 0.45)) }
                let color = translated ? Vec4(0.93, 0.93, 0.95, 1) : Vec4(0.6, 0.6, 0.62, 1)
                TextImage.draw(fit(text.replacingOccurrences(of: "\n", with: " ⏎ "), 34), into: &image, x: Float(x + 10), y: Float(y) + 6, size: 15,
                               color: color, font: columnFonts[c], atlas: atlas)
            }
        }
        return (image, rows)
    }

    private static func fit(_ text: String, _ limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit - 1)) + "…" : text
    }
}
