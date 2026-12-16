import EditorCore
import Engine
import Foundation

/// The keybind tools (ACRO_NEEDS 29): `input.bindings.get`, `input.bindings.set`, `input.bindings.reset`.
@MainActor
public enum EditorInputBindingsCommands {
    public static let all: [any EditorCommand.Type] = [
        InputBindingsGetCommand.self,
        InputBindingsSetCommand.self,
        InputBindingsResetCommand.self,
        GameSettingsGetCommand.self,
        GameSettingsSetCommand.self,
        GameMenuShowCommand.self,
    ]

    static let formatDoc = """
        The project's keymap is a .input file (default Assets/Input/default.input; without one games use the built-in \
        "mmo" map): `contexts` [{id, name, exclusive}] (gameplay, ui (menus, exclusive: only its actions fire while a \
        menu is open), vehicle), `categories` [{id, name}], `actions` [{id, name, category, context, primary, secondary, \
        gamepad, gamepadSecondary, keywords, pressMode}], `clickToMove`, `timing` and `layout`. An action with a `pressMode` \
        (hold or toggle: moveForward, cameraRotate, cameraTurn in the mmo map) lets players choose between holding its \
        input and pressing it once to turn it on and again to turn it off (Roadmap 5C); `timing` {holdTime, \
        doubleTapTime, repeatDelay, repeatInterval, reactionScale} sets long-press, double-tap and repeat times and how \
        much longer timed prompts wait (keybinds.wasHeld / wasDoubleTapped / wasRepeated); `layout` (standard, \
        oneHandedLeft, oneHandedRight) moves every binding to one side of the keyboard or pad (half-QWERTY mirrors, \
        Alt / Ctrl or LT / RT when the mirror is taken) for players who use one hand. A binding is text: modifiers (shift, ctrl, alt, cmd), \
        chord parts and the trigger joined with "+": "key.w", "shift+key.num1", "ctrl+key.f", "mouse.left+mouse.right", \
        "mouse.back", "shift+wheel.down", "pad.south", "pad.leftShoulder+pad.west", "axis.leftStickY+", "axis.rightTrigger+", \
        and on touch screens "touch.tap", "touch.swipeUp@right" (press, tap, doubleTap, longPress, swipeUp/Down/Left/Right, drag; \
        @ a region: full, left, right, top, bottom, topLeft… or "x,y,w,h" fractions of the screen) and "virtual.jump" (a .ui virtualButton). \
        Keys: a…z, num0…num9, f1…f12, space, enter, escape, tab, grave, minus, equal, numpad0…numpad9, home, end, pageUp, \
        pageDown, up, down, left, right, leftShift…; mouse: left, right, middle, back, forward; pad: south, east, west, \
        north, leftShoulder, rightShoulder, leftStickClick, rightStickClick, dpadUp/Down/Left/Right, start, back, guide. \
        Action bar buttons are "actionBar<1-5>.slot<1-12>": the gameplay HUD labels and casts them from these bindings. \
        Game code: world.gameUI?.keybinds.wasPressed("jump"); the keybind screen is uiLayout.new {preset: "keybinds"} \
        (world.gameUI?.showKeybinds() in code), the settings screen {preset: "settings"}.
        """
}

/// One action of a keymap as the tools show it.
public struct InputBindingInfo: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var category: String
    public var context: String
    public var primary: String?
    public var secondary: String?
    public var gamepad: String?
    public var gamepadSecondary: String?
    /// hold or toggle when players can choose (nil: always held).
    public var pressMode: KeybindPressMode?
    /// What the action bar / screen shows: short and long names of the primary (or first bound) binding.
    public var label: String
    public var longLabel: String
}

/// A keymap as the tools return it.
public struct InputBindingsResult: Codable, Equatable, Sendable {
    /// The .input file ("" when the project has none and the built-in map is shown).
    public var path: String
    /// "project" (the .input file) or "player" (the running game's map with the player's overrides).
    public var scope: String
    public var contexts: [KeybindContext]
    public var categories: [KeybindCategory]
    public var actions: [InputBindingInfo]
    public var clickToMove: Bool
    /// Long-press, double-tap and repeat times.
    public var timing: KeybindTiming
    /// standard, oneHandedLeft or oneHandedRight.
    public var layout: KeybindLayout
    /// Inputs bound twice in one context: "key.b: toggleBags.primary, jump.primary (gameplay)".
    public var conflicts: [String]
    /// The player's overrides (player scope).
    public var overrides: KeybindOverrides?
    /// Bindings changed by this call: "jump.primary: key.space → key.f".
    public var changes: [String]
    public var warnings: [String]

