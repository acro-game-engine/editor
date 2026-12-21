import Engine
import Foundation

/// The editor in the Linux desktop's app launcher (GNOME, KDE…): a freedesktop.org desktop entry
/// in ~/.local/share/applications (`$XDG_DATA_HOME`), so Acro has an app icon to start, pin and
/// right-click for New Window (its `Actions`). The editor writes it on a windowed start, pointing
/// at itself, and rewrites it when it has moved (an update or another copy). macOS has the app
/// bundle and its Dock menu; Windows the installer's Start menu shortcut.
public enum EditorDesktopEntry {
    public static let fileName = "acro-editor.desktop"
    public static let iconName = "acro-editor"

    /// The entry's text for the editor at `executable`.
    public static func text(executable: String, icon: String) -> String {
        let exec = quoted(executable)
        return """
            [Desktop Entry]
            Type=Application
            Name=Acro Editor
            GenericName=Game Editor
            Comment=Make games with the Acro engine
            Exec=\(exec) --launcher
            Icon=\(icon)
            Terminal=false
            Categories=Development;IDE;Game;
            StartupWMClass=Editor
            Actions=new-window;

            [Desktop Action new-window]
            Name=New Window
            Exec=\(exec) --launcher

            """
    }

    /// An Exec argument, quoted when it needs it (the spec's reserved characters).
    static func quoted(_ argument: String) -> String {
        let reserved = CharacterSet(charactersIn: " \t\n\"'\\><~|&;$*?#()`=%")
        guard argument.rangeOfCharacter(from: reserved) != nil else { return argument }
        var escaped = ""
        for character in argument {
            if "\"`$\\".contains(character) { escaped.append("\\") }
            escaped.append(character)
        }
        return "\"" + escaped.replacingOccurrences(of: "%", with: "%%") + "\""
    }

    /// ~/.local/share (or `$XDG_DATA_HOME`).
    static func dataHome(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        if let home = environment["XDG_DATA_HOME"], home.hasPrefix("/") { return URL(fileURLWithPath: home) }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share")
    }

    /// Writes the entry (and its 256-pixel icon) under `dataHome` when it is missing or points
    /// elsewhere; returns whether it wrote. `ACRO_NO_DESKTOP_ENTRY=1` turns it off.
    @discardableResult
    public static func install(executable: String, dataHome: URL, icon: () -> Data) throws -> Bool {
        let applications = dataHome.appendingPathComponent("applications")
        let entryURL = applications.appendingPathComponent(fileName)
        let iconURL = dataHome.appendingPathComponent("icons/hicolor/256x256/apps/\(iconName).png")
        let wanted = text(executable: executable, icon: iconName)
        let fileManager = FileManager.default
        if (try? String(contentsOf: entryURL, encoding: .utf8)) == wanted, fileManager.fileExists(atPath: iconURL.path) { return false }
        try fileManager.createDirectory(at: iconURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try icon().write(to: iconURL, options: .atomic)
        try fileManager.createDirectory(at: applications, withIntermediateDirectories: true)
        try Data(wanted.utf8).write(to: entryURL, options: .atomic)
        return true
    }

    /// On Linux, for a windowed editor: keeps the entry current (quietly; a read-only home only
    /// logs). Elsewhere nothing.
    @MainActor
    static func installIfNeeded(log: EditorLog) {
        #if os(Linux)
        guard ProcessInfo.processInfo.environment["ACRO_NO_DESKTOP_ENTRY"] != "1" else { return }
        let executable = EditorWindows.executable.path
        // Not for a build inside a checkout's .build folder: that's a developer's, not an install.
        guard !executable.contains("/.build/") else { return }
        do {
            if try install(executable: executable, dataHome: dataHome(), icon: { EditorAppIcon.image(size: 256).pngData() }) {
                log.info("Added Acro to the desktop's app launcher (\(dataHome().path)/applications/\(fileName))")
            }
        } catch {
            log.warning("Couldn't add Acro to the app launcher: \(error)")
        }
        #endif
    }
}
