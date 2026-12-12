import Engine
import Foundation

// Lobby tools (Roadmap 8B): try a session game's lobby flow with several simulated players in the
// editor, the way network play tries replication. The players talk to a `LobbyServer` over a
// loopback network (`LoopbackLobbyService`, the rendezvous server's lobby logic), so ready states,
// chat, host settings, the match start and host migration behave as they will online. Each tool
// call runs simulated time until things settle. In play mode player 1's lobby is the game's
// `world.lobby`, so the scene's lobby Visual Script nodes and the lobby screen see it.
//
// ```
// lobby.start {players: 3, maxMembers: 4}             // player 1 creates, the others join by code
// lobby.act {player: 2, action: "ready"}
// lobby.act {player: 1, action: "sessionData", key: "round", value: "2"}
// lobby.act {player: 1, action: "start", value: "127.0.0.1:7777"}
// lobby.act {player: 1, action: "leave"}              // host migration: player 2 or 3 hosts
// lobby.state                                         // each player's view, events, the server's numbers
// lobby.stop
// ```

@MainActor
public enum EditorLobbyCommands {
    public static let all: [any EditorCommand.Type] = [LobbyStartCommand.self, LobbyActCommand.self, LobbyStateCommand.self, LobbyStopCommand.self]
}

/// The simulated players of the lobby tools.
@MainActor
final class EditorLobbySimulation {
    let service: LoopbackLobbyService
    var players: [Lobby] = []
    /// Recent events per player, as text (the last 30).
    var events: [[String]] = []

    init(seed: UInt64) {
        var options = LobbyServer.Options()
        options.seed = seed
        service = LoopbackLobbyService(options: options)
    }

    /// Runs `seconds` of simulated time (20 steps a second).
    func run(seconds: Double = 1) {
        for _ in 0..<max(1, Int(seconds * 20)) {
            service.update(dt: 0.05)
            for (i, lobby) in players.enumerated() {
                for event in lobby.update(dt: 0.05) {
                    events[i].append(Self.describe(event, in: lobby))
                }
                if events[i].count > 30 { events[i].removeFirst(events[i].count - 30) }
            }
        }
    }

    static func describe(_ event: LobbyEvent, in lobby: Lobby) -> String {
        func name(_ id: UInt64) -> String { lobby.state?.member(id)?.name ?? String(id) }
        switch event {
        case .entered(let state): return "entered \(state.code)"
        case .memberJoined(let member): return "joined \(member.name)"
        case .memberLeft(let member, let reason): return "left \(member.name) (\(reason.rawValue))"
        case .readyChanged(let member, let ready): return "\(name(member)) \(ready ? "ready" : "not ready")"
        case .memberDataChanged(let member): return "member data \(name(member))"
        case .settingsChanged: return "settings changed"
        case .sessionDataChanged: return "session data changed"
        case .chat(let line): return "chat \(line.name): \(line.text)"
        case .hostChanged(_, let new): return "host is now \(name(new))"
        case .matchStarted(let match): return "match \(match.address) (epoch \(match.epoch))"
        case .left(let reason): return "out (\(reason.rawValue))"
        case .failed(let error): return "failed: \(error.rawValue)"
        case .list(let lobbies): return "list \(lobbies.map(\.code).joined(separator: ","))"
        case .invited(let code, let from): return "invited to \(code) by \(from)"
        }
    }

    struct Entry {
        weak var session: EditorSession?
        let simulation: EditorLobbySimulation
    }
    static var entries: [ObjectIdentifier: Entry] = [:]

    static func of(_ session: EditorSession) -> EditorLobbySimulation? {
        guard let entry = entries[ObjectIdentifier(session)], entry.session === session else { return nil }
        return entry.simulation
    }

    static func set(_ simulation: EditorLobbySimulation?, for session: EditorSession) {
        entries = entries.filter { $0.value.session != nil }
        entries[ObjectIdentifier(session)] = simulation.map { Entry(session: session, simulation: $0) }
    }
}

/// One simulated player as the lobby tools report it.
public struct LobbyPlayerState: Codable, Equatable, Sendable {
    public var player: Int
    public var name: String
    public var inLobby: Bool
    public var isHost: Bool
    public var memberID: String?
    /// The latest events, oldest first.
    public var events: [String]
}

/// What the lobby tools return.
public struct LobbyToolResult: Codable, Equatable, Sendable {
    public var active: Bool
    /// The lobby as player 1 (or the first player in one) sees it.
    public var code: String?
    public var name: String?
    public var phase: String?
    public var host: String?
    /// Members in join order: name, ready, host.
    public var members: [String]
    public var settings: LobbySettings?
    public var sessionData: [String: String]
    public var match: LobbyMatch?
    public var chat: [String]
    public var players: [LobbyPlayerState]
    public var hostMigrations: Int
    public var lobbies: Int

