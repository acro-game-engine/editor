import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuilders2D
@testable import EditorBuildersAnimation
@testable import EditorBuildersLogic
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineText
@testable import EngineAssets
@testable import EngineUI

// Localization (roadmap 4C) as an agent uses it (strings.* tools, JSON in and out) and as a
// user does (the Strings tab). Keys start "loc4c." so they never meet another suite's.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("StringsToolsTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
@Suite struct StringsToolsTests {
    @MainActor private func project(_ folder: URL) throws -> EditorSession {
        let session = makeSession()
        try call(session, "project.new", ["path": folder.appendingPathComponent("Game").path])
        return session
    }

    @Test func newEditGetAndUndo() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = try project(folder)

        let created = try call(session, "strings.new", ["name": "menu", "folder": "Text", "languages": ["en", "fr", "ja"], "strings": [
            ["key": "loc4c.play", "comment": "Main menu", "values": ["en": "Play", "fr": "Jouer"]],
            ["key": "loc4c.items", "values": ["en": ["one": "{count} item", "other": "{count} items"]]],
        ]])
        #expect(created["path"] as? String == "Text/menu.strings")
        #expect(created["progress"] as? [String] == ["en: 2/2", "fr: 1/2", "ja: 0/2"])
        #expect((created["warnings"] as? [String])?.contains("ja: 2 strings aren't translated: 'loc4c.play', 'loc4c.items'") == true)
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(session.isStringsFile(id))

        let edited = try call(session, "strings.edit", ["path": "Text/menu.strings", "set": [
            "loc4c.play": ["ja": "プレイ"], "loc4c.items": ["fr": ["one": "{count} objet", "many": "{count} d'objets", "other": "{count} objets"]],
        ], "addLanguages": ["de"]])
        #expect(edited["progress"] as? [String] == ["en: 2/2", "fr: 2/2", "ja: 1/2", "de: 0/2"])
        let got = try call(session, "strings.get", ["path": "Text/menu.strings", "untranslatedIn": "ja"])
        let strings = ((got["table"] as? [String: Any])?["strings"] as? [[String: Any]])?.compactMap { $0["key"] as? String }
        #expect(strings == ["loc4c.items"])

