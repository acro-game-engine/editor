import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineCore
@testable import EngineAssets

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("EditorWindowTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

// window.new: another editor process; a project stays in the editor that has it open.
@MainActor @Suite(.serialized) struct EditorWindowTests {
    /// Runs `body` with window.new's process start recorded instead of run.
    private func withSpawnRecorded(_ body: (_ launched: () -> [[String]]) throws -> Void) rethrows {
        var launches: [[String]] = []
        let saved = EditorWindows.spawn
        EditorWindows.spawn = { executable, arguments in
            launches.append([executable.path] + arguments)
            return 4242
        }
        defer { EditorWindows.spawn = saved }
        try body { launches }
    }

    @Test func newWindowShowsTheLauncherByDefault() throws {
        try withSpawnRecorded { launched in
            let session = makeSession()
            let result = try session.commands.run(WindowNewCommand.self, .init())
            #expect(result.pid == 4242)
            #expect(launched().map { Array($0.dropFirst()) } == [["--launcher"]])
            #expect(result.command == launched().first)
        }
    }

    @Test func newWindowOpensAProject() throws {
        let root = temporaryDirectory().appendingPathComponent("Other")
        _ = try Project.create(at: root)
        try withSpawnRecorded { launched in
            let session = makeSession()
            _ = try session.commands.run(WindowNewCommand.self, .init(project: root.appendingPathComponent(Project.fileName).path))
            #expect(launched().map { Array($0.dropFirst()) } == [["--project", root.standardizedFileURL.path]])
        }
    }

    @Test func refusesAMissingProjectOrTheOneOpenHere() throws {
        let root = temporaryDirectory().appendingPathComponent("Here")
        _ = try Project.create(at: root)
        try withSpawnRecorded { launched in
            let session = makeSession()
            #expect(throws: CommandError.self) {
                try session.commands.run(WindowNewCommand.self, .init(project: root.deletingLastPathComponent().appendingPathComponent("Nope").path))
            }
            try session.commands.run(ProjectOpenCommand.self, .init(path: root.path))
            #expect(throws: CommandError.self) { try session.commands.run(WindowNewCommand.self, .init(project: root.path)) }
            #expect(launched().isEmpty)
        }
    }

    @Test func aStaleMCPFileDoesntHoldTheProject() throws {
        let root = temporaryDirectory().appendingPathComponent("Stale")
        _ = try Project.create(at: root)
        let library = root.appendingPathComponent(Project.libraryFolder)
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        // pid 1 is alive but serves no MCP there: not an editor holding the project.
        try Data(#"{"url":"http://127.0.0.1:1/mcp","token":"x","pid":1}"#.utf8).write(to: library.appendingPathComponent("mcp.json"))
        #expect(EditorWindows.openElsewhereReason(root) == nil)
        let session = makeSession()
        try session.commands.run(ProjectOpenCommand.self, .init(path: root.path))
        #expect(session.project != nil)
    }

    @Test func shortcutIsShiftCommandN() {
        let mac = EditorShortcuts(shortcutModifier: .command)
        #expect(mac.action(for: KeyEvent(key: .n, modifiers: [.command, .shift])) == .newWindow)
        #expect(mac.action(for: KeyEvent(key: .n, modifiers: .command)) == nil)
        #expect(mac.shortcutText(for: .newWindow) == "⇧⌘N")
        #expect(EditorShortcuts(shortcutModifier: .control).shortcutText(for: .newWindow) == "Ctrl+Shift+N")
    }
}

// The Linux app launcher's entry for the editor.
@Suite struct EditorDesktopEntryTests {
    @Test func entryStartsTheLauncherAndOffersNewWindow() {
        let text = EditorDesktopEntry.text(executable: "/opt/Acro 1.27/Editor", icon: "acro-editor")
        #expect(text.contains("Exec=\"/opt/Acro 1.27/Editor\" --launcher\n"))
        #expect(text.contains("Actions=new-window;"))
        #expect(text.contains("[Desktop Action new-window]\nName=New Window\n"))
        #expect(EditorDesktopEntry.quoted("/opt/acro/Editor") == "/opt/acro/Editor")
        #expect(EditorDesktopEntry.quoted("/a b/$x%") == #""/a b/\$x%%""#)
    }

    @Test func installWritesOnceAndAgainWhenTheEditorMoves() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("desktop-\(UUID().uuidString)")
        var icons = 0
        let icon = { icons += 1; return Data([1, 2, 3]) }
        #expect(try EditorDesktopEntry.install(executable: "/opt/a/Editor", dataHome: home, icon: icon))
        #expect(try !EditorDesktopEntry.install(executable: "/opt/a/Editor", dataHome: home, icon: icon))
        #expect(try EditorDesktopEntry.install(executable: "/opt/b/Editor", dataHome: home, icon: icon))
        #expect(icons == 2)
        let entry = try String(contentsOf: home.appendingPathComponent("applications/acro-editor.desktop"), encoding: .utf8)
        #expect(entry.contains("Exec=/opt/b/Editor --launcher"))
        #expect(FileManager.default.fileExists(atPath: home.appendingPathComponent("icons/hicolor/256x256/apps/acro-editor.png").path))
    }
}
