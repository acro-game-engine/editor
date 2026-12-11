import EditorCore
import Engine
import Foundation

// Social services (ACRO_NEEDS 18) for agent playtests: chat, channels, friends and ignores,
// groups, guilds with their bank, mail. Every tool acts as a player (an entity with an
// `Inventory.owner`) through the world's social node (`world.social`), which logs the character
// in when it isn't yet; in network play (`net.start`) `client: N` sends the request as that
// client's typed message instead and waits for the server's reply.
//
// ```
// chat.send {entity: "<doug>", channel: "say", text: "Well met!"}
// chat.send {entity: "<doug>", channel: "whisper", target: "Ilsa", text: "psst", client: 1}
// group.state {entity: "<doug>", op: "invite", name: "Ilsa"}  then  group.state {entity: "<ilsa>", op: "accept"}
// guild.state {entity: "<doug>", op: "create", text: "Ember Knights"}
// guild.bank {entity: "<doug>", op: "deposit", location: "0:2", tab: 0}
// mail.send {entity: "<doug>", to: "Ilsa", subject: "Pelts", items: ["0:1"], money: 50, cod: 0}
// mail.state {entity: "<ilsa>", op: "takeItem", mail: "<id>", index: 0}
// ```

public enum EditorSocialCommands {
    public static let all: [any EditorCommand.Type] = [
        ChatSendCommand.self, ChatLogCommand.self, ChatMuteCommand.self, ChatChannelCommand.self, ChatFriendsCommand.self,
        GroupStateCommand.self, GuildStateCommand.self, GuildBankCommand.self, MailSendCommand.self, MailStateCommand.self,
    ]

    /// The tools that act as a network play client with `client` (recorded as playtest tool steps).
    public static let clientTools: Set<String> = [
        "chat.send", "chat.channel", "chat.friends", "group.state", "guild.state", "guild.bank", "mail.send", "mail.state",
    ]
}

/// What the social tools return: the result and the character's social state (from the server's
/// node, or the client's mirror with `client`).
public struct SocialToolResult: Codable, Equatable, Sendable {
    public var ok: Bool
    public var failure: String?
    public var message: String
    public var owner: String
    /// The last chat lines this character got, as plain text.
    public var chat: [String]?
    public var messages: [ChatMessage]?
    public var friends: [FriendView]?
    public var ignores: [FriendView]?
    public var channels: [ChannelView]?
    public var group: SocialGroup?
    /// Group members' frames (health, power, position, zone, their zone server).
    public var members: [GroupMemberStatus]?
    public var groupInvite: String?
    public var guild: GuildView?
    public var guildInvite: String?
    public var bank: GuildBank?
    public var mailbox: [Mail]?
    public var mutedUntil: Double?

    init(_ result: SocialResult?, owner: String) {
        ok = result?.succeeded ?? true
        failure = result?.failure?.rawValue
        message = result?.message ?? ""
        self.owner = owner
    }
}

extension EditorSession {
    /// The player `entity` as a hosted character of the world's social node (logged in when it isn't).
    func socialCharacter(_ entity: EntityID, _ title: String) throws -> (Entity, String) {
        let world = self.world
        let e = try world.require(entity)
        guard let owner = world.social.owner(of: e) else { throw CommandError.failed("\(title): that entity has no Inventory.owner") }
        if !world.social.isOnline(owner) {
            let result = world.social.login(e)
            guard result.succeeded else { throw CommandError.failed("\(title): \(result.message)") }
        }
        return (e, owner)
    }

    /// Runs a request on the server's node as `owner` and waits (play frames) when the hub is in
    /// another process.
    func socialServerRequest(_ title: String, _ send: (SocialNode) -> UInt32) throws -> SocialResult {
        let node = world.social
        let request = send(node)
        if let result = node.result(of: request) { return result }
        try awaitNetAnswer(title) { node.result(of: request) != nil }
        return node.result(of: request) ?? SocialResult()
    }

