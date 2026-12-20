import EditorCore
import Engine
import Foundation

/// The builder tabs of this module: the Visual Script, Behavior Tree, Dialogue, Ability, Weapon, Brain and Strings tabs (see EditorCore/EditorBuilders.swift).
@MainActor
package enum EditorBuildersLogic {
    package static var modules: [EditorBuilderModule] { [visualScript, behaviorTree, dialogue, ability, weapon, brain, strings] }

    static let visualScriptAsset = EditorBuilderAsset(isFile: { $0.isVisualScriptFile($1) }, newTitle: "New Visual Script", newCommand: VScriptNewCommand.id,
                                             create: { $0.run(VScriptNewCommand.self, .init(folder: $1))?.asset },
                                             open: { $0.run(VScriptOpenCommand.self, .init(asset: AssetReference($1))) })

    static var visualScript: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.visualScript, title: "Visual Script", minSize: Vec2(360, 220), commands: EditorVisualScriptCommands.all, asset: visualScriptAsset,
                            inspector: { context in
            let session = context.session, id = context.asset
            guard session.isVisualScriptFile(id) else { return nil }
            let open = Button("Open in Visual Script", role: .primary, name: "openVisualScript") { [unowned session] in
                session.run(VScriptOpenCommand.self, .init(asset: AssetReference(id)))
            }
            open.command = VScriptOpenCommand.id.rawValue
            open.tooltip = "Edit this graph in the Visual Script tab (or double-click it in the Assets panel)"
            let attach = BuilderSceneAction.applyToSelection.button(name: "attachVisualScript", primary: false) { [unowned session] in
                if let entity = session.selection.ids.first { session.run(VScriptAttachCommand.self, .init(asset: AssetReference(id), entity: entity)) }
            }
            attach.command = VScriptAttachCommand.id.rawValue
            attach.tooltip = "Run this graph on the selected entity (adds a VisualScript component)"
            let graph = session.assets?.visualScript(of: id)
            return [HStack(spacing: 6, [open, attach, Spacer()]),
                    context.note("A visual script of \(graph?.nodes.count ?? 0) nodes. It runs on entities with a VisualScript component in play mode and built games.")]
        }) { app in
            let workspace = VisualScriptWorkspace(session: app.session)
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenVisualScript = { [unowned app, unowned workspace] id in
                    guard workspace.open(id) else { return }
                    app.showBuilderPanel(EditorLayout.visualScript)
                }
            })
        }
    }

    static let behaviorTreeAsset = EditorBuilderAsset(isFile: { $0.isBehaviorFile($1) }, newTitle: "New Behavior Tree", newCommand: BehaviorNewCommand.id,
                                             create: { $0.run(BehaviorNewCommand.self, .init(folder: $1))?.asset },
                                             open: { $0.run(BehaviorOpenCommand.self, .init(asset: AssetReference($1))) })

    static var behaviorTree: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.behaviorTree, title: "Behavior Tree", commands: EditorBehaviorCommands.all + EditorNavigationCommands.all, asset: behaviorTreeAsset,
                            inspector: { context in
            let session = context.session, id = context.asset
            guard session.isBehaviorFile(id) else { return nil }
            let open = Button("Open in Behavior Tree Builder", role: .primary, name: "openBehaviorTree") { [unowned session] in
                session.run(BehaviorOpenCommand.self, .init(asset: AssetReference(id)))
            }
            open.command = BehaviorOpenCommand.id.rawValue
            open.tooltip = "Edit this tree in the Behavior Tree tab (or double-click it in the Assets panel)"
            let count = session.assets?.behaviorTreeContents(of: id)?.nodes.count ?? 0
            return [HStack(spacing: 6, [open, Spacer()]),
                    context.note("NPC AI of \(count) node\(count == 1 ? "" : "s"). An entity runs it in play mode with a BehaviorTreeRunner component (behavior.assign).")]
        }) { app in
            let workspace = BehaviorTreeWorkspace(session: app.session)
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenBehavior = { [unowned app, unowned workspace] id in
                    guard workspace.open(id) else { return }
                    app.showBuilderPanel(EditorLayout.behaviorTree)
                }
            })
        }
    }

    static let dialogueAsset = EditorBuilderAsset(isFile: { $0.isDialogueFile($1) }, newTitle: "New Dialogue", newCommand: DialogueNewCommand.id,
                                             create: { $0.run(DialogueNewCommand.self, .init(folder: $1))?.asset },
                                             open: { $0.run(DialogueOpenCommand.self, .init(asset: AssetReference($1))) })

    static var dialogue: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.dialogueBuilder, title: "Dialogue", commands: EditorDialogueCommands.all, asset: dialogueAsset,
                            inspector: { context in
            let session = context.session, id = context.asset
            guard session.isDialogueFile(id) else { return nil }
            let open = Button("Open in Dialogue Builder", role: .primary, name: "openDialogueBuilder") { [unowned session] in
                session.run(DialogueOpenCommand.self, .init(asset: AssetReference(id)))
            }
            open.command = DialogueOpenCommand.id.rawValue
            open.tooltip = "Edit this conversation in the Dialogue tab (or double-click it in the Assets panel)"
            let dialogue = session.assets?.dialogueContents(of: id)
            return [HStack(spacing: 6, [open, Spacer()]),
                    context.note("A conversation of \(dialogue?.nodes.count ?? 0) nodes. A DialoguePlayer component plays it in game; the Dialogue tab has a graph view and a play-through preview.")]
        }) { app in
            let workspace = DialogueWorkspace(session: app.session)
            workspace.images = { [unowned app] path in app.projectTexture(path, fullSize: false) }
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenDialogue = { [unowned app, unowned workspace] id in
                    guard workspace.open(id) else { return }
                    app.showBuilderPanel(EditorLayout.dialogueBuilder)
                }
            })
        }
    }
    static let stringsAsset = EditorBuilderAsset(isFile: { $0.isStringsFile($1) }, newTitle: "New String Table", newCommand: StringsNewCommand.id,
                                                 create: { $0.run(StringsNewCommand.self, .init(folder: $1))?.asset },
                                                 open: { $0.run(StringsOpenCommand.self, .init(asset: AssetReference($1))) })

    static var strings: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.stringsBuilder, title: "Strings", minSize: Vec2(420, 220), commands: EditorStringsCommands.all,
                            asset: stringsAsset, inspector: { context in
            let session = context.session, id = context.asset
            guard session.isStringsFile(id) else { return nil }
            let open = Button("Open in Strings", role: .primary, name: "openStringsBuilder") { [unowned session] in
                session.run(StringsOpenCommand.self, .init(asset: AssetReference(id)))
            }
            open.command = StringsOpenCommand.id.rawValue
            open.tooltip = "Edit this table in the Strings tab (or double-click it in the Assets panel)"
            let table = session.assets?.stringTableContents(of: id)
            let progress = table?.progress.map { "\($0.language) \($0.translated)/\($0.total)" }.joined(separator: ", ") ?? ""
            return [HStack(spacing: 6, [open, Spacer()]),
                    context.note("A string table of \(table?.strings.count ?? 0) keys (\(progress)). Dialogue lines, UI text (textKey) and Timeline subtitles name its keys; games show them in the player's language.")]
        }) { app in
            let workspace = StringsWorkspace(session: app.session)
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenStrings = { [unowned app, unowned workspace] id, language in
                    guard workspace.open(id, language: language) else { return }
                    app.showBuilderPanel(EditorLayout.stringsBuilder)
                }
            })
        }
    }

    static let abilityAsset = EditorBuilderAsset(isFile: { $0.isAbilityFile($1) || $0.isAuraFile($1) }, newTitle: "New Ability",
                                                 newCommand: AbilityNewCommand.id,
                                                 create: { $0.run(AbilityNewCommand.self, .init(folder: $1))?.asset },
                                                 open: { session, id in
        if session.isAuraFile(id) {
            session.run(AuraOpenCommand.self, .init(asset: AssetReference(id)))
        } else {
            session.run(AbilityOpenCommand.self, .init(asset: AssetReference(id)))
        }
    }, openCommand: AbilityOpenCommand.id)

    static var ability: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.abilityBuilder, title: "Ability", minSize: Vec2(420, 240), commands: EditorAbilityCommands.all,
                            asset: abilityAsset, inspector: { context in
            let session = context.session, id = context.asset
            guard session.isAbilityFile(id) || session.isAuraFile(id) else { return nil }
            let open = Button("Open in Ability Builder", role: .primary, name: "openAbilityBuilder") { [unowned session] in
                abilityAsset.open(session, id)
            }
            open.command = AbilityOpenCommand.id.rawValue
            open.tooltip = "Edit this file in the Ability tab (or double-click it in the Assets panel)"
            let text: String
            if let ability = session.assets?.abilityContents(of: id) {
                text = "\(ability.name.isEmpty ? "An ability" : ability.name): \(ability.summaryLine). Units cast it with world.cast(path, by:target:), ability.cast in play mode or the Cast Ability node."
            } else if let aura = session.assets?.auraContents(of: id) {
                text = "An aura: \(aura.summaryLine). Abilities apply it with an applyAura effect naming this file."
            } else {
                text = "This file doesn't import (see the Console)."
            }
            return [HStack(spacing: 6, [open, Spacer()]), context.note(text)]
        }) { app in
            let workspace = AbilityWorkspace(session: app.session)
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenAbility = { [unowned app, unowned workspace] id in
                    guard workspace.open(id) else { return }
                    app.showBuilderPanel(EditorLayout.abilityBuilder)
                }
            })
        }
    }
    static let weaponAsset = EditorBuilderAsset(isFile: { $0.isWeaponFile($1) }, newTitle: "New Weapon", newCommand: WeaponNewCommand.id,
                                                create: { $0.run(WeaponNewCommand.self, .init(folder: $1))?.asset },
                                                open: { $0.run(WeaponOpenCommand.self, .init(asset: AssetReference($1))) })

    static var weapon: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.weaponBuilder, title: "Weapon", minSize: Vec2(420, 240), commands: EditorWeaponCommands.all,
                            asset: weaponAsset, inspector: { context in
            let session = context.session, id = context.asset
            guard session.isWeaponFile(id) else { return nil }
            let open = Button("Open in Weapon Builder", role: .primary, name: "openWeaponBuilder") { [unowned session] in
                session.run(WeaponOpenCommand.self, .init(asset: AssetReference(id)))
            }
            open.command = WeaponOpenCommand.id.rawValue
            open.tooltip = "Edit this file in the Weapon tab (or double-click it in the Assets panel)"
            let text: String
            if let weapon = session.assets?.weaponContents(of: id) {
                text = "\(weapon.displayName): \(weapon.summaryLine). A Weapon component fires it (its weapon path, or an equipped item whose weapon column names it)."
            } else {
                text = "This file doesn't import (see the Console)."
            }
            return [HStack(spacing: 6, [open, Spacer()]), context.note(text)]
        }) { app in
            let workspace = WeaponWorkspace(session: app.session)
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenWeapon = { [unowned app, unowned workspace] id in
                    guard workspace.open(id) else { return }
                    app.showBuilderPanel(EditorLayout.weaponBuilder)
                }
            })
        }
    }

    static let brainAsset = EditorBuilderAsset(isFile: { $0.isBrainFile($1) }, newTitle: "New Brain", newCommand: BrainNewCommand.id,
                                               create: { $0.run(BrainNewCommand.self, .init(folder: $1))?.asset },
                                               open: { $0.run(BrainOpenCommand.self, .init(asset: AssetReference($1))) })

    static var brain: EditorBuilderModule {
        EditorBuilderModule(panelID: EditorLayout.brainBuilder, title: "Brain", minSize: Vec2(420, 240), commands: EditorBrainCommands.all,
                            asset: brainAsset, inspector: { context in
            let session = context.session, id = context.asset
            guard session.isBrainFile(id) else { return nil }
            let open = Button("Open in Brain Builder", role: .primary, name: "openBrainBuilder") { [unowned session] in
                session.run(BrainOpenCommand.self, .init(asset: AssetReference(id)))
            }
            open.command = BrainOpenCommand.id.rawValue
            open.tooltip = "Edit this brain in the Brain tab (or double-click it in the Assets panel)"
            let attach = BuilderSceneAction.applyToSelection.button(name: "assignBrain", primary: false) { [unowned session] in
                if let entity = session.selection.ids.first { session.run(BrainAssignCommand.self, .init(entity: entity, asset: AssetReference(id))) }
            }
            attach.command = BrainAssignCommand.id.rawValue
            attach.tooltip = "Run this brain on the selected entity (adds a BrainRunner and a Perception component)"
            let brain = session.assets?.brainContents(of: id)
            let text = brain.map { "A \($0.kind) brain of \($0.actions.count) actions\($0.goals.isEmpty ? "" : " and \($0.goals.count) goals"). An NPC runs it in play mode with a BrainRunner component (brain.assign); the Brain tab debugs it live." }
                ?? "This file doesn't import (see the Console)."
            return [HStack(spacing: 6, [open, attach, Spacer()]), context.note(text)]
        }) { app in
            let workspace = BrainWorkspace(session: app.session)
            return EditorBuilderTab(workspace: workspace, view: workspace.view, update: { [unowned workspace] _, _ in workspace.update() },
                                    connect: { [unowned app, unowned workspace] in
                app.session.onOpenBrain = { [unowned app, unowned workspace] id in
                    guard workspace.open(id) else { return }
                    app.showBuilderPanel(EditorLayout.brainBuilder)
                }
            })
        }
    }
}