        try call(session, "edit.undo")
        #expect(session.assets?.stringTableContents(of: id)?.entry("loc4c.play")?.values["ja"] == nil)
        #expect(throws: (any Error).self) { try call(session, "strings.edit", ["path": "Text/menu.strings", "removeLanguages": ["en"]]) }
        #expect(throws: (any Error).self) { try call(session, "strings.get", ["path": "Text/nothing.strings"]) }
    }

    @Test func csvExportAndImportForTranslators() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = try project(folder)
        try call(session, "strings.new", ["name": "ui", "languages": ["en", "fr"], "strings": [
            ["key": "loc4c.hint", "comment": "Tooltip, may wrap", "values": ["en": "Press \"E\", then\nhold", "fr": "Appuyez sur « E »"]],
            ["key": "loc4c.done", "values": ["en": "Done, finally"]],
        ]])
        let exported = try call(session, "strings.export", ["path": "ui.strings", "file": "Translations/ui.csv"])
        let csv = try #require(exported["csv"] as? String)
        #expect(csv.hasPrefix("key,comment,en,fr\n"))
        #expect(csv.contains("\"Press \"\"E\"\", then\nhold\""))
        #expect(csv.contains("\"Done, finally\""))
        #expect(exported["rows"] as? Int == 2)
        let csvURL = try #require(session.assets?.project.url(forAssetPath: "Translations/ui.csv"))
        let written = try String(contentsOf: csvURL, encoding: .utf8)
        #expect(written == csv)
        let missing = try call(session, "strings.export", ["path": "ui.strings", "untranslatedOnly": true])
        #expect((missing["csv"] as? String)?.contains("loc4c.hint") == false)

        // A translator fills in French and adds German (Windows line ends, a byte order mark, quoted newlines).
        let translated = "\u{FEFF}key,comment,en,fr,de\r\nloc4c.hint,,,,\"Drücke „E“,\r\ndann halten\"\r\nloc4c.done,,,\"Enfin, fini\",Endlich fertig\r\n"
        let imported = try call(session, "strings.import", ["path": "ui.strings", "csv": translated])
        #expect(imported["addedLanguages"] as? [String] == ["de"])
        #expect(imported["updatedCells"] as? Int == 3)
        let tableID = try #require(session.assets?.id(forPath: "ui.strings"))
        let table = try #require(session.assets?.stringTableContents(of: tableID))
        #expect(table.entry("loc4c.hint")?.values["fr"] == .text("Appuyez sur « E »"))  // the empty cell kept it
        #expect(table.entry("loc4c.hint")?.values["de"] == .text("Drücke „E“,\r\ndann halten"))
        #expect(table.entry("loc4c.done")?.values["fr"] == .text("Enfin, fini"))
        #expect(throws: (any Error).self) { try call(session, "strings.import", ["path": "ui.strings", "csv": "key,en\n\"never closed"]) }
    }

    @Test func checkFindsMissingAndUntranslatedKeysAcrossBuilders() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = try project(folder)
        try call(session, "strings.new", ["name": "game", "languages": ["en", "fr"], "strings": [
            ["key": "loc4c.hello", "values": ["en": "Hello", "fr": "Bonjour"]],
            ["key": "loc4c.play", "values": ["en": "Play"]],
            ["key": "loc4c.unused", "values": ["en": "Unused"]],
        ]])
        try call(session, "dialogue.new", ["name": "talk", "empty": true])
        try call(session, "dialogue.edit", ["path": "talk.dialogue", "addNodes": [
            ["id": "a", "type": "line", "text": "Hello", "key": "loc4c.hello"], ["id": "b", "type": "line", "text": "Bye", "key": "loc4c.bye"]]])
        try call(session, "uiLayout.new", ["name": "menu", "preset": "empty", "widgets": [
            ["id": "play", "type": "button", "text": "Play", "textKey": "loc4c.play"]]])
        let timeline = try call(session, "timeline.new", ["name": "intro"])
        _ = timeline
        try call(session, "timeline.edit", ["path": "intro.timeline", "addTracks": [
            ["id": "subs", "kind": "subtitle", "keys": [["time": 0, "text": "Wake up", "key": "loc4c.wake"]]]]])

        let check = try call(session, "strings.check")
        #expect(check["missingKeys"] as? [String] == ["loc4c.bye", "loc4c.wake"])
        #expect((check["untranslated"] as? [String: [String]])?["fr"] == ["loc4c.play"])
        #expect(check["unusedKeys"] as? [String] == ["loc4c.unused"])
        let paths = (check["files"] as? [[String: Any]])?.compactMap { $0["path"] as? String } ?? []
        #expect(paths.contains("talk.dialogue") && paths.contains("menu.ui") && paths.contains("intro.timeline"))
        // The builders' own results carry the same warnings.
        let dialogue = try call(session, "dialogue.get", ["path": "talk.dialogue"])
        #expect((dialogue["warnings"] as? [String])?.contains("localization: no string table has the key 'loc4c.bye' (the text written here shows)") == true)
        let layout = try call(session, "uiLayout.get", ["path": "menu.ui"])
        #expect((layout["warnings"] as? [String])?.contains("localization: 1 key isn't translated into fr: 'loc4c.play'") == true)
    }

    @Test func examplesPreviewAndLanguage() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = try project(folder)
        let list = try JSONSerialization.jsonObject(with: session.commands.run("strings.examples", json: Data("{}".utf8))) as? [[String: Any]]
        #expect(list?.compactMap { $0["name"] as? String } == ["menu", "plurals", "dialogue"])
        let created = try call(session, "strings.new", ["name": "plurals", "example": "plurals"])
        #expect((created["warnings"] as? [String])?.contains { $0.contains("plural lacks") } == false)

        let preview = try call(session, "strings.preview", ["path": "plurals.strings", "count": 3, "languages": ["fr", "ru", "ja"]])
        let image = try #require(preview["image"] as? [String: Any])
        #expect(image["mimeType"] as? String == "image/png")
        #expect((image["width"] as? Int ?? 0) == StringsPreviewCommand.keyWidth + 4 * StringsPreviewCommand.columnWidth)
        let rows = try #require(preview["rows"] as? [String: [String: String]])
        #expect(rows["inventory.items"]?["ru"] == "3 предмета")
        #expect(rows["inventory.items"]?["fr"] == "3 objets")
        #expect(rows["quest.enemiesLeft"]?["ja"] == "残りの敵：3")
        // The PNG has text drawn on it (not one flat color).
        let data = try #require((image["data"] as? String).flatMap { Data(base64Encoded: $0) })
        let decoded = try ImageDecoder.decode(data)
        #expect(Set(stride(from: 0, to: decoded.pixels.count, by: 4 * 97).map { decoded.pixels[$0] }).count > 4)

        let language = try call(session, "strings.language", ["language": "fr"])
        #expect(language["language"] as? String == "fr")
        #expect(Localization.current.text("inventory.items", count: 1) == "1 objet")
        #expect(throws: (any Error).self) { try call(session, "strings.language", ["language": "not a language"]) }
        try call(session, "strings.language", ["language": "system"])
    }

    @Test func workspaceEditsCellsLanguagesAndFollowsUndo() throws {
        let folder = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = try project(folder)
        let created = try call(session, "strings.new", ["name": "menu", "example": "menu"])
        let id = try #require((created["asset"] as? String).flatMap { AssetID($0) })
        #expect(EditorBuilderRegistry.module(forFile: id, in: session)?.panelID == EditorLayout.stringsBuilder)

        let workspace = StringsWorkspace(session: session)
        #expect(workspace.open(id))
        workspace.update()
        #expect(workspace.shownKeys == ["menu.play", "menu.options", "menu.quit", "menu.welcome"])
        #expect(workspace.view.descendant(named: "stringsCell.menu.play.ja") != nil)

        workspace.setText(key: "menu.play", language: "de", text: "Los geht's")
        workspace.update()
        #expect(session.assets?.stringTableContents(of: id)?.entry("menu.play")?.values["de"] == .text("Los geht's"))
        workspace.addKey()
        workspace.update()
        #expect(workspace.table.strings.count == 5)
        #expect(workspace.selectedKey == "menu.new")

        try call(session, "edit.undo")
        workspace.update()
        #expect(workspace.table.strings.count == 4)

        // Filtering and the Untranslated toggle.
        try call(session, "strings.edit", ["path": "menu.strings", "addLanguages": ["it"], "set": ["menu.play": ["it": "Gioca"]]])
        workspace.update()
        (workspace.view.descendant(named: "stringsUntranslatedOnly") as? Checkbox)?.onChange?(true)
        workspace.update()
        #expect(workspace.shownKeys == ["menu.options", "menu.quit", "menu.welcome"])
        (workspace.view.descendant(named: "stringsFilter") as? TextField)?.onChange?("welcome")
        workspace.update()
        #expect(workspace.shownKeys == ["menu.welcome"])

        // Open routes to the tab.
        var opened: (AssetID, String?)?
        session.onOpenStrings = { opened = ($0, $1) }
        try call(session, "strings.open", ["path": "menu.strings", "language": "fr"])
        #expect(opened?.0 == id && opened?.1 == "fr")
    }
}