    /// Sends a request through client `index` (whose player is `entity`) and waits for its reply.
    func socialAsClient(_ index: Int, _ entity: EntityID, _ title: String, _ send: (NetSocialClient) -> UInt32) throws -> (NetSocialClient, SocialResult) {
        let gameplay = try netGameplay(client: index, player: entity, title)
        guard let social = gameplay.social else { throw CommandError.failed("\(title): client \(index) runs no social service") }
        let request = send(social)
        try awaitNetAnswer(title) { social.replies[request] != nil }
        let reply = social.replies[request]!
        return (social, reply.accepted ? SocialResult(message: reply.message)
                    : .refused(SocialFailure(rawValue: reply.failure) ?? .badRequest, reply.message))
    }

    /// `owner`'s social state for a tool result.
    func socialState(_ result: SocialResult?, owner: String, client: NetSocialClient?, chat: Int = 0) -> SocialToolResult {
        var out = SocialToolResult(result, owner: owner)
        let node = world.social
        if let client {
            out.friends = client.friends
            out.ignores = client.ignores
            out.channels = client.channels
            out.group = client.group
            out.members = client.group?.members.compactMap { client.statuses[$0.owner] }
            out.groupInvite = client.groupInvite?.from
            out.guild = client.guild
            out.guildInvite = client.guildInvite?.guild
            out.mutedUntil = client.mutedUntil > 0 ? client.mutedUntil : nil
            if chat > 0 { out.chat = client.chat.suffix(chat).map(\.plainText) }
        } else {
            out.friends = node.friends[owner]
            out.ignores = node.ignores[owner]
            out.channels = node.channels[owner]
            out.group = node.groups[owner]
            out.members = node.groupView(for: owner)?.statuses
            out.groupInvite = node.groupInvites[owner]?.from
            out.guild = node.guilds[owner]
            out.guildInvite = node.guildInvites[owner]?.guild
            out.mutedUntil = node.mutedUntil[owner].flatMap { $0 > 0 ? $0 : nil }
            if chat > 0 { out.chat = (node.chatLog[owner] ?? []).suffix(chat).map(\.plainText) }
        }
        return out
    }
}

@MainActor private func playing(_ session: EditorSession) -> String? { session.isPlaying ? nil : "Social services run in play mode (play.start first)" }

// MARK: Chat

public enum ChatSendCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The speaker (a player entity with Inventory.owner).
        public var entity: EntityID
        /// say, yell, emote, whisper, party, raid, guild, officer, zone, trade, custom.
        public var channel: ChatChannel
        public var text: String
        /// whisper: the character name; custom: the channel name.
        public var target: String?
        /// Opaque links (items, players, quests) the chat UI renders.
        public var links: [ChatLink]?
        public var client: Int?
        public init(entity: EntityID, channel: ChatChannel, text: String, target: String? = nil, links: [ChatLink]? = nil, client: Int? = nil) {
            self.entity = entity
            self.channel = channel
            self.text = text
            self.target = target
            self.links = links
            self.client = client
        }
    }

    public static let id: CommandID = "chat.send"
    public static let title = "Send Chat"
    public static let doc = "While playing: says `text` on `channel` as a player: say (30 m), yell (150 m), emote, whisper (target: a character name, on any zone server), party, raid, guild, officer, zone, trade or custom (target: a channel joined with chat.channel). The server checks mutes, the rate limit (2 lines a second, bursts of 8), repeats, the length (255), ignores; the other faction hears say and yell as gibberish. Returns the result and the speaker's last chat lines. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (_, owner) = try session.socialCharacter(arguments.entity, title)
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) {
                $0.say(arguments.text, on: arguments.channel, to: arguments.target ?? "", links: arguments.links ?? [])
            }
            return session.socialState(result, owner: owner, client: client, chat: 20)
        }
        let result = try session.socialServerRequest(title) {
            $0.chat(arguments.channel, arguments.text, from: owner, to: arguments.target ?? "", links: arguments.links ?? [])
        }
        return session.socialState(result, owner: owner, client: nil, chat: 20)
    }
}

