import Engine
import EngineMCP
import Foundation

// More editor windows (window.new: the View menu's New Window, Cmd/Ctrl+Shift+N). Each window is
// its own editor process, started from this one's executable, so windows are as independent as
// separate launches: their own project, undo, Play and MCP server (on the next free port).
//
// A project is open in at most one editor: its Library/mcp.json names the editor that has it
// (pid, address and token, written when the editor's MCP server starts). Opening it elsewhere
// (window.new with a project, or project.open) is refused while that editor is alive and answers.

/// Starting editor windows, and finding the editor that already has a project open.
@MainActor
public enum EditorWindows {
    /// Starts a process (tests replace it: they don't open windows). Returns its process id.
    static var spawn: (_ executable: URL, _ arguments: [String]) throws -> Int32 = { executable, arguments in
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process.processIdentifier
    }

    /// This editor's executable (inside Acro Editor.app on macOS).
    static var executable: URL {
        (Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])).resolvingSymlinksInPath()
    }

    /// The command-line arguments of a new window: the project, or the launcher (never the
    /// last project, which the launcher would otherwise reopen).
    nonisolated static func launchArguments(project: String?) -> [String] {
        if let project { return ["--project", project] }
        return ["--launcher"]
    }

    /// The project folder `path` names: the folder itself, or its Project.json.
    nonisolated static func projectRoot(_ path: URL) -> URL {
        let url = path.standardizedFileURL
        return url.lastPathComponent == Project.fileName ? url.deletingLastPathComponent() : url
    }

    /// Another running editor that has the project at `root` open (its MCP server is alive and
    /// answers), or nil. This editor doesn't count.
    nonisolated static func otherEditor(holding root: URL) -> MCPConfigFile? {
        let config = projectRoot(root).appendingPathComponent(Project.libraryFolder).appendingPathComponent("mcp.json")
        guard FileManager.default.fileExists(atPath: config.path),
              let host = MCPStdioRelay.liveHost(configAt: config),
              host.pid != ProcessInfo.processInfo.processIdentifier else { return nil }
        return host
    }

    /// Why the project at `root` can't be opened here, or nil.
    nonisolated static func openElsewhereReason(_ root: URL) -> String? {
        otherEditor(holding: root).map { "\(root.lastPathComponent) is open in another editor window (process \($0.pid)); switch to that window" }
    }
}

/// What window.new started.
public struct WindowNewResult: Codable, Equatable, Sendable {
    /// The new editor's process id.
    public var pid: Int32
    /// Its executable and arguments.
    public var command: [String]
}

public enum WindowNewCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The project to open in it: a folder, its Project.json, or a recent project's name.
        /// Default: none, so the new window shows the launcher (recent projects, new project).
        public var project: String?
        public init(project: String? = nil) { self.project = project }
    }

    public static let id: CommandID = .newWindow
    public static let title = "New Window"
    public static let doc = """
        Opens another editor window: a separate editor process with its own project, undo history, Play \
        and MCP server (on the next free port; its Library/mcp.json says where). With `project` it opens \
        that project, else the launcher. A project open in another editor window is refused: switch to that \
        window. Returns the new editor's process id.
        """
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> WindowNewResult {
        var project: String?
        if let requested = arguments.project {
            let url = session.resolvedFileURL(forPath: ProjectOpenCommand.resolvedPath(requested, in: session))
            let root = EditorWindows.projectRoot(url)
            guard FileManager.default.fileExists(atPath: root.appendingPathComponent(Project.fileName).path) else {
                throw CommandError.failed("no project at \(root.path) (no \(Project.fileName))")
            }
            if let project = session.project, project.root.standardizedFileURL == root {
                throw CommandError.failed("\(root.lastPathComponent) is open in this window")
            }
            if let reason = EditorWindows.openElsewhereReason(root) {
                throw CommandError.failed(reason)
            }
            project = root.path
        }
        let executable = EditorWindows.executable
        let launch = EditorWindows.launchArguments(project: project)
        let pid: Int32
        do {
            pid = try EditorWindows.spawn(executable, launch)
        } catch {
            throw CommandError.failed("couldn't start \(executable.path): \(error)")
        }
        session.log.info("\(title): started an editor (process \(pid))\(project.map { " on \($0)" } ?? "")")
        return WindowNewResult(pid: pid, command: [executable.path] + launch)
    }
}
