import EditorCore
import Engine
import Foundation

// Crafting (Roadmap 5B; EngineGameplay/Items/Crafting.swift, EngineAssets/Assets/RecipeTable.swift):
// make a recipe table, read recipes with warnings and what a character can craft now, and craft
// as a character through the same World API a server runs for `InventoryOp.craft`. A recipe
// table is a data table (edit it with table.* or the Data Table tab); an Inventory's `recipes`
// names the one its character crafts from, a CraftingStation's `recipes` adds its own.
//
// ```
// crafting.newTable {folder: "Data", name: "Recipes"}                      // starter recipes for the starter item table
// crafting.get {path: "Data/Recipes.table", itemTable: "Data/Items.table"}  // recipes and warnings
// crafting.get {entity: "…"}                                               // what it can craft now, and why not
// crafting.craft {entity: "…", recipe: "copperSword", quantity: 2}         // edit mode: done at once, one undo step
// ```

public enum EditorCraftingCommands {
    public static let all: [any EditorCommand.Type] = [CraftingNewTableCommand.self, CraftingGetCommand.self, CraftingCraftCommand.self]

    static let tableDoc = "A recipe table is a .table with the columns `inputs` and `outputs` (item lists as text: \"copperBar x3, leatherStrip\"); optional name, description, icon, category, time (seconds per craft; 0: at once), station (a CraftingStation kind needed in range: anvil, forge…), money, currencies (\"valeTokens 5\"), level (the `level` stat) and requires (a stat formula: \"smithing >= 20\"). Point an Inventory's `recipes` at it (a CraftingStation's `recipes` adds a table for anyone using it)."
}

/// One recipe as the tools report it.
public struct RecipeInfo: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var category: String?
    public var inputs: [ItemGrant]
    public var outputs: [ItemGrant]
    public var time: Double
    public var station: String?
    public var money: Int?
    public var currencies: [String: Int]?
    public var level: Int?
    public var requires: String?
    /// With an entity: whether it could start it now, and why not.
    public var canCraft: Bool?
    public var failure: String?
    public var reason: String?
}

/// A character's crafting in progress.
public struct CraftingJobInfo: Codable, Equatable, Sendable {
    public var recipe: String
    public var left: Int
    public var done: Int
    public var progress: Double
    public var remaining: Double
    public var station: EntityID?
}

public struct CraftingResult: Codable, Equatable, Sendable {
    /// The recipe table read (a path, or the entity's Inventory.recipes).
    public var table: String
    public var recipes: [RecipeInfo]
    public var job: CraftingJobInfo?
    /// Recent crafting events of the entity ("crafted copperSword ×2", "failed smeltCopper: needs 2 Copper Ore").
    public var events: [String]?
    public var warnings: [String]
}

extension EditorSession {
    func recipeInfo(_ recipe: CraftingRecipe, entity: Entity? = nil, station: Entity? = nil) -> RecipeInfo {
        var info = RecipeInfo(id: recipe.id, name: recipe.displayName, category: recipe.category.isEmpty ? nil : recipe.category, inputs: recipe.inputs,
                              outputs: recipe.outputs, time: recipe.time, station: recipe.station.isEmpty ? nil : recipe.station,
                              money: recipe.money > 0 ? recipe.money : nil, currencies: recipe.currencies.isEmpty ? nil : recipe.currencies,
                              level: recipe.level > 0 ? recipe.level : nil, requires: recipe.requires.isEmpty ? nil : recipe.requires)
        if let entity {
            let problem = world.craftingProblem(recipe.id, station: station, by: entity)
            info.canCraft = problem == nil
            info.failure = problem?.failure.rawValue
            info.reason = problem?.message
        }
        return info
    }

