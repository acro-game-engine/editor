import EditorCore
import Engine
import Foundation

// Instances and queues (ACRO_NEEDS 17; docs/Server.md "Instances") for agent playtests and
// realm checks:
//
// ```
// instance.scene                                        the open scene's portals, team spawns, capture points, encounters
// instance.list {url: "http://127.0.0.1:9090"}          a world service's hosts, instances (players), queues, stats
// instance.lockouts {owner: "character-7", bracket: 2}  a character's raid saves and arena rating there
// queue.join {entity: "<doug>", queue: "dungeon", roles: "tank", client: 1}
// queue.state {entity: "<doug>", op: "ready", client: 1}
// instance.state {entity: "<doug>", op: "leave", client: 1}
// ```
//
// The player tools (`queue.*`, `instance.state`) send the same requests a game client does (the
// social service's instance and queue ops), answered by the realm's `InstanceDirector`, which
// runs beside the hub in a world service. The editor's own play and net.start realms have no
// director (no instance hosts): there they report the character's state and the requests are
// refused as `unavailable`.

public enum EditorInstanceCommands {
    public static let all: [any EditorCommand.Type] = [
        InstanceSceneCommand.self, InstanceListCommand.self, InstanceLockoutsCommand.self, InstanceStateCommand.self, QueueJoinCommand.self, QueueStateCommand.self,
    ]
    public static let clientTools: Set<String> = ["instance.state", "queue.join", "queue.state"]
}

/// A player's instance and queue state, as the instance and queue tools return it.
public struct InstanceToolResult: Codable, Equatable, Sendable {
    public var ok: Bool
    public var failure: String?
    public var message: String
    public var owner: String
    public var state: InstancePlayerState
}

extension EditorSession {
    /// `owner`'s instance state after `result` (from client `client`'s mirror, else the server node's).
    func instanceState(_ result: SocialResult?, owner: String, client: NetSocialClient?) -> InstanceToolResult {
        InstanceToolResult(ok: result?.succeeded ?? true, failure: result?.failure?.rawValue, message: result?.message ?? "", owner: owner,
                           state: client?.instance ?? world.social.instanceStates[owner] ?? InstancePlayerState())
    }

    /// Runs `op` as the player `entity` (through client `client` in network play).
    func instanceRequest(_ entity: EntityID, client: Int?, _ title: String, op: SocialOp, target: String = "", text: String = "", value: Int = 0,
                         flag: Bool = false) throws -> InstanceToolResult {
        let (_, owner) = try socialCharacter(entity, title)
        if let index = client {
            let (social, result) = try socialAsClient(index, entity, title) { $0.request(op, target: target, text: text, value: value, flag: flag) }
            return instanceState(result, owner: owner, client: social)
        }
        let result = try socialServerRequest(title) { $0.request(op, as: owner, target: target, text: text, value: value, flag: flag) }
        return instanceState(result, owner: owner, client: nil)
    }
}

@MainActor private func playing(_ session: EditorSession) -> String? { session.isPlaying ? nil : "Instance and queue requests run in play mode (play.start first)" }

/// GET `path` of a world service (`url`: http://host:port).
private func worldServiceGet(_ url: String, _ path: String, _ title: String) throws -> Data {
    guard let base = URL(string: url), let host = base.host else { throw CommandError.failed("\(title): bad world service URL \(url)") }
    #if canImport(Darwin) || canImport(Glibc)
    guard let answer = ServerHealthEndpoint.get(host: host == "localhost" ? "127.0.0.1" : host, port: UInt16(base.port ?? 80), path: path, timeout: 3) else {
        throw CommandError.failed("\(title): no answer from \(url)\(path)")
    }
    guard answer.status == 200 else { throw CommandError.failed("\(title): \(url)\(path) answered \(answer.status): \(answer.body)") }
    return Data(answer.body.utf8)
    #else
    _ = (host, path)
    throw CommandError.failed("\(title): world service requests need macOS or Linux")
    #endif
}

// MARK: Scene

