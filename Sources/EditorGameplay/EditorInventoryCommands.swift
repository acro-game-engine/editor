import EditorCore
import Engine
import Foundation

// Items and inventories (EngineScene/Gameplay/Items, EngineAssets/Assets/ItemTable.swift) for agent
// playtests: make an item table, give items, move / split / equip / unequip / destroy / drop / use
// them, and read the result with the stats the equipment gives. Every change runs through the
// same World API a server runs for clients (atomic, validated). In edit mode a change is one undo
// step on the Inventory component; while playing it changes the live world.
//
// ```
// item.newTable {folder: "Data", name: "items"}                       // a starter item table (crafting.* for recipes)
// inventory.give {entity: "…", items: [{item: "copperSword"}, {item: "linenCloth", count: 30}]}
// inventory.equip {entity: "…", from: "0:0"}                         // or {unequip: "mainHand"}
// inventory.move {entity: "…", from: "0:1", to: "0:5", count: 10}    // a split; {sort: true} sorts
// inventory.remove {entity: "…", at: "0:2", mode: "drop"}            // destroy | drop | use
// inventory.get {entity: "…"}
// ```

public enum EditorInventoryCommands {
    public static let all: [any EditorCommand.Type] = [
        ItemNewTableCommand.self, InventoryGetCommand.self, InventoryGiveCommand.self, InventoryMoveCommand.self,
        InventoryEquipCommand.self, InventoryRemoveCommand.self,
    ]

    static let locationDoc = "Locations are \"container:slot\" (\"0:3\": the backpack's 4th slot; containers 1… are the bags in bag slots 1…) or an equipment slot name (head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger1, finger2, trinket1, trinket2, mainHand, offHand, ranged, bag1…)."
}

/// One slot as the tools report it.
public struct InventorySlotInfo: Codable, Equatable, Sendable {
    public var location: String
    public var item: String
    public var name: String
    public var count: Int
    public var id: UInt64
    public var durability: Int?
    public var maxDurability: Int?
    public var boundTo: String?
    public var properties: [String: String]?
}

/// An entity's inventory as the tools report it.
public struct InventoryResult: Codable, Equatable, Sendable {
    public var entity: EntityID
    public var owner: String
    public var table: String
    public var characterClass: String
    public var revision: UInt64
    /// Slot counts per container ([0] the backpack).
    public var containerSizes: [Int]
    public var freeSlots: Int
    public var items: [InventorySlotInfo]
    public var equipment: [InventorySlotInfo]
    /// Item id → how many (bags and equipment).
    public var counts: [String: Int]
    public var money: Int
    /// Other currencies by name.
    public var currencies: [String: Int]?
    /// What the items weigh, and the limit (the carryWeight stat, else Inventory.maxWeight; absent: none).
    public var weight: Double
    public var weightLimit: Double?
    /// The recipe table it crafts from (Inventory.recipes) and its crafting in progress.
    public var recipes: String?
    public var crafting: CraftingJobInfo?
    /// The stat modifiers equipment gives (sources "item:<instance id>").
    public var modifiers: [StatModifier]
    /// What other players see.
    public var visuals: [EquippedVisual]
    /// Recent item log lines for this entity (newest last).
    public var log: [String]
    /// Unknown items, a missing table, item table problems.
    public var warnings: [String]
}

/// What a change did, and the inventory after.
public struct InventoryChangeResult: Codable, Equatable, Sendable {
    public var ok: Bool
    /// An ItemFailure name when refused (inventoryFull, cannotEquipThere, requirementsNotMet, bagNotEmpty, staleItem…).
    public var failure: String?
    public var message: String
    public var placed: [String]
    public var removed: Int
    public var inventory: InventoryResult
}

extension EditorSession {
    /// Makes the editor's world read item tables from the project (play mode's gameplay systems do it too).
    func prepareItems() {
        if world.items.catalogLoader == nil { world.useItemTables(from: { [weak self] in self?.assets }) }
    }

    func requireInventory(_ id: EntityID, _ title: String) throws -> Entity {
        prepareItems()
        let entity = try world.require(id)
        guard world.has(Inventory.self, for: entity) else {
            throw CommandError.failed("\(title): the entity has no Inventory (component.add {component: \"Inventory\", value: {table: \"Data/Items.table\"}} first, or pass `table` to inventory.give)")
        }
        return entity
    }