    func craftingResult(entity: Entity?, station: Entity?, path: String?, itemTable: String?) throws -> CraftingResult {
        prepareItems()
        var warnings: [String] = []
        var recipes: [CraftingRecipe] = []
        var tablePath = path ?? ""
        if let path, !path.isEmpty {
            guard let assets, let reader = assets.dataTable(path: path) else { throw CommandError.failed("Get Recipes: no data table '\(path)'") }
            guard reader.table.isRecipeTable else { throw CommandError.failed("Get Recipes: '\(path)' isn't a recipe table (it needs `inputs` and `outputs` columns)") }
            recipes = reader.table.recipes
            let items = itemTable ?? entity.flatMap { world.get(Inventory.self, for: $0)?.table } ?? ""
            warnings += assets.recipeTableIssues(reader.table, itemTable: items).map(\.description)
            if !items.isEmpty, assets.itemCatalog(path: items) == nil { warnings.append("no item table '\(items)'") }
        } else if let entity {
            let inventory = try commands.require(world.get(Inventory.self, for: entity), "Inventory")
            tablePath = inventory.recipes
            if !inventory.recipes.isEmpty, world.crafting.recipeLoader?(inventory.recipes) == nil {
                warnings.append("no recipe table '\(inventory.recipes)' (Inventory.recipes)")
            }
            if let path = inventory.recipes.isEmpty ? nil : inventory.recipes, let catalog = world.crafting.recipeLoader?(path) {
                warnings += catalog.problems.map { "\(path): \($0)" }
            }
            recipes = world.recipes(for: entity, at: station)
            if recipes.isEmpty { warnings.append("it knows no recipes: set its Inventory.recipes to a recipe table (crafting.newTable makes one)") }
        } else {
            throw CommandError.failed("Get Recipes: give `path` (a recipe table) or `entity` (a character with an Inventory)")
        }
        var job: CraftingJobInfo?
        var events: [String]?
        if let entity {
            if let j = world.craftingJob(of: entity) {
                job = CraftingJobInfo(recipe: j.recipe, left: j.left, done: j.done, progress: j.progress, remaining: j.remaining,
                                      station: j.station.flatMap { world.id(of: $0) })
            }
            events = world.crafting.events.filter { $0.entity == entity }.suffix(10).map {
                "\($0.kind.rawValue) \($0.recipe)\($0.count > 0 ? " ×\($0.count)" : "")\($0.message.isEmpty ? "" : ": \($0.message)")"
            }
        }
        return CraftingResult(table: tablePath, recipes: recipes.map { recipeInfo($0, entity: path == nil ? entity : nil, station: station) }, job: job,
                              events: events, warnings: warnings)
    }
}

public enum CraftingNewTableCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var folder: String?
        /// Default "Recipes" (the file gets ".table").
        public var name: String?
        public init(folder: String? = nil, name: String? = nil) {
            self.folder = folder
            self.name = name
        }
    }

    public static let id: CommandID = "crafting.newTable"
    public static let title = "New Recipe Table"
    public static let doc = "Writes a starter recipe table for the starter item table (item.newTable) and imports it: smelting copper at a forge, a copper sword at an anvil for a little money, a pouch and a healing potion anywhere, and a ring that costs a currency and needs level 10. " + EditorCraftingCommands.tableDoc + " Warnings report item lists that don't parse, recipes that make or cost nothing, negative times and costs and requirements that don't parse."
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> TableResult {
        let table = DataTable.starterRecipeTable
        let id = try session.commands.require(session.createTableAsset(in: arguments.folder ?? "", name: arguments.name ?? "Recipes", table: table), title)
        return TableResult(id, table, in: session)
    }
}

public enum CraftingGetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// A recipe table.
        public var path: String?
        /// A character: its recipes (Inventory.recipes, plus the station's) with whether it can craft each now.
        public var entity: EntityID?
        /// A CraftingStation entity the character stands at.
        public var station: EntityID?
        /// The item table recipes are checked against (default: the entity's Inventory.table).
        public var itemTable: String?
        public init(path: String? = nil, entity: EntityID? = nil, station: EntityID? = nil, itemTable: String? = nil) {
            self.path = path
            self.entity = entity
            self.station = station
            self.itemTable = itemTable
        }
    }

    public static let id: CommandID = "crafting.get"
    public static let title = "Get Recipes"
    public static let doc = "Reads recipes: with `path`, a recipe table's recipes and warnings (items checked against `itemTable`); with `entity`, the recipes that character can use (its Inventory.recipes table, registered ones, and `station`'s own table) with `canCraft`, `failure` and `reason` for each (unknownRecipe, requirementsNotMet, noStation, missingMaterials, notEnoughMoney, notEnoughCurrency, busy), its crafting job in progress and recent crafting events. " + EditorCraftingCommands.tableDoc
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> CraftingResult {
        let entity = try arguments.entity.map { try session.world.require($0) }
        let station = try arguments.station.map { try session.world.require($0) }
        return try session.craftingResult(entity: entity, station: station, path: arguments.path, itemTable: arguments.itemTable)
    }
}