public enum InstanceSceneCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public struct Portal: Codable, Equatable, Sendable {
        public var entity: EntityID?
        public var name: String
        public var map: String
        public var exit: Bool
        public var radius: Float
        public var position: [Float]
    }

    public struct Encounter: Codable, Equatable, Sendable {
        public var entity: EntityID?
        public var name: String
        public var lockoutID: String
        public var enrage: Float
        public var enrageMultiplier: Float
    }

    public struct Result: Codable, Equatable, Sendable {
        public var portals: [Portal]
        public var encounters: [Encounter]
        public var capturePoints: [String]
        /// Spawn points instance servers use: InstanceEntrance, TeamSpawn1, TeamSpawn2, PlayerSpawn.
        public var spawns: [String]
        /// What this scene works as: "open world" (portals in), "dungeon or raid" (an exit), "battleground", "arena".
        public var role: String
        public var warnings: [String]
    }

    public static let id: CommandID = "instance.scene"
    public static let title = "Instance Scene"
    public static let doc = "The open scene's instance pieces: InstancePortals (into a map, or exits inside an instance), boss encounters with their lockout id and enrage timer, CapturePoints, the spawn points an instance server uses (InstanceEntrance, TeamSpawn1/2, PlayerSpawn), what the scene works as, and warnings (an instance scene without an exit, a PvP scene without team spawns, a portal without a map, two encounters with one lockout id)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        var portals: [Portal] = []
        world.query(InstancePortal.self) { entity, portal in
            let p = Transform(matrix: world.worldMatrix(of: entity)).position
            portals.append(Portal(entity: world.id(of: entity), name: session.displayName(of: entity), map: portal.map, exit: portal.exit, radius: portal.radius,
                                  position: [p.x, p.y, p.z]))
        }
        var encounters: [Encounter] = []
        world.query(EncounterArea.self) { entity, area in
            encounters.append(Encounter(entity: world.id(of: entity), name: session.displayName(of: entity), lockoutID: world.encounterLockoutID(entity),
                                        enrage: area.enrage, enrageMultiplier: area.enrageMultiplier))
        }
        var points: [String] = []
        world.query(CapturePoint.self) { entity, _ in points.append(session.displayName(of: entity)) }
        var spawns: [String] = []
        let spawnNames: Set<String> = ["InstanceEntrance", "TeamSpawn1", "TeamSpawn2", "PlayerSpawn", "SpawnPoint", "Spawn"]
        world.query(Name.self) { _, name in if spawnNames.contains(name.value) { spawns.append(name.value) } }
        spawns.sort()
        var warnings: [String] = []
        let exits = portals.filter(\.exit), entries = portals.filter { !$0.exit }
        let pvp = spawns.contains("TeamSpawn1") || spawns.contains("TeamSpawn2") || !points.isEmpty
        let role = !entries.isEmpty ? "open world" : pvp ? (points.isEmpty ? "arena" : "battleground") : (encounters.isEmpty && exits.isEmpty ? "plain" : "dungeon or raid")
        for portal in entries where portal.map.isEmpty { warnings.append("portal \(portal.name) leads nowhere: set its map (the world file's instances.maps id)") }
        if role == "dungeon or raid", exits.isEmpty { warnings.append("no exit InstancePortal: players leave only by the instanceLeave request") }
        if role == "dungeon or raid", !spawns.contains("InstanceEntrance"), !spawns.contains("PlayerSpawn") {
            warnings.append("no InstanceEntrance (or PlayerSpawn): arrivals stand at the origin")
        }
        if pvp, !(spawns.contains("TeamSpawn1") && spawns.contains("TeamSpawn2")) { warnings.append("a PvP scene needs TeamSpawn1 and TeamSpawn2") }
        var ids: [String: Int] = [:]
        for e in encounters { ids[e.lockoutID, default: 0] += 1 }
        for (id, n) in ids where n > 1 { warnings.append("\(n) encounters share the lockout id '\(id)': killing one saves both") }
        return Result(portals: portals.sorted { $0.name < $1.name }, encounters: encounters.sorted { $0.name < $1.name }, capturePoints: points.sorted(),
                      spawns: spawns, role: role, warnings: warnings.sorted())
    }
}

// MARK: A world service

public enum InstanceListCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The world service (default http://127.0.0.1:9090).
        public var url: String?
        public init(url: String? = nil) { self.url = url }
    }

    public static let id: CommandID = "instance.list"
    public static let title = "List Instances"
    public static let doc = "A world service's instances (GET /v1/instances): its instance hosts (capacity, kinds, dedicated or shared, instances, players, seconds since their heartbeat), every instance (id, map, kind, host, addresses, players inside, the group or match it is for, creating / ready / closing, empty since), the queues (players waiting per queue), pops waiting on ready checks, and the director's counters (created, closed, tickets, lockout refusals, boss kills, pops, matches, rating updates, deserters, resets)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InstanceDirector.Status {
        let data = try worldServiceGet(arguments.url ?? "http://127.0.0.1:9090", "/v1/instances", title)
        do { return try JSONDecoder().decode(InstanceDirector.Status.self, from: data) } catch {
            throw CommandError.failed("\(title): the world service's answer didn't decode: \(error)")
        }
    }
}

public enum InstanceLockoutsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The character's owner key ("character-7").
        public var owner: String
        /// The arena bracket of the rating (2 or 3; default 2).
        public var bracket: Int?
        public var url: String?
        public init(owner: String, bracket: Int? = nil, url: String? = nil) {
            self.owner = owner
            self.bracket = bracket
            self.url = url
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var lockouts: [InstanceLockout]
        public var rating: PvPRating
    }

    public static let id: CommandID = "instance.lockouts"
    public static let title = "Instance Lockouts"
    public static let doc = "A character's raid saves (map, the instance it is saved to, the bosses killed, when the weekly reset ends it, extended) and its arena rating in a bracket (rating, games, wins), from a world service (GET /v1/lockouts, /v1/rating)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let url = arguments.url ?? "http://127.0.0.1:9090"
        let owner = arguments.owner.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? arguments.owner
        let saves = try JSONDecoder().decode(PlayerLockouts.self, from: worldServiceGet(url, "/v1/lockouts?owner=\(owner)", title))
        let rating = try JSONDecoder().decode(PvPRating.self, from: worldServiceGet(url, "/v1/rating?owner=\(owner)&bracket=\(arguments.bracket ?? 2)", title))
        return Result(lockouts: saves.lockouts, rating: rating)
    }
}