    func inventoryResult(_ id: EntityID) throws -> InventoryResult {
        let entity = try world.require(id)
        let inventory = try commands.require(world.get(Inventory.self, for: entity), "Inventory")
        func info(_ location: ItemLocation, _ item: ItemInstance) -> InventorySlotInfo {
            let d = world.items.definition(item.item, table: inventory.table)
            return InventorySlotInfo(location: location.description, item: item.item, name: d?.displayName ?? item.item, count: item.count, id: item.id,
                                     durability: (d?.durability ?? 0) > 0 ? item.durability : nil, maxDurability: (d?.durability ?? 0) > 0 ? d?.durability : nil,
                                     boundTo: item.boundTo.isEmpty ? nil : item.boundTo, properties: item.properties.isEmpty ? nil : item.properties)
        }
        var warnings: [String] = []
        if !inventory.table.isEmpty {
            if let catalog = world.items.catalogLoader?(inventory.table) {
                warnings += catalog.problems.map { "\(inventory.table): \($0)" }
            } else {
                warnings.append("no item table '\(inventory.table)'")
            }
        }
        for (location, item) in inventory.allItems where world.items.definition(item.item, table: inventory.table) == nil {
            warnings.append("\(location): unknown item '\(item.item)'")
        }
        let all = inventory.allItems
        let log = world.items.log.filter { $0.entity == entity }.suffix(10).map { "\($0.action) \($0.item)\($0.count > 0 ? " ×\($0.count)" : "")\($0.message.isEmpty ? "" : ": \($0.message)")" }
        return InventoryResult(entity: id, owner: inventory.owner, table: inventory.table, characterClass: inventory.characterClass, revision: inventory.revision,
                               containerSizes: inventory.containers.map(\.slots.count), freeSlots: inventory.freeSlotCount,
                               items: all.filter { !$0.location.isEquipment }.map { info($0.location, $0.item) },
                               equipment: all.filter { $0.location.isEquipment }.map { info($0.location, $0.item) },
                               counts: all.reduce(into: [:]) { $0[$1.item.item, default: 0] += $1.item.count },
                               money: inventory.money, currencies: inventory.currencies.isEmpty ? nil : inventory.currencies,
                               weight: world.inventoryWeight(of: entity), weightLimit: world.weightLimit(of: entity) > 0 ? world.weightLimit(of: entity) : nil,
                               recipes: inventory.recipes.isEmpty ? nil : inventory.recipes,
                               crafting: world.craftingJob(of: entity).map { j in
                                   CraftingJobInfo(recipe: j.recipe, left: j.left, done: j.done, progress: j.progress, remaining: j.remaining,
                                                   station: j.station.flatMap { world.id(of: $0) })
                               },
                               modifiers: world.equipmentModifiers(inventory), visuals: world.equipmentVisuals(inventory).items,
                               log: Array(log), warnings: warnings)
    }

    /// Runs an item operation. In edit mode the inventory change becomes one undo step (stats and
    /// visuals follow when play starts); while playing it is the live change.
    func changeInventory(_ id: EntityID, _ title: String, _ operation: (Entity) -> ItemResult) throws -> InventoryChangeResult {
        let entity = try requireInventory(id, title)
        let oldInventory = world.get(Inventory.self, for: entity)!
        let oldAttributes = world.get(Attributes.self, for: entity), oldVisuals = world.get(EquipmentVisuals.self, for: entity)
        let result = operation(entity)
        if !isPlaying, result.succeeded, let newInventory = world.get(Inventory.self, for: entity), newInventory != oldInventory {
            world.add(oldInventory, to: entity)
            if let oldAttributes { world.add(oldAttributes, to: entity) }
            if let oldVisuals { world.add(oldVisuals, to: entity) } else { world.remove(EquipmentVisuals.self, from: entity) }
            try commands.check(perform(try SetComponentCommand(entity, to: newInventory, in: world, label: title)), title)
        }
        return InventoryChangeResult(ok: result.succeeded, failure: result.failure?.rawValue, message: result.message,
                                     placed: result.placed.map(\.description), removed: result.removed, inventory: try inventoryResult(id))
    }
}

func parseLocation(_ text: String?, _ name: String, _ title: String) throws -> ItemLocation? {
    guard let text, !text.isEmpty else { return nil }
    guard let location = ItemLocation(text: text) else { throw CommandError.failed("\(title): `\(name)` '\(text)' isn't a location. " + EditorInventoryCommands.locationDoc) }
    return location
}