    static let inactive = LobbyToolResult(active: false, members: [], sessionData: [:], chat: [], players: [], hostMigrations: 0, lobbies: 0)

    @MainActor
    init(_ simulation: EditorLobbySimulation) {
        let viewer = simulation.players.first { $0.state != nil }
        let state = viewer?.state
        self.init(active: true, code: state?.code, name: state?.settings.name, phase: state?.phase.rawValue, host: state?.host?.name,
                  members: state?.members.map { member in
                      member.name + (member.id == state?.hostID ? " (host)" : "") + (member.isReady ? " ready" : "")
                  } ?? [],
                  settings: state?.settings, sessionData: state?.sessionData ?? [:], match: state?.match,
                  chat: state?.chat.map { "\($0.name): \($0.text)" } ?? [],
                  players: simulation.players.enumerated().map { i, lobby in
                      LobbyPlayerState(player: i + 1, name: lobby.playerName, inLobby: lobby.isInLobby, isHost: lobby.isHost,
                                       memberID: lobby.localMemberID.map { String($0) }, events: simulation.events[i])
                  },
                  hostMigrations: simulation.service.server.stats.hostMigrations, lobbies: simulation.service.server.lobbies.count)
    }

    init(active: Bool, code: String? = nil, name: String? = nil, phase: String? = nil, host: String? = nil, members: [String],
         settings: LobbySettings? = nil, sessionData: [String: String], match: LobbyMatch? = nil, chat: [String],
         players: [LobbyPlayerState], hostMigrations: Int, lobbies: Int) {
        self.active = active
        self.code = code
        self.name = name
        self.phase = phase
        self.host = host
        self.members = members
        self.settings = settings
        self.sessionData = sessionData
        self.match = match
        self.chat = chat
        self.players = players
        self.hostMigrations = hostMigrations
        self.lobbies = lobbies
    }
}

private let notStarted = "no simulated lobby (lobby.start first)"

public enum LobbyStartCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Simulated players (1-8, default 2): player 1 creates the lobby, the others join by its code.
        public var players: Int?
        /// Their names (default "Player 1", "Player 2"…).
        public var names: [String]?
        /// The lobby's settings (default: "Lobby", 8 members).
        public var name: String?
        public var maxMembers: Int?
        public var mode: String?
        public var isPublic: Bool?
        public init(players: Int? = nil, names: [String]? = nil, name: String? = nil, maxMembers: Int? = nil, mode: String? = nil,
                    isPublic: Bool? = nil) {
            self.players = players
            self.names = names
            self.name = name
            self.maxMembers = maxMembers
            self.mode = mode
            self.isPublic = isPublic
        }
    }

    public static let id: CommandID = "lobby.start"
    public static let title = "Start Lobby Simulation"
    public static let doc = "Simulates a session game's lobby with `players` local players (1-8, default 2) on a loopback lobby service: "
        + "player 1 creates it (`name`, `maxMembers`, `mode`, `isPublic`) and the others join by its code. Replaces a running simulation. "
        + "In play mode player 1's lobby is the game's `world.lobby` (lobby Visual Script nodes, the lobby screen). Then lobby.act and lobby.state."
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LobbyToolResult {
        let count = arguments.players ?? 2
        guard (1...8).contains(count) else { throw CommandError.failed("`players` must be between 1 and 8") }
        let simulation = EditorLobbySimulation(seed: 8)
        for i in 0..<count {
            let name = arguments.names?.indices.contains(i) == true ? arguments.names![i] : "Player \(i + 1)"
            simulation.players.append(simulation.service.makeLobby(playerName: name))
            simulation.events.append([])
        }
        var settings = LobbySettings()
        if let name = arguments.name { settings.name = name }
        if let maxMembers = arguments.maxMembers { settings.maxMembers = maxMembers }
        if let mode = arguments.mode { settings.mode = mode }
        settings.isPublic = arguments.isPublic ?? false
        simulation.players[0].create(settings)
        simulation.run(seconds: 0.5)
        guard let code = simulation.players[0].code else { throw CommandError.failed("the lobby wasn't created") }
        for player in simulation.players.dropFirst() {
            player.join(code: code)
            simulation.run(seconds: 0.3)
        }
        simulation.run()
        EditorLobbySimulation.set(simulation, for: session)
        if session.isPlaying { session.world.lobby = simulation.players[0] }
        return LobbyToolResult(simulation)
    }
}

public enum LobbyActCommand: EditorCommand {
    public enum Action: String, Codable, Sendable, CaseIterable {
        case ready, unready, chat, leave, join, create, start, kick, setting, sessionData, memberData, list
    }