// MARK: As a player

public enum InstanceStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// info, leave, reset, extend, unextend, lockouts (omitted: report).
        public var op: String?
        /// extend / unextend: the raid map.
        public var map: String?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, map: String? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.map = map
            self.client = client
        }
    }

    public static let id: CommandID = "instance.state"
    public static let title = "Instance State"
    public static let doc = "While playing: a player's instance state (the instance it is in, its last ticket, raid saves, arena ratings, the last match, the deserter debuff, the last portal refusal) and requests: op info (refresh it all), leave (back where it entered from), reset (the group leader resets its dungeons, nobody inside), extend / unextend (map: keep a raid save a week past the reset), lockouts. Answered by the realm's instance director (a world service); the editor's own realm has none and refuses with unavailable. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InstanceToolResult {
        guard let opName = arguments.op, !opName.isEmpty else {
            let (_, owner) = try session.socialCharacter(arguments.entity, title)
            return session.instanceState(nil, owner: owner, client: nil)
        }
        switch opName {
        case "info": return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .instanceInfo)
        case "leave": return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .instanceLeave)
        case "reset": return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .instanceReset)
        case "lockouts": return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .lockoutList)
        case "extend", "unextend":
            guard let map = arguments.map, !map.isEmpty else { throw CommandError.failed("\(title): \(opName) needs map") }
            return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .lockoutExtend, text: map, flag: opName == "extend")
        default:
            throw CommandError.failed("\(title): op is info, leave, reset, extend, unextend or lockouts")
        }
    }
}

public enum QueueJoinCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// dungeon (the random finder), dungeon:<map>, battleground:<map>, arena:2, arena:3.
        public var queue: String
        /// This player's roles: tank, healer, dps, "tank,dps", all (default dps).
        public var roles: String?
        /// Its group members' roles: "Ilsa=healer,Bram=tank" (others dps).
        public var memberRoles: String?
        public var client: Int?
        public init(entity: EntityID, queue: String, roles: String? = nil, memberRoles: String? = nil, client: Int? = nil) {
            self.entity = entity
            self.queue = queue
            self.roles = roles
            self.memberRoles = memberRoles
            self.client = client
        }
    }

    public static let id: CommandID = "queue.join"
    public static let title = "Join Queue"
    public static let doc = "While playing: queues a player (or, as its group's leader, the group) for the dungeon finder (dungeon, dungeon:<map>; roles tank/healer/dps), a battleground (battleground:<map>; teams by faction) or rated arena (arena:2, arena:3; whole groups, matched by rating). A match pops with a ready check (queue.state op ready), then everyone is moved in. Refused while in an instance, queued already, with the deserter debuff (PvP), outside the level range or with roles that can't fit. Answered by the realm's instance director (a world service); the editor's own realm has none and refuses with unavailable. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InstanceToolResult {
        var roles = InstanceRole.dps
        if let text = arguments.roles {
            guard let parsed = InstanceRole(names: text) else { throw CommandError.failed("\(title): roles are tank, healer, dps (comma separated) or all") }
            roles = parsed
        }
        return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .queueJoin, target: arguments.memberRoles ?? "",
                                           text: arguments.queue, value: roles.rawValue)
    }
}

public enum QueueStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// status, leave, ready, decline (omitted: report).
        public var op: String?
        /// leave: the queue (omitted: every queue).
        public var queue: String?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, queue: String? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.queue = queue
            self.client = client
        }
    }

    public static let id: CommandID = "queue.state"
    public static let title = "Queue State"
    public static let doc = "While playing: a player's queues (queue, joined, roles, entries ahead, as a group), a pending pop (map, role, team, the group whose ready check answers it, when it expires) and how the last pop went. op status (refresh), leave (queue: one, omitted: all), ready / decline (answer the pop's ready check: the hub's group ready check). " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InstanceToolResult {
        guard let opName = arguments.op, !opName.isEmpty else {
            let (_, owner) = try session.socialCharacter(arguments.entity, title)
            return session.instanceState(nil, owner: owner, client: nil)
        }
        switch opName {
        case "status": return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .queueStatus)
        case "leave": return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .queueLeave, text: arguments.queue ?? "")
        case "ready", "decline":
            return try session.instanceRequest(arguments.entity, client: arguments.client, title, op: .groupReadyAnswer, flag: opName == "ready")
        default:
            throw CommandError.failed("\(title): op is status, leave, ready or decline")
        }
    }
}