public enum ChatLogCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The most lines (50).
        public var limit: Int?
        /// Network play: the client's mirror instead of the server's.
        public var client: Int?
        public init(entity: EntityID, limit: Int? = nil, client: Int? = nil) {
            self.entity = entity
            self.limit = limit
            self.client = client
        }
    }

    public static let id: CommandID = "chat.log"
    public static let title = "Chat Log"
    public static let doc = "While playing: the chat lines a player got (newest last; channel, sender, text, scrambled, echo, links, time) and its friends, channels, group and guild. With `client`, what that network play client received."
    public static let isReadOnly = true
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let limit = max(1, arguments.limit ?? 50)
        if let index = arguments.client {
            let gameplay = try session.netGameplay(client: index, player: arguments.entity, title)
            guard let social = gameplay.social else { throw CommandError.failed("\(title): client \(index) runs no social service") }
            var out = session.socialState(nil, owner: social.owner, client: social, chat: limit)
            out.messages = Array(social.chat.suffix(limit))
            return out
        }
        let (_, owner) = try session.socialCharacter(arguments.entity, title)
        var out = session.socialState(nil, owner: owner, client: nil, chat: limit)
        out.messages = Array((session.world.social.chatLog[owner] ?? []).suffix(limit))
        return out
    }
}

public enum ChatMuteCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The character name.
        public var name: String
        /// Seconds (300).
        public var seconds: Int?
        public var reason: String?
        public var unmute: Bool?
        public init(name: String, seconds: Int? = nil, reason: String? = nil, unmute: Bool? = nil) {
            self.name = name
            self.seconds = seconds
            self.reason = reason
            self.unmute = unmute
        }
    }

    public static let id: CommandID = "chat.mute"
    public static let title = "Mute Character"
    public static let doc = "While playing: mutes (or with unmute: true, unmutes) a character by name for `seconds` (300), as the server itself (a game master). A muted character's chat is refused (muted) until then; the mute is stored with its social record."
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let node = session.world.social
        guard node.findCharacter(named: arguments.name) != nil else { throw CommandError.failed("\(title): no character named \(arguments.name)") }
        node.mute(arguments.name, seconds: arguments.seconds ?? 300, reason: arguments.reason ?? "", unmute: arguments.unmute ?? false)
        _ = session.step(maxFrames: 2) { false }
        return SocialToolResult(SocialResult(message: arguments.unmute == true ? "unmuted \(arguments.name)" : "muted \(arguments.name)"), owner: "")
    }
}

public enum ChatChannelCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// join, leave, password, moderator, unmoderator, kick, ban, unban, owner (omitted: report).
        public var op: String?
        public var channel: String?
        /// moderator, unmoderator, kick, ban, unban, owner: the character name.
        public var name: String?
        /// join, password: the password ("" none).
        public var password: String?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, channel: String? = nil, name: String? = nil, password: String? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.channel = channel
            self.name = name
            self.password = password
            self.client = client
        }
    }

    static let ops: [String: SocialOp] = [
        "join": .channelJoin, "leave": .channelLeave, "password": .channelPassword, "moderator": .channelModerator, "unmoderator": .channelUnmoderator,
        "kick": .channelKick, "ban": .channelBan, "unban": .channelUnban, "owner": .channelOwner,
    ]

    public static let id: CommandID = "chat.channel"
    public static let title = "Chat Channel"
    public static let doc = "While playing: custom chat channels as a player. op join (channel, password: a new channel is created with it, its joiner the owner), leave, password (owner or moderator; \"\" removes it), moderator / unmoderator / owner (the owner; name), kick / ban / unban (owner or moderator; name). Without op it reports the player's channels (members online, moderators). Joined channels are stored and rejoined at login. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (_, owner) = try session.socialCharacter(arguments.entity, title)
        guard let opName = arguments.op, !opName.isEmpty else { return session.socialState(nil, owner: owner, client: nil) }
        guard let op = ops[opName] else { throw CommandError.failed("\(title): op is \(ops.keys.sorted().joined(separator: ", "))") }
        guard let channel = arguments.channel, !channel.isEmpty else { throw CommandError.failed("\(title): \(opName) needs channel") }
        let text = op == .channelJoin || op == .channelPassword ? arguments.password ?? "" : arguments.name ?? ""
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) { $0.request(op, target: channel, text: text) }
            return session.socialState(result, owner: owner, client: client)
        }
        let result = try session.socialServerRequest(title) { $0.request(op, as: owner, target: channel, text: text) }
        return session.socialState(result, owner: owner, client: nil)
    }
}