public enum CraftingCraftCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public var entity: EntityID
        public var recipe: String?
        /// Crafts (default 1).
        public var quantity: Int?
        /// The CraftingStation to craft at (default: the nearest of the recipe's kind in range).
        public var station: EntityID?
        /// Stop the craft in progress instead.
        public var cancel: Bool?
        /// Network play: send it as this client (its player is `entity`) and wait for the server.
        public var client: Int?
        public init(entity: EntityID, recipe: String? = nil, quantity: Int? = nil, station: EntityID? = nil, cancel: Bool? = nil, client: Int? = nil) {
            self.entity = entity
            self.recipe = recipe
            self.quantity = quantity
            self.station = station
            self.cancel = cancel
            self.client = client
        }
    }

    public static let id: CommandID = "crafting.craft"
    public static let title = "Craft"
    public static let doc = "Crafts `recipe` `quantity` times as `entity` (World.startCrafting): checks the recipe, requirements, station (`station`, or the nearest CraftingStation of the recipe's kind in range), materials, money and currencies, then takes the inputs and gives the outputs, each craft one atomic edit (gear gets a `crafter` property). While playing a recipe with a `time` runs as a job the items system finishes (crafting.get shows it); in edit mode every craft happens at once as one undo step. `cancel: true` stops the job. Refusals come back as `failure` (unknownRecipe, missingMaterials, noStation, requirementsNotMet, notEnoughMoney, notEnoughCurrency, inventoryFull, tooHeavy, busy). " + EditorNetPlay.clientToolDoc
    public static let isUndoable = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> InventoryChangeResult {
        if let client = arguments.client {
            if arguments.cancel == true { return try session.changeInventoryAsClient(client, arguments.entity, title) { $0.cancelCraft() } }
            guard let recipe = arguments.recipe else { throw CommandError.failed("\(title): give `recipe` (or `cancel: true`)") }
            return try session.changeInventoryAsClient(client, arguments.entity, title) { inventory in
                inventory.craft(recipe, quantity: arguments.quantity ?? 1, station: arguments.station)
            }
        }
        let station = try arguments.station.map { try session.world.require($0) }
        if arguments.cancel == true { return try session.changeInventory(arguments.entity, title) { session.world.cancelCrafting(by: $0) } }
        guard let recipe = arguments.recipe else { throw CommandError.failed("\(title): give `recipe` (or `cancel: true`)") }
        let quantity = arguments.quantity ?? 1
        return try session.changeInventory(arguments.entity, title) { entity in
            let started = session.world.startCrafting(recipe, quantity: quantity, station: station, by: entity)
            guard started.succeeded, !session.isPlaying, let job = session.world.craftingJob(of: entity) else { return started }
            // Edit mode: nothing ticks, so the job runs to its end now (each craft still checked and committed).
            session.world.updateCrafting(dt: Float(job.time * Double(job.left)) + 0.001)
            if let failed = session.world.crafting.events.last(where: { $0.entity == entity }), failed.kind == .failed {
                // Crafts done before the failure stay (and become the undo step).
                guard failed.count > 0 else { return ItemResult(failure: failed.failure, message: failed.message, item: recipe) }
                return ItemResult(message: "crafted \(failed.count) of \(quantity), then: \(failed.message)", item: recipe)
            }
            return ItemResult(message: "crafted \(quantity)", item: recipe)
        }
    }
}