    public struct Arguments: Codable, Equatable, Sendable {
        /// The player acting (1-based).
        public var player: Int
        public var action: Action
        /// chat: the line; start: the match address (default 127.0.0.1:7777); join: the code (default the lobby's);
        /// setting / sessionData / memberData: the value (empty removes session data).
        public var value: String?
        /// setting / sessionData / memberData: the key.
        public var key: String?
        /// kick: the player to remove (1-based).
        public var target: Int?
        /// Simulated seconds to run afterwards (default 1).
        public var seconds: Double?
        public init(player: Int, action: Action, value: String? = nil, key: String? = nil, target: Int? = nil, seconds: Double? = nil) {
            self.player = player
            self.action = action
            self.value = value
            self.key = key
            self.target = target
            self.seconds = seconds
        }
    }

    public static let id: CommandID = "lobby.act"
    public static let title = "Lobby Action"
    public static let doc = "Makes simulated `player` (1-based) act in the lobby: ready, unready, chat (`value`), leave (the host leaving "
        + "migrates the host), join (`value`: a code, default the lobby's), create, start (host: `value` the match address), kick "
        + "(host: `target` player), setting / sessionData / memberData (`key`, `value`), list (public lobbies). Then runs `seconds` "
        + "(default 1) of simulated time and returns the lobby. Host-only actions by a member fail as they would in the game (see the player's events)."
    public static func isAvailable(in session: EditorSession) -> Bool { EditorLobbySimulation.of(session) != nil }
    public static func unavailableReason(in session: EditorSession) -> String? { notStarted }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> LobbyToolResult {
        guard let simulation = EditorLobbySimulation.of(session) else { throw CommandError.failed(notStarted) }
        guard simulation.players.indices.contains(arguments.player - 1) else {
            throw CommandError.failed("`player` must be between 1 and \(simulation.players.count)")
        }
        let lobby = simulation.players[arguments.player - 1]
        func key() throws -> String {
            guard let key = arguments.key, !key.isEmpty else { throw CommandError.failed("`\(arguments.action.rawValue)` needs `key`") }
            return key
        }
        switch arguments.action {
        case .ready: lobby.setReady(true)
        case .unready: lobby.setReady(false)
        case .chat: lobby.sendChat(arguments.value ?? "")
        case .leave: lobby.leave()
        case .join:
            guard let code = arguments.value ?? simulation.players.first(where: { $0.code != nil })?.code else {
                throw CommandError.failed("no lobby to join: give `value` (a code)")
            }
            lobby.join(code: code)
        case .create: lobby.create()
        case .start: lobby.startMatch(address: arguments.value ?? "127.0.0.1:7777")
        case .kick:
            guard let target = arguments.target, simulation.players.indices.contains(target - 1),
                  let member = simulation.players[target - 1].localMemberID else { throw CommandError.failed("`target` isn't a player in the lobby") }
            lobby.kick(member)
        case .setting:
            guard var settings = lobby.state?.settings else { throw CommandError.failed("player \(arguments.player) isn't in a lobby") }
            settings.data[try key()] = arguments.value ?? ""
            lobby.updateSettings(settings)
        case .sessionData:
            let value = arguments.value ?? ""
            lobby.setSessionData(try key(), value.isEmpty ? nil : value)
        case .memberData:
            lobby.setMemberData(try key(), arguments.value ?? "")
        case .list:
            lobby.requestList()
        }
        simulation.run(seconds: min(max(arguments.seconds ?? 1, 0.05), 30))
        return LobbyToolResult(simulation)
    }
}

public enum LobbyStateCommand: EditorCommand {
    public static let id: CommandID = "lobby.state"
    public static let title = "Lobby State"
    public static let doc = "The simulated lobby: code, phase, host, members (ready, host), settings, session data, the match, chat, "
        + "each player's view and recent events, and the service's lobby count and host migrations. `active` false without lobby.start."
    public static let isReadOnly = true
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> LobbyToolResult {
        EditorLobbySimulation.of(session).map(LobbyToolResult.init) ?? .inactive
    }
}

public enum LobbyStopCommand: EditorCommand {
    public static let id: CommandID = "lobby.stop"
    public static let title = "Stop Lobby Simulation"
    public static let doc = "Ends the lobby simulation (and clears the game's `world.lobby` in play mode when it was the simulation's)."
    public static func run(_ arguments: NoArguments, in session: EditorSession) throws -> LobbyToolResult {
        if let simulation = EditorLobbySimulation.of(session), session.world.lobby === simulation.players.first {
            session.world.lobby = nil
        }
        EditorLobbySimulation.set(nil, for: session)
        return .inactive
    }
}