extension EditorApp {
    /// The Visual Script tab (VisualScriptWorkspace.swift).
    public var visualScriptWorkspace: VisualScriptWorkspace! { builderWorkspace(VisualScriptWorkspace.self) }
    /// The Behavior Tree tab (BehaviorTreeWorkspace.swift).
    public var behaviorWorkspace: BehaviorTreeWorkspace! { builderWorkspace(BehaviorTreeWorkspace.self) }
    /// The Dialogue tab (DialogueWorkspace.swift).
    public var dialogueWorkspace: DialogueWorkspace! { builderWorkspace(DialogueWorkspace.self) }
    /// The Ability tab (AbilityWorkspace.swift).
    public var abilityWorkspace: AbilityWorkspace! { builderWorkspace(AbilityWorkspace.self) }
    /// The Weapon tab (WeaponWorkspace.swift).
    public var weaponWorkspace: WeaponWorkspace! { builderWorkspace(WeaponWorkspace.self) }
    /// The Brain tab (BrainWorkspace.swift).
    public var brainWorkspace: BrainWorkspace! { builderWorkspace(BrainWorkspace.self) }
    /// The Strings tab (StringsWorkspace.swift).
    public var stringsWorkspace: StringsWorkspace! { builderWorkspace(StringsWorkspace.self) }
}