public enum ItemNewTableCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "Items" (the file gets ".table").
        public var name: String?
        public init(folder: String? = nil, name: String? = nil) {
            self.folder = folder
            self.name = name
        }
    }

    public static let id: CommandID = "item.newTable"
    public static let title = "New Item Table"
    public static let doc = "Writes a starter item table (a .table with columns name, description, icon, quality, stackSize, slot, stats, useAbility, consumeOnUse, bind, unique, durability, sellPrice, weight, level, classes, requires, bagSlots, visual, bone, covers, shell, finish, hidesHair, dye, visuals, sheath; rows: a one-hand sword, a two-hand axe with a level and strength requirement, a buckler, a cap, a class-restricted robe, a unique bind-on-pickup ring, two bags, a potion, trade goods and crafting materials for crafting.newTable) and imports it. Edit it with table.edit like any data table and point an entity's Inventory.table at it. `stats` is text: \"strength +10, critChance +5%, armor x1.1, speed =7\" (stat modifiers while equipped). `slot`: none, head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger, trinket, oneHand, mainHand, offHand, twoHand, ranged, bag. `bind`: none, pickup, equip, use. `weight` counts against Inventory.maxWeight (or a carryWeight stat): grants past it are refused as tooHeavy. `useAbility` is an .ability, `visual` a .meshbuild attached to `bone` when equipped. On characters with a CharacterAppearance: `covers` (body regions hidden: head, torso, upperArms, forearms, hands, thighs, shins, feet, arms, legs), `shell` (meters a skinned shell over them stands off), `finish` (cloth, leather, mail, plate), `hidesHair`, `dye` (\"primary #8a8f99, trim #c9a640\"), `visuals` (\"dwarf=Items/HelmDwarf.meshbuild\"), `sheath` (none, back, hip). Warnings report unknown slots, stats that don't parse, missing abilities, icons and visuals, stacking equipment and bags without slots."
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> TableResult {
        let table = DataTable.starterItemTable
        let id = try session.commands.require(session.createTableAsset(in: arguments.folder ?? "", name: arguments.name ?? "Items", table: table), title)
        return TableResult(id, table, in: session)
    }
}

public enum InventoryGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public init(entity: EntityID) { self.entity = entity }
    }

    public static let id: CommandID = "inventory.get"
    public static let title = "Get Inventory"
    public static let doc = "Reads an entity's Inventory: every item with its location, count, unique instance id, durability, binding and per-instance properties; equipment; container sizes and free slots; counts by item; money, other currencies, the weight carried and its limit; the recipe table and crafting in progress; the stat modifiers the equipment gives; what other players see (EquipmentVisuals); recent item log lines (including refusals) and warnings (unknown items, a missing or broken item table). " + EditorInventoryCommands.locationDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InventoryResult {
        _ = try session.requireInventory(arguments.entity, title)
        return try session.inventoryResult(arguments.entity)
    }
}

public enum InventoryGiveCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// {item, count, properties}.
        public var items: [ItemGrant]
        /// Adds an Inventory reading this item table when the entity has none.
        public var table: String?
        /// Money (the smallest coin) given with the items.
        public var money: Int?
        /// Other currencies by name given with the items ({"honor": 50}).
        public var currencies: [String: Int]?
        public init(entity: EntityID, items: [ItemGrant] = [], table: String? = nil, money: Int? = nil, currencies: [String: Int]? = nil) {
            self.entity = entity
            self.items = items
            self.table = table
            self.money = money
            self.currencies = currencies
        }
    }

    public static let id: CommandID = "inventory.give"
    public static let title = "Give Items"
    public static let doc = "Puts items in an entity's bags, as loot or a quest reward would (World.grantItems): `items` [{item (an item table row id), count, properties (per-instance data such as a random suffix)}], with `money` and `currencies` ({\"honor\": 50}: Inventory.currencies) in the same edit. All or nothing: refused when they don't all fit, would take it over its weight limit (tooHeavy), an item is unknown, or a unique item is already owned. Stacks fill first; bind-on-pickup items bind to the inventory's owner. With `table`, an entity without an Inventory gets one reading that item table. Returns where they went and the inventory."
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InventoryChangeResult {
        guard !arguments.items.isEmpty || (arguments.money ?? 0) != 0 || !(arguments.currencies ?? [:]).isEmpty else {
            throw CommandError.failed("\(title): give at least one item, money or a currency")
        }
        let entity = try session.world.require(arguments.entity)
        if !session.world.has(Inventory.self, for: entity) {
            guard let table = arguments.table else {
                throw CommandError.failed("\(title): the entity has no Inventory; pass `table` (an item table) to give it one")
            }
            try session.commands.check(session.perform(try AddComponentCommand(entity, Inventory(table: table), in: session.world, label: title)), title)
        }
        return try session.changeInventory(arguments.entity, title) {
            session.world.grantItems(arguments.items, money: arguments.money ?? 0, currencies: arguments.currencies ?? [:], to: $0)
        }
    }
}

