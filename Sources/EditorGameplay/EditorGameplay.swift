import EditorCore
import Engine

// The gameplay systems' editor commands (physics, camera rigs, attributes, targeting, inventory,
// mobs, loot, quests, social, maps, instances, races), in a module of their own so that editing
// them rebuilds only this module, not EditorCore and every builder module. They have no tab:
// `EditorBuilders.registerAll()` registers them with `EditorBuilderRegistry.register(commands:)`.
@MainActor
package enum EditorGameplay {
    package static let commands: [any EditorCommand.Type] =
        EditorPhysicsCommands.all + EditorCameraRigCommands.all + EditorAttributeCommands.all + EditorTargetingCommands.all
        + EditorInventoryCommands.all + EditorCraftingCommands.all + EditorMobCommands.all + EditorLootCommands.all + EditorQuestCommands.all
        + EditorSocialCommands.all + EditorMapCommands.all + EditorInstanceCommands.all + EditorRaceCommands.all

    /// The asset inspector sections for loot tables, quests, zone maps and terrain maps.
    package static let inspectors: [@MainActor (EditorBuilderInspection) -> [Widget]?] = [
        { lootInspectorWidgets(session: $0.session, asset: $0.asset, note: $0.note) },
        { questInspectorWidgets(session: $0.session, asset: $0.asset, note: $0.note) },
        { mapZoneInspectorWidgets(session: $0.session, asset: $0.asset, note: $0.note) },
        { terrainMapInspectorWidgets(session: $0.session, asset: $0.asset, note: $0.note) },
    ]

    /// The ids a playtest forwards to a network play client when the call names one.
    package static let clientTools: Set<String> = EditorSocialCommands.clientTools.union(EditorInstanceCommands.clientTools)
}