extension AssetBrowserModel {
    /// Creates a visual script in the current folder (`vscript.new`) and selects it.
    @discardableResult
    public func newVisualScript() -> AssetID? { newBuilderAsset(EditorBuildersLogic.visualScriptAsset) }

    /// Creates a behavior tree in the current folder (`behavior.new`) and selects it.
    @discardableResult
    public func newBehaviorTree() -> AssetID? { newBuilderAsset(EditorBuildersLogic.behaviorTreeAsset) }

    /// Creates a dialogue in the current folder (`dialogue.new`) and selects it.
    @discardableResult
    public func newDialogue() -> AssetID? { newBuilderAsset(EditorBuildersLogic.dialogueAsset) }

    /// Creates an ability in the current folder (`ability.new`) and selects it.
    @discardableResult
    public func newAbility() -> AssetID? { newBuilderAsset(EditorBuildersLogic.abilityAsset) }

    /// Creates a weapon in the current folder (`weapon.new`) and selects it.
    @discardableResult
    public func newWeapon() -> AssetID? { newBuilderAsset(EditorBuildersLogic.weaponAsset) }
    /// Creates a brain in the current folder (`brain.new`) and selects it.
    @discardableResult
    public func newBrain() -> AssetID? { newBuilderAsset(EditorBuildersLogic.brainAsset) }
}