public enum ChatFriendsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// add, remove, note, ignore, unignore (omitted: report).
        public var op: String?
        /// The character name.
        public var name: String?
        public var note: String?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, name: String? = nil, note: String? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.name = name
            self.note = note
            self.client = client
        }
    }

    static let ops: [String: SocialOp] = ["add": .addFriend, "remove": .removeFriend, "note": .friendNote, "ignore": .addIgnore, "unignore": .removeIgnore]

    public static let id: CommandID = "chat.friends"
    public static let title = "Friends and Ignores"
    public static let doc = "While playing: a player's friend list (name, note, online, level, class, zone) and ignore list. op add (name, note), remove, note, ignore, unignore by character name (online or stored). Friends hear when the other comes online or goes offline; an ignored character's chat, whispers and invitations never reach the player (the server drops them). " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (_, owner) = try session.socialCharacter(arguments.entity, title)
        guard let opName = arguments.op, !opName.isEmpty else { return session.socialState(nil, owner: owner, client: nil) }
        guard let op = ops[opName] else { throw CommandError.failed("\(title): op is \(ops.keys.sorted().joined(separator: ", "))") }
        let name = arguments.name ?? "", note = arguments.note ?? ""
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) { $0.request(op, target: name, text: note) }
            return session.socialState(result, owner: owner, client: client)
        }
        let result = try session.socialServerRequest(title) { $0.request(op, as: owner, target: name, text: note) }
        return session.socialState(result, owner: owner, client: nil)
    }
}

// MARK: Groups

public enum GroupStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// invite, accept, decline, leave, kick, promote, assistant, convertToRaid, move, lootMode, readyCheck, ready (omitted: report).
        public var op: String?
        /// invite, kick, promote, assistant, move: the character name; lootMode: the master looter.
        public var name: String?
        /// move: the raid subgroup (1-8).
        public var subgroup: Int?
        /// lootMode: freeForAll, roundRobin, masterLooter, needBeforeGreed.
        public var mode: LootMode?
        /// lootMode: the lowest quality rolled for.
        public var threshold: ItemQuality?
        /// ready: ready (true) or not; assistant: on or off.
        public var flag: Bool?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, name: String? = nil, subgroup: Int? = nil, mode: LootMode? = nil, threshold: ItemQuality? = nil,
                    flag: Bool? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.name = name
            self.subgroup = subgroup
            self.mode = mode
            self.threshold = threshold
            self.flag = flag
            self.client = client
        }
    }

    static let ops: [String: SocialOp] = [
        "invite": .groupInvite, "accept": .groupAccept, "decline": .groupDecline, "leave": .groupLeave, "kick": .groupKick, "promote": .groupPromote,
        "assistant": .groupAssistant, "convertToRaid": .groupConvertToRaid, "move": .groupMove, "lootMode": .groupLootMode,
        "readyCheck": .groupReadyCheck, "ready": .groupReadyAnswer,
    ]

    public static let id: CommandID = "group.state"
    public static let title = "Group State"
    public static let doc = "While playing: a player's group or raid (leader, members with subgroup, assistant and online state, loot mode and threshold, ready check), the members' frames (health, power, position, zone, zone server) and a pending invitation. op invite (name), accept, decline, leave, kick (name), promote (name: the new leader), assistant (name, flag; raids), convertToRaid, move (name, subgroup: 1-8; a full subgroup swaps), lootMode (mode, threshold, name: master looter; the world's LootGroup follows, so loot rolls use it), readyCheck, ready (flag). A party holds 5, a raid 8 × 5. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (_, owner) = try session.socialCharacter(arguments.entity, title)
        guard let opName = arguments.op, !opName.isEmpty else { return session.socialState(nil, owner: owner, client: nil) }
        guard let op = ops[opName] else { throw CommandError.failed("\(title): op is \(ops.keys.sorted().joined(separator: ", "))") }
        let name = arguments.name ?? ""
        let text = arguments.mode?.rawValue ?? ""
        let value = op == .groupMove ? arguments.subgroup ?? 0 : arguments.threshold.map { $0.rank + 1 } ?? 0
        let flag = arguments.flag ?? (op == .groupReadyAnswer || op == .groupAssistant)
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) { $0.request(op, target: name, text: text, value: value, flag: flag) }
            return session.socialState(result, owner: owner, client: client)
        }
        let result = try session.socialServerRequest(title) { $0.request(op, as: owner, target: name, text: text, value: value, flag: flag) }
        return session.socialState(result, owner: owner, client: nil)
    }
}

