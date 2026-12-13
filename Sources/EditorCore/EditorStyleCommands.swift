import Engine
import Foundation

// The project style tools (engine Roadmap 9C): `Assets/Project.style` holds the project's palettes
// and style rules (roughness range, metalness, edge wear, color saturation and value, texel
// density, pixel art), which every builder's importer applies when it generates. `style.check`
// reports the assets whose files don't match, with severity and the fix; `style.apply` writes the
// fixes into the files (one file, a list, or all of them) as one undo step.
//
// ```
// style.presets                                  // realistic, stylized, lowPoly, pixelArt
// style.set {preset: "stylized", changes: {"texelDensity": 512}}
// style.check                                    // {issues: [{asset, field, rule, severity, message, fix}], summary}
// style.apply                                    // fixes every asset, one undo step
// style.set {optOut: ["Models/Logo.meshbuild"]}  // that asset keeps its own look
// ```

@MainActor
public enum EditorStyleCommands {
    public static let all: [any EditorCommand.Type] = [
        StyleGetCommand.self, StyleSetCommand.self, StyleCheckCommand.self, StyleApplyCommand.self, StylePresetsCommand.self,
    ]

    /// What the tool docs say about the file, shared by the tools.
    static let formatDoc = """
        Assets/Project.style (every key optional): preset (informational), colors free|range|palette (default: palette when \
        there is one, else range), palette {"name": "#rrggbb" or [r,g,b] sRGB}, palettes {category: {name: color}} (categories: \
        a mesh build part's look name or "metal", a character's skin|body|legs|accent|eyes, hair (grooms), cloth, terrain, \
        water and sky (these two only with a palette of their own)), saturation [min, max] and value [min, max] (HSV 0..1, \
        range colors), roughness [min, max], metalness any|binary|none, edgeWear 0..1 (mesh build look parts without a wear), \
        texelDensity px/m (look textures and automatic terrain albedo are generated at it; worldUV textures and terrain sizes \
        more than 2x off are reported), pixelArt {pixelsPerUnit, paletteLock (sprite palettes snap to palette)} (sprite pivots \
        must sit on whole pixels), applyOnImport (default true; false only checks), exclude [paths under Assets/, * wildcards] \
        (the per-asset opt-out). Styled files: .meshbuild, .material (plain), .proctex, .character, .groom, .cloth, .sprite, \
        .tilemap, .terrain, .path, .water, .weather.
        """
}

/// One undo step over raw files under `Assets/` (the style and the files `style.apply` fixes):
/// performing writes `new`, reverting writes `old`; nil removes the file. Rescans once after.
public struct StyleFilesEditCommand: UndoCommand {
    public struct File: Sendable {
        public var path: String
        public var old: Data?
        public var new: Data?
    }

    public var label: String
    public let files: [File]
    let warnings = PostFXFileEditCommand.Box<[String]>([])
    private weak var database: AssetDatabase?

    public init(files: [File], in database: AssetDatabase, label: String) {
        self.files = files
        self.database = database
        self.label = label
    }

    public mutating func perform(in world: World) throws { try write(\.new) }
    public mutating func revert(in world: World) throws { try write(\.old) }

    private func write(_ side: KeyPath<File, Data?>) throws {
        guard let database else { throw AssetError.noSuchAsset(ProjectStyle.fileName) }
        for file in files {
            let url = database.project.url(forAssetPath: file.path)
            if let data = file[keyPath: side] {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url, options: .engineAtomic)
            } else if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        }
        let report = database.refresh()
        let paths = Set(files.map(\.path))
        warnings.value = report.warnings.filter { warning in paths.contains { warning.hasPrefix($0 + ": ") } }
            + report.errors.filter { paths.contains($0.path) }.map { "\($0.path): import failed: \($0.message)" }
    }
}

extension EditorSession {
    /// Replaces `Assets/Project.style` with `style` (nil removes it) as one undo step. Returns the
    /// style file's import warnings, nil on failure.
    @discardableResult
    public func applyProjectStyle(_ style: ProjectStyle?, label: String = "Set Project Style") -> [String]? {
        guard let assets else {
            log.error("\(label): no project is open")
            return nil
        }
        let url = assets.project.url(forAssetPath: ProjectStyle.fileName)
        let old = try? Data(contentsOf: url)
        let new: Data?
        do { new = try style?.fileData() } catch {
            log.error("\(label): \(error)")
            return nil
        }
        guard old != new else { return [] }
        let command = StyleFilesEditCommand(files: [.init(path: ProjectStyle.fileName, old: old, new: new)], in: assets, label: label)
        guard perform(command) else { return nil }
        return command.warnings.value.map { $0.hasPrefix(ProjectStyle.fileName + ": ") ? String($0.dropFirst(ProjectStyle.fileName.count + 2)) : $0 }
    }
}

