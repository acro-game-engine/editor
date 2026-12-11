import Foundation
import Testing
@testable import EditorCore
@testable import EditorGameplay
@testable import Engine

/// The social tools (ACRO_NEEDS 18) an agent playtests with: chat.*, group.*, guild.*, mail.*,
/// on the server's world in play mode and as network play clients (`client: N`).
@MainActor @Suite struct SocialToolsTests {
    private func makeSession() -> EditorSession {
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        session.newDocument()
        return session
    }

    @Test func toolsChatGroupGuildAndMailAsServerAndAsClients() throws {
        let session = makeSession()
        let world = session.world
        world.items.register(ItemDefinition(id: "pelt", name: "Pelt", stackSize: 20))
        let doug = world.spawn(Transform(), Name("Doug"), MeshRenderer(mesh: .cube), Health(max: 100, team: "players"),
                               Inventory(owner: "doug", backpackSize: 8, bagSlotCount: 0, money: 500))
        let ilsa = world.spawn(Transform(position: Vec3(4, 0, 0)), Name("Ilsa"), MeshRenderer(mesh: .cube), Health(max: 100, team: "players"),
                               Inventory(owner: "ilsa", backpackSize: 8, bagSlotCount: 0, money: 500))
        let dougID = world.ensureID(of: doug)!, ilsaID = world.ensureID(of: ilsa)!

        let state = try session.commands.run(NetStartCommand.self, .init(clients: 2))
        #expect(state.clients.first?.services.contains("social") == true)
        let net = try #require(session.netPlay)
        session.step(frames: 30)

        // Chat as client 1: say, and a whisper the other client receives.
        let said = try session.commands.run(ChatSendCommand.self, .init(entity: dougID, channel: .say, text: "Well met!", client: 1))
        #expect(said.ok && said.chat?.last == "Doug says: Well met!", "\(said)")
        let whispered = try session.commands.run(ChatSendCommand.self, .init(entity: dougID, channel: .whisper, text: "psst", target: "Ilsa", client: 1))
        #expect(whispered.ok)
        session.step(frames: 10)
        let log = try session.commands.run(ChatLogCommand.self, .init(entity: ilsaID, client: 2))
        #expect(log.messages?.map(\.text) == ["Well met!", "psst"] && log.messages?.last?.channel == .whisper)
        let refused = try session.commands.run(ChatSendCommand.self, .init(entity: dougID, channel: .whisper, text: "x", target: "Nobody", client: 1))
        #expect(!refused.ok && refused.failure == "notFound")

        // A group through the clients.
        #expect(try session.commands.run(GroupStateCommand.self, .init(entity: dougID, op: "invite", name: "Ilsa", client: 1)).ok)
        session.step(frames: 5)
        #expect(try session.commands.run(GroupStateCommand.self, .init(entity: ilsaID, client: 2)).groupInvite == "Doug")
        let joined = try session.commands.run(GroupStateCommand.self, .init(entity: ilsaID, op: "accept", client: 2))
        #expect(joined.ok && joined.group?.members.map(\.name) == ["Doug", "Ilsa"])
        let mode = try session.commands.run(GroupStateCommand.self, .init(entity: dougID, op: "lootMode", mode: .roundRobin, threshold: .epic))
        #expect(mode.ok && mode.group?.lootMode == .roundRobin && mode.group?.threshold == .epic)
        #expect(world.loot.groups[mode.group!.id]?.mode == .roundRobin, "the server world's loot follows")
        #expect(net.server.relevantTo.values.contains { $0.contains(ilsa) }, "relevantTo fed")

        // A guild (server side), its chat, its bank.
        let created = try session.commands.run(GuildStateCommand.self, .init(entity: dougID, op: "create", text: "Tool Makers"))
        #expect(created.ok && created.guild?.name == "Tool Makers")
        #expect(try session.commands.run(GuildStateCommand.self, .init(entity: dougID, op: "invite", name: "Ilsa")).ok)
        #expect(try session.commands.run(GuildStateCommand.self, .init(entity: ilsaID, op: "accept", client: 2)).guild?.members.count == 2)
        let ranks = try session.commands.run(GuildStateCommand.self, .init(entity: dougID, op: "setRank", rank: 4, permissions: ["guildChatListen", "bankDeposit"]))
        #expect(ranks.ok && ranks.guild?.ranks[4].permissions == [.guildChatListen, .bankDeposit])
        #expect(try session.commands.run(ChatSendCommand.self, .init(entity: ilsaID, channel: .guild, text: "hi", client: 2)).failure == "noPermission")
        try session.commands.run(InventoryGiveCommand.self, .init(entity: dougID, items: [ItemGrant("pelt", count: 7)]))
        let deposit = try session.commands.run(GuildBankCommand.self, .init(entity: dougID, op: "deposit", tab: 0, location: "0:0"))
        #expect(deposit.ok && deposit.bank?.items.map(\.count) == [7], "\(deposit.message)")
        let bank = try session.commands.run(GuildBankCommand.self, .init(entity: ilsaID, client: 2))
        #expect(bank.ok && bank.bank?.items.count == 1)
        let withdraw = try session.commands.run(GuildBankCommand.self, .init(entity: ilsaID, op: "withdraw", tab: 0, slot: 0, client: 2))
        #expect(withdraw.failure == "noPermission")

        // Mail: Doug (server side) sends money; Ilsa (client 2) takes it.
        let sent = try session.commands.run(MailSendCommand.self, .init(entity: dougID, to: "Ilsa", subject: "Dues", money: 100))
        #expect(sent.ok, "\(sent.message)")
        let box = try session.commands.run(MailStateCommand.self, .init(entity: ilsaID, client: 2))
        let letter = try #require(box.mailbox?.first)
        #expect(letter.money == 100 && letter.fromName == "Doug")
        let took = try session.commands.run(MailStateCommand.self, .init(entity: ilsaID, op: "takeMoney", mail: letter.id, client: 2))
        #expect(took.ok && world.get(Inventory.self, for: ilsa)?.money == 600)

        // Friends and a mute.
        let friends = try session.commands.run(ChatFriendsCommand.self, .init(entity: dougID, op: "add", name: "Ilsa", note: "banker"))
        #expect(friends.friends?.first?.online == true)
        try session.commands.run(ChatMuteCommand.self, .init(name: "Ilsa", seconds: 60))
        #expect(try session.commands.run(ChatSendCommand.self, .init(entity: ilsaID, channel: .say, text: "hm", client: 2)).failure == "muted")
        try session.commands.run(PlayStopCommand.self)
    }