public enum InventoryMoveCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var from: String?
        /// Empty with a `count`: a split into the first free slot.
        public var to: String?
        /// Part of the stack (a split, or a partial merge); omit for the whole stack.
        public var count: Int?
        /// Merge stacks and order the bags instead.
        public var sort: Bool?
        /// The instance id expected at `from` (refused as stale if another item is there).
        public var expect: UInt64?
        /// Network play: send it as this client (its player is `entity`) and wait for the server.
        public var client: Int?
        public init(entity: EntityID, from: String? = nil, to: String? = nil, count: Int? = nil, sort: Bool? = nil, expect: UInt64? = nil,
                    client: Int? = nil) {
            self.entity = entity
            self.from = from
            self.to = to
            self.count = count
            self.sort = sort
            self.expect = expect
            self.client = client
        }
    }

    public static let id: CommandID = "inventory.move"
    public static let title = "Move Item"
    public static let doc = "Moves `count` (default: the whole stack) of the item at `from` to `to`: into an empty slot (a split when it is part of the stack), onto a stack of the same item (merging up to the stack size), or swapping with what is there (whole stacks). An equipment slot as `to` equips; as `from` unequips. Without `to` and with a `count`, splits into the first free slot. `sort: true` merges stacks and orders the bags instead. Bags: a bag item in a bag slot (bag1…) adds a container; it can't leave while it holds items or go inside itself. " + EditorNetPlay.clientToolDoc + EditorInventoryCommands.locationDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InventoryChangeResult {
        if let client = arguments.client {
            if arguments.sort == true { return try session.changeInventoryAsClient(client, arguments.entity, title) { $0.sort() } }
            guard let from = try parseLocation(arguments.from, "from", title) else { throw CommandError.failed("\(title): give `from` (or `sort: true`)") }
            let to = try parseLocation(arguments.to, "to", title)
            return try session.changeInventoryAsClient(client, arguments.entity, title) { inventory in
                if let to { return inventory.send(.move, from: from, to: to, count: arguments.count ?? 0, expect: arguments.expect ?? 0) }
                return inventory.send(.split, from: from, count: arguments.count ?? 0, expect: arguments.expect ?? 0)
            }
        }
        if arguments.sort == true { return try session.changeInventory(arguments.entity, title) { session.world.sortInventory(of: $0) } }
        guard let from = try parseLocation(arguments.from, "from", title) else { throw CommandError.failed("\(title): give `from` (or `sort: true`)") }
        let to = try parseLocation(arguments.to, "to", title)
        return try session.changeInventory(arguments.entity, title) { entity in
            if let to { return session.world.moveItem(from: from, to: to, count: arguments.count, expect: arguments.expect, in: entity) }
            guard let count = arguments.count else { return ItemResult(failure: .badLocation, message: "give `to`, or a `count` to split into a free slot") }
            return session.world.splitItem(from: from, count: count, expect: arguments.expect, in: entity)
        }
    }
}