/// The project style as the tools return it.
public struct StyleResult: Codable, Equatable, Sendable {
    /// "Project.style" (under Assets/).
    public var path: String
    /// Whether the project has a style file.
    public var exists: Bool
    public var style: ProjectStyle?
    /// How colors are styled (free, range or palette).
    public var colorMode: String?
    /// Problems with the style itself (unknown keys or presets, bad ranges, an empty palette in palette mode).
    public var warnings: [String]
    /// The style check's summary over the project ("all 12 styled assets match…").
    public var check: String?
}

extension StyleResult {
    @MainActor init(_ session: EditorSession, warnings: [String] = []) {
        let assets = session.assets
        let style = assets?.projectStyle()
        let json = assets.flatMap { try? Data(contentsOf: $0.project.url(forAssetPath: ProjectStyle.fileName)) }
            .flatMap { try? JSONDecoder().decode(JSONValue.self, from: $0) }
        self.init(path: ProjectStyle.fileName, exists: style != nil, style: style, colorMode: style?.colorMode.rawValue,
                  warnings: Array(Set((style?.problems(json: json) ?? []) + warnings)).sorted(),
                  check: style == nil ? nil : assets?.styleCheck().summary)
    }
}

public enum StyleGetCommand: EditorCommand {
    public static let id: CommandID = "style.get"
    public static let title = "Get Project Style"
    public static let doc = "Reads the project style (Assets/Project.style): its keys, how colors are styled, problems with it and the style "
        + "check's one-line summary. `exists` false: the project has no style (style.set makes one). " + EditorStyleCommands.formatDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> StyleResult { StyleResult(session) }
}