    init(_ map: KeybindMap, path: String, scope: String, overrides: KeybindOverrides? = nil, changes: [KeybindChange] = [],
         warnings: [String] = []) {
        self.path = path
        self.scope = scope
        contexts = map.contexts
        categories = map.categories
        actions = map.actions.map { action in
            let first = KeybindSlot.allCases.lazy.compactMap { action[$0] }.first
            return InputBindingInfo(id: action.id, name: action.name, category: action.category, context: action.context,
                                    primary: action.primary?.text, secondary: action.secondary?.text, gamepad: action.gamepad?.text,
                                    gamepadSecondary: action.gamepadSecondary?.text, pressMode: action.pressMode,
                                    label: first.map { KeybindNames.short($0) } ?? "",
                                    longLabel: first.map { KeybindNames.long($0) } ?? "")
        }
        clickToMove = map.clickToMove
        timing = map.timing
        layout = map.layout
        conflicts = map.conflicts.map { "\($0.keybind.text): \($0.refs.map(\.description).joined(separator: ", ")) (\($0.context))" }
        self.overrides = overrides
        self.changes = changes.map { "\($0.ref): \($0.old?.text ?? "unbound") → \($0.new?.text ?? "unbound")" }
        self.warnings = warnings
    }
}

/// One binding to change.
public struct InputBindingChange: Codable, Equatable, Sendable {
    /// The action id ("jump", "actionBar1.slot3").
    public var action: String
    /// primary (default), secondary, gamepad or gamepadSecondary.
    public var slot: KeybindSlot?
    /// The binding text ("shift+key.num1"); "" or omitted unbinds.
    public var binding: String?
    public init(action: String, slot: KeybindSlot? = nil, binding: String? = nil) {
        self.action = action
        self.slot = slot
        self.binding = binding
    }
}

extension EditorSession {
    /// The running game's keymap (play mode), if any.
    var playKeybinds: Keybinds? { isPlaying ? world.gameUI?.keybinds : nil }

    /// The project's keymap and its file path ("" when there is none: the built-in mmo map).
    func projectInputMap(path: String?, _ title: String) throws -> (KeybindMap, String) {
        guard let assets else { throw CommandError.failed("\(title): \(noProjectReason)") }
        if let id = assets.inputMapID(path: path), let filePath = assets.path(of: id) {
            guard let map = assets.inputMap(of: id) else { throw CommandError.failed("\(title): \(filePath) isn't a readable .input file") }
            return (map, filePath)
        }
        if let path { throw CommandError.failed("\(title): no .input file at \(path)") }
        return (.mmo, "")
    }

    /// Writes the project's keymap and points a running game at it. Returns the import's warnings.
    func writeProjectInputMap(_ map: KeybindMap, path: String, _ title: String) throws -> [String] {
        guard let assets else { throw CommandError.failed("\(title): \(noProjectReason)") }
        let target = path.isEmpty ? AssetDatabase.defaultInputMapPath : path
        let warnings: [String]
        do { warnings = try assets.writeInputMap(map, to: target) } catch { throw CommandError.failed("\(title): \(error)") }
        playKeybinds?.setDefaults(map)
        return warnings
    }
}