// MARK: Guilds

public enum GuildStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// create, invite, accept, decline, leave, kick, promote, demote, setLeader, motd, info, note, officerNote, setRank, addRank, removeRank, disband (omitted: report).
        public var op: String?
        /// A character name (invite, kick, promote, demote, setLeader, note, officerNote).
        public var name: String?
        /// create: the guild name; motd, info, note, officerNote: the text; addRank: the rank name.
        public var text: String?
        /// setRank: the rank index (1 … ranks - 1).
        public var rank: Int?
        /// setRank / addRank: the rank's name, permissions (names: guildChatListen, guildChatSpeak, officerChatListen, officerChatSpeak, invite, remove, promote, demote, setMotd, editPublicNote, viewOfficerNote, editOfficerNote, bankDeposit, bankWithdrawItems, bankWithdrawMoney, editRanks), stacks a day per bank tab (-1 unlimited) and money a day (-1 unlimited).
        public var rankName: String?
        public var permissions: [String]?
        public var tabWithdrawalsPerDay: [Int]?
        public var moneyPerDay: Int?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, name: String? = nil, text: String? = nil, rank: Int? = nil, rankName: String? = nil,
                    permissions: [String]? = nil, tabWithdrawalsPerDay: [Int]? = nil, moneyPerDay: Int? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.name = name
            self.text = text
            self.rank = rank
            self.rankName = rankName
            self.permissions = permissions
            self.tabWithdrawalsPerDay = tabWithdrawalsPerDay
            self.moneyPerDay = moneyPerDay
            self.client = client
        }
    }

    static let ops: [String: SocialOp] = [
        "create": .guildCreate, "invite": .guildInvite, "accept": .guildAccept, "decline": .guildDecline, "leave": .guildLeave, "kick": .guildKick,
        "promote": .guildPromote, "demote": .guildDemote, "setLeader": .guildSetLeader, "motd": .guildMotd, "info": .guildInfo, "note": .guildNote,
        "officerNote": .guildOfficerNote, "setRank": .guildSetRank, "addRank": .guildAddRank, "removeRank": .guildRemoveRank, "disband": .guildDisband,
    ]

    public static let id: CommandID = "guild.state"
    public static let title = "Guild State"
    public static let doc = "While playing: a player's guild as it sees it (name, message of the day, info, ranks with permissions and bank limits, the roster with rank, online state, level, class, zone, notes; officer notes only with viewOfficerNote; its own rank and permissions) and a pending invitation. op create (text: a unique name, 3-24 letters), invite (name), accept, decline, leave, kick (name), promote / demote (name: one rank, only below the actor's), setLeader (name), motd / info (text), note / officerNote (name, text), setRank (rank, rankName, permissions, tabWithdrawalsPerDay, moneyPerDay), addRank (text), removeRank (the lowest, empty), disband (the guild master; the bank must be empty). The bank is guild.bank. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (_, owner) = try session.socialCharacter(arguments.entity, title)
        guard let opName = arguments.op, !opName.isEmpty else { return session.socialState(nil, owner: owner, client: nil) }
        guard let op = ops[opName] else { throw CommandError.failed("\(title): op is \(ops.keys.sorted().joined(separator: ", "))") }
        var rank: GuildRank?
        if op == .guildSetRank || op == .guildAddRank {
            let current = session.world.social.guilds[owner]?.ranks
            let base = arguments.rank.flatMap { i in current.flatMap { i < $0.count ? $0[i] : nil } }
                ?? GuildRank(name: arguments.rankName ?? arguments.text ?? "", permissions: [.guildChatListen, .guildChatSpeak])
            rank = GuildRank(name: arguments.rankName ?? base.name, permissions: arguments.permissions.map { GuildPermissions(names: $0) } ?? base.permissions,
                             tabWithdrawalsPerDay: arguments.tabWithdrawalsPerDay ?? base.tabWithdrawalsPerDay, moneyPerDay: arguments.moneyPerDay ?? base.moneyPerDay)
        }
        let name = arguments.name ?? "", text = arguments.text ?? "", value = arguments.rank ?? 0
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) {
                $0.request(op, target: name, text: text, value: value, rank: rank)
            }
            return session.socialState(result, owner: owner, client: client)
        }
        let result = try session.socialServerRequest(title) { $0.request(op, as: owner, target: name, text: text, value: value, rank: rank) }
        return session.socialState(result, owner: owner, client: nil)
    }
}