public enum StyleSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Start from this preset (style.presets); replaces the style.
        public var preset: String?
        /// Or the whole style.
        public var style: ProjectStyle?
        /// Keys to change over the current style (or `preset`): {"roughness": [0.3, 1]}; `palette` and `palettes` merge by
        /// name (a null color removes it); null removes a key.
        public var changes: JSONValue?
        /// Asset paths (under Assets/, * wildcards) to add to `exclude`: they keep their own look.
        public var optOut: [String]?
        /// Paths to take out of `exclude`.
        public var optIn: [String]?
        /// Removes the style file (the project has no style).
        public var remove: Bool?
        public init(preset: String? = nil, style: ProjectStyle? = nil, changes: JSONValue? = nil, optOut: [String]? = nil,
                    optIn: [String]? = nil, remove: Bool? = nil) {
            self.preset = preset
            self.style = style
            self.changes = changes
            self.optOut = optOut
            self.optIn = optIn
            self.remove = remove
        }
    }

    public static let id: CommandID = "style.set"
    public static let title = "Set Project Style"
    public static let doc = "Writes the project style in one undoable step: a `preset` or a whole `style`, then `changes` (keys over it; "
        + "palette and palettes merge by name, null removes), `optOut` / `optIn` asset paths (the per-asset opt-out, `exclude`), or "
        + "`remove: true` to delete it. Every asset the style covers is reimported with it. Returns the style, its problems and the "
        + "check's summary; run style.check for the assets that don't match and style.apply to fix them. " + EditorStyleCommands.formatDoc
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> StyleResult {
        let assets = try session.commands.require(session.assets, title)
        if arguments.remove == true {
            _ = try session.commands.require(session.applyProjectStyle(nil, label: "Remove Project Style"), title)
            return StyleResult(session)
        }
        let style = try edited(assets.projectStyle(), with: arguments)
        let warnings = try session.commands.require(session.applyProjectStyle(style, label: title), title)
        return StyleResult(session, warnings: warnings)
    }

    /// `current` with the arguments applied (pure, for tests).
    public static func edited(_ current: ProjectStyle?, with arguments: Arguments) throws -> ProjectStyle {
        var style = current ?? ProjectStyle()
        if let name = arguments.preset {
            guard let preset = ProjectStylePreset(rawValue: name) else {
                throw CommandError.failed("Unknown style preset '\(name)'; use \(ProjectStylePreset.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            style = preset.style
        }
        if let whole = arguments.style { style = whole }
        if let changes = arguments.changes { style = try merged(style, with: changes) }
        for path in arguments.optOut ?? [] where !style.exclude.contains(path) { style.exclude.append(path) }
        if let optIn = arguments.optIn { style.exclude.removeAll { optIn.contains($0) } }
        return style
    }

    static func merged(_ style: ProjectStyle, with changes: JSONValue) throws -> ProjectStyle {
        guard case .object(let edits) = changes else { throw CommandError.failed("changes must be an object of keys") }
        guard case .object(var fields) = try AssetJSON.value(style) else { return style }
        for (key, value) in edits {
            guard ProjectStyle.keys.contains(key) else {
                throw CommandError.failed("Unknown style key '\(key)' (keys: \(ProjectStyle.keys.joined(separator: ", ")))")
            }
            switch (key, value) {
            case (_, .null):
                fields[key] = nil
            case ("palette", .object(let colors)):
                fields[key] = mergedNames(fields[key], colors)
            case ("palettes", .object(let categories)):
                var merged: [String: JSONValue] = [:]
                if case .object(let existing)? = fields[key] { merged = existing }
                for (category, colors) in categories {
                    if case .object(let entries) = colors { merged[category] = mergedNames(merged[category], entries) } else { merged[category] = nil }
                }
                fields[key] = .object(merged)
            default:
                fields[key] = value
            }
        }
        do {
            return try AssetJSON.decode(ProjectStyle.self, from: .object(fields))
        } catch {
            throw CommandError.failed("Invalid style value: \(error)")
        }
    }

    /// Named colors `existing` with `changes` over them (null removes a name).
    private static func mergedNames(_ existing: JSONValue?, _ changes: [String: JSONValue]) -> JSONValue {
        var names: [String: JSONValue] = [:]
        if case .object(let current)? = existing { names = current }
        for (name, color) in changes { names[name] = color == .null ? nil : color }
        return .object(names)
    }
}

/// What `style.check` returns.
public struct StyleCheckResult: Codable, Equatable, Sendable {
    public var checked: Int
    public var excluded: [String]
    /// Worst first, at most `limit`.
    public var issues: [StyleIssue]
    /// Issues by severity.
    public var counts: [String: Int]
    /// Issues left out by `limit`.
    public var more: Int
    public var summary: String
}

public enum StyleCheckCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One asset (path under Assets/).
        public var path: String?
        /// Or several; neither: every styled asset.
        public var paths: [String]?
        /// Check against this preset instead of the project's style (nothing is written).
        public var preset: String?
        /// Only issues at least this severe: info (default), warning or error.
        public var severity: String?
        /// Most issues returned (default 100).
        public var limit: Int?
        public init(path: String? = nil, paths: [String]? = nil, preset: String? = nil, severity: String? = nil, limit: Int? = nil) {
            self.path = path
            self.paths = paths
            self.preset = preset
            self.severity = severity
            self.limit = limit
        }
    }

    public static let id: CommandID = "style.check"
    public static let title = "Check Project Style"
    public static let doc = "Reports the assets that don't match the project style: per value its `asset`, `field` (\"parts[2].color\"), "
        + "`rule` (palette, saturation, value, roughness, metalness, edgeWear, texelDensity, pixelsPerUnit, pixelGrid, paletteLock), "
        + "`severity` (info: small, the importer applies it anyway; warning; error: far off), a `message` naming the nearest palette "
        + "color or the range, the file's `value` and the `fix` style.apply writes. Excluded assets (the style's `exclude`) are listed "
        + "apart. `preset` checks against a preset without changing the project. Read-only."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> StyleCheckResult {
        let assets = try session.commands.require(session.assets, title)
        let style = try arguments.preset.map { name -> ProjectStyle in
            guard let preset = ProjectStylePreset(rawValue: name) else { throw CommandError.failed("Unknown style preset '\(name)'") }
            return preset.style
        }
        guard style != nil || assets.projectStyle() != nil else {
            throw CommandError.failed("\(title): the project has no style (style.set {preset} makes one; style.presets lists them)")
        }
        let minimum = try arguments.severity.map { name -> StyleIssue.Severity in
            guard let severity = StyleIssue.Severity(rawValue: name) else { throw CommandError.failed("severity is info, warning or error") }
            return severity
        } ?? .info
        let report = assets.styleCheck(paths: StyleApplyCommand.paths(arguments.path, arguments.paths), style: style)
        let issues = report.issues.filter { $0.severity >= minimum }
        let limit = max(arguments.limit ?? 100, 0)
        return StyleCheckResult(checked: report.checked, excluded: report.excluded, issues: Array(issues.prefix(limit)),
                                counts: report.counts, more: max(issues.count - limit, 0), summary: report.summary)
    }
}