public enum InputBindingsGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The .input file (default: Input/default.input, else the first .input file).
        public var path: String?
        /// "project" (default) or "player" (the running game's map with the player's overrides; play mode).
        public var scope: String?
        public init(path: String? = nil, scope: String? = nil) {
            self.path = path
            self.scope = scope
        }
    }

    public static let id: CommandID = "input.bindings.get"
    public static let title = "Get Input Bindings"
    public static let doc = "Reads the keymap: contexts, categories, every action's four bindings with its HUD label, click-to-move, conflicts (an input bound twice in one context) and warnings (bindings a browser keeps, keyboard keys in gamepad slots). scope \"player\" reads the running game's map and the player's overrides. " + EditorInputBindingsCommands.formatDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InputBindingsResult {
        if arguments.scope == "player" {
            guard let keybinds = session.playKeybinds else { throw CommandError.failed("\(title): not playing (play.start first)") }
            return InputBindingsResult(keybinds.map, path: "", scope: "player", overrides: keybinds.overrides, warnings: keybinds.map.issues())
        }
        let (map, path) = try session.projectInputMap(path: arguments.path, title)
        var warnings = map.issues()
        if path.isEmpty { warnings.insert("the project has no .input file: games use the built-in mmo map (input.bindings.set or reset writes \(AssetDatabase.defaultInputMapPath))", at: 0) }
        return InputBindingsResult(map, path: path, scope: "project", warnings: warnings)
    }
}

public enum InputBindingsSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var path: String?
        /// "project" (default: the .input file, made from the mmo map when missing) or "player" (the running game's map; play mode).
        public var scope: String?
        /// Bindings to change, in order.
        public var bindings: [InputBindingChange]?
        /// What happens to other actions bound to the same input in the same context: unbindOther (default), swap, keepBoth, cancel.
        public var resolution: KeybindConflictResolution?
        /// Actions to add or replace (by id), with their bindings (project scope).
        public var actions: [KeybindAction]?
        /// Action ids to remove (project scope).
        public var removeActions: [String]?
        /// Categories to add or rename (by id; project scope).
        public var categories: [KeybindCategory]?
        public var clickToMove: Bool?
        /// Hold or toggle per action id (actions with a pressMode; in project scope any action, which then offers the choice).
        public var pressModes: [String: KeybindPressMode]?
        /// Long-press, double-tap and repeat times (clamped to sensible ranges).
        public var timing: KeybindTiming?
        /// standard, oneHandedLeft or oneHandedRight (player scope): moves every binding to one side, from the project's.
        public var layout: KeybindLayout?
        public init(path: String? = nil, scope: String? = nil, bindings: [InputBindingChange]? = nil,
                    resolution: KeybindConflictResolution? = nil, actions: [KeybindAction]? = nil, removeActions: [String]? = nil,
                    categories: [KeybindCategory]? = nil, clickToMove: Bool? = nil, pressModes: [String: KeybindPressMode]? = nil,
                    timing: KeybindTiming? = nil, layout: KeybindLayout? = nil) {
            self.pressModes = pressModes
            self.timing = timing
            self.layout = layout
            self.path = path
            self.scope = scope
            self.bindings = bindings
            self.resolution = resolution
            self.actions = actions
            self.removeActions = removeActions
            self.categories = categories
            self.clickToMove = clickToMove
        }
    }

    public static let id: CommandID = "input.bindings.set"
    public static let title = "Set Input Bindings"
    public static let doc = "Changes the keymap: `bindings` [{action, slot: primary|secondary|gamepad|gamepadSecondary, binding (\"\" unbinds)}] with `resolution` for inputs already bound in the same context (unbindOther, swap, keepBoth, cancel), `actions` to add or replace, `removeActions`, `categories`, `clickToMove`, `pressModes` {action: hold|toggle}, `timing` and `layout` (player scope). scope \"project\" (default) writes the .input file (Input/default.input from the mmo map when the project has none) and a running game follows it; scope \"player\" changes the running game's map as the keybind screen would (saved as the player's overrides). Returns the map, the changes, conflicts and warnings. " + EditorInputBindingsCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InputBindingsResult {
        let player = arguments.scope == "player"
        var map: KeybindMap
        var path = ""
        if player {
            guard let keybinds = session.playKeybinds else { throw CommandError.failed("\(title): not playing (play.start first)") }
            // A layout starts from the project's bindings, so it goes first.
            if let layout = arguments.layout { keybinds.applyLayout(layout) }
            map = keybinds.map
        } else {
            if arguments.layout != nil {
                throw CommandError.failed("\(title): layout is the player's choice (scope \"player\" while playing, or the accessibility settings screen)")
            }
            (map, path) = try session.projectInputMap(path: arguments.path, title)
            for category in arguments.categories ?? [] {
                if let i = map.categories.firstIndex(where: { $0.id == category.id }) { map.categories[i] = category } else { map.categories.append(category) }
            }
            for action in arguments.actions ?? [] {
                if let i = map.index(of: action.id) { map.actions[i] = action } else { map.actions.append(action) }
            }
            if let remove = arguments.removeActions { map.actions.removeAll { remove.contains($0.id) } }
        }
        if let clickToMove = arguments.clickToMove { map.clickToMove = clickToMove }
        for (action, mode) in (arguments.pressModes ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let i = map.index(of: action) else { throw CommandError.failed("\(title): no action '\(action)'") }
            if player, map.actions[i].pressMode == nil {
                throw CommandError.failed("\(title): '\(action)' has no hold-or-toggle choice (set its pressMode in the project first)")
            }
            map.actions[i].pressMode = mode
        }
        if let timing = arguments.timing { map.timing = timing.clamped }
        var changes: [KeybindChange] = []
        for change in arguments.bindings ?? [] {
            guard map.action(change.action) != nil else { throw CommandError.failed("\(title): no action '\(change.action)'") }
            var keybind: Keybind?
            if let text = change.binding, !text.isEmpty {
                guard let parsed = Keybind(text) else { throw CommandError.failed("\(title): '\(text)' isn't a binding (e.g. \"shift+key.num1\")") }
                keybind = parsed
            }
            changes += map.assign(keybind, to: KeybindRef(change.action, change.slot ?? .primary), resolution: arguments.resolution ?? .unbindOther)
        }
        if player, let keybinds = session.playKeybinds {
            keybinds.map = map
            return InputBindingsResult(map, path: "", scope: "player", overrides: keybinds.overrides, changes: changes, warnings: map.issues())
        }
        let warnings = try session.writeProjectInputMap(map, path: path, title)
        return InputBindingsResult(map, path: path.isEmpty ? AssetDatabase.defaultInputMapPath : path, scope: "project", changes: changes,
                                   warnings: warnings)
    }
}