public enum GuildBankCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// get (default), deposit, withdraw, money.
        public var op: String?
        public var tab: Int?
        /// deposit: the bank slot (default: the first free); withdraw: the slot.
        public var slot: Int?
        /// deposit: the bag slot ("0:3").
        public var location: String?
        /// withdraw: how many (default: the whole stack).
        public var count: Int?
        /// money: positive deposits, negative withdraws.
        public var money: Int?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, tab: Int? = nil, slot: Int? = nil, location: String? = nil, count: Int? = nil, money: Int? = nil,
                    client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.tab = tab
            self.slot = slot
            self.location = location
            self.count = count
            self.money = money
            self.client = client
        }
    }

    public static let id: CommandID = "guild.bank"
    public static let title = "Guild Bank"
    public static let doc = "While playing: a player's guild bank (tabs of slots, money, today's withdrawals per member, the log). op deposit (location: a bag slot \"0:3\", tab, slot), withdraw (tab, slot, count: within the rank's stacks a day for that tab), money (positive deposits, negative withdraws within the rank's money a day). Each moves the item or money between the inventory and the bank in one store transaction (refused with no permission, a full tab, a bound item, a stale slot). " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (player, owner) = try session.socialCharacter(arguments.entity, title)
        let node = session.world.social
        let op = arguments.op ?? "get"
        let tab = arguments.tab ?? 0
        var location: ItemLocation?
        if op == "deposit" {
            guard let text = arguments.location, let l = ItemLocation(text: text) else { throw CommandError.failed("\(title): deposit needs location (\"0:3\")") }
            location = l
        }
        if let index = arguments.client {
            let request: GuildBankRequest
            switch op {
            case "get": request = GuildBankRequest(request: 0, op: .open)
            case "deposit": request = GuildBankRequest(request: 0, op: .deposit, tab: tab, slot: arguments.slot ?? -1, location: location)
            case "withdraw": request = GuildBankRequest(request: 0, op: .withdraw, tab: tab, slot: arguments.slot ?? 0, count: arguments.count ?? 0)
            case "money": request = GuildBankRequest(request: 0, op: .money, money: arguments.money ?? 0)
            default: throw CommandError.failed("\(title): op is get, deposit, withdraw or money")
            }
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) { $0.bank(request) }
            var out = session.socialState(result, owner: owner, client: client)
            out.bank = client.bank
            return out
        }
        let result: SocialResult?
        switch op {
        case "get": result = nil
        case "deposit": result = node.depositToGuildBank(from: location!, tab: tab, slot: arguments.slot, by: player)
        case "withdraw": result = node.withdrawFromGuildBank(tab: tab, slot: arguments.slot ?? 0, count: arguments.count, by: player)
        case "money": result = node.moveGuildMoney(arguments.money ?? 0, by: player)
        default: throw CommandError.failed("\(title): op is get, deposit, withdraw or money")
        }
        var out = session.socialState(result, owner: owner, client: nil)
        out.bank = node.guildBank(of: owner)
        return out
    }
}

// MARK: Mail