public enum InventoryEquipCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        /// The bag location of the item to equip.
        public var from: String?
        /// The equipment slot (default: the first fitting empty one, else a swap).
        public var slot: String?
        /// Instead: take off what is in this equipment slot (into `to` or the first free slot).
        public var unequip: String?
        public var to: String?
        /// Network play: send it as this client (its player is `entity`) and wait for the server.
        public var client: Int?
        public init(entity: EntityID, from: String? = nil, slot: String? = nil, unequip: String? = nil, to: String? = nil, client: Int? = nil) {
            self.entity = entity
            self.from = from
            self.slot = slot
            self.unequip = unequip
            self.to = to
            self.client = client
        }
    }

    public static let id: CommandID = "inventory.equip"
    public static let title = "Equip Item"
    public static let doc = "Equips the item at `from` (in `slot`, or the first fitting empty slot, else swapping with what is there), or with `unequip: \"mainHand\"` takes an item off (into `to` or the first free slot). Checks the item's slot kind, level (the `level` stat), classes (Inventory.characterClass) and `requires` condition; binds bind-on-equip items. Equipping adds the item's stats as Attributes modifiers (source \"item:<instance id>\"; broken items give none) and updates EquipmentVisuals (the item's .meshbuild attaches to its bone while playing). A two-hand weapon sends the off-hand item to the bags. " + EditorNetPlay.clientToolDoc + EditorInventoryCommands.locationDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InventoryChangeResult {
        if let client = arguments.client {
            if let slot = arguments.unequip, !slot.isEmpty {
                let to = try parseLocation(arguments.to, "to", title)
                return try session.changeInventoryAsClient(client, arguments.entity, title) { $0.unequip(slot, to: to) }
            }
            guard let from = try parseLocation(arguments.from, "from", title) else { throw CommandError.failed("\(title): give `from` or `unequip`") }
            return try session.changeInventoryAsClient(client, arguments.entity, title) { $0.equip(from: from, slot: arguments.slot ?? "") }
        }
        if let slot = arguments.unequip, !slot.isEmpty {
            let to = try parseLocation(arguments.to, "to", title)
            return try session.changeInventory(arguments.entity, title) { session.world.unequipItem(slot, to: to, in: $0) }
        }
        guard let from = try parseLocation(arguments.from, "from", title) else { throw CommandError.failed("\(title): give `from` or `unequip`") }
        return try session.changeInventory(arguments.entity, title) { session.world.equipItem(from: from, slot: arguments.slot, in: $0) }
    }
}

public enum InventoryRemoveCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var at: String
        /// Default: the whole stack (use: one).
        public var count: Int?
        /// destroy (default), drop (a Loot entity in front of it) or use (casts its use ability, consumes one).
        public var mode: String?
        /// A use's target entity.
        public var target: EntityID?
        public init(entity: EntityID, at: String, count: Int? = nil, mode: String? = nil, target: EntityID? = nil) {
            self.entity = entity
            self.at = at
            self.count = count
            self.mode = mode
            self.target = target
        }
    }

    public static let id: CommandID = "inventory.remove"
    public static let title = "Remove Item"
    public static let doc = "Takes the item at `at` out of the inventory: `mode` destroy (default; `count` or the whole stack), drop (on the ground in front of the entity as a Loot entity anyone can loot; soulbound items can't be dropped) or use (casts the item's useAbility on `target` and, for consumables, takes one). " + EditorInventoryCommands.locationDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InventoryChangeResult {
        guard let at = try parseLocation(arguments.at, "at", title) else { throw CommandError.failed("\(title): give `at`") }
        let mode = arguments.mode ?? "destroy"
        let target = try arguments.target.map { try session.world.require($0) }
        switch mode {
        case "destroy": return try session.changeInventory(arguments.entity, title) { session.world.destroyItem(at: at, count: arguments.count, in: $0) }
        case "drop": return try session.changeInventory(arguments.entity, title) { session.world.dropItem(at: at, count: arguments.count, from: $0) }
        case "use": return try session.changeInventory(arguments.entity, title) { session.world.useItem(at: at, target: target, by: $0) }
        default: throw CommandError.failed("\(title): `mode` is destroy, drop or use, not '\(mode)'")
        }
    }
}

extension EditorSession {
    /// Sends an inventory request through client `index` (its player is `entity`) and waits for
    /// the reply; returns it as the inventory tools do, with the server's inventory after.
    func changeInventoryAsClient(_ index: Int, _ entity: EntityID, _ title: String,
                                 _ send: (NetInventoryClient) -> UInt32) throws -> InventoryChangeResult {
        let gameplay = try netGameplay(client: index, player: entity, title)
        guard let inventory = gameplay.inventory else { throw CommandError.failed("\(title): client \(index) runs no inventory service") }
        try awaitNetAnswer(title) { inventory.inventory != nil }  // the first update: requests check the instance ids it shows
        var wanted: UInt32 = 0
        var reply: InventoryReply?
        let previous = inventory.onReply
        inventory.onReply = { answer, request in
            previous?(answer, request)
            if request.request == wanted { reply = answer }
        }
        defer { inventory.onReply = previous }
        let pending = inventory.pendingRequests
        wanted = send(inventory)
        guard inventory.pendingRequests > pending else { throw CommandError.failed("\(title): client \(index) couldn't send the request") }
        try awaitNetAnswer(title) { reply != nil }
        let answer = reply!
        return InventoryChangeResult(ok: answer.accepted, failure: answer.failure.isEmpty ? nil : answer.failure, message: answer.message,
                                     placed: [], removed: Int(answer.removed), inventory: try inventoryResult(entity))
    }
}