public enum InputBindingsResetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var path: String?
        /// "project" (default) or "player".
        public var scope: String?
        /// Project scope: the map to start from, "mmo" (default) or "empty".
        public var preset: String?
        /// Only this action (back to the preset's bindings, or the project's for the player scope).
        public var action: String?
        public init(path: String? = nil, scope: String? = nil, preset: String? = nil, action: String? = nil) {
            self.path = path
            self.scope = scope
            self.preset = preset
            self.action = action
        }
    }

    public static let id: CommandID = "input.bindings.reset"
    public static let title = "Reset Input Bindings"
    public static let doc = "Resets the keymap. scope \"project\" (default) writes the .input file from `preset` (mmo: the World of Doug style map with about 60 actions; empty), or puts one `action` back to the preset's bindings. scope \"player\" drops the running game's player overrides (all, or one `action`), like the keybind screen's Reset All / Reset Action. " + EditorInputBindingsCommands.formatDoc
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InputBindingsResult {
        if arguments.scope == "player" {
            guard let keybinds = session.playKeybinds else { throw CommandError.failed("\(title): not playing (play.start first)") }
            keybinds.reset(arguments.action)
            return InputBindingsResult(keybinds.map, path: "", scope: "player", overrides: keybinds.overrides, warnings: keybinds.map.issues())
        }
        let name = arguments.preset ?? "mmo"
        guard let preset = KeybindMap.preset(name) else {
            throw CommandError.failed("\(title): unknown preset '\(name)' (one of \(KeybindMap.presetNames.joined(separator: ", ")))")
        }
        var (map, path) = try session.projectInputMap(path: arguments.path, title)
        if let action = arguments.action {
            guard map.action(action) != nil else { throw CommandError.failed("\(title): no action '\(action)'") }
            map.reset(action, to: preset)
        } else {
            map = preset
        }
        let warnings = try session.writeProjectInputMap(map, path: path, title)
        return InputBindingsResult(map, path: path.isEmpty ? AssetDatabase.defaultInputMapPath : path, scope: "project", warnings: warnings)
    }
}