    @Test func toolsWorkInPlainPlayMode() throws {
        let session = makeSession()
        let world = session.world
        let a = world.spawn(Transform(), Name("Ann"), Inventory(owner: "ann", backpackSize: 4, bagSlotCount: 0))
        let b = world.spawn(Transform(position: Vec3(2, 0, 0)), Name("Bob"), Inventory(owner: "bob", backpackSize: 4, bagSlotCount: 0))
        let aID = world.ensureID(of: a)!, bID = world.ensureID(of: b)!
        try session.commands.run(PlayStartCommand.self, .init(paused: true))
        // The first tool logs the players in to a hub of the world's own.
        _ = try session.commands.run(ChatLogCommand.self, .init(entity: bID))
        let said = try session.commands.run(ChatSendCommand.self, .init(entity: aID, channel: .say, text: "hello"))
        #expect(said.ok)
        #expect(try session.commands.run(ChatLogCommand.self, .init(entity: bID)).chat == ["Ann says: hello"])
        let channel = try session.commands.run(ChatChannelCommand.self, .init(entity: aID, op: "join", channel: "Testers"))
        #expect(channel.ok && channel.channels?.first?.name == "Testers")
        #expect(throws: CommandError.self) { try session.commands.run(GroupStateCommand.self, .init(entity: aID, op: "frobnicate")) }
        try session.commands.run(PlayStopCommand.self)
        #expect(throws: (any Error).self) { try session.commands.run(ChatSendCommand.self, .init(entity: aID, channel: .say, text: "x")) }
    }
}
