import EditorCore
import Engine
import Foundation

// The player's settings and the game's menus in play mode (Roadmap 5C): `gameSettings.get`,
// `gameSettings.set` and `gameMenu.show`, so agents can check subtitles, captions, the colorblind
// filter, high contrast and the menus as a player would see them (view.screenshot {source: "game"}).

/// The running game's settings as the tools return them.
public struct GameSettingsResult: Codable, Equatable, Sendable {
    public var settings: GameSettings
    /// Where they are saved ("" when the game doesn't save them).
    public var file: String
    /// The menus and settings screens open now: "mainMenu", "pauseMenu", "saveSlots", "settings", "graphicsSettings", "keybinds"…
    public var open: [String]
    /// The subtitle and caption lines on screen now ("Guard: Halt.", "[Door creaks] →").
    public var subtitles: [String]
}

extension EditorSession {
    /// The running game's UI layer (play mode).
    var playGameUI: GameUILayer? { isPlaying ? world.gameUI : nil }
}

@MainActor
func gameSettingsResult(_ layer: GameUILayer) -> GameSettingsResult {
    var open: [String] = []
    if layer.menuController.mainMenu != nil { open.append("mainMenu") }
    if layer.menuController.pauseMenu != nil { open.append("pauseMenu") }
    if layer.menuController.saveSlots != nil { open.append("saveSlots") }
    if let screen = layer.settingsScreen { open.append(screen.page) }
    if layer.keybindSettings != nil { open.append("keybinds") }
    let lines = layer.subtitles.lines.map { line -> String in
        let text = line.speaker.isEmpty ? line.text : "\(line.speaker): \(line.text)"
        guard let direction = line.direction else { return text }
        return direction < 0 ? "← " + text : text + " →"
    }
    return GameSettingsResult(settings: layer.settings, file: layer.settingsStore?.url.path ?? "", open: open, subtitles: lines)
}

public enum GameSettingsGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public static let id: CommandID = "gameSettings.get"
    public static let title = "Get Game Settings"
    public static let doc = """
        Reads the running game's player settings (play mode): uiScale, the four volumes, quality, renderScale, vsync, \
        brightness, mouse sensitivity, invertY, clickToMove, subtitles, captions, subtitleSize, subtitleBackground, \
        speakerColors, subtitleDuration, colorblind (none, protanopia, deuteranopia, tritanopia), colorblindStrength and \
        highContrast; the file they are saved in; the menus and settings screens open; and the subtitle and caption \
        lines on screen. Change them with gameSettings.set; the keymap's hold-or-toggle, timing and one-handed layout \
        are input.bindings.set {scope: "player"}.
        """
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.playGameUI != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { "not playing (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> GameSettingsResult {
        guard let layer = session.playGameUI else { throw CommandError.failed("\(title): not playing (play.start first)") }
        return gameSettingsResult(layer)
    }
}

public enum GameSettingsSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Settings to change by name (the keys gameSettings.get returns): {"colorblind": "deuteranopia", "subtitleSize": 1.5}.
        public var settings: [String: JSONValue]?
        /// Back to the defaults first.
        public var reset: Bool?
        /// Save them where the game keeps them (default true).
        public var save: Bool?
        public init(settings: [String: JSONValue]? = nil, reset: Bool? = nil, save: Bool? = nil) {
            self.settings = settings
            self.reset = reset
            self.save = save
        }
    }

    public static let id: CommandID = "gameSettings.set"
    public static let title = "Set Game Settings"
    public static let doc = """
        Changes the running game's player settings (play mode) as the settings screens would, and applies them at once: \
        `settings` {name: value} with the names gameSettings.get returns (colorblind takes a mode name; numbers are \
        clamped to the screens' ranges), `reset` back to the defaults first, `save` (default true) to the player's \
        settings file. Subtitles and captions, subtitle size / background / speaker colors / duration, the colorblind \
        filter and brightness, high contrast, the UI scale, volumes and the graphics options all take effect on the \
        next frame. Returns the settings as gameSettings.get does.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.playGameUI != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { "not playing (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> GameSettingsResult {
        guard let layer = session.playGameUI else { throw CommandError.failed("\(title): not playing (play.start first)") }
        var settings = arguments.reset == true ? GameSettings() : layer.settings
        if let changes = arguments.settings, !changes.isEmpty {
            // Through JSON, so every field takes the names and types the file uses.
            var object = try JSONSerialization.jsonObject(with: AssetJSON.encoder().encode(settings)) as? [String: Any] ?? [:]
            for (key, value) in changes {
                guard object[key] != nil || GameSettings.fieldNames.contains(key) else {
                    throw CommandError.failed("\(title): no setting '\(key)' (one of \(GameSettings.fieldNames.joined(separator: ", ")))")
                }
                object[key] = try JSONSerialization.jsonObject(with: AssetJSON.encoder().encode(value), options: .fragmentsAllowed)
            }
            do {
                settings = try AssetJSON.decoder().decode(GameSettings.self, from: JSONSerialization.data(withJSONObject: object))
            } catch {
                throw CommandError.failed("\(title): \(error)")
            }
        }
        layer.applySettings(settings.clamped)
        if arguments.save ?? true, let store = layer.settingsStore {
            store.values = layer.settings
            do { try store.save() } catch { throw CommandError.failed("\(title): couldn't save: \(error)") }
        }
        layer.settingsScreen?.refresh()
        return gameSettingsResult(layer)
    }
}

public enum GameMenuShowCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// mainMenu, pauseMenu, load, save, settings, graphicsSettings, audioSettings, accessibility, keybinds, or close (everything; the pause menu resumes).
        public var menu: String
        public init(menu: String) { self.menu = menu }
    }

    public static let id: CommandID = "gameMenu.show"
    public static let title = "Show Game Menu"
    public static let doc = """
        Opens one of the running game's menus (play mode), as the game or the player would: mainMenu, pauseMenu (game \
        time stops), load / save (the save-slot screen), settings, graphicsSettings, audioSettings, accessibility, \
        keybinds; or close (closes them all and resumes). The menus are the engine's presets (uiLayout.new {preset: \
        "mainMenu"} and the others make editable copies) in the project's UI style. Returns what is open and the \
        settings, as gameSettings.get. Look at them with view.screenshot {source: "game"}.
        """
    public static func isAvailable(in session: EditorSession) -> Bool { session.playGameUI != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { "not playing (play.start first)" }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> GameSettingsResult {
        guard let layer = session.playGameUI else { throw CommandError.failed("\(title): not playing (play.start first)") }
        switch arguments.menu {
        case "mainMenu": layer.showMainMenu()
        case "pauseMenu": layer.showPauseMenu()
        case "load": layer.showSaveSlots(saving: false)
        case "save": layer.showSaveSlots(saving: true)
        case "settings", "graphicsSettings", "audioSettings", "accessibility": layer.showSettings(page: arguments.menu)
        case "keybinds": layer.showKeybinds()
        case "close":
            layer.keybindSettings?.close()
            layer.settingsScreen?.close()
            layer.menuController.closeSaveSlots()
            layer.resume()
            layer.hideMainMenu()
        default:
            throw CommandError.failed("\(title): unknown menu '\(arguments.menu)' (mainMenu, pauseMenu, load, save, settings, graphicsSettings, audioSettings, accessibility, keybinds, close)")
        }
        return gameSettingsResult(layer)
    }
}