/// What `style.apply` returns.
public struct StyleApplyResult: Codable, Equatable, Sendable {
    /// The files written.
    public var changed: [String]
    /// Values fixed.
    public var fixed: Int
    /// The fixes by asset ("parts[0].color: #cc3326 → #b23a30").
    public var fixes: [String: [String]]
    /// The check afterwards.
    public var remaining: Int
    public var summary: String
    /// Import warnings of the rewritten files.
    public var warnings: [String]
}

public enum StyleApplyCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// One asset (path under Assets/).
        public var path: String?
        /// Or several; neither: every styled asset.
        public var paths: [String]?
        /// Only these rules (palette, roughness, …; default all).
        public var rules: [String]?
        public init(path: String? = nil, paths: [String]? = nil, rules: [String]? = nil) {
            self.path = path
            self.paths = paths
            self.rules = rules
        }
    }

    public static let id: CommandID = "style.apply"
    public static let title = "Apply Project Style"
    public static let doc = "Fixes assets to match the project style: writes each style.check fix into its file (only that value; the "
        + "rest of the file stays) for one `path`, a list of `paths` or every styled asset, optionally only some `rules`, as one undo "
        + "step. Returns the files changed, the fixes and what the check still finds (excluded assets are left alone)."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> StyleApplyResult {
        let assets = try session.commands.require(session.assets, title)
        guard assets.projectStyle() != nil else { throw CommandError.failed("\(title): the project has no style (style.set first)") }
        let rules = try arguments.rules.map { names in
            try Set(names.map { name -> StyleIssue.Rule in
                guard let rule = StyleIssue.Rule(rawValue: name) else {
                    throw CommandError.failed("Unknown rule '\(name)'; use \(StyleIssue.Rule.allCases.map(\.rawValue).joined(separator: ", "))")
                }
                return rule
            })
        }
        let paths = paths(arguments.path, arguments.paths)
        let fixes = assets.styleFixes(paths: paths, rules: rules)
        var warnings: [String] = []
        if !fixes.isEmpty {
            let command = StyleFilesEditCommand(files: fixes.map { .init(path: $0.path, old: $0.old, new: $0.new) }, in: assets,
                                                label: fixes.count == 1 ? "Apply Style to \(fixes[0].path.split(separator: "/").last!)" : "Apply Style")
            guard session.perform(command) else { throw CommandError.failed("\(title): couldn't write the fixes") }
            warnings = command.warnings.value
        }
        let after = assets.styleCheck(paths: paths)
        return StyleApplyResult(
            changed: fixes.map(\.path), fixed: fixes.reduce(0) { $0 + $1.issues.count },
            fixes: Dictionary(uniqueKeysWithValues: fixes.map { fix in
                (fix.path, fix.issues.map { "\($0.field): \(describe($0.value)) → \(describe($0.fix))" })
            }),
            remaining: after.issues.count, summary: after.summary, warnings: warnings)
    }

    static func paths(_ path: String?, _ paths: [String]?) -> [String]? {
        let all = (path.map { [$0] } ?? []) + (paths ?? [])
        return all.isEmpty ? nil : all
    }

    private static func describe(_ value: JSONValue) -> String {
        guard let data = try? JSONEncoder().encode(value) else { return "?" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// A preset as `style.presets` lists it.
public struct StylePresetInfo: Codable, Equatable, Sendable {
    public var name: String
    public var summary: String
    public var style: ProjectStyle
}

public enum StylePresetsCommand: EditorCommand {
    public static let id: CommandID = "style.presets"
    public static let title = "Project Style Presets"
    public static let doc = "Lists the style presets (realistic, stylized: hand-painted, lowPoly: flat, pixelArt) with a summary and their "
        + "full style; style.set {preset} starts the project's style from one. Read-only."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> [StylePresetInfo] {
        ProjectStylePreset.allCases.map { StylePresetInfo(name: $0.rawValue, summary: $0.summary, style: $0.style) }
    }
}