public enum MailSendCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The recipient's character name.
        public var to: String
        public var subject: String?
        public var body: String?
        /// Bag slots ("0:3") whose whole stacks are attached (up to 12; not bound or equipped).
        public var items: [String]?
        public var money: Int?
        /// Cash on delivery: the recipient pays this to take the items.
        public var cod: Int?
        public var client: Int?
        public init(entity: EntityID, to: String, subject: String? = nil, body: String? = nil, items: [String]? = nil, money: Int? = nil, cod: Int? = nil,
                    client: Int? = nil) {
            self.entity = entity
            self.to = to
            self.subject = subject
            self.body = body
            self.items = items
            self.money = money
            self.cod = cod
            self.client = client
        }
    }

    public static let id: CommandID = "mail.send"
    public static let title = "Send Mail"
    public static let doc = "While playing: sends a letter from a player to a character by name (online or not, on any zone server): subject, body, items (bag slots \"0:3\"; whole unbound stacks, up to 12), money and an optional cod (cash on delivery, with items). Postage is 30 plus 30 per item. The items and money leave the inventory in the same store transaction that stores the letter; letters go back to their sender after 30 days. Returns the sender's mailbox. " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (player, owner) = try session.socialCharacter(arguments.entity, title)
        let locations = try (arguments.items ?? []).map { text -> ItemLocation in
            guard let l = ItemLocation(text: text) else { throw CommandError.failed("\(title): '\(text)' isn't a bag slot (\"0:3\")") }
            return l
        }
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) {
                $0.sendMail(to: arguments.to, subject: arguments.subject ?? "", body: arguments.body ?? "", items: locations.map { MailAttachment($0) },
                            money: arguments.money ?? 0, cod: arguments.cod ?? 0)
            }
            var out = session.socialState(result, owner: owner, client: client)
            out.mailbox = client.mailbox
            return out
        }
        let node = session.world.social
        let result = node.sendMail(from: player, to: arguments.to, subject: arguments.subject ?? "", body: arguments.body ?? "",
                                   items: locations.map { TradeItem($0) }, money: arguments.money ?? 0, cod: arguments.cod ?? 0)
        var out = session.socialState(result, owner: owner, client: nil)
        out.mailbox = node.mailbox(of: owner)
        return out
    }
}

public enum MailStateCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// list (default), read, takeItem, takeMoney, delete, return.
        public var op: String?
        /// The letter's id (from list).
        public var mail: String?
        /// takeItem: the attachment's index.
        public var index: Int?
        public var client: Int?
        public init(entity: EntityID, op: String? = nil, mail: String? = nil, index: Int? = nil, client: Int? = nil) {
            self.entity = entity
            self.op = op
            self.mail = mail
            self.index = index
            self.client = client
        }
    }

    static let ops: [String: MailOp] = ["list": .list, "read": .read, "takeItem": .takeItem, "takeMoney": .takeMoney, "delete": .delete, "return": .returnToSender]

    public static let id: CommandID = "mail.state"
    public static let title = "Mailbox"
    public static let doc = "While playing: a player's mailbox (letters newest first: sender, subject, body, items, money, cod, sent, expires, read, returned). op read, takeItem (mail, index: into the bags; an unpaid cod is paid first and sent to the sender as a letter), takeMoney, delete (an empty letter), return (back to its sender). " + EditorNetPlay.clientToolDoc
    public static func isAvailable(in session: EditorSession) -> Bool { session.isPlaying }
    public static func unavailableReason(in session: EditorSession) -> String? { playing(session) }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> SocialToolResult {
        let (player, owner) = try session.socialCharacter(arguments.entity, title)
        let opName = arguments.op ?? "list"
        guard let op = ops[opName] else { throw CommandError.failed("\(title): op is \(ops.keys.sorted().joined(separator: ", "))") }
        let mail = arguments.mail ?? ""
        guard op == .list || !mail.isEmpty else { throw CommandError.failed("\(title): \(opName) needs mail (an id from list)") }
        if let index = arguments.client {
            let (client, result) = try session.socialAsClient(index, arguments.entity, title) {
                $0.mail(MailRequest(request: 0, op: op, mail: mail, index: arguments.index ?? 0))
            }
            var out = session.socialState(result, owner: owner, client: client)
            out.mailbox = client.mailbox
            return out
        }
        let node = session.world.social
        let result: SocialResult?
        switch op {
        case .list: result = nil
        case .read: result = node.readMail(mail, by: owner)
        case .takeItem: result = node.takeMailItem(mail, index: arguments.index ?? 0, by: player)
        case .takeMoney: result = node.takeMailMoney(mail, by: player)
        case .delete: result = node.deleteMail(mail, by: owner)
        case .returnToSender: result = node.returnMail(mail, by: owner)
        case .send: result = nil
        }
        var out = session.socialState(result, owner: owner, client: nil)
        out.mailbox = node.mailbox(of: owner)
        return out
    }
}
