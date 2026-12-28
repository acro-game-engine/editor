# Editor MCP tool reference

Generated from the editor's command registry by `swift run Editor --mcp-tool-docs > docs/MCPTools.md`;
`swift test --filter ToolReferenceTests` fails when it is out of date. Every editor command is a tool
named by its id (see README › Use the editor › AI control). 553 tools.

Hints: **read-only** (changes nothing), **undoable** (one undo step, labeled "AI: …" when an MCP client
made it), **destructive** (can lose work undo can't bring back; needs `confirm: true`), **idempotent**
(running it again changes nothing more), **deferred** (answers after a frame or more). Types: entity ids
are 32-hex strings, assets `asset:<id>[#object]` references, vectors `[x, y, z]` number arrays, `?` marks
optional arguments.

| Namespace | Tools |
|---|---|
| `ability` | [`ability.cast`](#abilitycast), [`ability.edit`](#abilityedit), [`ability.examples`](#abilityexamples), [`ability.get`](#abilityget), [`ability.log`](#abilitylog), [`ability.new`](#abilitynew), [`ability.open`](#abilityopen), [`ability.preview`](#abilitypreview), [`ability.set`](#abilityset), [`ability.state`](#abilitystate) |
| `achievements` | [`achievements.get`](#achievementsget), [`achievements.new`](#achievementsnew), [`achievements.reset`](#achievementsreset), [`achievements.setStat`](#achievementssetstat), [`achievements.unlock`](#achievementsunlock) |
| `activity` | [`activity.clear`](#activityclear), [`activity.list`](#activitylist), [`activity.revert`](#activityrevert) |
| `ai` | [`ai.settings`](#aisettings) |
| `animGraph` | [`animGraph.assign`](#animgraphassign), [`animGraph.bones`](#animgraphbones), [`animGraph.clipEvents`](#animgraphclipevents), [`animGraph.edit`](#animgraphedit), [`animGraph.get`](#animgraphget), [`animGraph.hitboxes`](#animgraphhitboxes), [`animGraph.new`](#animgraphnew), [`animGraph.open`](#animgraphopen), [`animGraph.set`](#animgraphset), [`animGraph.setClipEvents`](#animgraphsetclipevents) |
| `appearance` | [`appearance.get`](#appearanceget), [`appearance.set`](#appearanceset) |
| `asset` | [`asset.applySettings`](#assetapplysettings), [`asset.assign`](#assetassign), [`asset.delete`](#assetdelete), [`asset.extractMaterials`](#assetextractmaterials), [`asset.get`](#assetget), [`asset.import`](#assetimport), [`asset.instantiate`](#assetinstantiate), [`asset.list`](#assetlist), [`asset.move`](#assetmove), [`asset.newFolder`](#assetnewfolder), [`asset.newMaterial`](#assetnewmaterial), [`asset.newProceduralTexture`](#assetnewproceduraltexture), [`asset.openPopOut`](#assetopenpopout), [`asset.reimport`](#assetreimport), [`asset.rename`](#assetrename), [`asset.select`](#assetselect), [`asset.setProceduralTexture`](#assetsetproceduraltexture), [`asset.waitForImports`](#assetwaitforimports) |
| `attributes` | [`attributes.addModifier`](#attributesaddmodifier), [`attributes.gain`](#attributesgain), [`attributes.get`](#attributesget), [`attributes.newTable`](#attributesnewtable), [`attributes.removeModifiers`](#attributesremovemodifiers), [`attributes.set`](#attributesset), [`attributes.spend`](#attributesspend) |
| `audio` | [`audio.info`](#audioinfo), [`audio.preview`](#audiopreview) |
| `aura` | [`aura.edit`](#auraedit), [`aura.get`](#auraget), [`aura.new`](#auranew), [`aura.open`](#auraopen), [`aura.set`](#auraset) |
| `behavior` | [`behavior.assign`](#behaviorassign), [`behavior.debug`](#behaviordebug), [`behavior.edit`](#behavioredit), [`behavior.get`](#behaviorget), [`behavior.navigation`](#behaviornavigation), [`behavior.new`](#behaviornew), [`behavior.open`](#behavioropen), [`behavior.set`](#behaviorset) |
| `brain` | [`brain.assign`](#brainassign), [`brain.edit`](#brainedit), [`brain.examples`](#brainexamples), [`brain.get`](#brainget), [`brain.new`](#brainnew), [`brain.open`](#brainopen), [`brain.preview`](#brainpreview), [`brain.set`](#brainset), [`brain.state`](#brainstate) |
| `builder` | [`builder.select`](#builderselect) |
| `cameraRig` | [`cameraRig.activate`](#camerarigactivate), [`cameraRig.setTarget`](#camerarigsettarget), [`cameraRig.state`](#camerarigstate) |
| `character` | [`character.action`](#characteraction), [`character.bones`](#characterbones), [`character.combat`](#charactercombat), [`character.edit`](#characteredit), [`character.get`](#characterget), [`character.ik`](#characterik), [`character.new`](#characternew), [`character.open`](#characteropen), [`character.ragdoll`](#characterragdoll), [`character.set`](#characterset), [`character.state`](#characterstate) |
| `chat` | [`chat.channel`](#chatchannel), [`chat.friends`](#chatfriends), [`chat.log`](#chatlog), [`chat.mute`](#chatmute), [`chat.send`](#chatsend) |
| `cloth` | [`cloth.apply`](#clothapply), [`cloth.edit`](#clothedit), [`cloth.examples`](#clothexamples), [`cloth.get`](#clothget), [`cloth.new`](#clothnew), [`cloth.open`](#clothopen), [`cloth.presets`](#clothpresets), [`cloth.preview`](#clothpreview), [`cloth.set`](#clothset) |
| `combat` | [`combat.inspect`](#combatinspect), [`combat.overlay`](#combatoverlay), [`combat.simulateHit`](#combatsimulatehit), [`combat.state`](#combatstate) |
| `component` | [`component.add`](#componentadd), [`component.remove`](#componentremove), [`component.setField`](#componentsetfield), [`component.types`](#componenttypes) |
| `crafting` | [`crafting.craft`](#craftingcraft), [`crafting.get`](#craftingget), [`crafting.newTable`](#craftingnewtable) |
| `diagnostics` | [`diagnostics.get`](#diagnosticsget) |
| `dialogue` | [`dialogue.edit`](#dialogueedit), [`dialogue.get`](#dialogueget), [`dialogue.new`](#dialoguenew), [`dialogue.open`](#dialogueopen), [`dialogue.play`](#dialogueplay), [`dialogue.set`](#dialogueset) |
| `edit` | [`edit.batch`](#editbatch), [`edit.beginBatch`](#editbeginbatch), [`edit.endBatch`](#editendbatch), [`edit.redo`](#editredo), [`edit.undo`](#editundo) |
| `encounter` | [`encounter.get`](#encounterget) |
| `entity` | [`entity.create`](#entitycreate), [`entity.delete`](#entitydelete), [`entity.duplicate`](#entityduplicate), [`entity.find`](#entityfind), [`entity.get`](#entityget), [`entity.rename`](#entityrename), [`entity.reparent`](#entityreparent) |
| `face` | [`face.set`](#faceset), [`face.shapes`](#faceshapes), [`face.visemes`](#facevisemes) |
| `factions` | [`factions.get`](#factionsget), [`factions.newTable`](#factionsnewtable) |
| `file` | [`file.openInCodeEditor`](#fileopenincodeeditor), [`file.reveal`](#filereveal) |
| `files` | [`files.list`](#fileslist), [`files.newScene`](#filesnewscene), [`files.open`](#filesopen) |
| `game` | [`game.build`](#gamebuild), [`game.buildServer`](#gamebuildserver), [`game.info`](#gameinfo), [`game.load`](#gameload), [`game.modules`](#gamemodules), [`game.playInBrowser`](#gameplayinbrowser), [`game.reload`](#gamereload), [`game.stopWebServer`](#gamestopwebserver), [`game.unload`](#gameunload) |
| `gameMenu` | [`gameMenu.show`](#gamemenushow) |
| `gameSettings` | [`gameSettings.get`](#gamesettingsget), [`gameSettings.set`](#gamesettingsset) |
| `gridMap` | [`gridMap.edit`](#gridmapedit), [`gridMap.erase`](#gridmaperase), [`gridMap.fill`](#gridmapfill), [`gridMap.get`](#gridmapget), [`gridMap.new`](#gridmapnew), [`gridMap.open`](#gridmapopen), [`gridMap.paint`](#gridmappaint), [`gridMap.set`](#gridmapset) |
| `groom` | [`groom.apply`](#groomapply), [`groom.edit`](#groomedit), [`groom.examples`](#groomexamples), [`groom.get`](#groomget), [`groom.new`](#groomnew), [`groom.open`](#groomopen), [`groom.presets`](#groompresets), [`groom.preview`](#groompreview), [`groom.set`](#groomset) |
| `group` | [`group.state`](#groupstate) |
| `guild` | [`guild.bank`](#guildbank), [`guild.state`](#guildstate) |
| `input` | [`input.action`](#inputaction), [`input.actions`](#inputactions), [`input.bindings.get`](#inputbindingsget), [`input.bindings.reset`](#inputbindingsreset), [`input.bindings.set`](#inputbindingsset), [`input.clear`](#inputclear), [`input.gamepad`](#inputgamepad), [`input.inject`](#inputinject), [`input.state`](#inputstate) |
| `instance` | [`instance.list`](#instancelist), [`instance.lockouts`](#instancelockouts), [`instance.scene`](#instancescene), [`instance.state`](#instancestate) |
| `interaction` | [`interaction.list`](#interactionlist), [`interaction.use`](#interactionuse) |
| `inventory` | [`inventory.equip`](#inventoryequip), [`inventory.get`](#inventoryget), [`inventory.give`](#inventorygive), [`inventory.move`](#inventorymove), [`inventory.remove`](#inventoryremove) |
| `item` | [`item.newTable`](#itemnewtable) |
| `launcher` | [`launcher.dismiss`](#launcherdismiss), [`launcher.settings`](#launchersettings), [`launcher.show`](#launchershow) |
| `layout` | [`layout.reset`](#layoutreset) |
| `lighting` | [`lighting.bake`](#lightingbake), [`lighting.debug`](#lightingdebug) |
| `lobby` | [`lobby.act`](#lobbyact), [`lobby.start`](#lobbystart), [`lobby.state`](#lobbystate), [`lobby.stop`](#lobbystop) |
| `log` | [`log.clear`](#logclear), [`log.read`](#logread) |
| `loot` | [`loot.edit`](#lootedit), [`loot.examples`](#lootexamples), [`loot.get`](#lootget), [`loot.group`](#lootgroup), [`loot.new`](#lootnew), [`loot.preview`](#lootpreview), [`loot.set`](#lootset), [`loot.state`](#lootstate) |
| `mail` | [`mail.send`](#mailsend), [`mail.state`](#mailstate) |
| `map` | [`map.bake`](#mapbake), [`map.discovery`](#mapdiscovery), [`map.edit`](#mapedit), [`map.get`](#mapget), [`map.list`](#maplist), [`map.markers`](#mapmarkers) |
| `material` | [`material.get`](#materialget), [`material.set`](#materialset) |
| `materialGraph` | [`materialGraph.assign`](#materialgraphassign), [`materialGraph.edit`](#materialgraphedit), [`materialGraph.get`](#materialgraphget), [`materialGraph.new`](#materialgraphnew), [`materialGraph.nodes`](#materialgraphnodes), [`materialGraph.open`](#materialgraphopen), [`materialGraph.set`](#materialgraphset) |
| `memory` | [`memory.check`](#memorycheck), [`memory.get`](#memoryget), [`memory.setBudget`](#memorysetbudget) |
| `meshBuild` | [`meshBuild.cage`](#meshbuildcage), [`meshBuild.compare`](#meshbuildcompare), [`meshBuild.docs`](#meshbuilddocs), [`meshBuild.edit`](#meshbuildedit), [`meshBuild.examples`](#meshbuildexamples), [`meshBuild.get`](#meshbuildget), [`meshBuild.new`](#meshbuildnew), [`meshBuild.open`](#meshbuildopen), [`meshBuild.preview`](#meshbuildpreview), [`meshBuild.query`](#meshbuildquery), [`meshBuild.set`](#meshbuildset), [`meshBuild.viewCamera`](#meshbuildviewcamera) |
| `mob` | [`mob.get`](#mobget) |
| `music` | [`music.edit`](#musicedit), [`music.exportMidi`](#musicexportmidi), [`music.exportWav`](#musicexportwav), [`music.generate`](#musicgenerate), [`music.get`](#musicget), [`music.importMidi`](#musicimportmidi), [`music.importSfz`](#musicimportsfz), [`music.importSoundFont`](#musicimportsoundfont), [`music.instruments`](#musicinstruments), [`music.new`](#musicnew), [`music.open`](#musicopen), [`music.play`](#musicplay), [`music.set`](#musicset), [`music.suggestChords`](#musicsuggestchords), [`music.useInstrument`](#musicuseinstrument) |
| `navigation` | [`navigation.bake`](#navigationbake), [`navigation.overlay`](#navigationoverlay), [`navigation.query`](#navigationquery) |
| `net` | [`net.bandwidth`](#netbandwidth), [`net.desync.report`](#netdesyncreport), [`net.desync.start`](#netdesyncstart), [`net.desync.stop`](#netdesyncstop), [`net.overlay`](#netoverlay), [`net.relevance`](#netrelevance), [`net.replicate`](#netreplicate), [`net.setConditions`](#netsetconditions), [`net.start`](#netstart), [`net.stats`](#netstats), [`net.stop`](#netstop), [`net.view`](#netview) |
| `panel` | [`panel.close`](#panelclose), [`panel.dock`](#paneldock), [`panel.focus`](#panelfocus), [`panel.list`](#panellist), [`panel.open`](#panelopen), [`panel.popOut`](#panelpopout) |
| `path` | [`path.edit`](#pathedit), [`path.flattenTerrain`](#pathflattenterrain), [`path.get`](#pathget), [`path.new`](#pathnew), [`path.open`](#pathopen), [`path.sample`](#pathsample), [`path.set`](#pathset) |
| `physics` | [`physics.materialAt`](#physicsmaterialat) |
| `physicsMaterial` | [`physicsMaterial.edit`](#physicsmaterialedit), [`physicsMaterial.get`](#physicsmaterialget), [`physicsMaterial.list`](#physicsmateriallist), [`physicsMaterial.new`](#physicsmaterialnew), [`physicsMaterial.set`](#physicsmaterialset) |
| `play` | [`play.continue`](#playcontinue), [`play.pause`](#playpause), [`play.setTimeScale`](#playsettimescale), [`play.start`](#playstart), [`play.state`](#playstate), [`play.step`](#playstep), [`play.stop`](#playstop), [`play.toggle`](#playtoggle), [`play.touchSimulation`](#playtouchsimulation) |
| `playtest` | [`playtest.assert`](#playtestassert), [`playtest.result`](#playtestresult), [`playtest.run`](#playtestrun), [`playtest.save`](#playtestsave), [`playtest.start`](#playteststart), [`playtest.stop`](#playteststop) |
| `postfx` | [`postfx.assign`](#postfxassign), [`postfx.edit`](#postfxedit), [`postfx.get`](#postfxget), [`postfx.new`](#postfxnew), [`postfx.open`](#postfxopen), [`postfx.set`](#postfxset) |
| `prefab` | [`prefab.apply`](#prefabapply), [`prefab.create`](#prefabcreate), [`prefab.createVariant`](#prefabcreatevariant), [`prefab.overrides`](#prefaboverrides), [`prefab.revert`](#prefabrevert), [`prefab.unpack`](#prefabunpack) |
| `profiler` | [`profiler.capture`](#profilercapture), [`profiler.compare`](#profilercompare), [`profiler.list`](#profilerlist), [`profiler.systems`](#profilersystems), [`profiler.top`](#profilertop) |
| `project` | [`project.close`](#projectclose), [`project.new`](#projectnew), [`project.open`](#projectopen), [`project.recent.list`](#projectrecentlist), [`project.recent.locate`](#projectrecentlocate), [`project.recent.pin`](#projectrecentpin), [`project.recent.remove`](#projectrecentremove), [`project.recent.reveal`](#projectrecentreveal) |
| `quest` | [`quest.edit`](#questedit), [`quest.examples`](#questexamples), [`quest.get`](#questget), [`quest.new`](#questnew), [`quest.open`](#questopen), [`quest.preview`](#questpreview), [`quest.set`](#questset), [`quest.state`](#queststate) |
| `queue` | [`queue.join`](#queuejoin), [`queue.state`](#queuestate) |
| `race` | [`race.get`](#raceget), [`race.list`](#racelist), [`race.new`](#racenew) |
| `rollback` | [`rollback.report`](#rollbackreport), [`rollback.syncTest`](#rollbacksynctest) |
| `scene` | [`scene.discardRecovery`](#scenediscardrecovery), [`scene.hierarchy`](#scenehierarchy), [`scene.listRecovery`](#scenelistrecovery), [`scene.new`](#scenenew), [`scene.open`](#sceneopen), [`scene.raycast`](#sceneraycast), [`scene.recover`](#scenerecover), [`scene.save`](#scenesave), [`scene.saveAs`](#scenesaveas), [`scene.setMode`](#scenesetmode) |
| `script` | [`script.list`](#scriptlist), [`script.new`](#scriptnew), [`script.open`](#scriptopen), [`script.save`](#scriptsave) |
| `selection` | [`selection.clear`](#selectionclear), [`selection.get`](#selectionget), [`selection.set`](#selectionset) |
| `server` | [`server.profile`](#serverprofile) |
| `settings` | [`settings.get`](#settingsget), [`settings.setEditor`](#settingsseteditor), [`settings.setProject`](#settingssetproject) |
| `sfx` | [`sfx.edit`](#sfxedit), [`sfx.exportWav`](#sfxexportwav), [`sfx.get`](#sfxget), [`sfx.new`](#sfxnew), [`sfx.open`](#sfxopen), [`sfx.play`](#sfxplay), [`sfx.set`](#sfxset) |
| `sky` | [`sky.assign`](#skyassign), [`sky.edit`](#skyedit), [`sky.examples`](#skyexamples), [`sky.get`](#skyget), [`sky.new`](#skynew), [`sky.open`](#skyopen), [`sky.preview`](#skypreview), [`sky.set`](#skyset), [`sky.time`](#skytime) |
| `spawner` | [`spawner.get`](#spawnerget), [`spawner.new`](#spawnernew), [`spawner.preview`](#spawnerpreview), [`spawner.set`](#spawnerset) |
| `sprite` | [`sprite.draw`](#spritedraw), [`sprite.edit`](#spriteedit), [`sprite.get`](#spriteget), [`sprite.importSheet`](#spriteimportsheet), [`sprite.new`](#spritenew), [`sprite.open`](#spriteopen), [`sprite.set`](#spriteset) |
| `stats` | [`stats.get`](#statsget) |
| `steam` | [`steam.depots`](#steamdepots) |
| `strings` | [`strings.check`](#stringscheck), [`strings.edit`](#stringsedit), [`strings.examples`](#stringsexamples), [`strings.export`](#stringsexport), [`strings.get`](#stringsget), [`strings.import`](#stringsimport), [`strings.language`](#stringslanguage), [`strings.new`](#stringsnew), [`strings.open`](#stringsopen), [`strings.preview`](#stringspreview), [`strings.set`](#stringsset) |
| `style` | [`style.apply`](#styleapply), [`style.check`](#stylecheck), [`style.get`](#styleget), [`style.presets`](#stylepresets), [`style.set`](#styleset) |
| `table` | [`table.edit`](#tableedit), [`table.exportCsv`](#tableexportcsv), [`table.get`](#tableget), [`table.importCsv`](#tableimportcsv), [`table.new`](#tablenew), [`table.open`](#tableopen), [`table.query`](#tablequery), [`table.set`](#tableset) |
| `target` | [`target.click`](#targetclick), [`target.get`](#targetget), [`target.set`](#targetset), [`target.tab`](#targettab) |
| `terrain` | [`terrain.edit`](#terrainedit), [`terrain.get`](#terrainget), [`terrain.new`](#terrainnew), [`terrain.open`](#terrainopen), [`terrain.paint`](#terrainpaint), [`terrain.scatter`](#terrainscatter), [`terrain.sculpt`](#terrainsculpt), [`terrain.set`](#terrainset) |
| `threat` | [`threat.get`](#threatget) |
| `tilemap` | [`tilemap.edit`](#tilemapedit), [`tilemap.erase`](#tilemaperase), [`tilemap.fill`](#tilemapfill), [`tilemap.get`](#tilemapget), [`tilemap.new`](#tilemapnew), [`tilemap.open`](#tilemapopen), [`tilemap.paint`](#tilemappaint), [`tilemap.set`](#tilemapset) |
| `timeline` | [`timeline.edit`](#timelineedit), [`timeline.get`](#timelineget), [`timeline.new`](#timelinenew), [`timeline.open`](#timelineopen), [`timeline.sample`](#timelinesample), [`timeline.set`](#timelineset) |
| `tool` | [`tool.set`](#toolset), [`tool.snapping`](#toolsnapping) |
| `transform` | [`transform.lookAt`](#transformlookat), [`transform.set`](#transformset) |
| `ui` | [`ui.click`](#uiclick), [`ui.drag`](#uidrag), [`ui.find`](#uifind), [`ui.hover`](#uihover), [`ui.key`](#uikey), [`ui.scroll`](#uiscroll), [`ui.snapshot`](#uisnapshot), [`ui.type`](#uitype) |
| `uiLayout` | [`uiLayout.edit`](#uilayoutedit), [`uiLayout.get`](#uilayoutget), [`uiLayout.new`](#uilayoutnew), [`uiLayout.open`](#uilayoutopen), [`uiLayout.place`](#uilayoutplace), [`uiLayout.set`](#uilayoutset) |
| `update` | [`update.check`](#updatecheck), [`update.install`](#updateinstall), [`update.restart`](#updaterestart) |
| `vendor` | [`vendor.edit`](#vendoredit), [`vendor.examples`](#vendorexamples), [`vendor.get`](#vendorget), [`vendor.new`](#vendornew), [`vendor.set`](#vendorset), [`vendor.trade`](#vendortrade) |
| `vfx` | [`vfx.edit`](#vfxedit), [`vfx.get`](#vfxget), [`vfx.new`](#vfxnew), [`vfx.open`](#vfxopen), [`vfx.set`](#vfxset) |
| `view` | [`view.animateInEditMode`](#viewanimateineditmode), [`view.appearance`](#viewappearance), [`view.frameSelection`](#viewframeselection), [`view.gameCamera`](#viewgamecamera), [`view.goTo`](#viewgoto), [`view.home`](#viewhome), [`view.pick`](#viewpick), [`view.scenePostFX`](#viewscenepostfx), [`view.screenshot`](#viewscreenshot) |
| `vscript` | [`vscript.attach`](#vscriptattach), [`vscript.edit`](#vscriptedit), [`vscript.get`](#vscriptget), [`vscript.new`](#vscriptnew), [`vscript.nodes`](#vscriptnodes), [`vscript.open`](#vscriptopen), [`vscript.set`](#vscriptset), [`vscript.step`](#vscriptstep), [`vscript.validate`](#vscriptvalidate) |
| `water` | [`water.edit`](#wateredit), [`water.examples`](#waterexamples), [`water.get`](#waterget), [`water.lake`](#waterlake), [`water.new`](#waternew), [`water.open`](#wateropen), [`water.place`](#waterplace), [`water.preview`](#waterpreview), [`water.river`](#waterriver), [`water.sample`](#watersample), [`water.set`](#waterset) |
| `weapon` | [`weapon.edit`](#weaponedit), [`weapon.examples`](#weaponexamples), [`weapon.fire`](#weaponfire), [`weapon.get`](#weaponget), [`weapon.new`](#weaponnew), [`weapon.open`](#weaponopen), [`weapon.preview`](#weaponpreview), [`weapon.set`](#weaponset), [`weapon.state`](#weaponstate) |
| `weather` | [`weather.assign`](#weatherassign), [`weather.edit`](#weatheredit), [`weather.examples`](#weatherexamples), [`weather.force`](#weatherforce), [`weather.get`](#weatherget), [`weather.new`](#weathernew), [`weather.open`](#weatheropen), [`weather.preview`](#weatherpreview), [`weather.schedule`](#weatherschedule), [`weather.set`](#weatherset), [`weather.state`](#weatherstate) |
| `window` | [`window.new`](#windownew) |
| `world` | [`world.edit`](#worldedit), [`world.examples`](#worldexamples), [`world.generate`](#worldgenerate), [`world.get`](#worldget), [`world.new`](#worldnew), [`world.open`](#worldopen), [`world.preview`](#worldpreview), [`world.save`](#worldsave), [`world.set`](#worldset), [`world.state`](#worldstate) |

## ability

### `ability.cast`

**Cast Ability**

While playing: `caster` casts `ability` at `target` / `aim` through the same checks as game code (cost, cooldown, GCD, range, requirements, crowd control). Returns whether it started and why not. Step frames (play.step) to let casts finish; read the result with ability.state and ability.log. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `caster`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `ability`: string
- `aim?`: number[3] — [x, y, z]
- `caster`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `client?`: integer
- `rank?`: integer
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `castID`: integer
- `castTime`: number
- `failure?`: string
- `gcd`: number
- `message`: string
- `succeeded`: boolean

### `ability.edit`

**Edit Ability** · _undoable_

Changes part of an .ability file in one undoable step, in this order: fields (top-level keys merged), removeEffects, updateEffects, addEffects, removeAuras, updateAuras, addAuras, removeRequirements, addRequirements, ranks. Returns the summary, effects, auras and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addAuras?`: [{breakOnDamage?: boolean, crowdControl?: string, description?: string, dispelType?: string, duration?: number, harmful?: boolean, icon?: string, id?: string, maxStacks?: integer, modifiers?: [object], name?: string, period?: number, refresh?: "duration" \| "pandemic" \| "add" \| "none", school?: string, stacking?: "perCaster" \| "shared", tick?: [object]}]
- `addEffects?`: [{ability?: string, amount?: number, aura?: string, chance?: number, count?: integer, dispelType?: string, distance?: number, duration?: number, formula?: string, lockout?: number, on?: "target" \| "caster", percent?: number, pet?: object, pool?: string, prefab?: string, rank?: integer, school?: string, stacks?: integer, to?: "aim" \| "forward" \| "behindTarget" \| "target", type?: string (12 cases)}]
- `addRequirements?`: [{aura?: string, behindTarget?: boolean, combat?: string, flag?: string, form?: string, max?: number, message?: string, min?: number, missing?: boolean, on?: "caster" \| "target", pool?: string, stance?: string, stat?: string, targetHealthBelow?: number}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `fields?`: any — Any JSON value.
- `path?`: string
- `ranks?`: [{amounts?: [number], castTime?: number, cooldown?: number, cost?: [object], level?: integer, range?: number}]
- `removeAuras?`: [string]
- `removeEffects?`: [integer]
- `removeRequirements?`: [integer]
- `updateAuras?`: object
- `updateEffects?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `auras`: [string]
- `effects`: [string]
- `name`: string
- `path`: string
- `ranks`: integer
- `requirements`: [string]
- `summary`: string
- `warnings`: [string]

### `ability.examples`

**Ability Examples** · _read-only_, _idempotent_

Returns warning-free .ability files to copy or adapt: Frost Bolt (cast, projectile, damage, slow aura, ranks), Corruption (DoT, pandemic), Arcane Missiles (channel), Blizzard (ground channel), Cone of Cold (cone), Counterspell (interrupt, off GCD), Hammer of Justice (stun with diminishing returns), Renew (HoT on a friend), Cleanse (dispel), Eviscerate (combo points requirement, formula), Shadowstep (teleport behind, charges), Summon Water Elemental (pet), Taunt. Pass `name` for one; ability.new {example} writes one.

Arguments:

- `name?`: string

Result:

- `examples`: [{ability: object, about: string, name: string}]

### `ability.get`

**Get Ability** · _read-only_, _idempotent_

Reads an .ability file as stored (defaults left out), a one-line summary and its warnings.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `ability`: {auras?: [object], castTime?: number, castWhileMoving?: boolean, channel?: number, charges?: integer, cooldown?: number, cost?: [object], description?: string, effects?: [object], gcd?: number, gcdCategory?: string, icon?: string, interruptible?: boolean, lineOfSight?: boolean, minRange?: number, name?: string, projectile?: {prefab?: string, speed?: number}, pushback?: number, range?: number, ranks?: [object], requirements?: [object], school?: string, targeting?: {affects?: string, angle?: number, maxTargets?: integer, radius?: number, type?: "self" \| "unit" \| "friendlyUnit" \| "ground" \| "cone" \| "line", width?: number}, threat?: number, ticks?: integer}
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `summary`: string
- `warnings`: [string]

### `ability.log`

**Combat Log** · _read-only_, _idempotent_

The combat log: every cast start and end, effect (damage, heals, resources, knockbacks, teleports, interrupts, dispels, taunts, summons), aura change, cooldown and death, as text and fields. `after` continues from a previous call.

Arguments:

- `after?`: integer
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `limit?`: integer

Result:

- `last`: integer
- `lines`: [{ability: string, amount: number, aura: string, kind: string (32 cases), school: string, sequence: integer, source?: entity id, target?: entity id, text: string, time: number}]

### `ability.new`

**New Ability**

Writes an .ability file in `folder` (default: the Assets root) and imports it: `ability` as given, else the example `example` (ability.examples), else Frost Bolt. Returns a summary, effects, auras and warnings. Change it with ability.edit, try it with ability.preview. An .ability file (every key optional): name, description, icon, school (damage school: frost, fire, physical…; silence blocks non-physical), cost [{pool (any resource pool: mana, rage, energy, comboPoints…), amount, percentOfMax}], cooldown (s; with charges > 1 the recharge per charge), charges, gcdCategory ("global"; "none" = off the GCD), gcd (s; default the Caster's globalCooldown 1.5), castTime (s, 0 = instant), channel (s) + ticks, range, minRange, targeting {type self|unit|friendlyUnit|ground|cone|line, radius (ground area / splash), angle (cone degrees), width (line), maxTargets, affects enemies|allies|all}, requirements [{pool|stat + min/max, behindTarget, aura (+ on caster|target, missing), stance, form, flag, targetHealthBelow (%), combat in|out, message}], interruptible, pushback (s per hit, max 2), castWhileMoving, projectile {speed m/s, prefab}, effects [{type damage|heal|applyAura|resource|knockback|teleport|interrupt|dispel|taunt|summon|triggerAbility|threat, amount, formula (over the caster's stats and pools, with amount, rank, stacks: "amount + spellPower * 0.8"), school, on target|caster, chance (%), aura (an id in `auras` or a .aura path), stacks, pool, distance, to aim|forward|behindTarget|target (teleport), lockout (interrupt s), dispelType + count, duration (taunt/summon), percent (threat: -100 drops it), prefab + pet {mode assist|passive|stay, followDistance, attackRange, speed, attackAbility, attackDamage, attackInterval, attackSchool} (summon), ability + rank (trigger)}], auras [{id, name, description, icon, duration (0 = until removed), period + tick [damage/heal/resource effects, × stacks], harmful, dispelType (magic, curse, poison, disease…), maxStacks, refresh duration|pandemic|add|none, stacking perCaster|shared, modifiers [{stat, kind add|percent|multiply|override, value, perStack}] (applied to the unit's Attributes with the aura as source), crowdControl stun|root|silence|fear|slow (diminishing returns on players: 100/50/25%/immune within 18 s), breakOnDamage, school}], ranks [{level, cost, castTime, cooldown, range, amounts (per effect)}], lineOfSight (default true: the target must be in sight), threat (multiplies the threat its damage and healing cause). Units cast with a Caster component (spellbook, globalCooldown, stance/form/flags, player); game code calls world.cast(path, by:target:aim:). Problems come back as `warnings`.

Arguments:

- `ability?`: {auras?: [object], castTime?: number, castWhileMoving?: boolean, channel?: number, charges?: integer, cooldown?: number, cost?: [object], description?: string, effects?: [object], gcd?: number, gcdCategory?: string, icon?: string, interruptible?: boolean, lineOfSight?: boolean, minRange?: number, name?: string, projectile?: {prefab?: string, speed?: number}, pushback?: number, range?: number, ranks?: [object], requirements?: [object], school?: string, targeting?: {affects?: string, angle?: number, maxTargets?: integer, radius?: number, type?: "self" \| "unit" \| "friendlyUnit" \| "ground" \| "cone" \| "line", width?: number}, threat?: number, ticks?: integer}
- `example?`: string
- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `auras`: [string]
- `effects`: [string]
- `name`: string
- `path`: string
- `ranks`: integer
- `requirements`: [string]
- `summary`: string
- `warnings`: [string]

### `ability.open`

**Open in Ability Builder** · _idempotent_

Opens an .ability file in the editor's Ability tab (a form for its settings, effects, auras, requirements and costs, plus a simulated preview of the combat log) and brings the tab to the front. view.screenshot {source: "panel", panel: "abilityBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `ability.preview`

**Preview Ability** · _read-only_, _idempotent_

Simulates an .ability without the game: a caster (Attributes with `casterStats`, pools for its costs) casts it `casts` times at a target dummy `distance` m ahead (a friend for friendly abilities, the aimed point for ground ones) at 60 steps per second. Returns the combat log as a timeline, total damage and healing, DPS, auras applied, resources spent, casts that failed, and warnings. Read-only.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `casterStats?`: object
- `casts?`: integer
- `distance?`: number
- `path?`: string
- `rank?`: integer
- `seconds?`: number
- `targetHealth?`: number

Result:

- `aurasApplied`: [string]
- `casts`: integer
- `damagePerSecond`: number
- `failures`: [string]
- `firstEffectAt?`: number
- `spent`: object
- `summary`: string
- `timeline`: [string]
- `totalDamage`: number
- `totalHealing`: number
- `warnings`: [string]

### `ability.set`

**Set Ability** · _undoable_, _idempotent_

Replaces an .ability file's whole contents and reimports it (running games pick it up). Undoable. For a few changes, ability.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `ability`: {auras?: [object], castTime?: number, castWhileMoving?: boolean, channel?: number, charges?: integer, cooldown?: number, cost?: [object], description?: string, effects?: [object], gcd?: number, gcdCategory?: string, icon?: string, interruptible?: boolean, lineOfSight?: boolean, minRange?: number, name?: string, projectile?: {prefab?: string, speed?: number}, pushback?: number, range?: number, ranks?: [object], requirements?: [object], school?: string, targeting?: {affects?: string, angle?: number, maxTargets?: integer, radius?: number, type?: "self" \| "unit" \| "friendlyUnit" \| "ground" \| "cone" \| "line", width?: number}, threat?: number, ticks?: integer}
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `auras`: [string]
- `effects`: [string]
- `name`: string
- `path`: string
- `ranks`: integer
- `requirements`: [string]
- `summary`: string
- `warnings`: [string]

### `ability.state`

**Ability State** · _read-only_, _idempotent_

An entity's ability state now: its cast bar (progress), cooldowns, charges, global cooldowns, school lockouts, auras (remaining, stacks, caster, crowd control), diminishing returns, movement multiplier, attack target and pets.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `auras`: [{caster?: entity id, crowdControl?: "stun" \| "root" \| "silence" \| "fear" \| "slow", duration: number, harmful: boolean, id: integer, key: string, name: string, remaining: number, stacks: integer}]
- `cast?`: {ability: string, aim?: number[3], castWhileMoving: boolean, channeled: boolean, duration: number, elapsed: number, id: integer, interruptible: boolean, name: string, predicted: boolean, pushbacks: integer, rank: integer, school: string, target?: {$entity: integer[2]}, ticks: integer, ticksDone: integer}
- `castTarget?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `charges`: object
- `cooldowns`: object
- `crowdControl`: ["stun" \| "root" \| "silence" \| "fear" \| "slow"]
- `diminishingReturns`: object
- `globalCooldowns`: object
- `lockouts`: object
- `movementMultiplier`: number
- `pets`: [entity id]
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

## achievements

### `achievements.get`

**Get Achievements** · _read-only_, _idempotent_

Reads the project's achievements (the table at runtime.achievements.table, default Data/achievements.table): each definition, its name and description in the current language, the stats they read, and problems (a stat without a threshold, a threshold without a stat, Steam names used twice or with characters Steam refuses, localization keys no .strings file has, bad cells). In play mode also each one's progress (unlocked, when, the stat's value against the threshold), every stat's value, the toast on screen and warnings from the running game.

Arguments: none.

Result:

- `achievements`: [{definition: object, displayDescription: string, displayName: string, progress?: object}]
- `path`: string
- `playing`: boolean
- `statValues?`: object
- `stats`: [{id: string, type: "int" \| "float"}]
- `toast?`: string
- `toastsShown?`: integer
- `warnings`: [string]

### `achievements.new`

**New Achievements Table**

Writes the project's achievements table (Roadmap 7C): a Data Table with one row per achievement (the row id is its id) and the columns name, description, nameKey, descriptionKey (Localization keys, which win over the text), icon, lockedIcon (images), hidden (bool: lists hide it until unlocked), stat + threshold (the stat that unlocks it; no stat: a manual unlock from code or the Unlock Achievement node), statType (int or float, as Steam keeps it), steamName (its Steam API name; empty: the id) and order. Without `rows` it has three examples. Fails when the file exists (edit it with table.edit). Exported games and play mode load it; unlocks show the achievementToast `.ui` (runtime.achievements.toastLayout replaces it: uiLayout.new {preset: "achievementToast"}) and are saved in the `_achievements` save slot, and synced to Steam when runtime.steam is on. Returns what achievements.get does.

Arguments:

- `path?`: string
- `rows?`: [boolean]

Result:

- `achievements`: [{definition: object, displayDescription: string, displayName: string, progress?: object}]
- `path`: string
- `playing`: boolean
- `statValues?`: object
- `stats`: [{id: string, type: "int" \| "float"}]
- `toast?`: string
- `toastsShown?`: integer
- `warnings`: [string]

### `achievements.reset`

**Reset Achievements**

Locks achievements again in the running game (play mode): one (`id`) or all, and with `stats` sets their stats back to 0. Returns what achievements.get does.

Arguments:

- `id?`: string
- `stats?`: boolean

Result:

- `achievements`: [{definition: object, displayDescription: string, displayName: string, progress?: object}]
- `path`: string
- `playing`: boolean
- `statValues?`: object
- `stats`: [{id: string, type: "int" \| "float"}]
- `toast?`: string
- `toastsShown?`: integer
- `warnings`: [string]

### `achievements.setStat`

**Set Achievement Stat**

Sets (`value`) or adds to (`add`) a stat in the running game (play mode), unlocking the achievements whose threshold it reaches (with their toasts) and raising progress events at a quarter, half and three quarters. Returns what achievements.get does.

Arguments:

- `add?`: number
- `stat`: string
- `value?`: number

Result:

- `achievements`: [{definition: object, displayDescription: string, displayName: string, progress?: object}]
- `path`: string
- `playing`: boolean
- `statValues?`: object
- `stats`: [{id: string, type: "int" \| "float"}]
- `toast?`: string
- `toastsShown?`: integer
- `warnings`: [string]

### `achievements.unlock`

**Unlock Achievement**

Unlocks an achievement in the running game (play mode), as game code or the Unlock Achievement node would: the unlock toast shows (look at it with view.screenshot {source: "game"}) and On Achievement Unlocked nodes run. Play mode keeps the record in memory: stopping forgets it. Fails for an unknown id; unlocking one twice changes nothing. Returns what achievements.get does.

Arguments:

- `id`: string

Result:

- `achievements`: [{definition: object, displayDescription: string, displayName: string, progress?: object}]
- `path`: string
- `playing`: boolean
- `statValues?`: object
- `stats`: [{id: string, type: "int" \| "float"}]
- `toast?`: string
- `toastsShown?`: integer
- `warnings`: [string]

## activity

### `activity.clear`

**Clear Activity** · _idempotent_

Empties the AI activity log (the undo history stays).

Arguments: none.

### `activity.list`

**Activity** · _read-only_, _idempotent_

The AI activity log: every MCP call with its arguments, outcome, result summary and the undo step it recorded ("AI: …"), as the Activity panel lists it.

Arguments:

- `limit?`: integer
- `since?`: integer

Result:

- `entries`: [{arguments: string, id: integer, outcome: string, time: number, tool: string}]

### `activity.revert`

**Revert AI Changes**

Undoes the AI clients' steps on top of the undo history: all consecutive "AI: …" steps (the last AI batch), or down to the step of activity `entry`. Refused when a step of the user's is in the way. edit.redo brings them back.

Arguments:

- `entry?`: integer

Result:

- `undone`: [string]

## ai

### `ai.settings`

**AI Settings** · _idempotent_

What AI clients may do: `readOnly` (only perception and query tools), `askBeforeDestructive` (the editor asks the user before deleting files or discarding changes) and `httpEnabled` (the localhost HTTP server). Returns the settings. Over MCP it only reads them: they change in the editor (the Activity panel) or the prefs file.

Arguments:

- `askBeforeDestructive?`: boolean
- `httpEnabled?`: boolean
- `readOnly?`: boolean

Result:

- `askBeforeDestructive?`: boolean
- `httpEnabled?`: boolean
- `readOnly?`: boolean

## animGraph

### `animGraph.assign`

**Assign Animation Graph** · _undoable_

Puts an Animator playing an .animgraph on an entity (default: the selection), usually a placed model's root: its targets are the entity and its descendants depth first, which is how imported clips address a model's nodes. Replaces an Animator already there. Undoable. The animator plays in play mode and in exported games, and follows the graph file when it changes. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string

Result:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `graph`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `targets`: integer
- `warnings`: [string]

### `animGraph.bones`

**Match Animation Bones** · _read-only_, _idempotent_

Shows how a clip's bones pair with a model's when retargeted by name: matched pairs, model bones left at rest, and animated clip bones that drive nothing, under the graph's `retarget` options (or `retarget` given here). Use it to write a `boneMap` before setting `retarget` with animGraph.edit. `model` (a glTF file, prefab or .character) defaults to the graph's preview.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `clip`: string
- `model?`: string
- `path?`: string
- `retarget?`: {boneMap?: object, matchNames?: boolean, rootScale?: number, rotation?: "copy" \| "local" \| "world", sampleRate?: number, translation?: "none" \| "root" \| "all"}

Result:

- `clipBones`: [string]
- `matched`: object
- `modelBones`: [string]
- `needsRetarget`: boolean
- `unmatchedClipBones`: [string]
- `unmatchedModelBones`: [string]

### `animGraph.clipEvents`

**Get Clip Events** · _read-only_, _idempotent_

Lists an animation clip's events ({time (seconds), name}, by time) and its duration. Animators report events as their clip plays past them (FiredAnimationEvent, VisualScript animation events); `editable` says whether animGraph.setClipEvents can change them.

Arguments:

- `clip`: string

Result:

- `clip`: string
- `duration`: number
- `editable`: boolean
- `events`: [{name: string, time: number}]

### `animGraph.edit`

**Edit Animation Graph** · _undoable_

Changes part of an .animgraph file in one undoable step, in this order: removeTransitions (indices), removeStates, removeParameters, removeLayers, parameters (add or replace by name), addStates, updateStates (name → fields; "name" renames everywhere), addTransitions, updateTransitions (index → fields), addLayers, updateLayers, initialState, preview, retarget / removeRetarget, removeIK, addIK, updateIK (name → fields). With `level` (a sub-state machine's path, e.g. "Combat"), the state and transition edits and initialState apply inside that machine, and its transitions may also go to states of enclosing levels (by name). Clip paths become asset references. Returns the states, numbered transitions, parameters and problems. An animation graph (.animgraph) is an Animator state machine; every key is optional: `preview` (the model prefab the builder previews on, an asset reference or path), `retarget` {boneMap {source bone: target bone}, matchNames (default true), rotation world|local|copy, translation root|none|all, rootScale, sampleRate} (plays clips made for another skeleton by matching bones by name; see animGraph.bones), `parameters` [{name, type float|bool|trigger, default}], `states` [{name, clip (one clip) or blend {parameter (a float), clips [{clip, position}]} (a 1D blend space; add parameterY (a second float) and give each clip a `y` for a 2D one, e.g. moveX / moveY for strafing), speed, speedParameter (a float multiplying speed), loops, position [x,y] (node position in the editor)}], `transitions` [{from (a state; omit or "*" for any state), to, conditions [{parameter, test greater|less|isTrue|isFalse|triggered, value}], exitTime (normalized time of the source state, e.g. 0.9), duration (crossfade seconds), canTransitionToSelf}] (checked in order, the first that applies fires), `layers` [{name, clip, weight, speed, referenceTime, blend additive|override (override replaces the bones the clip animates), mask [bone names: the layer only touches their subtrees]}], `initialState`, `ik` [{name, type twoBoneIK|aim|chainIK|footPlacement, bones (twoBoneIK: root, middle, end; aim and chainIK: root to tip), weight 0-1, weightParameter (a float multiplying the weight), target [x,y,z] (world) or targetEntity (an entity's Name), pole [x,y,z] (twoBoneIK: the way the middle joint bends, character space), aimAxis (aim: the last bone's axis that points, default [0,0,1]), maxAngle (aim, degrees per bone), iterations / tolerance (chainIK), legs [[hip, knee, ankle]…] and pelvis (footPlacement: rays against physics, the pelvis drops, feet align and lock), rayHeight, maxStep, alignFeet, lockFeet}] run in order after the states and layers. A state with `machine` {states, transitions, initialState} instead of a clip is a sub-state machine: entering it enters its initial state, its own transitions leave from any state inside, and transitions inside may go to states outside it by name (edit inside with animGraph.edit `level`). Clips are imported glTF clips: "asset:<id>#animation/<name>" or "Models/hero.glb#animation/Walk" (paths are turned into references). Put it on a model with animGraph.assign; scene animators follow the file when it changes. Undoable (one step; edit.undo reverts it).

Arguments:

- `addIK?`: [{aimAxis?: number[3], alignFeet?: boolean, bones?: [string], iterations?: integer, legs?: [[string]], lockFeet?: boolean, mask?: integer, maxAngle?: number, maxStep?: number, name?: string, pelvis?: string, plantHeight?: number, pole?: number[3], rayHeight?: number, target?: number[3], targetEntity?: string, tolerance?: number, type?: "twoBoneIK" \| "aim" \| "chainIK" \| "footPlacement", weight?: number, weightParameter?: string}]
- `addLayers?`: [{blend?: "additive" \| "override", clip?: string, mask?: [string], name?: string, referenceTime?: number, speed?: number, weight?: number}]
- `addStates?`: [{blend?: object, clip?: string, expression?: string, loops?: boolean, machine?: object, name?: string, position?: number[2], speed?: number, speedParameter?: string}]
- `addTransitions?`: [{canTransitionToSelf?: boolean, conditions?: [object], duration?: number, exitTime?: number, from?: string, to?: string}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `initialState?`: string
- `level?`: string
- `parameters?`: [{default?: boolean, name?: string, type?: "float" \| "bool" \| "trigger"}]
- `path?`: string
- `preview?`: string
- `removeIK?`: [string]
- `removeLayers?`: [string]
- `removeParameters?`: [string]
- `removeRetarget?`: boolean
- `removeStates?`: [string]
- `removeTransitions?`: [integer]
- `retarget?`: {boneMap?: object, matchNames?: boolean, rootScale?: number, rotation?: "copy" \| "local" \| "world", sampleRate?: number, translation?: "none" \| "root" \| "all"}
- `updateIK?`: object
- `updateLayers?`: object
- `updateStates?`: object
- `updateTransitions?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `ik?`: [string]
- `initialState?`: string
- `layers`: [string]
- `level?`: string
- `machines?`: [string]
- `parameters`: [string]
- `path`: string
- `states`: [string]
- `transitions`: [string]
- `warnings`: [string]

### `animGraph.get`

**Get Animation Graph** · _read-only_, _idempotent_

Reads an .animgraph file: its parameters, states, transitions (in order), layers and preview model (every field, defaults included), the clips it can use, and problems found (unknown states or parameters, wrong parameter types, missing clips, transitions that can't fire).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `clips`: [string]
- `graph`: {anyStatePosition?: number[2], hitboxes?: [object], ik?: [object], initialState?: string, layers?: [object], parameters?: [object], preview?: string, retarget?: {boneMap?: object, matchNames?: boolean, rootScale?: number, rotation?: "copy" \| "local" \| "world", sampleRate?: number, translation?: "none" \| "root" \| "all"}, states?: [object], transitions?: [object]}
- `path`: string
- `warnings`: [string]

### `animGraph.hitboxes`

**Animation Graph Hitboxes** · _undoable_

Reads or edits an .animgraph file's hitboxes: shapes on bones that deal damage while a state plays inside a window of its cycle (a swing). Each is {name, state (sub-machine states by path, "Combat/Slash"), clip (instead of state), bone, shape {kind: sphere | capsule | box, radius, from, to, size}, start, end (fractions 0...1 of the cycle), damage {amount, type, knockback}}. `set` replaces them all; `add` adds new ones or changes the named ones (only the keys given); `remove` deletes by name; one undo step. Animators playing the graph get them (Animator.hitboxes): in play mode each swing hits a victim's hurtboxes once. With no changes it lists them with the graph's states. Undoable (one step; edit.undo reverts it).

Arguments:

- `add?`: [any]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `remove?`: [string]
- `set?`: [{bone?: string, clip?: string, damage?: object, end?: number, name?: string, shape?: object, start?: number, state?: string}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `hitboxes`: [{bone?: string, clip?: string, damage?: object, end?: number, name?: string, shape?: object, start?: number, state?: string}]
- `path`: string
- `states`: [string]
- `warnings`: [string]

### `animGraph.new`

**New Animation Graph**

Writes an .animgraph file in `folder` (default: the Assets root) and imports it: `graph` contents, or a starter (Idle, plus Move on a `speed` parameter when the `preview` model has two clips or more, using its clips). Returns the states, transitions, parameters and warnings. An animation graph (.animgraph) is an Animator state machine; every key is optional: `preview` (the model prefab the builder previews on, an asset reference or path), `retarget` {boneMap {source bone: target bone}, matchNames (default true), rotation world|local|copy, translation root|none|all, rootScale, sampleRate} (plays clips made for another skeleton by matching bones by name; see animGraph.bones), `parameters` [{name, type float|bool|trigger, default}], `states` [{name, clip (one clip) or blend {parameter (a float), clips [{clip, position}]} (a 1D blend space; add parameterY (a second float) and give each clip a `y` for a 2D one, e.g. moveX / moveY for strafing), speed, speedParameter (a float multiplying speed), loops, position [x,y] (node position in the editor)}], `transitions` [{from (a state; omit or "*" for any state), to, conditions [{parameter, test greater|less|isTrue|isFalse|triggered, value}], exitTime (normalized time of the source state, e.g. 0.9), duration (crossfade seconds), canTransitionToSelf}] (checked in order, the first that applies fires), `layers` [{name, clip, weight, speed, referenceTime, blend additive|override (override replaces the bones the clip animates), mask [bone names: the layer only touches their subtrees]}], `initialState`, `ik` [{name, type twoBoneIK|aim|chainIK|footPlacement, bones (twoBoneIK: root, middle, end; aim and chainIK: root to tip), weight 0-1, weightParameter (a float multiplying the weight), target [x,y,z] (world) or targetEntity (an entity's Name), pole [x,y,z] (twoBoneIK: the way the middle joint bends, character space), aimAxis (aim: the last bone's axis that points, default [0,0,1]), maxAngle (aim, degrees per bone), iterations / tolerance (chainIK), legs [[hip, knee, ankle]…] and pelvis (footPlacement: rays against physics, the pelvis drops, feet align and lock), rayHeight, maxStep, alignFeet, lockFeet}] run in order after the states and layers. A state with `machine` {states, transitions, initialState} instead of a clip is a sub-state machine: entering it enters its initial state, its own transitions leave from any state inside, and transitions inside may go to states outside it by name (edit inside with animGraph.edit `level`). Clips are imported glTF clips: "asset:<id>#animation/<name>" or "Models/hero.glb#animation/Walk" (paths are turned into references). Put it on a model with animGraph.assign; scene animators follow the file when it changes.

Arguments:

- `folder?`: string
- `graph?`: {anyStatePosition?: number[2], hitboxes?: [object], ik?: [object], initialState?: string, layers?: [object], parameters?: [object], preview?: string, retarget?: {boneMap?: object, matchNames?: boolean, rootScale?: number, rotation?: "copy" \| "local" \| "world", sampleRate?: number, translation?: "none" \| "root" \| "all"}, states?: [object], transitions?: [object]}
- `name?`: string
- `preview?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `ik?`: [string]
- `initialState?`: string
- `layers`: [string]
- `level?`: string
- `machines?`: [string]
- `parameters`: [string]
- `path`: string
- `states`: [string]
- `transitions`: [string]
- `warnings`: [string]

### `animGraph.open`

**Open in Animation Graph Builder** · _idempotent_

Opens an .animgraph file in the editor's Animation Graph Builder tab (the node editor, a live preview on the graph's model with parameters you drive by hand, and the form) and brings the tab to the front. view.screenshot {source: "panel", panel: "animationGraph"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `animGraph.set`

**Set Animation Graph** · _undoable_, _idempotent_

Replaces an .animgraph file's whole contents and reimports it; animators using it follow. Undoable. For a few changes, animGraph.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `graph`: {anyStatePosition?: number[2], hitboxes?: [object], ik?: [object], initialState?: string, layers?: [object], parameters?: [object], preview?: string, retarget?: {boneMap?: object, matchNames?: boolean, rootScale?: number, rotation?: "copy" \| "local" \| "world", sampleRate?: number, translation?: "none" \| "root" \| "all"}, states?: [object], transitions?: [object]}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `ik?`: [string]
- `initialState?`: string
- `layers`: [string]
- `level?`: string
- `machines?`: [string]
- `parameters`: [string]
- `path`: string
- `states`: [string]
- `transitions`: [string]
- `warnings`: [string]

### `animGraph.setClipEvents`

**Set Clip Events** · _undoable_, _idempotent_

Replaces the events of a clip imported from a glTF file ({time, name}; footsteps, hits, sounds). They are kept in the model's import settings, so they survive reimports and apply wherever the clip plays. Undoable. Times outside the clip are clamped to it. Undoable (one step; edit.undo reverts it).

Arguments:

- `clip`: string
- `events`: [{name: string, time: number}]

Result:

- `clip`: string
- `duration`: number
- `editable`: boolean
- `events`: [{name: string, time: number}]

## appearance

### `appearance.get`

**Get Appearance** · _read-only_, _idempotent_

Reads an entity's CharacterAppearance and what it builds: the race, final proportions and face amounts, the skinned meshes (body parts, markings, equipment shells and trims, facial hair), attachments by bone (hair caps, parts, helmets, weapons in hand or sheathed on the back or hip), body regions hidden by equipment (head, torso, upperArms, forearms, hands, thighs, shins, feet), whether a helmet hides the hair, triangles, height and build milliseconds, and warnings.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `appearance`: {body?: integer, eyeColor?: number[3], facialHair?: string, hair?: string, hairColor?: number[3], markingColor?: number[3], markings?: [string], parts?: object, race?: string, skin?: number[3], sliders?: object}
- `attachments`: object
- `buildMilliseconds`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `face`: object
- `hairHidden`: boolean
- `height`: number
- `hiddenRegions`: [string]
- `meshes`: [string]
- `proportions`: {arms?: number, head?: number, height?: number, legs?: number, neck?: number, tail?: number, torso?: number, width?: number}
- `race`: string
- `triangles`: integer
- `warnings`: [string]

### `appearance.set`

**Set Appearance** · _undoable_

Gives an entity a CharacterAppearance or changes it (one undo step): a whole `appearance`, or `race` (its default look; race.list), `body` (body type index), `preset` (a preset name of the race), `sliders` (0...1, 0.5 the body type's value: height, build, head, torso, arms, legs, neck; face: eyes, ears, earTips, jaw, nose), `parts` (slot → part id, "" removes), `markings`, and sRGB `skin`, `hairColor`, `eyeColor`. The result is validated against the race (changes listed as warnings). While playing the "appearance" system builds the skinned character and dresses it with the entity's EquipmentVisuals (covered regions hidden, shells, helmets hiding hair, sheathed weapons). Returns appearance.get's result. Undoable (one step; edit.undo reverts it).

Arguments:

- `appearance?`: {body?: integer, eyeColor?: number[3], facialHair?: string, hair?: string, hairColor?: number[3], markingColor?: number[3], markings?: [string], parts?: object, race?: string, skin?: number[3], sliders?: object}
- `body?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `eyeColor?`: number[3] — [x, y, z]
- `hairColor?`: number[3] — [x, y, z]
- `markings?`: [string]
- `parts?`: object
- `preset?`: string
- `race?`: string
- `skin?`: number[3] — [x, y, z]
- `sliders?`: object

Result:

- `appearance`: {body?: integer, eyeColor?: number[3], facialHair?: string, hair?: string, hairColor?: number[3], markingColor?: number[3], markings?: [string], parts?: object, race?: string, skin?: number[3], sliders?: object}
- `attachments`: object
- `buildMilliseconds`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `face`: object
- `hairHidden`: boolean
- `height`: number
- `hiddenRegions`: [string]
- `meshes`: [string]
- `proportions`: {arms?: number, head?: number, height?: number, legs?: number, neck?: number, tail?: number, torso?: number, width?: number}
- `race`: string
- `triangles`: integer
- `warnings`: [string]

## asset

### `asset.applySettings`

**Apply Import Settings** · _destructive_, _idempotent_

Writes the asset's import settings to its sidecar and reimports it. Not undoable. Destructive: pass confirm: true.

Arguments:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `settings`: any — Any JSON value.

### `asset.assign`

**Assign Asset** · _undoable_, _idempotent_

Sets the entity's MeshRenderer mesh or material to the asset (an entity without a MeshRenderer gets one for a mesh). Undoable (one step; edit.undo reverts it).

Arguments:

- `asset`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `kind?`: "mesh" \| "material" \| "texture" \| "prefab" \| "animation" \| "animationGraph"

### `asset.delete`

**Delete Asset** · _destructive_

Deletes a file (with its sidecar) or a folder. Not undoable; the editor asks first, the command doesn't. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `path`: string

### `asset.extractMaterials`

**Extract Materials**

Writes the model's materials to .material files in "<model> Materials/", remaps the model to them and points the scene's renderers at them. The scene edit is one undo step; the files stay.

Arguments:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).

Result:

- `materials`: [asset id]

### `asset.get`

**Get Asset** · _read-only_, _idempotent_

One asset's metadata: id, path, importer, kind, load state, import error, objects, its effective import settings and the importer's defaults (as asset.applySettings takes them), and its revision.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: {error?: string, folder: string, id: asset id, importer?: string, kind: string, objects: [object], path: string, state: string}
- `defaultSettings?`: any — Any JSON value.
- `revision`: integer
- `settings?`: any — Any JSON value.

### `asset.import`

**Import**

Copies files or folders into `folder` of the project and imports them in the background (a .gltf brings its .bin and images). Taken names get " 2". Not undoable.

Arguments:

- `folder?`: string
- `sources`: [string]

Result:

- `paths`: [string]

### `asset.instantiate`

**Instantiate** · _undoable_

Places a model, prefab or mesh in the scene at `position`, under `parent` (default: a root), and selects it. Returns the new roots. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `parent?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `position?`: number[3] — [x, y, z]

Result:

- `entities`: [entity id]

### `asset.list`

**List Assets** · _read-only_, _idempotent_

Lists a folder of the project: its subfolders and assets, each with id, path, importer, kind, load state, import error and objects (sub-assets: meshes, materials, textures, prefabs as asset: references). `recursive` includes subfolders; `kind` and `search` filter (search looks at paths and object names, in the whole project when no folder is given).

Arguments:

- `folder?`: string
- `kind?`: "mesh" \| "material" \| "texture" \| "prefab" \| "animation" \| "animationGraph"
- `recursive?`: boolean
- `search?`: string

Result:

- `assets`: [{error?: string, folder: string, id: asset id, importer?: string, kind: string, objects: [object], path: string, state: string}]
- `folders`: [string]
- `importing`: integer

### `asset.move`

**Move Asset**

Moves a file or folder into `folder`, keeping asset ids. Returns the new path. Not undoable.

Arguments:

- `folder`: string
- `path`: string

Result:

- `path`: string

### `asset.newFolder`

**New Folder**

Creates a folder in `folder`. Returns its path.

Arguments:

- `folder?`: string
- `name?`: string

Result:

- `path`: string

### `asset.newMaterial`

**New Material**

Writes a .material file in `folder` (default parameters, or `material`). Returns its asset id and path.

Arguments:

- `folder?`: string
- `material?`: {addressMode?: "repeat" \| "clampToEdge" \| "mirrorRepeat", alphaCutoff?: number, alphaMode?: "opaque" \| "mask" \| "blend", bakedSurface?: boolean, baseColor?: number[4], checker?: boolean, detailNormal?: {scale?: number, strength?: number}, doubleSided?: boolean, edgeWear?: {color: number[3], crisp: number, metallic: number, noiseFrequency: number, roughness: number}, emissive?: number, emissiveColor?: number[3], emissiveStrength?: number, emissiveTexture?: asset id, eye?: {irisColor?: number[3], irisDepth?: number, irisSize?: number, limbalRing?: number, pupilSize?: number, scleraColor?: number[3], veins?: number}, filter?: "linear" \| "nearest", fur?: {flowImage?: object, groom?: object, maskImage?: object}, impostor?: boolean, metallic?: number, metallicRoughnessTexture?: asset id, mipFilter?: "linear" \| "nearest" \| "none", normalScale?: number, normalTexture?: asset id, occlusionStrength?: number, occlusionTexture?: asset id, roughness?: number, shading?: "pbr" \| "blinnPhong", shininess?: number, specular?: number, specularLobes?: {mix?: number, roughness?: number[2]}, subsurface?: {falloff?: number[3], radius?: number, strength?: number, transmission?: number}, texture?: asset id, translucency?: number, triplanar?: {grain: integer, offset: number[2], scale: number}, uvOffset?: number[2], uvRotation?: number, uvScale?: number[2], wind?: {bend?: number, flutter?: number, height?: number, origin?: number[3], up?: number[3]}}
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string

### `asset.newProceduralTexture`

**New Procedural Texture**

Writes a .proctex file in `folder`: a texture generated from parameters (generator windowGrid, checker, gradient, noise, bricks, stripes, or the tileable noise kinds fbm, ridged, voronoi, cells, woodRings, streaks; size, colors, seed, counts, margin, variation, scale, octaves, angle), imported like any texture so materials can use its `texture` object; normalStrength > 0 also makes a linear `normal` texture (a normal map of its height) for a material's normal slot. Returns its asset id and path. Change it with asset.setProceduralTexture.

Arguments:

- `folder?`: string
- `generator?`: "windowGrid" \| "checker" \| "gradient" \| "noise" \| "bricks" \| "stripes" \| "fbm" \| "ridged" \| "voronoi" \| "cells" \| "woodRings" \| "streaks"
- `name?`: string
- `texture?`: {angle?: number, colorA?: number[3], colorB?: number[3], colorC?: number[3], columns?: integer, fraction?: number, generator?: string (12 cases), height?: integer, margin?: number, normalStrength?: number, octaves?: integer, rows?: integer, scale?: integer, seed?: integer, variation?: number, width?: integer}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string

### `asset.openPopOut`

**Open in Pop-Out**

Opens a builder's file (a model, dialogue tree, timeline, effect…) in its builder and pops that builder out into an OS window of its own (as panel.popOut), so you can keep looking at it while working in the Scene or another tab, on another display if you like. Each builder has one view: a file of the same kind opened later shows in the same window.

Arguments:

- `asset`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).

Result:

- `panel`: string

### `asset.reimport`

**Reimport** · _idempotent_

Imports the asset again now, even if it is up to date (prefab instances in the scene follow). Returns its metadata (see asset.get).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: {error?: string, folder: string, id: asset id, importer?: string, kind: string, objects: [object], path: string, state: string}
- `defaultSettings?`: any — Any JSON value.
- `revision`: integer
- `settings?`: any — Any JSON value.

### `asset.rename`

**Rename Asset**

Renames a file or folder in place. Asset ids, and so every reference, survive. Returns the new path. Not undoable.

Arguments:

- `name`: string
- `path`: string

Result:

- `path`: string

### `asset.select`

**Select Asset** · _idempotent_

Selects an asset (or one of its objects) in the asset browser, opening its folder, and shows it in the inspector.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

### `asset.setProceduralTexture`

**Set Procedural Texture**

Overwrites a .proctex file with `texture` and reimports it, so materials using it update. Not undoable.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `texture`: {angle?: number, colorA?: number[3], colorB?: number[3], colorC?: number[3], columns?: integer, fraction?: number, generator?: string (12 cases), height?: integer, margin?: number, normalStrength?: number, octaves?: integer, rows?: integer, scale?: integer, seed?: integer, variation?: number, width?: integer}

Result:

- `path`: string

### `asset.waitForImports`

**Wait for Imports** · _read-only_, _idempotent_

Waits until the background imports (asset.import, hot reload, a project just opened) are done or `timeout` seconds pass, applying them; returns whether they finished and any import errors.

Arguments:

- `timeout?`: number

Result:

- `errors`: [string]
- `finished`: boolean
- `pending`: integer

## attributes

### `attributes.addModifier`

**Add Stat Modifiers** · _undoable_

Adds stat modifiers to an entity (equipping an item or applying an aura is adding its source's modifiers): each {stat, kind (add, percent, multiply, override; default add), value, source ("item:sword", "aura:blessing"), priority (overrides only), label (tooltip text)}. With `replaceSource`, the given sources' old modifiers are removed first. Returns the recomputed attributes with breakdowns of the changed stats. A stat's value: base (the entity's `base` value, else the stat table's) or its formula → + every add → × (1 + sum of percent/100) → × every multiply → the override with the highest priority (last added on a tie) replaces it → clamped to the stat's min/max. Undoable (one step; edit.undo reverts it).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `modifiers`: [{kind?: "add" \| "percent" \| "multiply" \| "override", label?: string, priority?: integer, source?: string, stat?: string, value?: number}]
- `replaceSource?`: boolean

Result:

- `base`: object
- `breakdowns`: [{add: number, base: number, category: string, display: string, formula?: string, formulaValue?: number, lines: [string], max?: number, min?: number, modifiers: [object], multiply: number, override?: number, percent: number, stat: string, value: number}]
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `health?`: number
- `healthMax?`: number
- `inCombat`: boolean
- `modifiers`: [{kind?: "add" \| "percent" \| "multiply" \| "override", label?: string, priority?: integer, source?: string, stat?: string, value?: number}]
- `pools`: [{current?: number, max?: number, maxStat?: string, name?: string, regen?: [object], sinceSpend?: number, visibility?: "owner" \| "everyone"}]
- `sources`: [string]
- `table`: string
- `values`: object
- `visible?`: {pools?: object, values?: object}
- `warnings`: [string]

### `attributes.gain`

**Gain Resource** · _undoable_

Adds up to `amount` to an entity's resource `pool` (not past its max). Returns what was added. Undoable (one step; edit.undo reverts it).

Arguments:

- `amount`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `pool`: string

Result:

- `amount`: number
- `ok`: boolean
- `pool`: {current?: number, max?: number, maxStat?: string, name?: string, regen?: [object], sinceSpend?: number, visibility?: "owner" \| "everyone"}

### `attributes.get`

**Get Attributes** · _read-only_, _idempotent_

Reads an entity's Attributes: every stat's computed value, its base values, modifiers (with sources), resource pools, what every client sees (VisibleStats), Health, warnings, and breakdowns of `stats` (or all with `breakdown: true`). A stat's value: base (the entity's `base` value, else the stat table's) or its formula → + every add → × (1 + sum of percent/100) → × every multiply → the override with the highest priority (last added on a tie) replaces it → clamped to the stat's min/max.

Arguments:

- `breakdown?`: boolean
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `stats?`: [string]

Result:

- `base`: object
- `breakdowns`: [{add: number, base: number, category: string, display: string, formula?: string, formulaValue?: number, lines: [string], max?: number, min?: number, modifiers: [object], multiply: number, override?: number, percent: number, stat: string, value: number}]
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `health?`: number
- `healthMax?`: number
- `inCombat`: boolean
- `modifiers`: [{kind?: "add" \| "percent" \| "multiply" \| "override", label?: string, priority?: integer, source?: string, stat?: string, value?: number}]
- `pools`: [{current?: number, max?: number, maxStat?: string, name?: string, regen?: [object], sinceSpend?: number, visibility?: "owner" \| "everyone"}]
- `sources`: [string]
- `table`: string
- `values`: object
- `visible?`: {pools?: object, values?: object}
- `warnings`: [string]

### `attributes.newTable`

**New Stat Table**

Writes a starter stat table (a .table with columns base, min, max, category, display, formula, visibility; one row per stat: level, strength, agility, intellect, stamina, and derived maxHealth, armor, attackPower, critChance, maxMana, manaRegen, fireDamageTaken) and imports it. Edit it with table.edit like any data table; point an entity's Attributes.table at it. Formulas: + - * / % ^, comparisons and && || ! (1 or 0), min max clamp floor ceil round abs sqrt pow lerp if, `base` for the stat's own base, [names with spaces]. Warnings report formulas that don't parse, unknown stats and cycles.

Arguments:

- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

### `attributes.removeModifiers`

**Remove Stat Modifiers** · _undoable_

Removes an entity's stat modifiers from `source` (unequipping an item, an aura ending), or on `stat`, or those matching both. Returns how many were removed and the recomputed attributes. Undoable (one step; edit.undo reverts it).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `source?`: string
- `stat?`: string

Result:

- `attributes`: {base: object, breakdowns: [object], entity: entity id, health?: number, healthMax?: number, inCombat: boolean, modifiers: [object], pools: [object], sources: [string], table: string, values: object, visible?: {pools?: object, values?: object}, warnings: [string]}
- `removed`: integer

### `attributes.set`

**Set Attributes** · _undoable_, _idempotent_

Sets an entity's base stat values (`base` {stat: number, or null for the table's}), its stat `table`, `inCombat` (picks regen rules) and pools' current amounts, then recomputes. Returns what attributes.get does. Undoable (one step; edit.undo reverts it).

Arguments:

- `base?`: object
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `inCombat?`: boolean
- `pools?`: object
- `table?`: string

Result:

- `base`: object
- `breakdowns`: [{add: number, base: number, category: string, display: string, formula?: string, formulaValue?: number, lines: [string], max?: number, min?: number, modifiers: [object], multiply: number, override?: number, percent: number, stat: string, value: number}]
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `health?`: number
- `healthMax?`: number
- `inCombat`: boolean
- `modifiers`: [{kind?: "add" \| "percent" \| "multiply" \| "override", label?: string, priority?: integer, source?: string, stat?: string, value?: number}]
- `pools`: [{current?: number, max?: number, maxStat?: string, name?: string, regen?: [object], sinceSpend?: number, visibility?: "owner" \| "everyone"}]
- `sources`: [string]
- `table`: string
- `values`: object
- `visible?`: {pools?: object, values?: object}
- `warnings`: [string]

### `attributes.spend`

**Spend Resource** · _undoable_

Spends `amount` of an entity's resource `pool` (mana, rage, energy, runes…). When there isn't enough, nothing changes and `ok` is false (what an ability's cost check does). Spending restarts regen rules that have a `delay`. Undoable (one step; edit.undo reverts it).

Arguments:

- `amount`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `pool`: string

Result:

- `amount`: number
- `ok`: boolean
- `pool`: {current?: number, max?: number, maxStat?: string, name?: string, regen?: [object], sinceSpend?: number, visibility?: "owner" \| "everyone"}

## audio

### `audio.info`

**Sound Info** · _read-only_

What the inspector shows about a sound asset (an audio file: WAV, Ogg Vorbis, MP3; or a .sfx): its format, duration, sample rate, channels, frames, file size and bitrate, peak and RMS levels in dBFS, and a waveform summary of `buckets` peak magnitudes (default 64).

Arguments:

- `asset`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `buckets?`: integer

Result:

- `bitrate?`: number
- `channels`: integer
- `duration`: number
- `fileSize?`: integer
- `format`: string
- `frames`: integer
- `peakDB?`: number
- `rmsDB?`: number
- `sampleRate`: number
- `waveform`: [number]

### `audio.preview`

**Preview Sound** · _read-only_

Plays a sound asset (an audio file or a .sfx) through the editor's audio output, as the inspector's Play and waveform do: from `from` seconds in, once or with `loop`; a new preview replaces the one playing. stop: true stops it. `playing` is false when the editor has no audio device.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `from?`: number
- `loop?`: boolean
- `stop?`: boolean

Result:

- `playing`: boolean

## aura

### `aura.edit`

**Edit Aura** · _undoable_

Changes some fields of a .aura file in one undoable step. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `fields`: any — Any JSON value.
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `summary`: string
- `warnings`: [string]

### `aura.get`

**Get Aura** · _read-only_, _idempotent_

Reads a .aura file, a one-line summary and its warnings.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `aura`: {breakOnDamage?: boolean, crowdControl?: string, description?: string, dispelType?: string, duration?: number, harmful?: boolean, icon?: string, id?: string, maxStacks?: integer, modifiers?: [object], name?: string, period?: number, refresh?: "duration" \| "pandemic" \| "add" \| "none", school?: string, stacking?: "perCaster" \| "shared", tick?: [object]}
- `path`: string
- `summary`: string
- `warnings`: [string]

### `aura.new`

**New Aura**

Writes a .aura file (a buff or debuff that any ability applies by path: applyAura {aura: "Spells/Chill.aura"}) and imports it. Keys as an ability's `auras` entries: name, description, icon, duration, period + tick, harmful, dispelType, maxStacks, refresh, stacking, modifiers, crowdControl, breakOnDamage, school.

Arguments:

- `aura?`: {breakOnDamage?: boolean, crowdControl?: string, description?: string, dispelType?: string, duration?: number, harmful?: boolean, icon?: string, id?: string, maxStacks?: integer, modifiers?: [object], name?: string, period?: number, refresh?: "duration" \| "pandemic" \| "add" \| "none", school?: string, stacking?: "perCaster" \| "shared", tick?: [object]}
- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `summary`: string
- `warnings`: [string]

### `aura.open`

**Open Aura** · _idempotent_

Opens a .aura file in the Ability tab (its form) and brings the tab to the front.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `aura.set`

**Set Aura** · _undoable_, _idempotent_

Replaces a .aura file's contents and reimports it. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `aura`: {breakOnDamage?: boolean, crowdControl?: string, description?: string, dispelType?: string, duration?: number, harmful?: boolean, icon?: string, id?: string, maxStacks?: integer, modifiers?: [object], name?: string, period?: number, refresh?: "duration" \| "pandemic" \| "add" \| "none", school?: string, stacking?: "perCaster" \| "shared", tick?: [object]}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `summary`: string
- `warnings`: [string]

## behavior

### `behavior.assign`

**Assign Behavior Tree** · _undoable_

Makes an entity run a .behavior tree while playing: adds or updates its BehaviorTreeRunner component (tree, optional target entity, speed and blackboard overrides) as one undoable step. Give it a CharacterController or dynamic RigidBody to move with physics; otherwise its Transform is moved. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `blackboard?`: object
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string
- `speed?`: number
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `path`: string

### `behavior.debug`

**Debug Behavior Tree** · _read-only_

While playing: an entity's behavior tree state from the last tick (root status, the running path, each ticked node's status, the blackboard, problems such as a missing custom leaf). The Behavior Tree tab highlights the same path.

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `blackboard`: object
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `nodes`: object
- `playing`: boolean
- `problems`: [string]
- `runningPath`: [string]
- `status`: string
- `ticks`: integer
- `tree`: string

### `behavior.edit`

**Edit Behavior Tree** · _undoable_

Changes part of a .behavior file in one undoable step, in this order: preset (replace everything first), removeNodes, addNodes, updateNodes, disconnect, connect, root, blackboard, speed / turnSpeed / tickRate. NPCs running it while playing pick up the change. Returns the outline and warnings. Example: {"addNodes": [{"id": "low", "type": "healthBelow", "value": 20}, {"id": "run", "type": "flee"}, {"id": "escape", "type": "sequence", "children": ["low", "run"]}], "connect": [{"parent": "root", "child": "escape", "index": 0}]}. A behavior tree (.behavior) is NPC AI as nodes: `nodes` is a flat list of {id, type, name?, children? [ids], ...parameters}, `root` the root id (default: the first node nobody lists as a child), `blackboard` starting shared values ({"health": 100, "home": [0, 0, 0]}), `speed` (m/s, default 3), `turnSpeed` (rad/s, 10) and `tickRate` (per second, 0 = every frame). Types: composites sequence (memory: resume at running child, default true), selector (re-checks from the first child every tick), parallel (succeedOn all|one, failOn one|all); decorators (one child) invert, repeat (count, 0 = forever; untilFailure), cooldown (seconds), succeed; conditions canSeeTarget (range, fov degrees about -Z, lineOfSight, eyeHeight), withinRange (range), healthBelow (key=health, value), checkBlackboard (key, op == != < <= > >= set unset, value), perceive (the entity's Perception is aware of something: level aware|alert|any, sense any|sight|hearing, seen; writes it to key=perceivedTarget and its position to positionKey=lastKnownPosition); actions moveTo (position [x,y,z] or key), patrol (points [[x,y,z]...], relative, loop, wait), chase (stopDistance, giveUpDistance), flee (safeDistance), attack (range, damage, cooldown, key, animation), wait (seconds, randomness), playAnimation (animation, fade, duration), setBlackboard (key, value), search (walks to random spots within radius of the position at key=lastKnownPosition, pausing at each, for seconds), custom (leaf: a name game code registered with BehaviorTreeLeaves.register). Move nodes take `speed`; target nodes take `target` (a blackboard key, default "target": an entity name, else the BehaviorTreeRunner's target entity). Problems are reported in `warnings`. An entity runs a tree with a BehaviorTreeRunner component (behavior.assign) while playing. Undoable (one step; edit.undo reverts it).

Arguments:

- `addNodes?`: [{children?: [string], id?: string, name?: string, type?: string}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `blackboard?`: object
- `connect?`: [{child: string, index?: integer, parent: string}]
- `disconnect?`: [{child: string, index?: integer, parent: string}]
- `path?`: string
- `preset?`: "empty" \| "patrol" \| "guard" \| "chaser" \| "coward" \| "mmoMob"
- `removeNodes?`: [string]
- `root?`: string
- `speed?`: number
- `tickRate?`: number
- `turnSpeed?`: number
- `updateNodes?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `blackboard`: [string]
- `nodeCount`: integer
- `outline`: [string]
- `path`: string
- `root`: string
- `warnings`: [string]

### `behavior.get`

**Get Behavior Tree** · _read-only_, _idempotent_

Reads a .behavior file: its nodes, blackboard and settings as stored, an indented outline from the root, and its problems.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `tree`: {blackboard?: object, nodes?: [object], root?: string, speed?: number, tickRate?: number, turnSpeed?: number}
- `warnings`: [string]

### `behavior.navigation`

**Behavior Navigation** · _read-only_

The navigation behavior trees walk on (moveTo, patrol, chase and flee follow paths on it, avoiding each other; straight-line steering where there is none): bakes the navmesh and the grid fallback from the static colliders of the current world (the play world while playing) if it has none or `rebake`, reports the grid's size and walkable areas and the navmesh's polygon count, and with `from` and `to` returns the path between them (on the navmesh when there is one). A NavigationArea component sets the baked box and the agent's radius, height, step and slope; without one the bake covers the static colliders around the agents. navigation.bake, navigation.query and navigation.overlay do more with the navmesh. Game code: `world.bakeNavigation()`, `world.findPath(from:to:)`.

Arguments:

- `from?`: number[3] — [x, y, z]
- `partial?`: boolean
- `rebake?`: boolean
- `to?`: number[3] — [x, y, z]

Result:

- `areas`: integer
- `baked`: boolean
- `boundsMax?`: number[3] — [x, y, z]
- `boundsMin?`: number[3] — [x, y, z]
- `cellSize`: number
- `depth`: integer
- `hasGrid`: boolean
- `navMeshPolygons`: integer
- `path`: [number[3]]
- `pathFound`: boolean
- `pathLength`: number
- `walkableCells`: integer
- `width`: integer

### `behavior.new`

**New Behavior Tree**

Writes a .behavior file in `folder` (default: the Assets root) from a `preset` (empty: a selector with a wait; patrol: walks a square; guard: patrols, chases and attacks the target it sees, flees when hurt; chaser; coward; mmoMob: the stock MMO mob tree — leash and evade home, flee, fight the top of its threat table with an ability or melee swings, patrol its .path) and imports it. Returns the outline and warnings. Change it with behavior.edit; run it on an entity with behavior.assign. A behavior tree (.behavior) is NPC AI as nodes: `nodes` is a flat list of {id, type, name?, children? [ids], ...parameters}, `root` the root id (default: the first node nobody lists as a child), `blackboard` starting shared values ({"health": 100, "home": [0, 0, 0]}), `speed` (m/s, default 3), `turnSpeed` (rad/s, 10) and `tickRate` (per second, 0 = every frame). Types: composites sequence (memory: resume at running child, default true), selector (re-checks from the first child every tick), parallel (succeedOn all|one, failOn one|all); decorators (one child) invert, repeat (count, 0 = forever; untilFailure), cooldown (seconds), succeed; conditions canSeeTarget (range, fov degrees about -Z, lineOfSight, eyeHeight), withinRange (range), healthBelow (key=health, value), checkBlackboard (key, op == != < <= > >= set unset, value), perceive (the entity's Perception is aware of something: level aware|alert|any, sense any|sight|hearing, seen; writes it to key=perceivedTarget and its position to positionKey=lastKnownPosition); actions moveTo (position [x,y,z] or key), patrol (points [[x,y,z]...], relative, loop, wait), chase (stopDistance, giveUpDistance), flee (safeDistance), attack (range, damage, cooldown, key, animation), wait (seconds, randomness), playAnimation (animation, fade, duration), setBlackboard (key, value), search (walks to random spots within radius of the position at key=lastKnownPosition, pausing at each, for seconds), custom (leaf: a name game code registered with BehaviorTreeLeaves.register). Move nodes take `speed`; target nodes take `target` (a blackboard key, default "target": an entity name, else the BehaviorTreeRunner's target entity). Problems are reported in `warnings`. An entity runs a tree with a BehaviorTreeRunner component (behavior.assign) while playing.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: "empty" \| "patrol" \| "guard" \| "chaser" \| "coward" \| "mmoMob"

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `blackboard`: [string]
- `nodeCount`: integer
- `outline`: [string]
- `path`: string
- `root`: string
- `warnings`: [string]

### `behavior.open`

**Open in Behavior Tree Builder** · _idempotent_

Opens a .behavior file in the editor's Behavior Tree tab (the tree as a node graph you can drag nodes on to reparent or reorder, with a node form, presets and the blackboard; while playing it tints each node with its last status for the selected entity) and brings the tab to the front. view.screenshot {source: "panel", panel: "behaviorTree"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `behavior.set`

**Set Behavior Tree** · _undoable_, _idempotent_

Replaces a .behavior file's whole contents and reimports it (NPCs running it while playing switch to it). Undoable. For a few changes, behavior.edit is shorter. A behavior tree (.behavior) is NPC AI as nodes: `nodes` is a flat list of {id, type, name?, children? [ids], ...parameters}, `root` the root id (default: the first node nobody lists as a child), `blackboard` starting shared values ({"health": 100, "home": [0, 0, 0]}), `speed` (m/s, default 3), `turnSpeed` (rad/s, 10) and `tickRate` (per second, 0 = every frame). Types: composites sequence (memory: resume at running child, default true), selector (re-checks from the first child every tick), parallel (succeedOn all|one, failOn one|all); decorators (one child) invert, repeat (count, 0 = forever; untilFailure), cooldown (seconds), succeed; conditions canSeeTarget (range, fov degrees about -Z, lineOfSight, eyeHeight), withinRange (range), healthBelow (key=health, value), checkBlackboard (key, op == != < <= > >= set unset, value), perceive (the entity's Perception is aware of something: level aware|alert|any, sense any|sight|hearing, seen; writes it to key=perceivedTarget and its position to positionKey=lastKnownPosition); actions moveTo (position [x,y,z] or key), patrol (points [[x,y,z]...], relative, loop, wait), chase (stopDistance, giveUpDistance), flee (safeDistance), attack (range, damage, cooldown, key, animation), wait (seconds, randomness), playAnimation (animation, fade, duration), setBlackboard (key, value), search (walks to random spots within radius of the position at key=lastKnownPosition, pausing at each, for seconds), custom (leaf: a name game code registered with BehaviorTreeLeaves.register). Move nodes take `speed`; target nodes take `target` (a blackboard key, default "target": an entity name, else the BehaviorTreeRunner's target entity). Problems are reported in `warnings`. An entity runs a tree with a BehaviorTreeRunner component (behavior.assign) while playing. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `tree`: {blackboard?: object, nodes?: [object], root?: string, speed?: number, tickRate?: number, turnSpeed?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `blackboard`: [string]
- `nodeCount`: integer
- `outline`: [string]
- `path`: string
- `root`: string
- `warnings`: [string]

## brain

### `brain.assign`

**Assign Brain** · _undoable_

Makes an entity run a .brain while playing: adds or updates its BrainRunner component (brain, optional target entity, speed, seed and blackboard overrides) and, unless `perception` is false, a Perception component (sight cone, hearing and memory; its findings fill the blackboard) as one undoable step. An entity with a BehaviorTreeRunner too runs only the tree. Give what it should notice (the player) a PerceptionTarget component. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `blackboard?`: object
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string
- `perception?`: boolean
- `seed?`: integer
- `speed?`: number
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `path`: string

### `brain.edit`

**Edit Brain** · _undoable_

Changes part of a .brain file in one undoable step, in this order: preset (replace everything first), removeActions, addActions, updateActions, removeGoals, addGoals, updateGoals, blackboard, then kind / tickRate / momentum / randomness / speed / turnSpeed / replanInterval. NPCs running it while playing pick up the change. Returns the actions, goals and warnings. Example: {"addActions": [{"id": "flee", "considerations": [{"input": "@health", "curve": "polynomial", "invert": true}], "nodes": [{"id": "run", "type": "flee", "target": "perceivedTarget"}]}], "updateActions": {"attack": {"weight": 1.5}}}. A brain (.brain) is NPC AI that picks what to do, an alternative to a behavior tree at the top: `kind` utility (every action is scored and the best runs) or goap (the most wanted unmet goal is planned for with A* over the actions' preconditions and effects). `actions`: [{id, name?, weight (utility, default 1), considerations [...], tree (a .behavior file) and node (run only that node's subtree), or nodes (an inline behavior tree, first node the root), set {key: value} (written when it starts), cost (goap, default 1), preconditions {fact: value}, effects {fact: value} (written when it succeeds), interruptible (default true), cooldown (s)}]; an action with no tree is instant. `goals` (goap): [{id, priority, considerations, conditions {fact: value}, loop (a standing goal, planned again once met)}]. A consideration is {input, min (0), max (1), curve linear|polynomial|logistic|logit|step|points, slope, exponent, shift, offset, threshold (step), points [[x, y]...], invert, target (for @distance), name}: the input (a blackboard key, or @awareness, @distance, @health, @random, @running, @idle, @current) is mapped to 0…1 between min and max, through the curve; an action's score is weight × its considerations' product (compensated for their count). Facts are blackboard values: true/false (unset is false), numbers (unset is 0), text, null (unset). Brain settings: blackboard (starting values), tickRate (decisions per second, default 4), momentum (the running action's score × 1 + momentum, 0.15), randomness (seeded noise added to scores), speed / turnSpeed (inline trees), maxPlanLength, maxPlanNodes, replanInterval (s, goap). With a Perception component the NPC's blackboard has awareness, perceivedTarget, lastKnownPosition, heardPosition, seesTarget, suspicious and alerted. Problems are reported in `warnings`. An entity runs a brain with a BrainRunner component (brain.assign) while playing. Undoable (one step; edit.undo reverts it).

Arguments:

- `addActions?`: [{considerations?: [object], cooldown?: number, cost?: number, effects?: object, id?: string, interruptible?: boolean, name?: string, node?: string, nodes?: [object], preconditions?: object, set?: object, tree?: string, weight?: number}]
- `addGoals?`: [{conditions?: object, considerations?: [object], id?: string, loop?: boolean, name?: string, priority?: number}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `blackboard?`: object
- `kind?`: "utility" \| "goap"
- `momentum?`: number
- `path?`: string
- `preset?`: "empty" \| "guard" \| "goapGuard" \| "worker"
- `randomness?`: number
- `removeActions?`: [string]
- `removeGoals?`: [string]
- `replanInterval?`: number
- `speed?`: number
- `tickRate?`: number
- `turnSpeed?`: number
- `updateActions?`: object
- `updateGoals?`: object

Result:

- `actions`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `goals`: [string]
- `kind`: string
- `path`: string
- `warnings`: [string]

### `brain.examples`

**Brain Examples** · _read-only_, _idempotent_

Returns warning-free .brain files to copy or adapt: guard (utility guard: patrol, investigate noises, search the last known position, chase and attack what it sees (needs Perception)); goapGuard (goap guard: goals patrol / investigate / take down the intruder, planned from patrol, go to lead, search, chase and attack); worker (utility needs: eat when hungry, rest when tired, else work (hunger and energy on the blackboard)). Pass `name` for one; brain.new {preset} writes one.

Arguments:

- `name?`: string

Result:

- `examples`: [{about: string, brain: object, name: string}]

### `brain.get`

**Get Brain** · _read-only_, _idempotent_

Reads a .brain file: its kind, actions, goals and settings as stored, a line per action and goal, and its problems (missing behavior trees and nodes included).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `actions`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `brain`: {actions?: [object], blackboard?: object, goals?: [object], kind?: string, maxPlanLength?: integer, maxPlanNodes?: integer, momentum?: number, randomness?: number, replanInterval?: number, speed?: number, tickRate?: number, turnSpeed?: number}
- `goals`: [string]
- `path`: string
- `warnings`: [string]

### `brain.new`

**New Brain**

Writes a .brain file in `folder` (default: the Assets root) from a `preset` (empty: one idle action; guard: utility guard: patrol, investigate noises, search the last known position, chase and attack what it sees (needs Perception); goapGuard: goap guard: goals patrol / investigate / take down the intruder, planned from patrol, go to lead, search, chase and attack; worker: utility needs: eat when hungry, rest when tired, else work (hunger and energy on the blackboard)) and imports it. Returns its actions, goals and warnings. Change it with brain.edit; run it on an entity with brain.assign. A brain (.brain) is NPC AI that picks what to do, an alternative to a behavior tree at the top: `kind` utility (every action is scored and the best runs) or goap (the most wanted unmet goal is planned for with A* over the actions' preconditions and effects). `actions`: [{id, name?, weight (utility, default 1), considerations [...], tree (a .behavior file) and node (run only that node's subtree), or nodes (an inline behavior tree, first node the root), set {key: value} (written when it starts), cost (goap, default 1), preconditions {fact: value}, effects {fact: value} (written when it succeeds), interruptible (default true), cooldown (s)}]; an action with no tree is instant. `goals` (goap): [{id, priority, considerations, conditions {fact: value}, loop (a standing goal, planned again once met)}]. A consideration is {input, min (0), max (1), curve linear|polynomial|logistic|logit|step|points, slope, exponent, shift, offset, threshold (step), points [[x, y]...], invert, target (for @distance), name}: the input (a blackboard key, or @awareness, @distance, @health, @random, @running, @idle, @current) is mapped to 0…1 between min and max, through the curve; an action's score is weight × its considerations' product (compensated for their count). Facts are blackboard values: true/false (unset is false), numbers (unset is 0), text, null (unset). Brain settings: blackboard (starting values), tickRate (decisions per second, default 4), momentum (the running action's score × 1 + momentum, 0.15), randomness (seeded noise added to scores), speed / turnSpeed (inline trees), maxPlanLength, maxPlanNodes, replanInterval (s, goap). With a Perception component the NPC's blackboard has awareness, perceivedTarget, lastKnownPosition, heardPosition, seesTarget, suspicious and alerted. Problems are reported in `warnings`. An entity runs a brain with a BrainRunner component (brain.assign) while playing.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: "empty" \| "guard" \| "goapGuard" \| "worker"

Result:

- `actions`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `goals`: [string]
- `kind`: string
- `path`: string
- `warnings`: [string]

### `brain.open`

**Open in Brain Builder** · _idempotent_

Opens a .brain file in the editor's Brain tab (a form for its settings, actions, considerations and goals with each response curve drawn; a preview of what it would pick; while playing, a live debugger of the selected NPC: every score and consideration, the current action, the goal and plan, recent switches and what it perceives) and brings the tab to the front. view.screenshot {source: "panel", panel: "brainBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `brain.preview`

**Preview Brain** · _read-only_, _idempotent_

What a .brain would pick without playing: scores every action (utility) or goal (goap) from `facts` (blackboard values over its own) and `inputs` (@awareness, @distance, @health…; @health defaults to 1), shows each consideration's input and score, the winning action, and for goap the goal and its plan (cost, states explored). No momentum, cooldowns or randomness. Read-only.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `facts?`: object
- `inputs?`: object
- `path?`: string

Result:

- `evaluation`: {action: string, explored: integer, goal: string, plan: [string], planCost: number, scores: [object]}
- `lines`: [string]
- `warnings`: [string]

### `brain.set`

**Set Brain** · _undoable_, _idempotent_

Replaces a .brain file's whole contents and reimports it (NPCs running it while playing switch to it). Undoable. For a few changes, brain.edit is shorter. A brain (.brain) is NPC AI that picks what to do, an alternative to a behavior tree at the top: `kind` utility (every action is scored and the best runs) or goap (the most wanted unmet goal is planned for with A* over the actions' preconditions and effects). `actions`: [{id, name?, weight (utility, default 1), considerations [...], tree (a .behavior file) and node (run only that node's subtree), or nodes (an inline behavior tree, first node the root), set {key: value} (written when it starts), cost (goap, default 1), preconditions {fact: value}, effects {fact: value} (written when it succeeds), interruptible (default true), cooldown (s)}]; an action with no tree is instant. `goals` (goap): [{id, priority, considerations, conditions {fact: value}, loop (a standing goal, planned again once met)}]. A consideration is {input, min (0), max (1), curve linear|polynomial|logistic|logit|step|points, slope, exponent, shift, offset, threshold (step), points [[x, y]...], invert, target (for @distance), name}: the input (a blackboard key, or @awareness, @distance, @health, @random, @running, @idle, @current) is mapped to 0…1 between min and max, through the curve; an action's score is weight × its considerations' product (compensated for their count). Facts are blackboard values: true/false (unset is false), numbers (unset is 0), text, null (unset). Brain settings: blackboard (starting values), tickRate (decisions per second, default 4), momentum (the running action's score × 1 + momentum, 0.15), randomness (seeded noise added to scores), speed / turnSpeed (inline trees), maxPlanLength, maxPlanNodes, replanInterval (s, goap). With a Perception component the NPC's blackboard has awareness, perceivedTarget, lastKnownPosition, heardPosition, seesTarget, suspicious and alerted. Problems are reported in `warnings`. An entity runs a brain with a BrainRunner component (brain.assign) while playing. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `brain`: {actions?: [object], blackboard?: object, goals?: [object], kind?: string, maxPlanLength?: integer, maxPlanNodes?: integer, momentum?: number, randomness?: number, replanInterval?: number, speed?: number, tickRate?: number, turnSpeed?: number}
- `path?`: string

Result:

- `actions`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `goals`: [string]
- `kind`: string
- `path`: string
- `warnings`: [string]

### `brain.state`

**Brain State** · _read-only_

While playing, the live brain debugger: an NPC's last decision (every action's or goal's score with each consideration's input and score), the running action, the goap goal and plan with the step running, recent switches and why, the blackboard, and what its Perception perceives (each stimulus's source, sense, awareness, last known position). The Brain tab shows the same for the selected NPC.

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `action`: string
- `actionSeconds`: number
- `awareness`: number
- `blackboard`: object
- `brain`: string
- `decisions`: integer
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `goal`: string
- `history`: [string]
- `kind`: string
- `lastResult`: string
- `lines`: [string]
- `perceived`: [{awareness: number, position: number[3], seen: boolean, sense: string, source: string, tag: string}]
- `plan`: [string]
- `planCost`: number
- `planStep`: integer
- `playing`: boolean
- `problems`: [string]
- `scores`: [{considerations: [object], id: string, note: string, score: number}]

## builder

### `builder.select`

**Select in Builder Tab**

Selects something inside a builder tab as a click there does, bringing up the panels that only show for a selection (check them with ui.snapshot or view.screenshot): `panel` names the tab (panel id or title; default: the builder tab in front), `item` what to select ("" clears; leave it out to just read). Returns the selection and every selectable item. Items: Mesh Builder parts by name; Animation Graph "state:<name>", "transition:<index>", "anyState", "parameter:<name>", "layer:<name>", "ik:<name>"; Behavior Tree, Dialogue and Visual Script nodes by id. Open the file first (meshBuild.open, animGraph.open…). Needs the editor window.

Arguments:

- `item?`: string
- `panel?`: string

Result:

- `asset?`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `items`: [string]
- `panel`: string
- `selected`: [string]

## cameraRig

### `cameraRig.activate`

**Activate Camera Rig**

Makes a CameraRig the live rig: enables it and raises its priority above every other rig's. While playing the camera blends to it over blendTime seconds (default the rig's own; 0 cuts): step the game (play.step) and read cameraRig.state or view.screenshot {source: "game"}. When editing it changes the saved priority (one undo step), so the scene starts on it.

Arguments:

- `blendTime?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `blending`: boolean
- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `live?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `playing`: boolean
- `rigs`: [{blendWeight: number, cameraPosition?: number[3], collisionHit: boolean, desiredPosition?: number[3], enabled: boolean, entity: entity id, live: boolean, mode: string, name: string, priority: integer, target?: entity id}]

### `cameraRig.setTarget`

**Set Camera Rig Target**

Points a CameraRig at a target entity (what it follows: a character, a vehicle); no target makes it follow its own entity. While playing it changes the running rig (it glides to the new target with its damping); when editing it is one undo step.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `blending`: boolean
- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `live?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `playing`: boolean
- `rigs`: [{blendWeight: number, cameraPosition?: number[3], collisionHit: boolean, desiredPosition?: number[3], enabled: boolean, entity: entity id, live: boolean, mode: string, name: string, priority: integer, target?: entity id}]

### `cameraRig.state`

**Camera Rig State** · _read-only_, _idempotent_

Lists the scene's CameraRig components (mode, enabled, priority, target, where each puts its camera and where it wants to be, whether a wall pulled it in) and which rig is live, the camera it moves and whether a blend between rigs is running. While playing it reports the running rigs; when editing, the live rig is the enabled one with the highest priority and positions are the settled poses (no collision). Switch rigs with cameraRig.activate.

Arguments: none.

Result:

- `blending`: boolean
- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `live?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `playing`: boolean
- `rigs`: [{blendWeight: number, cameraPosition?: number[3], collisionHit: boolean, desiredPosition?: number[3], enabled: boolean, entity: entity id, live: boolean, mode: string, name: string, priority: integer, target?: entity id}]

## character

### `character.action`

**Character Action**

While playing, sets an input of an entity's CharacterController for its next step: crouch / stand (held until changed; it stands only with room above), grabLedge (grab a ledge within reach), mantle (pull up onto the ledge it hangs from or a low wall it walks toward), drop (let go of a ledge or climbing wall), jump. Step the game (play.step) and read character.state to see the result. Not recorded in playtests: drive characters there through input actions.

Arguments:

- `action`: "crouch" \| "stand" \| "grabLedge" \| "mantle" \| "drop" \| "jump"
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `canStand`: boolean
- `crouching`: boolean
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `ground?`: string
- `grounded`: boolean
- `ledgePoint?`: number[3] — [x, y, z]
- `leftHand?`: number[3] — [x, y, z]
- `mode`: string
- `position`: number[3] — [x, y, z]
- `rightHand?`: number[3] — [x, y, z]
- `sliding`: boolean
- `verticalVelocity`: number
- `wallNormal?`: number[3] — [x, y, z]

### `character.bones`

**Character Bones** · _read-only_, _idempotent_

Lists a body template's bones (name, parent, rest position in meters; +Y up, +Z forward, ".L" on the character's left at +X) and stock clips, without a file: pick bones for character.edit {attach}.

Arguments:

- `proportions?`: object
- `template?`: "humanoid" \| "quadruped" \| "bird" \| "blob"

Result:

- `bones`: [{name: string, parent?: string, position: number[3]}]
- `clips`: [string]
- `handBone`: string
- `template`: "humanoid" \| "quadruped" \| "bird" \| "blob"

### `character.combat`

**Character Combat** · _undoable_

Reads or changes a .character file's combat settings. With them the prefab's root gets a Health (`health`, `team`, `resistances` per damage type, `removeAfter` death), its bones Hurtboxes (capsules over the ragdoll bodies, a little fatter; damage multipliers per body region: head 2, torso 1, arm and leg 0.75 unless `regions` changes them) and its Animator hitbox tracks (`hitboxes`, by default the template's attack: the right hand during the attack clip's swing for a humanoid). Any argument adds the section; `remove` deletes it; one undo step. With no changes it lists the hurtboxes and hitboxes the importer makes. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `defaultHitboxes?`: boolean
- `health?`: number
- `hitboxes?`: [{bone?: string, clip?: string, damage?: object, end?: number, name?: string, shape?: object, start?: number, state?: string}]
- `hurtboxes?`: boolean
- `path?`: string
- `regions?`: object
- `remove?`: boolean
- `removeAfter?`: number
- `resistances?`: object
- `team?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `combat?`: {health?: number, hitboxes?: [object], hurtboxes?: boolean, regions?: object, removeAfter?: number, resistances?: object, team?: string}
- `hitboxes`: [{bone?: string, clip?: string, damage?: object, end?: number, name?: string, shape?: object, start?: number, state?: string}]
- `hurtboxes`: [{bone: string, multiplier: number, region: string, shape: object}]
- `path`: string
- `warnings`: [string]

### `character.edit`

**Edit Character** · _undoable_

Changes a .character file in one undoable step, in this order: template, proportions (name → multiplier), colors (region → [r,g,b]), resetColors, detach, attach, updateAttachments (name → fields; "name" renames), clips (stock), removeClips, addClips (clips from glTF animations or other characters, played by bone-name match; boneMap maps source node names to bones), defaultClip, smooth, segments. Placed copies update. Bone names for attach come from character.bones or character.get. Undoable (one step; edit.undo reverts it).

Arguments:

- `addClips?`: [string]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `attach?`: [{asset?: string, bone?: string, color?: number[3], groom?: string, name?: string, partColors?: object, position?: number[3], rotation?: number[3], scale?: number}]
- `clips?`: [string]
- `colors?`: object
- `defaultClip?`: string
- `detach?`: [string]
- `path?`: string
- `proportions?`: object
- `removeClips?`: [string]
- `resetColors?`: [string]
- `segments?`: integer
- `smooth?`: boolean
- `template?`: "humanoid" \| "quadruped" \| "bird" \| "blob"
- `updateAttachments?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachments`: [string]
- `bones`: [string]
- `clips`: [string]
- `entities?`: [entity id]
- `height`: number
- `parameters`: [string]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `template`: "humanoid" \| "quadruped" \| "bird" \| "blob"
- `warnings`: [string]

### `character.get`

**Get Character** · _read-only_, _idempotent_

Reads a .character file: template, proportions, colors (the ones in use, defaults included), attachments, the generated bones (name, parent, rest position) and clips (state name, clip reference, duration, looping, events), and a summary with problems.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `bones`: [{name: string, parent?: string, position: number[3]}]
- `character`: {attachments?: [object], clips?: [string], cloth?: object, colors?: {accent?: number[3], body?: number[3], eyes?: number[3], legs?: number[3], skin?: number[3]}, combat?: {health?: number, hitboxes?: [object], hurtboxes?: boolean, regions?: object, removeAfter?: number, resistances?: object, team?: string}, defaultClip?: string, grooms?: object, ik?: {footPlacement?: boolean, handIK?: boolean, lookAt?: boolean, lookTarget?: string}, proportions?: {arms?: number, head?: number, height?: number, legs?: number, neck?: number, tail?: number, torso?: number, width?: number}, ragdoll?: {blendTime?: number, bones?: [object], enabled?: boolean, mass?: number, strength?: number}, segments?: integer, smooth?: boolean, style?: "toy", template?: "humanoid" \| "quadruped" \| "bird" \| "blob"}
- `clips`: [{clip: string, duration: number, events: [string], loops: boolean, name: string, source?: string}]
- `colors`: object
- `summary`: {asset: asset id, attachments: [string], bones: [string], clips: [string], entities?: [entity id], height: number, parameters: [string], path: string, prefab: asset id, template: "humanoid" \| "quadruped" \| "bird" \| "blob", warnings: [string]}

### `character.ik`

**Character IK** · _undoable_

Reads or changes a .character file's inverse kinematics, which the importer turns into Animator IK nodes run after the animation: `footPlacement` (node "Feet": rays against physics find the ground under each foot, the pelvis drops, feet turn to the slope and planted feet lock), `lookAt` (node "Look": the spine, chest, neck and head turn toward the entity named `lookTarget`, or a point set at run time), `handIK` (humanoids, nodes "Hand.L" / "Hand.R": two-bone arms reach points set at run time). Returns the nodes. Set targets and weights at run time with the Visual Script nodes ik.setTarget / ik.setWeight or Animator.setIKTarget / setIKWeight. One undo step. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `footPlacement?`: boolean
- `handIK?`: boolean
- `lookAt?`: boolean
- `lookTarget?`: string
- `path?`: string
- `remove?`: boolean

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `ik?`: {footPlacement?: boolean, handIK?: boolean, lookAt?: boolean, lookTarget?: string}
- `nodes`: [{aimAxis?: number[3], alignFeet?: boolean, bones?: [string], iterations?: integer, legs?: [[string]], lockFeet?: boolean, mask?: integer, maxAngle?: number, maxStep?: number, name?: string, pelvis?: string, plantHeight?: number, pole?: number[3], rayHeight?: number, target?: number[3], targetEntity?: string, tolerance?: number, type?: "twoBoneIK" \| "aim" \| "chainIK" \| "footPlacement", weight?: number, weightParameter?: string}]
- `path`: string
- `warnings`: [string]

### `character.new`

**New Character**

Writes a .character file in `folder` (default: the Assets root) from a body template, imported as a skinned prefab with an Animator and the stock clips (idle, walk, run, jump, attack, die), optionally placed in the scene. Then change it with character.edit {proportions, colors, attach}. A character is a body `template` (humanoid, quadruped, bird, blob) with a generated skeleton, `proportions` (multipliers, 1 = as designed, 0.25-3: height (scales everything), head, torso, width, arms (a bird's wings), legs, neck, tail), `colors` by region (skin, body, legs, accent, eyes; [r,g,b] 0-1 sRGB; a missing one is the template's default), `attachments` (each: name, bone (see character.bones), asset (a .meshbuild path under Assets/), position [x,y,z] meters and rotation [x,y,z] degrees in the bone's space (+Y up, +Z forward, +X the character's left), scale, optional color recoloring every part, optional partColors {part name: [r,g,b]} recoloring single mesh-build parts over color), `clips` (stock clips to include: idle, walk, run, jump, attack, die; all by default; an entry may instead be {name, clip: "asset:<id>#animation/<name>" (a glTF animation or another character's clip), boneMap: {sourceNode: bone}, loops}, played by bone-name match: rotations of nodes named like bones, no rest-pose correction; named like a stock clip it replaces it), `defaultClip` (the Animator's first state), `smooth` (blended skin weights at joints) and `segments` (6-32, roundness). It imports as a skinned prefab with an Animator whose states are the clips plus `locomotion` (idle/walk/run blended by the float parameter `speed` in m/s), with triggers `jump`, `attack`, `die`. Every key is optional.

Arguments:

- `attachments?`: [{asset?: string, bone?: string, color?: number[3], groom?: string, name?: string, partColors?: object, position?: number[3], rotation?: number[3], scale?: number}]
- `colors?`: object
- `folder?`: string
- `name?`: string
- `place?`: boolean
- `position?`: number[3] — [x, y, z]
- `proportions?`: object
- `template?`: "humanoid" \| "quadruped" \| "bird" \| "blob"

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachments`: [string]
- `bones`: [string]
- `clips`: [string]
- `entities?`: [entity id]
- `height`: number
- `parameters`: [string]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `template`: "humanoid" \| "quadruped" \| "bird" \| "blob"
- `warnings`: [string]

### `character.open`

**Open in Character Builder** · _idempotent_

Opens a .character file in the editor's Character Builder tab (the character alone in a viewport playing a clip, with the template, proportion sliders, colors, attachments and clip buttons) and brings the tab to the front; `clip` picks the clip it plays. view.screenshot {source: "panel", panel: "characterBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `clip?`: string
- `path?`: string

Result:

- `path`: string

### `character.ragdoll`

**Character Ragdoll** · _undoable_

Reads or changes a .character file's ragdoll: capsule bodies sized automatically from the body shapes (humanoid: hips, spine, head, upper and lower arms and legs), ball joints with swing and twist limits at shoulders, hips, spine and neck, hinges at elbows and knees. With no changes it lists the bodies (bone, end bone, radius, parent, joint, limits in degrees, mass). `enabled` adds or switches it, `bones` merges per-bone changes {bone, radius, swing, minAngle, maxAngle, mass}, `resetBones` drops them, `remove` deletes the section; one undo step. The prefab gets a Ragdoll component: Visual Script ragdoll.enable / ragdoll.applyImpulse or Ragdoll.goLimp / hit / getUp in code. `test` opens the Character Builder and drops the preview (false stands it up). Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `blendTime?`: number
- `bones?`: [{bone?: string, mass?: number, maxAngle?: number, minAngle?: number, radius?: number, swing?: number}]
- `enabled?`: boolean
- `mass?`: number
- `path?`: string
- `remove?`: boolean
- `resetBones?`: [string]
- `strength?`: number
- `test?`: boolean

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bodies`: [{bone: string, edited: boolean, end?: string, joint: "fixed" \| "ball" \| "hinge" \| "distance", length?: number, mass: number, maxAngle: number, minAngle: number, parent?: string, radius: number, swing?: number}]
- `enabled`: boolean
- `mass`: number
- `path`: string
- `ragdoll?`: {blendTime?: number, bones?: [object], enabled?: boolean, mass?: number, strength?: number}
- `tested?`: boolean
- `warnings`: [string]

### `character.set`

**Set Character** · _undoable_, _idempotent_

Replaces a .character file's whole contents and reimports it; placed copies update. Undoable. For a few changes character.edit is shorter. A character is a body `template` (humanoid, quadruped, bird, blob) with a generated skeleton, `proportions` (multipliers, 1 = as designed, 0.25-3: height (scales everything), head, torso, width, arms (a bird's wings), legs, neck, tail), `colors` by region (skin, body, legs, accent, eyes; [r,g,b] 0-1 sRGB; a missing one is the template's default), `attachments` (each: name, bone (see character.bones), asset (a .meshbuild path under Assets/), position [x,y,z] meters and rotation [x,y,z] degrees in the bone's space (+Y up, +Z forward, +X the character's left), scale, optional color recoloring every part, optional partColors {part name: [r,g,b]} recoloring single mesh-build parts over color), `clips` (stock clips to include: idle, walk, run, jump, attack, die; all by default; an entry may instead be {name, clip: "asset:<id>#animation/<name>" (a glTF animation or another character's clip), boneMap: {sourceNode: bone}, loops}, played by bone-name match: rotations of nodes named like bones, no rest-pose correction; named like a stock clip it replaces it), `defaultClip` (the Animator's first state), `smooth` (blended skin weights at joints) and `segments` (6-32, roundness). It imports as a skinned prefab with an Animator whose states are the clips plus `locomotion` (idle/walk/run blended by the float parameter `speed` in m/s), with triggers `jump`, `attack`, `die`. Every key is optional. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `character`: {attachments?: [object], clips?: [string], cloth?: object, colors?: {accent?: number[3], body?: number[3], eyes?: number[3], legs?: number[3], skin?: number[3]}, combat?: {health?: number, hitboxes?: [object], hurtboxes?: boolean, regions?: object, removeAfter?: number, resistances?: object, team?: string}, defaultClip?: string, grooms?: object, ik?: {footPlacement?: boolean, handIK?: boolean, lookAt?: boolean, lookTarget?: string}, proportions?: {arms?: number, head?: number, height?: number, legs?: number, neck?: number, tail?: number, torso?: number, width?: number}, ragdoll?: {blendTime?: number, bones?: [object], enabled?: boolean, mass?: number, strength?: number}, segments?: integer, smooth?: boolean, style?: "toy", template?: "humanoid" \| "quadruped" \| "bird" \| "blob"}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachments`: [string]
- `bones`: [string]
- `clips`: [string]
- `entities?`: [entity id]
- `height`: number
- `parameters`: [string]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `template`: "humanoid" \| "quadruped" \| "bird" \| "blob"
- `warnings`: [string]

### `character.state`

**Character State** · _read-only_, _idempotent_

Returns an entity's CharacterController state: mode (walking, hanging, mantling, climbing), grounded, sliding, crouching and whether it has room to stand, the ledge point and wall normal, hand points for IK, and the physics material under its feet.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `canStand`: boolean
- `crouching`: boolean
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `ground?`: string
- `grounded`: boolean
- `ledgePoint?`: number[3] — [x, y, z]
- `leftHand?`: number[3] — [x, y, z]
- `mode`: string
- `position`: number[3] — [x, y, z]
- `rightHand?`: number[3] — [x, y, z]
- `sliding`: boolean
- `verticalVelocity`: number
- `wallNormal?`: number[3] — [x, y, z]

## chat

### `chat.channel`

**Chat Channel**

While playing: custom chat channels as a player. op join (channel, password: a new channel is created with it, its joiner the owner), leave, password (owner or moderator; "" removes it), moderator / unmoderator / owner (the owner; name), kick / ban / unban (owner or moderator; name). Without op it reports the player's channels (members online, moderators). Joined channels are stored and rejoined at login. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `channel?`: string
- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name?`: string
- `op?`: string
- `password?`: string

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

### `chat.friends`

**Friends and Ignores**

While playing: a player's friend list (name, note, online, level, class, zone) and ignore list. op add (name, note), remove, note, ignore, unignore by character name (online or stored). Friends hear when the other comes online or goes offline; an ignored character's chat, whispers and invitations never reach the player (the server drops them). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name?`: string
- `note?`: string
- `op?`: string

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

### `chat.log`

**Chat Log** · _read-only_

While playing: the chat lines a player got (newest last; channel, sender, text, scrambled, echo, links, time) and its friends, channels, group and guild. With `client`, what that network play client received.

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `limit?`: integer

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

### `chat.mute`

**Mute Character**

While playing: mutes (or with unmute: true, unmutes) a character by name for `seconds` (300), as the server itself (a game master). A muted character's chat is refused (muted) until then; the mute is stored with its social record.

Arguments:

- `name`: string
- `reason?`: string
- `seconds?`: integer
- `unmute?`: boolean

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

### `chat.send`

**Send Chat**

While playing: says `text` on `channel` as a player: say (30 m), yell (150 m), emote, whisper (target: a character name, on any zone server), party, raid, guild, officer, zone, trade or custom (target: a channel joined with chat.channel). The server checks mutes, the rate limit (2 lines a second, bursts of 8), repeats, the length (255), ignores; the other faction hears say and yell as gibberish. Returns the result and the speaker's last chat lines. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `channel`: "say" \| "yell" \| "emote" \| "whisper" \| "party" \| "raid" \| "guild" \| "officer" \| "zone" \| "trade" \| "custom" \| "system"
- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `links?`: [{data: string, id: string, kind: string, text: string}]
- `target?`: string
- `text`: string

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

## cloth

### `cloth.apply`

**Apply Cloth** · _undoable_

Puts a .cloth on something in one undoable step. `target`: {entity} (a scene entity: a `mesh`-shaped cloth simulates its own MeshRenderer, skinned or not; a panel / cape / skirt sheet is added as a child entity "Cloth" at `position`) or {character, name} (a .character file: the garment is fitted to the rig, skinned to its bone and kept off the body by capsules on the bones; `name` defaults to the cloth's shape). `remove: true` takes it off. The cloth simulates in play mode (and in the Character Builder and Cloth tabs) at the fixed step, in the scene's wind. Undoable (one step; edit.undo reverts it).

Arguments:

- `cloth`: string
- `remove?`: boolean
- `target`: {character?: string, entity?: entity id, name?: string, position?: number[3]}

Result:

- `applied`: [string]
- `particles`: integer
- `warnings`: [string]

### `cloth.edit`

**Edit Cloth** · _undoable_

Changes some keys of a .cloth file in one undoable step: optionally restart from a `preset`, then merge `changes` (`colliders` replaces the whole list). Returns the full contents, the sheet's particles and pins, and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `path?`: string
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `particles`: integer
- `path`: string
- `pinned`: integer
- `profile`: {bend?: number, bone?: string, collide?: boolean, colliders?: [object], color?: number[3], damping?: number, drag?: number, flare?: number, floor?: number, friction?: number, gravity?: number, lift?: number, mass?: number, maxDistance?: number, pin?: "top" \| "left" \| "right" \| "corners" \| "paint" \| "none", pinDepth?: number, pinPaint?: string, roughness?: number, segments?: [integer], selfCollision?: boolean, shape?: "panel" \| "cape" \| "skirt" \| "mesh", size?: number[2], stretch?: number, substeps?: integer, tether?: number, texture?: string, thickness?: number, wind?: number}
- `triangles`: integer
- `warnings`: [string]

### `cloth.examples`

**Cloth Examples** · _read-only_, _idempotent_

Lists the cloth presets (cape, flag, skirt, banner) with what each is for and its cost; with `preset`, returns that preset's whole profile to copy into cloth.new/cloth.set.

Arguments:

- `preset?`: string

### `cloth.get`

**Get Cloth** · _read-only_, _idempotent_

Reads a .cloth file: every key (defaults included), the generated sheet's particles, triangles and pins, and warnings about out-of-range values.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `particles`: integer
- `path`: string
- `pinned`: integer
- `profile`: {bend?: number, bone?: string, collide?: boolean, colliders?: [object], color?: number[3], damping?: number, drag?: number, flare?: number, floor?: number, friction?: number, gravity?: number, lift?: number, mass?: number, maxDistance?: number, pin?: "top" \| "left" \| "right" \| "corners" \| "paint" \| "none", pinDepth?: number, pinPaint?: string, roughness?: number, segments?: [integer], selfCollision?: boolean, shape?: "panel" \| "cape" \| "skirt" \| "mesh", size?: number[2], stretch?: number, substeps?: integer, tether?: number, texture?: string, thickness?: number, wind?: number}
- `triangles`: integer
- `warnings`: [string]

### `cloth.new`

**New Cloth**

Writes a .cloth file in `folder` (default: the Assets root) from a `preset` (default flag) with optional `settings` overrides, and imports it (a sheet mesh, its material and a preview prefab). Returns the contents, the sheet's particles and pins, and warnings. Put it on something with cloth.apply; tweak it with cloth.edit. A .cloth file is simulated cloth (every key optional): shape panel (a sheet size.x wide, size.y tall: flags, banners) | cape (from the shoulders down the back, wider at the hem by flare) | skirt (a cone around the hips, size.x the waist around) | mesh (the mesh of the entity it is put on, skinned or not); size [w, h] m, segments [across, down] (1..64), flare 0..2; pin top | left | right | corners | paint (vertex paint channel pinPaint >= 0.5) | none, pinDepth m (a held strip), bone (on a character: what the pinned edge follows; default chest for capes, hips for skirts); mass kg/m² (cotton 0.15, canvas 0.35, leather 0.8), stretch 0..1 (1 doesn't stretch), bend 0..1 (0 silk, 1 card), tether (1.05: at most 5% longer than the path from the pins; 0 off), maxDistance m (skinned cloth's reach from its skinned pose; 0 off), damping 0..1, drag 0..4, lift 0..2 (ripples), wind (x the scene's wind and weather), gravity (x), thickness m (kept from colliders), friction 0..1, substeps 1..32 per fixed step, selfCollision, collide, colliders [{bone, center, radius, end (a capsule)}], floor (a world height), color [r,g,b] sRGB, roughness, texture. Presets: cape (A knee-length wool cape hanging from the shoulders, fitted to a character (tethered so it doesn't stretch, colliding with the body). ~400 particles, ~0.15 ms.); flag (A 1.5 x 1 m cotton flag held along its left edge on a pole, rippling in the wind. ~370 particles, ~0.12 ms.); skirt (A calf-length skirt around the hips, flaring as the legs move (colliding with the thighs and shins). ~450 particles, ~0.15 ms.); banner (A heavy 0.8 x 2 m canvas banner hanging from its top edge, swaying slowly. ~300 particles, ~0.1 ms.). A Cloth component (cloth: path, "asset:<id>" or "preset:<name>") simulates its entity's MeshRenderer in play mode at the fixed step: pinned to the entity (or the skinned bones), in the scene's wind, out of nearby CharacterController capsules and sphere / capsule colliders.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: string
- `settings?`: any — Any JSON value.

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `particles`: integer
- `path`: string
- `pinned`: integer
- `profile`: {bend?: number, bone?: string, collide?: boolean, colliders?: [object], color?: number[3], damping?: number, drag?: number, flare?: number, floor?: number, friction?: number, gravity?: number, lift?: number, mass?: number, maxDistance?: number, pin?: "top" \| "left" \| "right" \| "corners" \| "paint" \| "none", pinDepth?: number, pinPaint?: string, roughness?: number, segments?: [integer], selfCollision?: boolean, shape?: "panel" \| "cape" \| "skirt" \| "mesh", size?: number[2], stretch?: number, substeps?: integer, tether?: number, texture?: string, thickness?: number, wind?: number}
- `triangles`: integer
- `warnings`: [string]

### `cloth.open`

**Open in Cloth Builder** · _idempotent_

Opens a .cloth file in the editor's Cloth tab (its preview simulating live in an adjustable wind, presets and the file's keys as a form) and brings the tab to the front. view.screenshot {source: "panel", panel: "clothBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `cloth.presets`

**Cloth Presets** · _read-only_, _idempotent_

Every cloth preset (cape, flag, skirt, banner) with its summary and whole profile: the starting points of cloth.new {preset}, cloth.set {preset} and the Cloth tab's preset buttons; "preset:<name>" also names one in a Cloth component.

Arguments: none.

### `cloth.preview`

**Preview Cloth** · _read-only_, _idempotent_, _deferred_

Returns one PNG of a .cloth file's preview (a flag or banner on its pole, a cape or skirt on a mannequin), simulated for `seconds` (default 3) in a `wind` (default 0.8), seen from the front three-quarters and the side (`size` tile pixels, default 384). Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `seconds?`: number
- `size?`: integer
- `wind?`: number

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `summary`: string
- `warnings`: [string]

### `cloth.set`

**Set Cloth** · _undoable_, _idempotent_

Replaces a .cloth file's whole contents (`profile`, or a `preset`) and reimports it; cloth using it restarts with the new settings. Undoable. For a few changes, cloth.edit is shorter. A .cloth file is simulated cloth (every key optional): shape panel (a sheet size.x wide, size.y tall: flags, banners) | cape (from the shoulders down the back, wider at the hem by flare) | skirt (a cone around the hips, size.x the waist around) | mesh (the mesh of the entity it is put on, skinned or not); size [w, h] m, segments [across, down] (1..64), flare 0..2; pin top | left | right | corners | paint (vertex paint channel pinPaint >= 0.5) | none, pinDepth m (a held strip), bone (on a character: what the pinned edge follows; default chest for capes, hips for skirts); mass kg/m² (cotton 0.15, canvas 0.35, leather 0.8), stretch 0..1 (1 doesn't stretch), bend 0..1 (0 silk, 1 card), tether (1.05: at most 5% longer than the path from the pins; 0 off), maxDistance m (skinned cloth's reach from its skinned pose; 0 off), damping 0..1, drag 0..4, lift 0..2 (ripples), wind (x the scene's wind and weather), gravity (x), thickness m (kept from colliders), friction 0..1, substeps 1..32 per fixed step, selfCollision, collide, colliders [{bone, center, radius, end (a capsule)}], floor (a world height), color [r,g,b] sRGB, roughness, texture. Presets: cape (A knee-length wool cape hanging from the shoulders, fitted to a character (tethered so it doesn't stretch, colliding with the body). ~400 particles, ~0.15 ms.); flag (A 1.5 x 1 m cotton flag held along its left edge on a pole, rippling in the wind. ~370 particles, ~0.12 ms.); skirt (A calf-length skirt around the hips, flaring as the legs move (colliding with the thighs and shins). ~450 particles, ~0.15 ms.); banner (A heavy 0.8 x 2 m canvas banner hanging from its top edge, swaying slowly. ~300 particles, ~0.1 ms.). A Cloth component (cloth: path, "asset:<id>" or "preset:<name>") simulates its entity's MeshRenderer in play mode at the fixed step: pinned to the entity (or the skinned bones), in the scene's wind, out of nearby CharacterController capsules and sphere / capsule colliders. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `preset?`: string
- `profile?`: {bend?: number, bone?: string, collide?: boolean, colliders?: [object], color?: number[3], damping?: number, drag?: number, flare?: number, floor?: number, friction?: number, gravity?: number, lift?: number, mass?: number, maxDistance?: number, pin?: "top" \| "left" \| "right" \| "corners" \| "paint" \| "none", pinDepth?: number, pinPaint?: string, roughness?: number, segments?: [integer], selfCollision?: boolean, shape?: "panel" \| "cape" \| "skirt" \| "mesh", size?: number[2], stretch?: number, substeps?: integer, tether?: number, texture?: string, thickness?: number, wind?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `particles`: integer
- `path`: string
- `pinned`: integer
- `profile`: {bend?: number, bone?: string, collide?: boolean, colliders?: [object], color?: number[3], damping?: number, drag?: number, flare?: number, floor?: number, friction?: number, gravity?: number, lift?: number, mass?: number, maxDistance?: number, pin?: "top" \| "left" \| "right" \| "corners" \| "paint" \| "none", pinDepth?: number, pinPaint?: string, roughness?: number, segments?: [integer], selfCollision?: boolean, shape?: "panel" \| "cape" \| "skirt" \| "mesh", size?: number[2], stretch?: number, substeps?: integer, tether?: number, texture?: string, thickness?: number, wind?: number}
- `triangles`: integer
- `warnings`: [string]

## combat

### `combat.inspect`

**Inspect Combat** · _read-only_, _idempotent_

Lists the scene's damageable entities (Health: current, max, dead, team, resistances), hitboxes (Hitbox components and animator hitbox tracks: world-space shape, whether active now, damage) and hurtboxes (shape, region, multiplier), and the latest hits. `entity` limits it to one entity's subtree. Hitbox tracks are active only while playing (their state's window). See combat.overlay to draw them.

Arguments:

- `activeOnly?`: boolean
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `health`: [{current: number, dead: boolean, entity?: entity id, max: number, name: string, resistances: object, team: string}]
- `hitboxes`: [{active?: boolean, bone: string, damage?: object, entity?: entity id, from: number[3], halfExtents?: number[3], kind: string, multiplier?: number, name: string, owner?: entity id, radius: number, region?: string, to: number[3]}]
- `hurtboxes`: [{active?: boolean, bone: string, damage?: object, entity?: entity id, from: number[3], halfExtents?: number[3], kind: string, multiplier?: number, name: string, owner?: entity id, radius: number, region?: string, to: number[3]}]
- `playing`: boolean
- `recentHits`: [{attacker?: entity id, bone: string, damage: number, health: number, hitbox: string, killed: boolean, normal: number[3], point: number[3], region: string, sequence: integer, type: string, victim?: entity id, victimName: string}]

### `combat.overlay`

**Show Hitboxes** · _idempotent_

Shows or hides hitboxes and hurtboxes in the Scene view, drawn over the scene: hurtboxes blue (gray once dead), hitboxes dim yellow, active ones bright red and thicker, and arrows along the normals of the latest hits. While playing it follows the animation (hitbox tracks light up during their window). view.screenshot shows it with gizmos on.

Arguments:

- `show?`: boolean

Result:

- `hitboxes`: integer
- `hurtboxes`: integer
- `shown`: boolean

### `combat.simulateHit`

**Simulate Hit**

While playing, hits `victim` as a hitbox would: `damage` of `type` from `attacker` at `bone` (its hurtbox's region multiplier applies) or `point`, then steps `frames` (default 1) so the combat system runs the effects: hit flash, hit stop, camera shake, VFX and sound, a partial ragdoll hit reaction, a full ragdoll on death, On Hit / On Death in visual scripts. Returns the hit (damage dealt after multipliers and resistances, killed), the victim's health and ragdoll mode.

Arguments:

- `attacker?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `bone?`: string
- `damage?`: number
- `frames?`: integer
- `knockback?`: number
- `point?`: number[3] — [x, y, z]
- `type?`: string
- `victim`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `health?`: {current: number, dead: boolean, entity?: entity id, max: number, name: string, resistances: object, team: string}
- `hit?`: {attacker?: entity id, bone: string, damage: number, health: number, hitbox: string, killed: boolean, normal: number[3], point: number[3], region: string, sequence: integer, type: string, victim?: entity id, victimName: string}
- `ragdoll?`: string

### `combat.state`

**Combat State** · _read-only_, _idempotent_

Whether a unit is in combat and why: it has a threat table, it is on one, its pet is, or its combat timer runs (5 s after a hostile action against a unit without a threat table). Killing or losing every enemy leaves combat at once. Also the tables it is on and Attributes.inCombat (in-/out-of-combat regen). Without `entity`: every unit in combat.

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `units`: [{attributesInCombat?: boolean, entity: entity id, inCombat: boolean, name: string, reasons: [string], tables: [entity id], timer: number}]

## component

### `component.add`

**Add Component** · _undoable_

Adds the default value of an addable component (`EditorComponentCatalog`) to the entity. Undoable (one step; edit.undo reverts it).

Arguments:

- `component`: string
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

### `component.remove`

**Remove Component** · _undoable_

Removes the named component from the entity. Undoable (one step; edit.undo reverts it).

Arguments:

- `component`: string
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

### `component.setField`

**Set Field** · _undoable_, _idempotent_

Sets one field of a component by reflection path (what the inspector edits): `component` "Transform" with `path` "position", or just `path` "Transform.position.x" (a trailing .x/.y/.z/.w sets one element of a vector). A rotation (a quaternion field) is [x, y, z, w] or {"eulerDegrees": [x, y, z]} (Z roll, then X pitch, then Y yaw). With `space` "world", Transform's position, rotation and scale are given in world space. Undoable (one step; edit.undo reverts it).

Arguments:

- `component?`: string
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `label?`: string
- `path`: string
- `previous?`: any — Any JSON value.
- `space?`: "local" \| "world"
- `transient?`: boolean
- `value`: any — Any JSON value.

### `component.types`

**Component Types** · _read-only_, _idempotent_

Lists the registered component types: whether component.add can add them, their fields (dotted paths for component.setField, kinds, enum cases, defaults, ranges) and the JSON Schema of their saved form.

Arguments:

- `component?`: string

Result:

- `components`: [{addable: boolean, fields: [object], name: string, schema: any}]

## crafting

### `crafting.craft`

**Craft** · _undoable_

Crafts `recipe` `quantity` times as `entity` (World.startCrafting): checks the recipe, requirements, station (`station`, or the nearest CraftingStation of the recipe's kind in range), materials, money and currencies, then takes the inputs and gives the outputs, each craft one atomic edit (gear gets a `crafter` property). While playing a recipe with a `time` runs as a job the items system finishes (crafting.get shows it); in edit mode every craft happens at once as one undo step. `cancel: true` stops the job. Refusals come back as `failure` (unknownRecipe, missingMaterials, noStation, requirementsNotMet, notEnoughMoney, notEnoughCurrency, inventoryFull, tooHeavy, busy). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly.  Undoable (one step; edit.undo reverts it).

Arguments:

- `cancel?`: boolean
- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `quantity?`: integer
- `recipe?`: string
- `station?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `failure?`: string
- `inventory`: {characterClass: string, containerSizes: [integer], counts: object, crafting?: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}, currencies?: object, entity: entity id, equipment: [object], freeSlots: integer, items: [object], log: [string], modifiers: [object], money: integer, owner: string, recipes?: string, revision: integer, table: string, visuals: [object], warnings: [string], weight: number, weightLimit?: number}
- `message`: string
- `ok`: boolean
- `placed`: [string]
- `removed`: integer

### `crafting.get`

**Get Recipes** · _read-only_, _idempotent_

Reads recipes: with `path`, a recipe table's recipes and warnings (items checked against `itemTable`); with `entity`, the recipes that character can use (its Inventory.recipes table, registered ones, and `station`'s own table) with `canCraft`, `failure` and `reason` for each (unknownRecipe, requirementsNotMet, noStation, missingMaterials, notEnoughMoney, notEnoughCurrency, busy), its crafting job in progress and recent crafting events. A recipe table is a .table with the columns `inputs` and `outputs` (item lists as text: "copperBar x3, leatherStrip"); optional name, description, icon, category, time (seconds per craft; 0: at once), station (a CraftingStation kind needed in range: anvil, forge…), money, currencies ("valeTokens 5"), level (the `level` stat) and requires (a stat formula: "smithing >= 20"). Point an Inventory's `recipes` at it (a CraftingStation's `recipes` adds a table for anyone using it).

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `itemTable?`: string
- `path?`: string
- `station?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `events?`: [string]
- `job?`: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}
- `recipes`: [{canCraft?: boolean, category?: string, currencies?: object, failure?: string, id: string, inputs: [object], level?: integer, money?: integer, name: string, outputs: [object], reason?: string, requires?: string, station?: string, time: number}]
- `table`: string
- `warnings`: [string]

### `crafting.newTable`

**New Recipe Table**

Writes a starter recipe table for the starter item table (item.newTable) and imports it: smelting copper at a forge, a copper sword at an anvil for a little money, a pouch and a healing potion anywhere, and a ring that costs a currency and needs level 10. A recipe table is a .table with the columns `inputs` and `outputs` (item lists as text: "copperBar x3, leatherStrip"); optional name, description, icon, category, time (seconds per craft; 0: at once), station (a CraftingStation kind needed in range: anvil, forge…), money, currencies ("valeTokens 5"), level (the `level` stat) and requires (a stat formula: "smithing >= 20"). Point an Inventory's `recipes` at it (a CraftingStation's `recipes` adds a table for anyone using it). Warnings report item lists that don't parse, recipes that make or cost nothing, negative times and costs and requirements that don't parse.

Arguments:

- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

## diagnostics

### `diagnostics.get`

**Diagnostics** · _read-only_, _idempotent_

Returns what is wrong: entities whose MeshRenderer names a mesh that doesn't exist (they draw nothing), assets whose import failed (with the importer's message), how many are still importing, graphics validation messages in the console, and the latest console warnings and errors.

Arguments: none.

Result:

- `backend?`: string
- `importErrors`: [{message: string, path: string}]
- `importing`: integer
- `missingMeshes`: [{entity: entity id, mesh: string, name: string}]
- `problems`: [{level: "info" \| "warning" \| "error", message: string, sequence: integer, time: number}]
- `validation`: [{level: "info" \| "warning" \| "error", message: string, sequence: integer, time: number}]
- `validationEnabled`: boolean

## dialogue

### `dialogue.edit`

**Edit Dialogue** · _undoable_

Changes part of a .dialogue file in one undoable step, in this order: speakers, removeSpeakers, variables, removeVariables, removeNodes, addNodes, updateNodes, connect, start, generateKeys, layout, uiLayout. Returns node summaries and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addNodes?`: [{args?: object, audio?: string, changes?: [object], choices?: [object], comment?: string, condition?: string, else?: string, event?: string, id?: string, key?: string, next?: string, position?: [number], speaker?: string, text?: string, type?: "line" \| "choice" \| "condition" \| "set" \| "event" \| "end"}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `connect?`: [{branch?: string, choice?: integer, from: string, text?: string, to: string}]
- `generateKeys?`: string
- `layout?`: boolean
- `path?`: string
- `removeNodes?`: [string]
- `removeSpeakers?`: [string]
- `removeVariables?`: [string]
- `speakers?`: [{color?: string, id?: string, name?: string, portrait?: string}]
- `start?`: string
- `uiLayout?`: string
- `updateNodes?`: object
- `variables?`: [{default?: any, name?: string, type?: "number" \| "bool" \| "text"}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `nodes`: [string]
- `path`: string
- `speakers`: [string]
- `start`: string
- `variables`: [string]
- `warnings`: [string]

### `dialogue.get`

**Get Dialogue** · _read-only_, _idempotent_

Reads a .dialogue file: speakers, variables and nodes as stored, its problems, and its localization keys with their text.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `dialogue`: {nodes?: [object], speakers?: [object], start?: string, uiLayout?: string, variables?: [object]}
- `localizationKeys`: object
- `path`: string
- `warnings`: [string]

### `dialogue.new`

**New Dialogue**

Writes a .dialogue file in `folder` (default: the Assets root) and imports it: `dialogue` as given, else a starter conversation (or nothing with empty: true). Returns the asset, node summaries and warnings. Build it up with dialogue.edit {addNodes, connect, variables, speakers}, try it with dialogue.play. A .dialogue file is a branching conversation: `start` (node id), `speakers` [{id, name, portrait (texture path), color "#RRGGBB"}], `variables` [{name, type number|bool|text, default}] and `nodes` [{id, type, ...}]. Node types: line {speaker, text, key, next}; choice {speaker?, text? (prompt), choices [{text, key, next, condition}], next (used when no option is available)}; condition {condition, next (true), else (false)}; set {changes [{variable, op set|add|subtract|toggle, value | expression}], next}; event {event, args {}, next}; end. An empty next ends the conversation. Text fills in {variable}. Conditions/expressions: `gold >= 10 && !paid`, `visits + 1` (== != < <= > >= && || ! and or not + - * / parentheses, "strings"). `key` is a localization key per line/option: games show that .strings key's text in the player's language (the written text when no table has it; strings.check reports missing and untranslated keys). `position` [x, y] places the node in the graph view (omitted: placed automatically). `uiLayout` (path or asset:<id>) shows the dialogue in a .ui layout instead of the default box: it sets the values speaker, speakerColor, text, portrait, hasPortrait, isLine, isChoice, active, choiceCount, choice1…9, hasChoice1…9 and answers the button events continue and choice1…9 (uiLayout.new {preset: "dialogue"} makes one). Problems (missing nodes, unknown speakers/variables, bad conditions, unreachable nodes) come back as `warnings`. In game a DialoguePlayer component {dialogue: path, startNode, autoStart, uiLayout} plays it; game code uses world.dialogues?.start(entity), world.dialogue(for:)?.setVariable / .variable, and world.dialogues?.onEvent.

Arguments:

- `dialogue?`: {nodes?: [object], speakers?: [object], start?: string, uiLayout?: string, variables?: [object]}
- `empty?`: boolean
- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `nodes`: [string]
- `path`: string
- `speakers`: [string]
- `start`: string
- `variables`: [string]
- `warnings`: [string]

### `dialogue.open`

**Open in Dialogue Builder** · _idempotent_

Opens a .dialogue file in the editor's Dialogue tab (graph view, node form and a play-through preview that tracks variables) and brings the tab to the front. view.screenshot {source: "panel", panel: "dialogue"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `dialogue.play`

**Play Dialogue** · _read-only_, _idempotent_

Plays a .dialogue file through without the game: lines are continued automatically, choices are picked from `choices` in order, variables start from the file's defaults plus `variables`. Returns the transcript (lines with speaker and filled-in text, options shown, picks, events, variable changes), where it stopped and the final variables. Use it to test branches and conditions.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `choices?`: [integer]
- `maxLines?`: integer
- `path?`: string
- `start?`: string
- `strings?`: object
- `variables?`: object

Result:

- `events`: [string]
- `node?`: string
- `state`: string
- `transcript`: [{args?: object, event?: string, kind: string, node?: string, options?: [string], speaker?: string, text?: string, value?: any, variable?: string}]
- `variables`: object

### `dialogue.set`

**Set Dialogue** · _undoable_, _idempotent_

Replaces a .dialogue file's whole contents and reimports it (running games pick it up). Undoable. Nodes without a position are placed automatically. For a few changes, dialogue.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `dialogue`: {nodes?: [object], speakers?: [object], start?: string, uiLayout?: string, variables?: [object]}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `nodes`: [string]
- `path`: string
- `speakers`: [string]
- `start`: string
- `variables`: [string]
- `warnings`: [string]

## edit

### `edit.batch`

**Batch** · _undoable_

Runs `calls` (each {command, arguments}) in order as ONE undo step named `label`. If a call fails, everything the batch did is undone, the selection is restored, and the error names the call. A string "$<n>.<path>" in arguments is replaced by part of call n's result ("$0.entity" is the entity call 0 created); "{$<n>.<path>}" inside a longer string interpolates it ("asset:{$2.asset}"). File operations and screenshots aren't rolled back or can't be batched. Undoable (one step; edit.undo reverts it).

Arguments:

- `calls`: [{arguments?: any, command: string}]
- `label`: string

Result:

- `results`: [any]

### `edit.beginBatch`

**Begin Batch**

Starts recording every following edit (from any tool) as ONE undo step named `label`, until edit.endBatch. Undo is unavailable meanwhile. Use edit.batch when the calls are known up front.

Arguments:

- `label`: string

### `edit.endBatch`

**End Batch**

Ends the batch edit.beginBatch started: its edits become one undo step, or with `cancel` are undone.

Arguments:

- `cancel?`: boolean

Result:

- `label`: string
- `recorded`: boolean

### `edit.redo`

**Redo**

Redoes the last undone step.

Arguments: none.

### `edit.undo`

**Undo**

Undoes the last recorded step (a whole command, gizmo drag or inspector gesture).

Arguments: none.

## encounter

### `encounter.get`

**Get Encounter** · _read-only_, _idempotent_

A boss encounter area (EncounterArea): its settings (enrage timer, lockout id), the boss, warnings (no boss, doors that aren't named entities with a Door) and, while playing, its phase (waiting, active, won), the players in the fight, the adds it will reset, the health thresholds passed (encounterPhase events for Visual Script) and how many wipes.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `adds`: [string]
- `boss?`: string
- `enraged`: boolean
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `lockoutID`: string
- `phase?`: string
- `phasesPassed`: [number]
- `players`: [string]
- `settings`: {boss?: string, doors?: [string], enrage?: number, enrageMultiplier?: number, height?: number, lockoutID?: string, phases?: [number], pullAdds?: boolean, radius?: number}
- `warnings`: [string]
- `wipes`: integer

## entity

### `entity.create`

**Create Entity** · _undoable_

Creates an entity from `template` at `position` ([x, y, z]), named `name` (default: after the template, "Cube 2" when taken), as a root or under `parent`, and selects it. Undoable (one step; edit.undo reverts it).

Arguments:

- `name?`: string
- `parent?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `position?`: number[3] — [x, y, z]
- `template`: "empty" \| "cube" \| "sphere" \| "plane" \| "cylinder" \| "capsule" \| "cone" \| "torus" \| "camera"

Result:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

### `entity.delete`

**Delete** · _undoable_

Deletes the selected entities (or `entities`) with their children. The editor asks for confirmation before running it; the command itself doesn't. Undoable (one step; edit.undo reverts it).

Arguments:

- `entities?`: [entity id]

Result:

- `count`: integer

### `entity.duplicate`

**Duplicate** · _undoable_

Duplicates the selected entities (or `entities`) with their children next to the originals and selects the copies. Returns the copies. Undoable (one step; edit.undo reverts it).

Arguments:

- `entities?`: [entity id]

Result:

- `entities`: [entity id]

### `entity.find`

**Find Entities** · _read-only_, _idempotent_

Finds entities by `name` (substring, any case; whole name with `exact`), by `component` they have, and/or by `id` (or its leading hex digits); all given criteria must match. Returns them in hierarchy order with id, name, path ("Parent/Child"), parent and component names.

Arguments:

- `component?`: string
- `exact?`: boolean
- `id?`: string
- `name?`: string

Result:

- `entities`: [{components: [string], id: entity id, name: string, parent?: entity id, path: string}]

### `entity.get`

**Get Entity** · _read-only_, _idempotent_

Returns one entity as the inspector shows it: name, parent, children, its world transform and every component's fields (the values `component.setField` takes, by field name).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `children`: [entity id]
- `components`: object
- `id`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name`: string
- `parent?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `world`: {position: number[3], rotation: number[4], scale: number[3]}

### `entity.rename`

**Rename** · _undoable_, _idempotent_

Sets the entity's `Name` (adding one if it has none). Undoable (one step; edit.undo reverts it).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name`: string

### `entity.reparent`

**Reparent** · _undoable_

Makes `entities` children of `parent` (nil: roots) at `index` (nil: last), keeping their world transforms. Undoable (one step; edit.undo reverts it).

Arguments:

- `entities`: [entity id]
- `index?`: integer
- `parent?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

## face

### `face.set`

**Set Face** · _undoable_

Sets a scene character's Face in one undo step (adding one if it has none): `expression` (a preset: neutral, smile, happy, frown, sad, angry, surprised, blink, wink, browsUp, browsDown, jawOpen, pout, or one of its `expressions`), `intensity`, `blendTime`, a held `viseme`, its dialogue `speaker` id, `autoBlink`, `lipSync`, custom `expressions` and a `shapeMap` for blend shapes with other names. Reports the shapes no mesh under it has. Faces show in play mode (and in the Character Builder preview). Undoable (one step; edit.undo reverts it).

Arguments:

- `autoBlink?`: boolean
- `blendTime?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `expression?`: string
- `expressions?`: object
- `intensity?`: number
- `lipSync?`: boolean
- `shapeMap?`: object
- `speaker?`: string
- `viseme?`: string

Result:

- `face`: {autoBlink?: boolean, blendTime?: number, expression?: string, expressions?: object, intensity?: number, lipSync?: boolean, lipSyncStrength?: number, shapeMap?: object, speaker?: string, viseme?: string}
- `meshes`: integer
- `unmatched`: [string]

### `face.shapes`

**List Blend Shapes** · _read-only_, _idempotent_

Lists the blend shapes (morph targets) of a model or .character asset's meshes, or of a scene entity and its children: each target's name, default weight and vertex count, the standard face shapes (ARKit names: eyeBlinkLeft, jawOpen, mouthSmileLeft...) and visemes the face system matches to them, and the standard shapes no mesh has. A Face's shapeMap maps names that don't match.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string

Result:

- `expressions`: [string]
- `meshes`: [{mesh: string, standard: object, targets: [object], vertices: integer, visemes: object}]
- `missing`: [string]
- `visemeNames`: [string]

### `face.visemes`

**Preview Visemes** · _read-only_, _idempotent_

Draws the lip-sync track of a dialogue line as one PNG: a row per viseme (sil, PP, FF, TH, DD, kk, CH, SS, nn, RR, aa, E, I, O, U) over time, shaded by weight, with the text's letters along the top. From a sound file asset (`audio`: loudness and band energies, 30 windows a second) or from `text` (letters and digraphs at about 13 a second, or spread over `duration`). Deterministic; returns the keys too.

Arguments:

- `audio?`: string
- `duration?`: number
- `text?`: string
- `width?`: integer

Result:

- `duration`: number
- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `keys`: [{time: number, viseme: string}]
- `source`: string

## factions

### `factions.get`

**Get Factions** · _read-only_, _idempotent_

The project's faction table (a .table with a `reaction` column; `factions.table`, else the first by path): each faction (a unit's Health.team) with its default reaction and overrides, every pair's reaction (the less friendly direction wins; a faction is friendly to itself), warnings, and with `a` and `b` the two units' reaction. Without a table: the same non-empty team is friendly, anything else hostile. Hostile and neutral units can be attacked; only friendly ones are allies.

Arguments:

- `a?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `b?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `factions`: [{display: string, friendly: [string], hostile: [string], id: string, neutral: [string], reaction: "hostile" \| "neutral" \| "friendly"}]
- `path?`: string
- `reaction?`: "hostile" \| "neutral" \| "friendly"
- `reactions`: object
- `warnings`: [string]

### `factions.newTable`

**New Faction Table**

Writes a starter faction table (a .table with columns reaction (hostile/neutral/friendly: the default toward other factions), friendly, hostile, neutral (factions it treats differently, comma separated) and display; rows players, guards, merchants, wolves, bandits) and imports it. A row id is a faction: units belong to the faction named by their Health.team. Edit it with table.edit like any data table. Warnings report unknown reactions, overrides naming factions that don't exist and factions that disagree about each other.

Arguments:

- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

## file

### `file.openInCodeEditor`

**Open in Code Editor** · _idempotent_

Opens a file or folder in the code editor picked in the Settings window (settings.setEditor `codeEditor`: the system default, VS Code, Cursor, Xcode, Zed, Sublime Text or a custom command). `path` is absolute, relative to the project folder or to Assets/; default: the game code's package folder, else the project folder. Only inside the project for AI clients. Returns the path and the command; it runs only in an editor with a window.

Arguments:

- `path?`: string

Result:

- `command`: [string]
- `launched`: boolean
- `path`: string

### `file.reveal`

**Show in Folder** · _idempotent_

Shows a file or folder in the system's file manager (Finder, Explorer; on Linux its folder opens): `path` absolute, relative to the project folder or to Assets/ (default: the project folder). Only inside the project for AI clients. Returns the path and the command; it runs only in an editor with a window.

Arguments:

- `path?`: string

Result:

- `command`: [string]
- `launched`: boolean
- `path`: string

## files

### `files.list`

**List Files** · _read-only_, _idempotent_

Lists what the Files panel shows: the project's scenes (.scene under Assets/) and its own scripts (script.list), with paths from the project folder.

Arguments: none.

Result:

- `files`: [{absolutePath: string, kind: string, path: string}]

### `files.newScene`

**New Scene** · _destructive_

Creates a scene file in the project's Assets/Scenes/ (Assets/ without a project), saves it and opens it in the Scene view, as the Files panel's New Scene does. Refuses a name that exists. The open scene is replaced (unsaved changes are lost). Not while playing. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `name`: string
- `template?`: string

Result:

- `path`: string

### `files.open`

**Open File** · _destructive_, _idempotent_

Opens a file from the Files panel: a scene replaces the open scene and shows the Scene view (as scene.open), a script opens in the Scripts editor tabbed with the Scene view (as script.open). Not for scenes while playing. Destructive only when `path` is a scene (it replaces the open scene); opening a script needs no confirm: then pass confirm: true.

Arguments:

- `confirm?`: true — Required only when `path` is a scene (it replaces the open scene); opening a script needs no confirm: that can lose work that undo can't bring back.
- `path`: string

Result:

- `path`: string

## game

### `game.build`

**Build Game** · _deferred_

Exports the project as a standalone game: cooks every asset reachable from the scenes into one pack (textures block-compressed for the target GPU family, no source files; a Web build has a pack per family, BC and ASTC, and the page downloads the one the browser's GPU samples, unless `textureFamily` names one), builds the game module (a generated one that only plays the scenes when the project has no game code) and Engine in release and links them into one executable, and lays out a runnable app (macOS: <output>/<Name>.app; Linux: <output>/<Name>/ with run.sh; Web: <output>/<Name>/, a static folder with index.html, the .wasm and the pack, to host on any web server and play in a browser: WebGPU, or WebGL 2 where WebGPU is missing; `renderer` (auto, webgpu or webgl2) picks the one it starts with). Runs in the background (the engine is compiled once per engine version, toolchain, platform, architecture and configuration into a cache shared by every project, minutes; later exports of any project compile only the game, seconds; `engineCache: false` builds in the project's own .build instead); progress and errors go to the console, and the result's `engineCache` says which it was ("cached", "building", "updating" or "off"). Returns the output path, the pack's contents and sizes, and timings. `platform`, `architecture` (x86_64 or arm64) and `configuration` (release or debug) pick what is built; only this machine's platform can be built (macOS builds either architecture, other platforms only their own), except with `docker: true`, which builds a Linux game in a container from any machine for either architecture (Docker must be installed and running; the first build takes many minutes). `platform: web` builds from any machine with the open-source Swift toolchain and its WebAssembly SDK (the error says how to install them); the result reports the .wasm's gzip and brotli sizes. `output` may be any folder. `cookOnly` writes just the pack (for any platform). The output folder is replaced. Projects with runtime.steam on get steam_appid.txt beside the executable (development runs); `steam: true` then lays out Steam depots from this build and the other platforms' exported ones (as steam.depots, which says what it writes). `platform: ios` (a Mac with Xcode) builds <output>/<Name>.app for iPhone and iPad (default output Build/ios-simulator or Build/ios-device): `iosTarget` simulator (the default, signed ad hoc) or device (signed with build.ios's identity and a provisioning profile for build.mobile.identifier, found among Xcode's when not set, plus <Name>.ipa; `sign: false` leaves it unsigned). Project.json's build.mobile sets the identifier, display name, version, build number, orientation, icon and status bar; build.ios the team ID, signing identity, profile, Simulator and device. `run: true` then installs and launches it: in the Simulator (`simulator`, booted and shown if needed) or on the connected `device`; its output goes to the console. `platform: android` (macOS or Linux with the Android SDK, NDK, a JDK and the Swift SDK for Android; the error says how to install what is missing) builds <output>/<Name>.apk (default output Build/android, Build/android-debug), arm64-v8a, ASTC textures, libraries stored and 16 KB-aligned, signed: debug builds with the SDK's debug keystore, release builds with build.android.keystore (passwords from ACRO_ANDROID_KEYSTORE_PASSWORD / ACRO_ANDROID_KEY_PASSWORD or the macOS keychain, never Project.json; without a keystore, the debug one). `format` aab or both also writes <Name>.aab for Google Play (needs bundletool). build.android sets minSdk, targetSdk, versionCode, format, device and avd. `run: true` then installs it with adb and launches it on `device` (an adb serial), else the only connected device, else an emulator (`avd`, started with a window if none runs); its log lines (logcat for its process) go to the console. `platform: web` takes its defaults from Project.json's build.web (renderer, textureFamilies, open, device, port, lan; arguments win) and writes build.mobile.orientation into player.json. `run: true` then serves the folder from this editor (http://localhost:8080, else the next free port; `port`) and opens it: `open` browser (this computer's default browser, the default), android (Chrome on the USB-connected `device`, through adb reverse, so localhost is a secure context and WebGPU works) or network (opens nothing; listens on the local network, as `lan: true` does, and returns its addresses: pages opened from other devices over plain HTTP use WebGL 2). The result's `urls` lists the addresses. One server at a time: the next run replaces it; game.stopWebServer stops it.

Arguments:

- `architecture?`: "x86_64" \| "arm64"
- `avd?`: string
- `configuration?`: "release" \| "debug"
- `cookOnly?`: boolean
- `device?`: string
- `docker?`: boolean
- `engineCache?`: boolean
- `format?`: "apk" \| "aab" \| "both"
- `iosTarget?`: "simulator" \| "device"
- `lan?`: boolean
- `open?`: "browser" \| "android" \| "network"
- `output?`: string
- `platform?`: "macos" \| "linux" \| "windows" \| "web" \| "ios" \| "android"
- `port?`: integer
- `renderer?`: "auto" \| "webgpu" \| "webgl2"
- `run?`: boolean
- `scenes?`: [string]
- `sign?`: boolean
- `simulator?`: string
- `steam?`: boolean
- `textureFamily?`: "bc" \| "astc"
- `textures?`: "compress" \| "asImported"

Result:

- `aabPath?`: string
- `apkPath?`: string
- `buildSeconds?`: number
- `bundleIdentifier?`: string
- `cook`: {assetCount: integer, fileBytes: integer, files: integer, fromCookCache: integer, fromLibrary: integer, imported: [string], manifestPath?: string, meshBytes: integer, packBytes: integer, packPath: string, regionPacks?: [object], scenes: [string], seconds: number, storedFileBytes: integer, storedMeshBytes: integer, storedTextureBytes: integer, textureBytes: integer, warnings: [string]}
- `engineCache?`: string
- `executablePath?`: string
- `ipaPath?`: string
- `outputPath`: string
- `packPath`: string
- `runningOn?`: string
- `servers?`: [{architecture: "x86_64" \| "arm64", executableBytes: integer, executablePath: string, image?: string, outputPath: string}]
- `signing?`: string
- `steam?`: {appBuildScript: string, command: string, contentFolders: object, depotScripts: object, fileCounts: object, output: string, steamLibraries: [string], warnings: [string]}
- `summary`: string
- `totalSeconds`: number
- `urls?`: [string]
- `warnings?`: [string]

### `game.buildServer`

**Build Server** · _deferred_

Exports the project's dedicated server (docs/Server.md): the game module and Engine built headless (no window, GPU, audio, Vulkan or X11: runs on a GPU-less Linux machine), linked into one executable that loads the cooked start scene with the module's systems and serves it over UDP at a fixed tick (20 Hz by default), with GET /healthz, JSON logs and a graceful shutdown on SIGTERM. One folder per architecture, <output>/<platform>-<arch>[-debug]-server/<Name>Server/, with the executable, the pack (textures as imported: the server never samples them), run.sh, README.txt and, for Linux, a Dockerfile; `image: true` also runs docker build (tag <name>-server:<amd64|arm64>). Linux is built in a Docker container unless this is a Linux machine of that architecture (Docker must be running; the first build compiles Engine: many minutes, more for the emulated architecture). `architectures` defaults to this machine's; pass ["x86_64", "arm64"] for both. Runs in the background; progress goes to the console. Returns each folder, the pack's contents and `warnings` (scenes with nothing marked Replicated send every entity; scenes without colliders leave --avatars characters floating; a project without game code runs only the engine's play systems).

Arguments:

- `architectures?`: ["x86_64" \| "arm64"]
- `configuration?`: "release" \| "debug"
- `image?`: boolean
- `output?`: string
- `platform?`: "macos" \| "linux" \| "windows" \| "web" \| "ios" \| "android"
- `scenes?`: [string]

Result:

- `aabPath?`: string
- `apkPath?`: string
- `buildSeconds?`: number
- `bundleIdentifier?`: string
- `cook`: {assetCount: integer, fileBytes: integer, files: integer, fromCookCache: integer, fromLibrary: integer, imported: [string], manifestPath?: string, meshBytes: integer, packBytes: integer, packPath: string, regionPacks?: [object], scenes: [string], seconds: number, storedFileBytes: integer, storedMeshBytes: integer, storedTextureBytes: integer, textureBytes: integer, warnings: [string]}
- `engineCache?`: string
- `executablePath?`: string
- `ipaPath?`: string
- `outputPath`: string
- `packPath`: string
- `runningOn?`: string
- `servers?`: [{architecture: "x86_64" \| "arm64", executableBytes: integer, executablePath: string, image?: string, outputPath: string}]
- `signing?`: string
- `steam?`: {appBuildScript: string, command: string, contentFolders: object, depotScripts: object, fileCounts: object, output: string, steamLibraries: [string], warnings: [string]}
- `summary`: string
- `totalSeconds`: number
- `urls?`: [string]
- `warnings?`: [string]

### `game.info`

**Game Code Info** · _read-only_, _idempotent_

The game module: where it comes from, whether it is loaded, its components and systems, whether a rebuild is running, the last error and the last reload's report (timings, restored and dropped components), and components the scene holds as JSON because their type isn't loaded.

Arguments: none.

Result:

- `busy`: boolean
- `components`: [string]
- `configured`: boolean
- `diagnostics?`: [{column: integer, file: string, line: integer, message: string, severity?: string}]
- `lastError?`: string
- `lastReport?`: {added: [string], buildMode?: string, buildSeconds?: number, built: boolean, carriedStateBytes?: integer, components: [string], failed: object, fastBuildSkipped?: string, libraryTargets?: [string], linkSeconds?: number, loadSeconds: number, module: string, playing: boolean, removed: object, resetFields: object, restored: integer, swapSeconds: number, systems: [string], totalSeconds: number, undoValuesRestored?: integer, warnings: [string]}
- `library?`: string
- `loaded`: boolean
- `module?`: string
- `progress?`: {elapsed: number, fraction?: number, note?: string, remaining?: number, step?: string, title: string}
- `settings?`: {buildCommand?: [string], library?: string, package?: string, target?: string, watch?: boolean}
- `summary?`: string
- `systems`: [string]
- `unresolved`: object

### `game.load`

**Load Game Code** · _deferred_

Loads game code: a SwiftPM `target` (built, then its objects linked into a module) or a prebuilt `library`. Its components become addable and its systems run in play mode; scene components of its types are restored. Replaces the module loaded before, like game.reload.

Arguments:

- `build?`: boolean
- `library?`: string
- `package?`: string
- `target?`: string
- `watch?`: boolean

Result:

- `added`: [string]
- `buildMode?`: string
- `buildSeconds?`: number
- `built`: boolean
- `carriedStateBytes?`: integer
- `components`: [string]
- `failed`: object
- `fastBuildSkipped?`: string
- `libraryTargets?`: [string]
- `linkSeconds?`: number
- `loadSeconds`: number
- `module`: string
- `playing`: boolean
- `removed`: object
- `resetFields`: object
- `restored`: integer
- `swapSeconds`: number
- `systems`: [string]
- `totalSeconds`: number
- `undoValuesRestored?`: integer
- `warnings`: [string]

### `game.modules`

**Engine Modules** · _read-only_, _idempotent_

The compiled engine modules game code is compiled against (EngineModulesPreparation.swift): `state` checking, preparing (rebuilding them for this machine's Swift toolchain, one time: `done`/`total`, `module`, `seconds` so far), ready (`source`: bundle = the ones the editor ships, cache = rebuilt for this toolchain, buildProducts = a development build's, environment = ACRO_HOST_MODULES; `modules` is the folder), failed or unavailable (`message` says why and what to do: install or select Xcode / the Command Line Tools, or set ACRO_ENGINE), or none (an editor built without them). `bundle` and `bundleToolchain` are the shipped modules and the compiler and SDK that built them, `localToolchain` this machine's, `cache` and `key` the cache folder for it (~/Library/Caches/Acro/engine-modules/<hash>). While preparing, game.reload and game.load wait for it and play.start waits for the game code.

Arguments: none.

Result:

- `state`: string

### `game.playInBrowser`

**Play in Browser** · _deferred_

Builds a debug Web export of the open project (as game.build with platform web, configuration debug and run: true; the first debug web build on this machine compiles the engine for WebAssembly, many minutes, into the engine build cache every project shares; later ones compile only the game) and plays it: the editor serves the folder (http://localhost:8080, else the next free port) and opens it where Project.json's build.web.open says, or `open`: browser (this computer's), android (the USB-connected `device`, through adb reverse; WebGPU works) or network (listens on the local network and returns its addresses; those pages use WebGL 2). build.web's renderer, texture families, port and lan apply. Returns game.build's result with `urls`. The previous server is replaced; game.stopWebServer stops it.

Arguments:

- `configuration?`: "release" \| "debug"
- `device?`: string
- `open?`: "browser" \| "android" \| "network"

Result:

- `aabPath?`: string
- `apkPath?`: string
- `buildSeconds?`: number
- `bundleIdentifier?`: string
- `cook`: {assetCount: integer, fileBytes: integer, files: integer, fromCookCache: integer, fromLibrary: integer, imported: [string], manifestPath?: string, meshBytes: integer, packBytes: integer, packPath: string, regionPacks?: [object], scenes: [string], seconds: number, storedFileBytes: integer, storedMeshBytes: integer, storedTextureBytes: integer, textureBytes: integer, warnings: [string]}
- `engineCache?`: string
- `executablePath?`: string
- `ipaPath?`: string
- `outputPath`: string
- `packPath`: string
- `runningOn?`: string
- `servers?`: [{architecture: "x86_64" \| "arm64", executableBytes: integer, executablePath: string, image?: string, outputPath: string}]
- `signing?`: string
- `steam?`: {appBuildScript: string, command: string, contentFolders: object, depotScripts: object, fileCounts: object, output: string, steamLibraries: [string], warnings: [string]}
- `summary`: string
- `totalSeconds`: number
- `urls?`: [string]
- `warnings?`: [string]

### `game.reload`

**Reload Game Code** · _deferred_

Rebuilds the game module in the background (one direct `swiftc` call for the game target once a build plan is cached, else `swift build --target <game>`, or its build command), then swaps it in with the scene kept: game components (scene, play snapshot, undo history) are serialized, the old code's willUnload state saved, the new types registered and the components restored (new fields get defaults, removed fields are dropped, components whose type is gone stay as JSON), the new code's didLoad given the state; play mode goes on with the new systems. A failed build keeps the old code running and fails with the first compiler errors (file:line:column: message); game.info's diagnostics has them all, structured. Returns what changed, how it was built and the build, link, load and swap times. Keeps the undo history. While the engine modules are being prepared for this machine's Swift toolchain (game.modules) it waits for them first; when they can't be used it fails saying why and what to do.

Arguments:

- `build?`: boolean

Result:

- `added`: [string]
- `buildMode?`: string
- `buildSeconds?`: number
- `built`: boolean
- `carriedStateBytes?`: integer
- `components`: [string]
- `failed`: object
- `fastBuildSkipped?`: string
- `libraryTargets?`: [string]
- `linkSeconds?`: number
- `loadSeconds`: number
- `module`: string
- `playing`: boolean
- `removed`: object
- `resetFields`: object
- `restored`: integer
- `swapSeconds`: number
- `systems`: [string]
- `totalSeconds`: number
- `undoValuesRestored?`: integer
- `warnings`: [string]

### `game.stopWebServer`

**Stop Web Server**

Stops the web server the editor started for a Web export (game.build with platform web and run: true, game.playInBrowser), freeing its port; an Android device's adb reverse forwarding is removed. Pages already open keep running until reloaded. Returns whether one was running and its URL.

Arguments: none.

Result:

- `stopped`: boolean
- `url?`: string

### `game.unload`

**Unload Game Code**

Unloads the game module: its systems stop, its components stay in the scene (and the undo history) as JSON (saved unchanged) until game code with those types is loaded again; its willUnload state is kept for the next load.

Arguments: none.

## gameMenu

### `gameMenu.show`

**Show Game Menu**

Opens one of the running game's menus (play mode), as the game or the player would: mainMenu, pauseMenu (game time stops), load / save (the save-slot screen), settings, graphicsSettings, audioSettings, accessibility, keybinds; or close (closes them all and resumes). The menus are the engine's presets (uiLayout.new {preset: "mainMenu"} and the others make editable copies) in the project's UI style. Returns what is open and the settings, as gameSettings.get. Look at them with view.screenshot {source: "game"}.

Arguments:

- `menu`: string

Result:

- `file`: string
- `open`: [string]
- `settings`: {brightness: number, captions: boolean, clickToMove: boolean, colorblind: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindStrength: number, effectsVolume: number, highContrast: boolean, invertY: boolean, masterVolume: number, mouseSensitivity: number, musicVolume: number, quality: integer, renderScale: number, speakerColors: boolean, subtitleBackground: number, subtitleDuration: number, subtitleSize: number, subtitles: boolean, uiScale: number, voiceVolume: number, vsync: boolean}
- `subtitles`: [string]

## gameSettings

### `gameSettings.get`

**Get Game Settings** · _read-only_, _idempotent_

Reads the running game's player settings (play mode): uiScale, the four volumes, quality, renderScale, vsync, brightness, mouse sensitivity, invertY, clickToMove, subtitles, captions, subtitleSize, subtitleBackground, speakerColors, subtitleDuration, colorblind (none, protanopia, deuteranopia, tritanopia), colorblindStrength and highContrast; the file they are saved in; the menus and settings screens open; and the subtitle and caption lines on screen. Change them with gameSettings.set; the keymap's hold-or-toggle, timing and one-handed layout are input.bindings.set {scope: "player"}.

Arguments: none.

Result:

- `file`: string
- `open`: [string]
- `settings`: {brightness: number, captions: boolean, clickToMove: boolean, colorblind: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindStrength: number, effectsVolume: number, highContrast: boolean, invertY: boolean, masterVolume: number, mouseSensitivity: number, musicVolume: number, quality: integer, renderScale: number, speakerColors: boolean, subtitleBackground: number, subtitleDuration: number, subtitleSize: number, subtitles: boolean, uiScale: number, voiceVolume: number, vsync: boolean}
- `subtitles`: [string]

### `gameSettings.set`

**Set Game Settings**

Changes the running game's player settings (play mode) as the settings screens would, and applies them at once: `settings` {name: value} with the names gameSettings.get returns (colorblind takes a mode name; numbers are clamped to the screens' ranges), `reset` back to the defaults first, `save` (default true) to the player's settings file. Subtitles and captions, subtitle size / background / speaker colors / duration, the colorblind filter and brightness, high contrast, the UI scale, volumes and the graphics options all take effect on the next frame. Returns the settings as gameSettings.get does.

Arguments:

- `reset?`: boolean
- `save?`: boolean
- `settings?`: object

Result:

- `file`: string
- `open`: [string]
- `settings`: {brightness: number, captions: boolean, clickToMove: boolean, colorblind: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindStrength: number, effectsVolume: number, highContrast: boolean, invertY: boolean, masterVolume: number, mouseSensitivity: number, musicVolume: number, quality: integer, renderScale: number, speakerColors: boolean, subtitleBackground: number, subtitleDuration: number, subtitleSize: number, subtitles: boolean, uiScale: number, voiceVolume: number, vsync: boolean}
- `subtitles`: [string]

## gridMap

### `gridMap.edit`

**Edit GridMap** · _undoable_

Changes a .gridmap file's settings and piece library in one undoable step, in this order: clear / clearFloor, cellSize, chunkSize, collider, layers, removePieces (their cells go too), addPieces, updatePieces (name → fields; "name" renames and cells follow). Placed copies update. Cells are painted with gridMap.paint, gridMap.fill and gridMap.erase. Undoable (one step; edit.undo reverts it).

Arguments:

- `addPieces?`: [{asset?: string, collider?: "auto" \| "mesh" \| "box" \| "none", footprint?: integer[2], join?: object, layer?: string, material?: string, name?: string, offset?: number[3], rotation?: number, scale?: number[3], size?: number[3]}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cellSize?`: number[3] — [x, y, z]
- `chunkSize?`: integer
- `clear?`: boolean
- `clearFloor?`: integer
- `collider?`: boolean
- `layers?`: [string]
- `path?`: string
- `removePieces?`: [string]
- `updatePieces?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[3] — [x, y, z]
- `cells`: integer
- `changed?`: integer
- `entities?`: [entity id]
- `floors`: [integer]
- `layers`: [string]
- `max?`: [integer]
- `min?`: [integer]
- `path`: string
- `pieces`: [string]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `gridMap.erase`

**Erase GridMap** · _undoable_

Clears cells of a .gridmap file in one undoable step: `cells` ([x, y, z] list) and/or `box` (two opposite corners), on `layer` or every layer. A multi-cell piece goes when any cell it covers is erased. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `box?`: [[integer]]
- `cells?`: [[integer]]
- `layer?`: string
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[3] — [x, y, z]
- `cells`: integer
- `changed?`: integer
- `entities?`: [entity id]
- `floors`: [integer]
- `layers`: [string]
- `max?`: [integer]
- `min?`: [integer]
- `path`: string
- `pieces`: [string]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `gridMap.fill`

**Fill GridMap** · _undoable_

Fills a box of cells (`box`: two opposite [x, y, z] corners, every floor between them) with a piece in one undoable step; `hollow` paints only each floor's edge (a ring of walls; auto-joining walls form corners by themselves). `rotation` 0/90/180/270, `layer` (default: the piece's). Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `box`: [[integer]]
- `hollow?`: boolean
- `layer?`: string
- `path?`: string
- `piece`: string
- `rotation?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[3] — [x, y, z]
- `cells`: integer
- `changed?`: integer
- `entities?`: [entity id]
- `floors`: [integer]
- `layers`: [string]
- `max?`: [integer]
- `min?`: [integer]
- `path`: string
- `pieces`: [string]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `gridMap.get`

**Get GridMap** · _read-only_, _idempotent_

Reads a .gridmap file: settings, the piece library (every field, defaults included), the cells (optionally one `floor`, up to `cellLimit`), a summary (floors, bounds, problems), and with `mapFloor` a text picture of one floor.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cellLimit?`: integer
- `floor?`: integer
- `mapFloor?`: integer
- `path?`: string

Result:

- `cellSize`: number[3] — [x, y, z]
- `cells`: [{at?: [integer], flipX?: boolean, flipZ?: boolean, layer?: string, piece?: string, rotation?: integer}]
- `chunkSize`: integer
- `collider`: boolean
- `layers`: [string]
- `map?`: [string]
- `mapOrigin?`: [integer]
- `pieces`: [{asset?: string, collider?: "auto" \| "mesh" \| "box" \| "none", footprint?: integer[2], join?: object, layer?: string, material?: string, name?: string, offset?: number[3], rotation?: number, scale?: number[3], size?: number[3]}]
- `summary`: {asset: asset id, cellSize: number[3], cells: integer, changed?: integer, entities?: [entity id], floors: [integer], layers: [string], max?: [integer], min?: [integer], path: string, pieces: [string], prefab: asset id, warnings: [string]}
- `truncated`: boolean

### `gridMap.new`

**New GridMap**

Writes a .gridmap file in `folder` (default: the Assets root) with a piece library: `library` pieces, `assets` paths (each a piece named after its file), and unless a library is given the starter pieces (Floor, auto-joining Wall with its Wall Single/End/Straight/Corner/Tee/Cross variants, Crate, Pillar) written as mesh builds next to it. Optionally places it in the scene. Then paint with gridMap.paint, gridMap.fill and gridMap.erase. A grid map is a level built from modular pieces on a grid: `cellSize` [x, floor height, z] meters, `chunkSize` (cells per chunk side; one merged collider per chunk and floor), `collider`, `layers` (default floor, walls, props; one piece per cell per layer), `pieces` (the library; each: name, asset (a .meshbuild, .gltf/.glb/.obj model or .prefab path under Assets/, or "asset:<id>#mesh/<name>" with `material`), footprint [w, d] cells, size [x,y,z] collision box meters (0: footprint by one floor), offset [x,y,z] pivot meters, rotation degrees (fixes how the model faces), scale, layer (default layer), collider (auto, mesh, box, none), join (auto-joining: single, end, straight, corner, tee, cross piece names, plus joinsWith)) and `cells` (each: at [x, y, z] (y is the floor), piece, layer, rotation 0/90/180/270, flipX, flipZ). Cell (x,y,z) spans x*cellSize.x...(x+1)*cellSize.x and z likewise, standing on y*cellSize.y; a piece is centered on its footprint, which runs from the anchor toward +x and +z. An auto-joining piece becomes the variant that fits its neighbors on the same floor and layer, turned to face them (variants are authored connecting toward +x (end), +x/-x (straight), +x/+z (corner), +x/-x/+z (tee)). Every key is optional.

Arguments:

- `assets?`: [string]
- `cellSize?`: number[3] — [x, y, z]
- `chunkSize?`: integer
- `folder?`: string
- `layers?`: [string]
- `library?`: [{asset?: string, collider?: "auto" \| "mesh" \| "box" \| "none", footprint?: integer[2], join?: object, layer?: string, material?: string, name?: string, offset?: number[3], rotation?: number, scale?: number[3], size?: number[3]}]
- `name?`: string
- `place?`: boolean
- `position?`: number[3] — [x, y, z]
- `starter?`: boolean

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[3] — [x, y, z]
- `cells`: integer
- `changed?`: integer
- `entities?`: [entity id]
- `floors`: [integer]
- `layers`: [string]
- `max?`: [integer]
- `min?`: [integer]
- `path`: string
- `pieces`: [string]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `gridMap.open`

**Open in GridMap Builder** · _idempotent_

Opens a .gridmap file in the editor's GridMap Builder tab (a viewport showing the map with the edited floor's grid, the floors below faded and the ones above hidden, brushes you click or drag, and the piece library form) and brings the tab to the front. view.screenshot {source: "panel", panel: "gridMapBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `floor?`: integer
- `path?`: string

Result:

- `path`: string

### `gridMap.paint`

**Paint GridMap** · _undoable_

Paints a piece (or a random one of `pieces`) onto a .gridmap file's cells in one undoable step and reimports it. `cells` are [x, y, z] (y is the floor); `brush` reads them as: cells (each one), line or rect / outline (between the first two), fill (flood fill from the first). `rotation` 0/90/180/270, `flipX` / `flipZ` mirror, `layer` (default: the piece's) — a piece replaces what it overlaps on its layer only. Auto-joining pieces (like the starter Wall) pick their straight/corner/tee/end shape from neighbors by themselves. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `brush?`: "cells" \| "line" \| "rect" \| "outline" \| "fill"
- `cells`: [[integer]]
- `flipX?`: boolean
- `flipZ?`: boolean
- `layer?`: string
- `path?`: string
- `piece?`: string
- `pieces?`: [string]
- `randomRotation?`: boolean
- `rotation?`: integer
- `seed?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[3] — [x, y, z]
- `cells`: integer
- `changed?`: integer
- `entities?`: [entity id]
- `floors`: [integer]
- `layers`: [string]
- `max?`: [integer]
- `min?`: [integer]
- `path`: string
- `pieces`: [string]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `gridMap.set`

**Set GridMap** · _undoable_, _idempotent_

Replaces a .gridmap file's whole contents (library and cells) and reimports it; placed copies update. Undoable. For library or settings changes gridMap.edit is shorter; paint with gridMap.paint / gridMap.fill / gridMap.erase. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `map`: {cellSize?: number[3], cells?: [object], chunkSize?: integer, collider?: boolean, hlod?: boolean, layers?: [string], pieces?: [object]}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[3] — [x, y, z]
- `cells`: integer
- `changed?`: integer
- `entities?`: [entity id]
- `floors`: [integer]
- `layers`: [string]
- `max?`: [integer]
- `min?`: [integer]
- `path`: string
- `pieces`: [string]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

## groom

### `groom.apply`

**Apply Groom** · _undoable_

Grows a .groom's fur on a mesh in one undoable step. `target`: {entity} (a scene entity with a MeshRenderer, or a placed model whose parts get it: those the groom's mask.parts names, or all), {character, part} (a .character body region skin|body|legs|accent|eyes, skinned with the body so it follows the animation, or an attachment's name: its parts), or {meshBuild, part} (a .meshbuild part's `groom` key). `remove: true` takes it off. Warns about meshes without UVs, fur too dense for the triangle count and masks that cover nothing. The fur draws in the editor views (needs the groom imported). Undoable (one step; edit.undo reverts it).

Arguments:

- `groom`: string
- `remove?`: boolean
- `target`: {character?: string, entity?: entity id, meshBuild?: string, part?: string}

Result:

- `applied`: [string]
- `furTriangles`: integer
- `warnings`: [string]

### `groom.edit`

**Edit Groom** · _undoable_

Changes part of a .groom file in one undoable step, in this order: clearStrokes, changes (top-level fields; nested objects such as mask or lod are replaced whole), addComb, addCut. Strokes are spheres in the mesh's space: comb {center [x,y,z], radius, direction [x,y,z], strength} turns strands toward a direction; cut {center, radius, length 0 (bald) … 1 (full) … 2, strength} sets the length (a mask). Fur using the groom updates. Returns detail levels and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addComb?`: [{center?: number[3], direction?: number[3], radius?: number, strength?: number}]
- `addCut?`: [{center?: number[3], length?: number, radius?: number, strength?: number}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `clearStrokes?`: boolean
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `levels`: [number]
- `material`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `style`: "shell" \| "cards" \| "strands"
- `warnings`: [string]

### `groom.examples`

**Groom Examples** · _read-only_, _idempotent_

Returns three warning-free .groom files to copy or adapt: fur with comb and cut strokes, long hair cards, and moss. Pass `name` for one.

Arguments:

- `name?`: string

Result:

- `examples`: [{about: string, groom: object, name: string}]

### `groom.get`

**Get Groom** · _read-only_, _idempotent_

Reads a .groom file: every field (defaults included), its fur material and preview prefab, detail levels and problems found.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `groom`: {cardSegments?: integer, cardTaper?: number, cardWidth?: number, clumpSize?: integer, clumping?: number, collide?: boolean, colliders?: [object], colorNoise?: number, comb?: [object], combDirection?: string, combStrength?: number, curl?: number, curlFrequency?: number, cut?: [object], density?: number, flowTexture?: string, flyaways?: number, fringe?: {amount?: number, length?: number, sweep?: number}, frizz?: number, gravity?: number, hairlineWidth?: number, hemline?: {back?: number, enabled?: boolean, front?: number, softness?: number}, innerLayer?: number, length?: number, lengthProfile?: {back?: number, front?: number, sides?: number, top?: number}, lengthVariation?: number, lod?: {cards?: [number], distances?: [number], shells?: [integer]}, mask?: {invert?: boolean, parts?: [string], texture?: string, vertexPaint?: string}, part?: {crown?: number, offset?: number, points?: [number[3]], strength?: number, style?: "none" \| "center" \| "side" \| "curve", width?: number}, previewMesh?: string, rootColor?: number[3], rootPlacement?: "even" \| "random", scalpHug?: number, seed?: integer, shells?: integer, specular?: number, stiffness?: number, strandsPerCard?: integer, style?: "shell" \| "cards" \| "strands", sweepBack?: number, thickness?: number[2], tie?: {enabled?: boolean, point?: number[3], radius?: number, tail?: number}, tipColor?: number[3], volume?: number, wave?: number, wind?: number}
- `summary`: {asset: asset id, levels: [number], material: asset id, path: string, prefab: asset id, style: "shell" \| "cards" \| "strands", warnings: [string]}

### `groom.new`

**New Groom**

Writes a .groom file in `folder` (default: the Assets root) from a `preset` (or `groom` contents) and imports it as a fur material and a preview prefab. Returns the asset, its fur material, the preview prefab, detail levels and warnings. Put it on a mesh with groom.apply; edit it with groom.edit or groom.set (fur using it updates). A .groom file is fur or hair any mesh can wear (every key optional): style shell (short fur, moss, velvet: instanced shells) | cards (longer hair, manes, feathers: ribbon cards along guide curves) | strands (reserved, draws as cards); length (m), lengthVariation 0-1, density (strands per cm² for shells, cards per cm² for cards), thickness [root, tip] (0-1 of the strand spacing), clumping, curl, frizz, gravity, stiffness (0-1), rootColor / tipColor ([r,g,b] 0-1 sRGB), colorNoise, specular (0-1), mask {texture (red scales the length), vertexPaint "r"|"g"|"b"|"a", parts [Mesh Builder part / entity names], invert}, combDirection "normal" | "followSurface" | [x,y,z] (mesh space) with combStrength 0-1 (1 lies flat), flowTexture (red/green: a direction in UV space), wind (scales the scene's wind; 0 still), shells (2-64 at full detail), cardWidth (m), cardSegments (2-16), strandsPerCard (1-32), lod {shells [per level], cards [fraction per level], distances [m where levels 1, 2… start; past the last only a fur-colored undercoat is drawn]}, comb [{center [x,y,z], radius, direction [x,y,z], strength}] and cut [{center, radius, length (0 bald, 1 full, up to 2), strength}] strokes in the mesh's space, applied in order, seed, previewMesh (sphere, cube, capsule, plane or a .meshbuild path). Hair styling (cards; positions in the hair's bounds, -1...1 over the furry area, face toward +Z): part {style none|center|side|curve, offset -1..1, crown, points [[x,y,z]] (curve, mesh space), strength, width m}, scalpHug 0-1 (how far along a strand it lies on the scalp before falling), volume 0-1, sweepBack 0-1 (front hair combed away from the face), collide (keep cards out of the mesh, default true), colliders [{center, radius, radii [x,y,z] (ellipsoid), end [x,y,z] (capsule)}] (mesh space; head, neck, shoulders for a scalp), rootPlacement even|random, hairlineWidth m (cards thin and shorten toward the hair's edge), innerLayer 0-1 (short flat cards hiding the scalp), flyaways 0-1, clumpSize (cards per clump), cardTaper 0-1, wave 0-1, curlFrequency (turns), lengthProfile {front, back, top, sides}, hemline {back, front, softness} (a blunt cut height), fringe {amount 0-1, length m, sweep -1..1} (bangs), tie {point [x,y,z], tail m, radius m} (ponytail). Presets: shortFur, shaggyFur, velvet, moss, tufts, straightHair, shortCrop, bob, bangs, longStraight, wavy, curly, ponytail, mane, feathers (groom.presets). Put it on a mesh with groom.apply (an entity, a .character body region or attachment, or a .meshbuild part).

Arguments:

- `folder?`: string
- `groom?`: {cardSegments?: integer, cardTaper?: number, cardWidth?: number, clumpSize?: integer, clumping?: number, collide?: boolean, colliders?: [object], colorNoise?: number, comb?: [object], combDirection?: string, combStrength?: number, curl?: number, curlFrequency?: number, cut?: [object], density?: number, flowTexture?: string, flyaways?: number, fringe?: {amount?: number, length?: number, sweep?: number}, frizz?: number, gravity?: number, hairlineWidth?: number, hemline?: {back?: number, enabled?: boolean, front?: number, softness?: number}, innerLayer?: number, length?: number, lengthProfile?: {back?: number, front?: number, sides?: number, top?: number}, lengthVariation?: number, lod?: {cards?: [number], distances?: [number], shells?: [integer]}, mask?: {invert?: boolean, parts?: [string], texture?: string, vertexPaint?: string}, part?: {crown?: number, offset?: number, points?: [number[3]], strength?: number, style?: "none" \| "center" \| "side" \| "curve", width?: number}, previewMesh?: string, rootColor?: number[3], rootPlacement?: "even" \| "random", scalpHug?: number, seed?: integer, shells?: integer, specular?: number, stiffness?: number, strandsPerCard?: integer, style?: "shell" \| "cards" \| "strands", sweepBack?: number, thickness?: number[2], tie?: {enabled?: boolean, point?: number[3], radius?: number, tail?: number}, tipColor?: number[3], volume?: number, wave?: number, wind?: number}
- `name?`: string
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `levels`: [number]
- `material`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `style`: "shell" \| "cards" \| "strands"
- `warnings`: [string]

### `groom.open`

**Open in Groom Builder** · _idempotent_

Opens a .groom file in the editor's Groom Builder tab (the fur growing live on its previewMesh in a light breeze, the settings form, and Mask / Restore / Length / Comb brushes that paint cut and comb strokes into the file) and brings the tab to the front. view.screenshot {source: "panel", panel: "groomBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `groom.presets`

**Groom Presets** · _read-only_, _idempotent_

Lists the built-in grooms (short fur, shaggy fur, velvet, moss, grass-like tufts, the hairstyles straight hair, short crop, bob, bangs, long straight, wavy, curly and ponytail, mane, feathers) with what each is for, its GPU budget and its full contents. groom.new {preset} makes a file from one.

Arguments: none.

Result:

- `presets`: [{about: string, groom: object, name: string, style: "shell" \| "cards" \| "strands"}]

### `groom.preview`

**Preview Groom** · _read-only_, _idempotent_, _deferred_

Returns one PNG of a .groom's fur grown on its previewMesh (a sphere by default, or a .meshbuild's parts): a 3/4 view from the front right and (closeUp, default true) a close-up of the surface, studio-lit (`environment` studio|outdoor|flat) in still air. `size`: tile pixels (default 384). Also returns a summary (style, length, detail levels, fur triangles on the preview mesh) and warnings. Read-only: shown in a world of its own. Finishes after a few frames. Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `closeUp?`: boolean
- `environment?`: "studio" \| "outdoor" \| "flat"
- `path?`: string
- `size?`: integer

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `summary`: string
- `warnings`: [string]

### `groom.set`

**Set Groom** · _undoable_, _idempotent_

Replaces a .groom file's whole contents and reimports it; fur using it updates. Undoable. For a few changes, groom.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `groom`: {cardSegments?: integer, cardTaper?: number, cardWidth?: number, clumpSize?: integer, clumping?: number, collide?: boolean, colliders?: [object], colorNoise?: number, comb?: [object], combDirection?: string, combStrength?: number, curl?: number, curlFrequency?: number, cut?: [object], density?: number, flowTexture?: string, flyaways?: number, fringe?: {amount?: number, length?: number, sweep?: number}, frizz?: number, gravity?: number, hairlineWidth?: number, hemline?: {back?: number, enabled?: boolean, front?: number, softness?: number}, innerLayer?: number, length?: number, lengthProfile?: {back?: number, front?: number, sides?: number, top?: number}, lengthVariation?: number, lod?: {cards?: [number], distances?: [number], shells?: [integer]}, mask?: {invert?: boolean, parts?: [string], texture?: string, vertexPaint?: string}, part?: {crown?: number, offset?: number, points?: [number[3]], strength?: number, style?: "none" \| "center" \| "side" \| "curve", width?: number}, previewMesh?: string, rootColor?: number[3], rootPlacement?: "even" \| "random", scalpHug?: number, seed?: integer, shells?: integer, specular?: number, stiffness?: number, strandsPerCard?: integer, style?: "shell" \| "cards" \| "strands", sweepBack?: number, thickness?: number[2], tie?: {enabled?: boolean, point?: number[3], radius?: number, tail?: number}, tipColor?: number[3], volume?: number, wave?: number, wind?: number}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `levels`: [number]
- `material`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `style`: "shell" \| "cards" \| "strands"
- `warnings`: [string]

## group

### `group.state`

**Group State**

While playing: a player's group or raid (leader, members with subgroup, assistant and online state, loot mode and threshold, ready check), the members' frames (health, power, position, zone, zone server) and a pending invitation. op invite (name), accept, decline, leave, kick (name), promote (name: the new leader), assistant (name, flag; raids), convertToRaid, move (name, subgroup: 1-8; a full subgroup swaps), lootMode (mode, threshold, name: master looter; the world's LootGroup follows, so loot rolls use it), readyCheck, ready (flag). A party holds 5, a raid 8 × 5. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `flag?`: boolean
- `mode?`: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed"
- `name?`: string
- `op?`: string
- `subgroup?`: integer
- `threshold?`: "poor" \| "common" \| "uncommon" \| "rare" \| "epic" \| "legendary" \| "artifact"

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

## guild

### `guild.bank`

**Guild Bank**

While playing: a player's guild bank (tabs of slots, money, today's withdrawals per member, the log). op deposit (location: a bag slot "0:3", tab, slot), withdraw (tab, slot, count: within the rank's stacks a day for that tab), money (positive deposits, negative withdraws within the rank's money a day). Each moves the item or money between the inventory and the bank in one store transaction (refused with no permission, a full tab, a bound item, a stale slot). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `count?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `location?`: string
- `money?`: integer
- `op?`: string
- `slot?`: integer
- `tab?`: integer

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

### `guild.state`

**Guild State**

While playing: a player's guild as it sees it (name, message of the day, info, ranks with permissions and bank limits, the roster with rank, online state, level, class, zone, notes; officer notes only with viewOfficerNote; its own rank and permissions) and a pending invitation. op create (text: a unique name, 3-24 letters), invite (name), accept, decline, leave, kick (name), promote / demote (name: one rank, only below the actor's), setLeader (name), motd / info (text), note / officerNote (name, text), setRank (rank, rankName, permissions, tabWithdrawalsPerDay, moneyPerDay), addRank (text), removeRank (the lowest, empty), disband (the guild master; the bank must be empty). The bank is guild.bank. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `moneyPerDay?`: integer
- `name?`: string
- `op?`: string
- `permissions?`: [string]
- `rank?`: integer
- `rankName?`: string
- `tabWithdrawalsPerDay?`: [integer]
- `text?`: string

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

## input

### `input.action`

**Input Action**

Presses an input action by name (play mode), from the next game frame: tapped (down one frame), held `duration` seconds, pressed (`down`: true) or released (false). `value` (-1…1) sets an analog source instead (a gamepad axis such as "axis.leftStickX+"); a key or button counts as pressed at |value| ≥ 0.5. Actions come from the scene's visual scripts (known once they started: step a frame first) and playtest.start's `actions`; input.actions lists them. Paused, it waits: play.step runs it. Recorded while a playtest records.

Arguments:

- `action`: string
- `down?`: boolean
- `duration?`: number
- `value?`: number

Result:

- `actionInputPending`: integer
- `state`: {buttons: ["left" \| "right" \| "middle" \| "back" \| "forward"], crashes?: integer, debug?: boolean, debuggerAttached?: boolean, frame: integer, gameCamera: boolean, host?: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: object, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}, hostPID?: integer, inputPending: integer, inputSeconds: number, keys: [string (97 cases)], lastCrash?: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}, paused: boolean, physics: boolean, playing: boolean, reason?: string, separateProcess?: boolean, stepped?: integer, time: number, timeScale: number, waitingForDebugger?: boolean, waitingForGameCode?: string, withoutGameCode?: string}

### `input.actions`

**Input Actions** · _read-only_, _idempotent_

Lists the input actions input.action can press, with their sources ("key.space", "pad.south", "axis.leftStickX+") and origin: "playtest" (playtest.start's `actions`) or "script" (a visual script running in the scene, so known once play ran a frame).

Arguments: none.

Result:

- `actions`: [{name: string, origin: string, sources: [string]}]

### `input.bindings.get`

**Get Input Bindings** · _read-only_, _idempotent_

Reads the keymap: contexts, categories, every action's four bindings with its HUD label, click-to-move, conflicts (an input bound twice in one context) and warnings (bindings a browser keeps, keyboard keys in gamepad slots). scope "player" reads the running game's map and the player's overrides. The project's keymap is a .input file (default Assets/Input/default.input; without one games use the built-in "mmo" map): `contexts` [{id, name, exclusive}] (gameplay, ui (menus, exclusive: only its actions fire while a menu is open), vehicle), `categories` [{id, name}], `actions` [{id, name, category, context, primary, secondary, gamepad, gamepadSecondary, keywords, pressMode}], `clickToMove`, `timing` and `layout`. An action with a `pressMode` (hold or toggle: moveForward, cameraRotate, cameraTurn in the mmo map) lets players choose between holding its input and pressing it once to turn it on and again to turn it off (Roadmap 5C); `timing` {holdTime, doubleTapTime, repeatDelay, repeatInterval, reactionScale} sets long-press, double-tap and repeat times and how much longer timed prompts wait (keybinds.wasHeld / wasDoubleTapped / wasRepeated); `layout` (standard, oneHandedLeft, oneHandedRight) moves every binding to one side of the keyboard or pad (half-QWERTY mirrors, Alt / Ctrl or LT / RT when the mirror is taken) for players who use one hand. A binding is text: modifiers (shift, ctrl, alt, cmd), chord parts and the trigger joined with "+": "key.w", "shift+key.num1", "ctrl+key.f", "mouse.left+mouse.right", "mouse.back", "shift+wheel.down", "pad.south", "pad.leftShoulder+pad.west", "axis.leftStickY+", "axis.rightTrigger+", and on touch screens "touch.tap", "touch.swipeUp@right" (press, tap, doubleTap, longPress, swipeUp/Down/Left/Right, drag; @ a region: full, left, right, top, bottom, topLeft… or "x,y,w,h" fractions of the screen) and "virtual.jump" (a .ui virtualButton). Keys: a…z, num0…num9, f1…f12, space, enter, escape, tab, grave, minus, equal, numpad0…numpad9, home, end, pageUp, pageDown, up, down, left, right, leftShift…; mouse: left, right, middle, back, forward; pad: south, east, west, north, leftShoulder, rightShoulder, leftStickClick, rightStickClick, dpadUp/Down/Left/Right, start, back, guide. Action bar buttons are "actionBar<1-5>.slot<1-12>": the gameplay HUD labels and casts them from these bindings. Game code: world.gameUI?.keybinds.wasPressed("jump"); the keybind screen is uiLayout.new {preset: "keybinds"} (world.gameUI?.showKeybinds() in code), the settings screen {preset: "settings"}.

Arguments:

- `path?`: string
- `scope?`: string

Result:

- `actions`: [{category: string, context: string, gamepad?: string, gamepadSecondary?: string, id: string, label: string, longLabel: string, name: string, pressMode?: "hold" \| "toggle", primary?: string, secondary?: string}]
- `categories`: [{id: string, name: string}]
- `changes`: [string]
- `clickToMove`: boolean
- `conflicts`: [string]
- `contexts`: [{exclusive?: boolean, id: string, name?: string}]
- `layout`: "standard" \| "oneHandedLeft" \| "oneHandedRight"
- `overrides?`: {bindings?: object, clickToMove?: boolean, layout?: "standard" \| "oneHandedLeft" \| "oneHandedRight", pressModes?: object, timing?: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}}
- `path`: string
- `scope`: string
- `timing`: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}
- `warnings`: [string]

### `input.bindings.reset`

**Reset Input Bindings**

Resets the keymap. scope "project" (default) writes the .input file from `preset` (mmo: the World of Doug style map with about 60 actions; empty), or puts one `action` back to the preset's bindings. scope "player" drops the running game's player overrides (all, or one `action`), like the keybind screen's Reset All / Reset Action. The project's keymap is a .input file (default Assets/Input/default.input; without one games use the built-in "mmo" map): `contexts` [{id, name, exclusive}] (gameplay, ui (menus, exclusive: only its actions fire while a menu is open), vehicle), `categories` [{id, name}], `actions` [{id, name, category, context, primary, secondary, gamepad, gamepadSecondary, keywords, pressMode}], `clickToMove`, `timing` and `layout`. An action with a `pressMode` (hold or toggle: moveForward, cameraRotate, cameraTurn in the mmo map) lets players choose between holding its input and pressing it once to turn it on and again to turn it off (Roadmap 5C); `timing` {holdTime, doubleTapTime, repeatDelay, repeatInterval, reactionScale} sets long-press, double-tap and repeat times and how much longer timed prompts wait (keybinds.wasHeld / wasDoubleTapped / wasRepeated); `layout` (standard, oneHandedLeft, oneHandedRight) moves every binding to one side of the keyboard or pad (half-QWERTY mirrors, Alt / Ctrl or LT / RT when the mirror is taken) for players who use one hand. A binding is text: modifiers (shift, ctrl, alt, cmd), chord parts and the trigger joined with "+": "key.w", "shift+key.num1", "ctrl+key.f", "mouse.left+mouse.right", "mouse.back", "shift+wheel.down", "pad.south", "pad.leftShoulder+pad.west", "axis.leftStickY+", "axis.rightTrigger+", and on touch screens "touch.tap", "touch.swipeUp@right" (press, tap, doubleTap, longPress, swipeUp/Down/Left/Right, drag; @ a region: full, left, right, top, bottom, topLeft… or "x,y,w,h" fractions of the screen) and "virtual.jump" (a .ui virtualButton). Keys: a…z, num0…num9, f1…f12, space, enter, escape, tab, grave, minus, equal, numpad0…numpad9, home, end, pageUp, pageDown, up, down, left, right, leftShift…; mouse: left, right, middle, back, forward; pad: south, east, west, north, leftShoulder, rightShoulder, leftStickClick, rightStickClick, dpadUp/Down/Left/Right, start, back, guide. Action bar buttons are "actionBar<1-5>.slot<1-12>": the gameplay HUD labels and casts them from these bindings. Game code: world.gameUI?.keybinds.wasPressed("jump"); the keybind screen is uiLayout.new {preset: "keybinds"} (world.gameUI?.showKeybinds() in code), the settings screen {preset: "settings"}.

Arguments:

- `action?`: string
- `path?`: string
- `preset?`: string
- `scope?`: string

Result:

- `actions`: [{category: string, context: string, gamepad?: string, gamepadSecondary?: string, id: string, label: string, longLabel: string, name: string, pressMode?: "hold" \| "toggle", primary?: string, secondary?: string}]
- `categories`: [{id: string, name: string}]
- `changes`: [string]
- `clickToMove`: boolean
- `conflicts`: [string]
- `contexts`: [{exclusive?: boolean, id: string, name?: string}]
- `layout`: "standard" \| "oneHandedLeft" \| "oneHandedRight"
- `overrides?`: {bindings?: object, clickToMove?: boolean, layout?: "standard" \| "oneHandedLeft" \| "oneHandedRight", pressModes?: object, timing?: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}}
- `path`: string
- `scope`: string
- `timing`: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}
- `warnings`: [string]

### `input.bindings.set`

**Set Input Bindings**

Changes the keymap: `bindings` [{action, slot: primary|secondary|gamepad|gamepadSecondary, binding ("" unbinds)}] with `resolution` for inputs already bound in the same context (unbindOther, swap, keepBoth, cancel), `actions` to add or replace, `removeActions`, `categories`, `clickToMove`, `pressModes` {action: hold|toggle}, `timing` and `layout` (player scope). scope "project" (default) writes the .input file (Input/default.input from the mmo map when the project has none) and a running game follows it; scope "player" changes the running game's map as the keybind screen would (saved as the player's overrides). Returns the map, the changes, conflicts and warnings. The project's keymap is a .input file (default Assets/Input/default.input; without one games use the built-in "mmo" map): `contexts` [{id, name, exclusive}] (gameplay, ui (menus, exclusive: only its actions fire while a menu is open), vehicle), `categories` [{id, name}], `actions` [{id, name, category, context, primary, secondary, gamepad, gamepadSecondary, keywords, pressMode}], `clickToMove`, `timing` and `layout`. An action with a `pressMode` (hold or toggle: moveForward, cameraRotate, cameraTurn in the mmo map) lets players choose between holding its input and pressing it once to turn it on and again to turn it off (Roadmap 5C); `timing` {holdTime, doubleTapTime, repeatDelay, repeatInterval, reactionScale} sets long-press, double-tap and repeat times and how much longer timed prompts wait (keybinds.wasHeld / wasDoubleTapped / wasRepeated); `layout` (standard, oneHandedLeft, oneHandedRight) moves every binding to one side of the keyboard or pad (half-QWERTY mirrors, Alt / Ctrl or LT / RT when the mirror is taken) for players who use one hand. A binding is text: modifiers (shift, ctrl, alt, cmd), chord parts and the trigger joined with "+": "key.w", "shift+key.num1", "ctrl+key.f", "mouse.left+mouse.right", "mouse.back", "shift+wheel.down", "pad.south", "pad.leftShoulder+pad.west", "axis.leftStickY+", "axis.rightTrigger+", and on touch screens "touch.tap", "touch.swipeUp@right" (press, tap, doubleTap, longPress, swipeUp/Down/Left/Right, drag; @ a region: full, left, right, top, bottom, topLeft… or "x,y,w,h" fractions of the screen) and "virtual.jump" (a .ui virtualButton). Keys: a…z, num0…num9, f1…f12, space, enter, escape, tab, grave, minus, equal, numpad0…numpad9, home, end, pageUp, pageDown, up, down, left, right, leftShift…; mouse: left, right, middle, back, forward; pad: south, east, west, north, leftShoulder, rightShoulder, leftStickClick, rightStickClick, dpadUp/Down/Left/Right, start, back, guide. Action bar buttons are "actionBar<1-5>.slot<1-12>": the gameplay HUD labels and casts them from these bindings. Game code: world.gameUI?.keybinds.wasPressed("jump"); the keybind screen is uiLayout.new {preset: "keybinds"} (world.gameUI?.showKeybinds() in code), the settings screen {preset: "settings"}.

Arguments:

- `actions?`: [{category?: string, context?: string, gamepad?: string, gamepadSecondary?: string, id: string, keywords?: string, name?: string, pressMode?: "hold" \| "toggle", primary?: string, secondary?: string}]
- `bindings?`: [{action: string, binding?: string, slot?: "primary" \| "secondary" \| "gamepad" \| "gamepadSecondary"}]
- `categories?`: [{id: string, name: string}]
- `clickToMove?`: boolean
- `layout?`: "standard" \| "oneHandedLeft" \| "oneHandedRight"
- `path?`: string
- `pressModes?`: object
- `removeActions?`: [string]
- `resolution?`: "unbindOther" \| "swap" \| "keepBoth" \| "cancel"
- `scope?`: string
- `timing?`: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}

Result:

- `actions`: [{category: string, context: string, gamepad?: string, gamepadSecondary?: string, id: string, label: string, longLabel: string, name: string, pressMode?: "hold" \| "toggle", primary?: string, secondary?: string}]
- `categories`: [{id: string, name: string}]
- `changes`: [string]
- `clickToMove`: boolean
- `conflicts`: [string]
- `contexts`: [{exclusive?: boolean, id: string, name?: string}]
- `layout`: "standard" \| "oneHandedLeft" \| "oneHandedRight"
- `overrides?`: {bindings?: object, clickToMove?: boolean, layout?: "standard" \| "oneHandedLeft" \| "oneHandedRight", pressModes?: object, timing?: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}}
- `path`: string
- `scope`: string
- `timing`: {doubleTapTime?: number, holdTime?: number, reactionScale?: number, repeatDelay?: number, repeatInterval?: number}
- `warnings`: [string]

### `input.clear`

**Clear Input** · _idempotent_

Drops scheduled input (input.inject's, input.action's and input.gamepad's) and releases every injected key and button and the virtual gamepad.

Arguments: none.

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `input.gamepad`

**Gamepad Input**

Drives a virtual gamepad in the game's input (play mode), from the next game frame: a `button` ("south", "east", "dpadUp", "start"…) tapped, held `duration` seconds or pressed / released (`down`), or an `axis` ("leftStickX", "leftStickY", "rightStickX", "rightStickY" -1…1, "leftTrigger", "rightTrigger" 0…1) set to `value` for `duration` seconds or until set again. Game code sees it in `Input.gamepads` like a real pad. Recorded while a playtest records.

Arguments:

- `axis?`: "leftStickX" \| "leftStickY" \| "rightStickX" \| "rightStickY" \| "leftTrigger" \| "rightTrigger"
- `button?`: "south" \| "east" \| "west" \| "north" \| "leftShoulder" \| "rightShoulder" \| "leftStickClick" \| "rightStickClick" \| "dpadUp" \| "dpadDown" \| "dpadLeft" \| "dpadRight" \| "start" \| "back" \| "guide"
- `down?`: boolean
- `duration?`: number
- `value?`: number

Result:

- `actionInputPending`: integer
- `state`: {buttons: ["left" \| "right" \| "middle" \| "back" \| "forward"], crashes?: integer, debug?: boolean, debuggerAttached?: boolean, frame: integer, gameCamera: boolean, host?: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: object, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}, hostPID?: integer, inputPending: integer, inputSeconds: number, keys: [string (97 cases)], lastCrash?: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}, paused: boolean, physics: boolean, playing: boolean, reason?: string, separateProcess?: boolean, stepped?: integer, time: number, timeScale: number, waitingForDebugger?: boolean, waitingForGameCode?: string, withoutGameCode?: string}

### `input.inject`

**Inject Input**

Plays input into the game (play mode) over game time, after what is already scheduled (`replace`: instead). Each step does one thing: `key` (or `keys` together) / `button` tapped for one frame, held `duration` seconds, or pressed (`down`: true) / released (false); `mouseTo` [x, y] in game-view points; `mouseBy`; `scroll`; `text`; `touch` [x, y] taps a finger there (`down` true puts it down, false lifts it; `finger` 0, 1… for several), `touchTo` [x, y] moves it (drags, swipes, pinches). The next step starts `wait` seconds later (default the step's `duration`; 0 overlaps them). Game systems read it from the session's gameInput, never the editor's UI. Paused, it waits: play.step runs it frame by frame. Example: [{"key": "w", "duration": 2}, {"key": "space"}].

Arguments:

- `replace?`: boolean
- `steps`: [{button?: "left" \| "right" \| "middle" \| "back" \| "forward", down?: boolean, duration?: number, finger?: integer, key?: string (97 cases), keys?: [string (97 cases)], mouseBy?: number[2], mouseTo?: number[2], scroll?: number[2], text?: string, touch?: number[2], touchTo?: number[2], wait?: number}]

Result:

- `seconds`: number
- `state`: {buttons: ["left" \| "right" \| "middle" \| "back" \| "forward"], crashes?: integer, debug?: boolean, debuggerAttached?: boolean, frame: integer, gameCamera: boolean, host?: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: object, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}, hostPID?: integer, inputPending: integer, inputSeconds: number, keys: [string (97 cases)], lastCrash?: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}, paused: boolean, physics: boolean, playing: boolean, reason?: string, separateProcess?: boolean, stepped?: integer, time: number, timeScale: number, waitingForDebugger?: boolean, waitingForGameCode?: string, withoutGameCode?: string}

### `input.state`

**Input State** · _read-only_, _idempotent_

Returns the game's input as of the last game frame: keys and buttons down, the cursor, keys held by injection, events still scheduled, and fingers on the screen and the gestures they made.

Arguments: none.

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `gestures?`: [string]
- `injectedKeys`: [string (97 cases)]
- `keys`: [string (97 cases)]
- `mouse`: number[2] — [x, y]
- `mouseDelta`: number[2] — [x, y]
- `pending`: integer
- `touches?`: [{id: integer, phase: string, position: number[2]}]

## instance

### `instance.list`

**List Instances** · _read-only_, _idempotent_

A world service's instances (GET /v1/instances): its instance hosts (capacity, kinds, dedicated or shared, instances, players, seconds since their heartbeat), every instance (id, map, kind, host, addresses, players inside, the group or match it is for, creating / ready / closing, empty since), the queues (players waiting per queue), pops waiting on ready checks, and the director's counters (created, closed, tickets, lockout refusals, boss kills, pops, matches, rating updates, deserters, resets).

Arguments:

- `url?`: string

Result:

- `hosts`: [{capacity: integer, dedicated: boolean, host: string, instances: integer, kinds: ["dungeon" \| "raid" \| "battleground" \| "arena"], players: integer, secondsSinceHeartbeat: number}]
- `instances`: [{addresses: [string], created: number, emptySince?: number, group: string, host: string, id: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, players: [string], state: string}]
- `proposals`: integer
- `queues`: object
- `stats`: {bossKills: integer, closed: integer, created: integer, deserters: integer, failed: integer, lockoutRefusals: integer, matchesEnded: integer, pops: integer, popsAccepted: integer, popsDeclined: integer, queueJoins: integer, ratingUpdates: integer, resets: integer, tickets: integer}

### `instance.lockouts`

**Instance Lockouts** · _read-only_, _idempotent_

A character's raid saves (map, the instance it is saved to, the bosses killed, when the weekly reset ends it, extended) and its arena rating in a bracket (rating, games, wins), from a world service (GET /v1/lockouts, /v1/rating).

Arguments:

- `bracket?`: integer
- `owner`: string
- `url?`: string

Result:

- `lockouts`: [{extended: boolean, instance: string, killed: [string], map: string, resetsAt: number}]
- `rating`: {bracket: integer, games: integer, rating: number, wins: integer}

### `instance.scene`

**Instance Scene** · _read-only_, _idempotent_

The open scene's instance pieces: InstancePortals (into a map, or exits inside an instance), boss encounters with their lockout id and enrage timer, CapturePoints, the spawn points an instance server uses (InstanceEntrance, TeamSpawn1/2, PlayerSpawn), what the scene works as, and warnings (an instance scene without an exit, a PvP scene without team spawns, a portal without a map, two encounters with one lockout id).

Arguments: none.

Result:

- `capturePoints`: [string]
- `encounters`: [{enrage: number, enrageMultiplier: number, entity?: entity id, lockoutID: string, name: string}]
- `portals`: [{entity?: entity id, exit: boolean, map: string, name: string, position: [number], radius: number}]
- `role`: string
- `spawns`: [string]
- `warnings`: [string]

### `instance.state`

**Instance State**

While playing: a player's instance state (the instance it is in, its last ticket, raid saves, arena ratings, the last match, the deserter debuff, the last portal refusal) and requests: op info (refresh it all), leave (back where it entered from), reset (the group leader resets its dungeons, nobody inside), extend / unextend (map: keep a raid save a week past the reset), lockouts. Answered by the realm's instance director (a world service); the editor's own realm has none and refuses with unavailable. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `map?`: string
- `op?`: string

Result:

- `failure?`: string
- `message`: string
- `ok`: boolean
- `owner`: string
- `state`: {current?: {addresses: [string], created: number, emptySince?: number, group: string, host: string, id: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, players: [string], state: string}, denials: integer, deniedFailure?: string, deniedMessage: string, deserterUntil: number, lastMatch?: {duration: number, map: string, reason: string, scores: [integer], teams: [[string]], winner: integer}, lastProposalResult?: string, lastTicket?: {addresses: [string], instance: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, reason: string, team: integer}, lockouts: [object], proposal?: {expires: number, group: string, id: integer, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, queue: string, role: integer, team: integer}, queues: [object], ratings: object, transfers: integer}

## interaction

### `interaction.list`

**List Interactables** · _read-only_, _idempotent_

Lists the scene's interactables (verb its prompt shows, use or pick-up action, enabled, door / lever / container state, times used) and interactors (what each focuses while playing, the prompt with the action's current input glyph, items carried).

Arguments: none.

Result:

- `glyphs`: object
- `interactables`: [{action: "use" \| "pickUp", enabled: boolean, entity?: entity id, kind: string, name: string, state?: boolean, uses: integer, verb: string}]
- `interactors`: [{entity?: entity id, focus?: entity id, items: object, name: string, prompt?: string}]
- `playing`: boolean

### `interaction.use`

**Use Interactable**

While playing, makes an interactor use an interactable as if it pressed the action: a door opens or closes (a locked one needs its key item), a lever flips and toggles its target, a container opens and hands over its items, a pickup joins the interactor's items. Defaults: the first Interactor and what it focuses. Not recorded in playtests (press the use action there: input.action {action: "use"}).

Arguments:

- `interactor?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `items`: object
- `result`: string
- `verb`: string

## inventory

### `inventory.equip`

**Equip Item** · _undoable_

Equips the item at `from` (in `slot`, or the first fitting empty slot, else swapping with what is there), or with `unequip: "mainHand"` takes an item off (into `to` or the first free slot). Checks the item's slot kind, level (the `level` stat), classes (Inventory.characterClass) and `requires` condition; binds bind-on-equip items. Equipping adds the item's stats as Attributes modifiers (source "item:<instance id>"; broken items give none) and updates EquipmentVisuals (the item's .meshbuild attaches to its bone while playing). A two-hand weapon sends the off-hand item to the bags. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. Locations are "container:slot" ("0:3": the backpack's 4th slot; containers 1… are the bags in bag slots 1…) or an equipment slot name (head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger1, finger2, trinket1, trinket2, mainHand, offHand, ranged, bag1…). Undoable (one step; edit.undo reverts it).

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `from?`: string
- `slot?`: string
- `to?`: string
- `unequip?`: string

Result:

- `failure?`: string
- `inventory`: {characterClass: string, containerSizes: [integer], counts: object, crafting?: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}, currencies?: object, entity: entity id, equipment: [object], freeSlots: integer, items: [object], log: [string], modifiers: [object], money: integer, owner: string, recipes?: string, revision: integer, table: string, visuals: [object], warnings: [string], weight: number, weightLimit?: number}
- `message`: string
- `ok`: boolean
- `placed`: [string]
- `removed`: integer

### `inventory.get`

**Get Inventory** · _read-only_, _idempotent_

Reads an entity's Inventory: every item with its location, count, unique instance id, durability, binding and per-instance properties; equipment; container sizes and free slots; counts by item; money, other currencies, the weight carried and its limit; the recipe table and crafting in progress; the stat modifiers the equipment gives; what other players see (EquipmentVisuals); recent item log lines (including refusals) and warnings (unknown items, a missing or broken item table). Locations are "container:slot" ("0:3": the backpack's 4th slot; containers 1… are the bags in bag slots 1…) or an equipment slot name (head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger1, finger2, trinket1, trinket2, mainHand, offHand, ranged, bag1…).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `characterClass`: string
- `containerSizes`: [integer]
- `counts`: object
- `crafting?`: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}
- `currencies?`: object
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `equipment`: [{boundTo?: string, count: integer, durability?: integer, id: integer, item: string, location: string, maxDurability?: integer, name: string, properties?: object}]
- `freeSlots`: integer
- `items`: [{boundTo?: string, count: integer, durability?: integer, id: integer, item: string, location: string, maxDurability?: integer, name: string, properties?: object}]
- `log`: [string]
- `modifiers`: [{kind?: "add" \| "percent" \| "multiply" \| "override", label?: string, priority?: integer, source?: string, stat?: string, value?: number}]
- `money`: integer
- `owner`: string
- `recipes?`: string
- `revision`: integer
- `table`: string
- `visuals`: [{bone?: string, item?: string, look?: object, quality?: string (7 cases), slot?: string, visual?: string}]
- `warnings`: [string]
- `weight`: number
- `weightLimit?`: number

### `inventory.give`

**Give Items** · _undoable_

Puts items in an entity's bags, as loot or a quest reward would (World.grantItems): `items` [{item (an item table row id), count, properties (per-instance data such as a random suffix)}], with `money` and `currencies` ({"honor": 50}: Inventory.currencies) in the same edit. All or nothing: refused when they don't all fit, would take it over its weight limit (tooHeavy), an item is unknown, or a unique item is already owned. Stacks fill first; bind-on-pickup items bind to the inventory's owner. With `table`, an entity without an Inventory gets one reading that item table. Returns where they went and the inventory. Undoable (one step; edit.undo reverts it).

Arguments:

- `currencies?`: object
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `items`: [{count?: integer, item?: string, properties?: object}]
- `money?`: integer
- `table?`: string

Result:

- `failure?`: string
- `inventory`: {characterClass: string, containerSizes: [integer], counts: object, crafting?: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}, currencies?: object, entity: entity id, equipment: [object], freeSlots: integer, items: [object], log: [string], modifiers: [object], money: integer, owner: string, recipes?: string, revision: integer, table: string, visuals: [object], warnings: [string], weight: number, weightLimit?: number}
- `message`: string
- `ok`: boolean
- `placed`: [string]
- `removed`: integer

### `inventory.move`

**Move Item** · _undoable_

Moves `count` (default: the whole stack) of the item at `from` to `to`: into an empty slot (a split when it is part of the stack), onto a stack of the same item (merging up to the stack size), or swapping with what is there (whole stacks). An equipment slot as `to` equips; as `from` unequips. Without `to` and with a `count`, splits into the first free slot. `sort: true` merges stacks and orders the bags instead. Bags: a bag item in a bag slot (bag1…) adds a container; it can't leave while it holds items or go inside itself. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. Locations are "container:slot" ("0:3": the backpack's 4th slot; containers 1… are the bags in bag slots 1…) or an equipment slot name (head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger1, finger2, trinket1, trinket2, mainHand, offHand, ranged, bag1…). Undoable (one step; edit.undo reverts it).

Arguments:

- `client?`: integer
- `count?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `expect?`: integer
- `from?`: string
- `sort?`: boolean
- `to?`: string

Result:

- `failure?`: string
- `inventory`: {characterClass: string, containerSizes: [integer], counts: object, crafting?: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}, currencies?: object, entity: entity id, equipment: [object], freeSlots: integer, items: [object], log: [string], modifiers: [object], money: integer, owner: string, recipes?: string, revision: integer, table: string, visuals: [object], warnings: [string], weight: number, weightLimit?: number}
- `message`: string
- `ok`: boolean
- `placed`: [string]
- `removed`: integer

### `inventory.remove`

**Remove Item** · _undoable_

Takes the item at `at` out of the inventory: `mode` destroy (default; `count` or the whole stack), drop (on the ground in front of the entity as a Loot entity anyone can loot; soulbound items can't be dropped) or use (casts the item's useAbility on `target` and, for consumables, takes one). Locations are "container:slot" ("0:3": the backpack's 4th slot; containers 1… are the bags in bag slots 1…) or an equipment slot name (head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger1, finger2, trinket1, trinket2, mainHand, offHand, ranged, bag1…). Undoable (one step; edit.undo reverts it).

Arguments:

- `at`: string
- `count?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `mode?`: string
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `failure?`: string
- `inventory`: {characterClass: string, containerSizes: [integer], counts: object, crafting?: {done: integer, left: integer, progress: number, recipe: string, remaining: number, station?: entity id}, currencies?: object, entity: entity id, equipment: [object], freeSlots: integer, items: [object], log: [string], modifiers: [object], money: integer, owner: string, recipes?: string, revision: integer, table: string, visuals: [object], warnings: [string], weight: number, weightLimit?: number}
- `message`: string
- `ok`: boolean
- `placed`: [string]
- `removed`: integer

## item

### `item.newTable`

**New Item Table**

Writes a starter item table (a .table with columns name, description, icon, quality, stackSize, slot, stats, useAbility, consumeOnUse, bind, unique, durability, sellPrice, weight, level, classes, requires, bagSlots, visual, bone, covers, shell, finish, hidesHair, dye, visuals, sheath; rows: a one-hand sword, a two-hand axe with a level and strength requirement, a buckler, a cap, a class-restricted robe, a unique bind-on-pickup ring, two bags, a potion, trade goods and crafting materials for crafting.newTable) and imports it. Edit it with table.edit like any data table and point an entity's Inventory.table at it. `stats` is text: "strength +10, critChance +5%, armor x1.1, speed =7" (stat modifiers while equipped). `slot`: none, head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet, finger, trinket, oneHand, mainHand, offHand, twoHand, ranged, bag. `bind`: none, pickup, equip, use. `weight` counts against Inventory.maxWeight (or a carryWeight stat): grants past it are refused as tooHeavy. `useAbility` is an .ability, `visual` a .meshbuild attached to `bone` when equipped. On characters with a CharacterAppearance: `covers` (body regions hidden: head, torso, upperArms, forearms, hands, thighs, shins, feet, arms, legs), `shell` (meters a skinned shell over them stands off), `finish` (cloth, leather, mail, plate), `hidesHair`, `dye` ("primary #8a8f99, trim #c9a640"), `visuals` ("dwarf=Items/HelmDwarf.meshbuild"), `sheath` (none, back, hip). Warnings report unknown slots, stats that don't parse, missing abilities, icons and visuals, stacking equipment and bags without slots.

Arguments:

- `folder?`: string
- `name?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

## launcher

### `launcher.dismiss`

**Continue Without a Project** · _idempotent_

Leaves the launcher for the editor without opening a project (an empty scene; no assets).

Arguments: none.

### `launcher.settings`

**Launcher Settings** · _idempotent_

Whether the editor skips the launcher at startup and reopens the last project (`reopenLastProject`, saved in the prefs). Returns the settings and whether the launcher is shown.

Arguments:

- `reopenLastProject?`: boolean

Result:

- `launcherShown`: boolean
- `reopenLastProject`: boolean

### `launcher.show`

**Close Project and Show Launcher** · _destructive_

Closes the open project (if any) and shows the launcher: the start screen with the recent projects, New Project and Open. The scene is replaced with a new empty scene, so unsaved changes are lost. Not while playing. Destructive only when the open scene has unsaved changes: then pass confirm: true.

Arguments:

- `confirm?`: true — Required only when the open scene has unsaved changes: that can lose work that undo can't bring back.

Result:

- `closedProject?`: string
- `launcherShown`: boolean

## layout

### `layout.reset`

**Reset Layout** · _idempotent_

Restores the default panel layout. Needs the editor window.

Arguments: none.

## lighting

### `lighting.bake`

**Bake Lighting** · _deferred_

Bakes the light probes of the current world (the play world while playing) on the GPU: every ReflectionProbe (a box-projected reflection captured from its point, blended by its influence box with `blendDistance`) and IrradianceVolume (a grid of L2 spherical-harmonic probes giving indirect diffuse light to everything in its box, `bounces` light bounces). Reports the probe counts, the bake time and warnings (irradiance probes inside geometry, which are turned off; volumes with no probes; empty boxes; reflection probes capturing from inside geometry). Bakes are cached in the project's Library/Lighting by what they were baked from and cooked into exported games, which load them instead of baking. Finishes a few frames later. Needs the editor window (GPU). Game code: `SceneRenderer.bakeProbes`.

Arguments:

- `show?`: boolean

Result:

- `bounces`: integer
- `cacheFiles`: [string]
- `irradianceProbes`: integer
- `irradianceVolumes`: integer
- `milliseconds`: number
- `probesInsideGeometry`: integer
- `reflectionProbes`: integer
- `warnings`: [string]

### `lighting.debug`

**Light Probe Views** · _idempotent_

Shows or hides the light probe debug views in the Scene view (what isn't given stays as it is): `probes` draws a sphere at every baked probe (reflection probes as mirror balls showing their image, irradiance probes shaded by their SH, red inside geometry), `volumes` the reflection probes' influence and projection boxes and the irradiance volumes with their probe points, `irradianceOnly` shades every surface with its indirect diffuse light only. Returns the views' state and the probe counts. view.screenshot shows them (boxes with gizmos on).

Arguments:

- `irradianceOnly?`: boolean
- `probes?`: boolean
- `volumes?`: boolean

Result:

- `irradianceOnly`: boolean
- `irradianceProbes`: integer
- `irradianceVolumes`: integer
- `probes`: boolean
- `reflectionProbes`: integer
- `volumes`: boolean

## lobby

### `lobby.act`

**Lobby Action**

Makes simulated `player` (1-based) act in the lobby: ready, unready, chat (`value`), leave (the host leaving migrates the host), join (`value`: a code, default the lobby's), create, start (host: `value` the match address), kick (host: `target` player), setting / sessionData / memberData (`key`, `value`), list (public lobbies). Then runs `seconds` (default 1) of simulated time and returns the lobby. Host-only actions by a member fail as they would in the game (see the player's events).

Arguments:

- `action`: "ready" \| "unready" \| "chat" \| "leave" \| "join" \| "create" \| "start" \| "kick" \| "setting" \| "sessionData" \| "memberData" \| "list"
- `key?`: string
- `player`: integer
- `seconds?`: number
- `target?`: integer
- `value?`: string

Result:

- `active`: boolean
- `chat`: [string]
- `code?`: string
- `host?`: string
- `hostMigrations`: integer
- `lobbies`: integer
- `match?`: {address: string, epoch: integer, hostID: integer}
- `members`: [string]
- `name?`: string
- `phase?`: string
- `players`: [{events: [string], inLobby: boolean, isHost: boolean, memberID?: string, name: string, player: integer}]
- `sessionData`: object
- `settings?`: {data: object, isPublic: boolean, joinInProgress: boolean, maxMembers: integer, mode: string, name: string}

### `lobby.start`

**Start Lobby Simulation**

Simulates a session game's lobby with `players` local players (1-8, default 2) on a loopback lobby service: player 1 creates it (`name`, `maxMembers`, `mode`, `isPublic`) and the others join by its code. Replaces a running simulation. In play mode player 1's lobby is the game's `world.lobby` (lobby Visual Script nodes, the lobby screen). Then lobby.act and lobby.state.

Arguments:

- `isPublic?`: boolean
- `maxMembers?`: integer
- `mode?`: string
- `name?`: string
- `names?`: [string]
- `players?`: integer

Result:

- `active`: boolean
- `chat`: [string]
- `code?`: string
- `host?`: string
- `hostMigrations`: integer
- `lobbies`: integer
- `match?`: {address: string, epoch: integer, hostID: integer}
- `members`: [string]
- `name?`: string
- `phase?`: string
- `players`: [{events: [string], inLobby: boolean, isHost: boolean, memberID?: string, name: string, player: integer}]
- `sessionData`: object
- `settings?`: {data: object, isPublic: boolean, joinInProgress: boolean, maxMembers: integer, mode: string, name: string}

### `lobby.state`

**Lobby State** · _read-only_

The simulated lobby: code, phase, host, members (ready, host), settings, session data, the match, chat, each player's view and recent events, and the service's lobby count and host migrations. `active` false without lobby.start.

Arguments: none.

Result:

- `active`: boolean
- `chat`: [string]
- `code?`: string
- `host?`: string
- `hostMigrations`: integer
- `lobbies`: integer
- `match?`: {address: string, epoch: integer, hostID: integer}
- `members`: [string]
- `name?`: string
- `phase?`: string
- `players`: [{events: [string], inLobby: boolean, isHost: boolean, memberID?: string, name: string, player: integer}]
- `sessionData`: object
- `settings?`: {data: object, isPublic: boolean, joinInProgress: boolean, maxMembers: integer, mode: string, name: string}

### `lobby.stop`

**Stop Lobby Simulation**

Ends the lobby simulation (and clears the game's `world.lobby` in play mode when it was the simulation's).

Arguments: none.

Result:

- `active`: boolean
- `chat`: [string]
- `code?`: string
- `host?`: string
- `hostMigrations`: integer
- `lobbies`: integer
- `match?`: {address: string, epoch: integer, hostID: integer}
- `members`: [string]
- `name?`: string
- `phase?`: string
- `players`: [{events: [string], inLobby: boolean, isHost: boolean, memberID?: string, name: string, player: integer}]
- `sessionData`: object
- `settings?`: {data: object, isPublic: boolean, joinInProgress: boolean, maxMembers: integer, mode: string, name: string}

## log

### `log.clear`

**Clear Console** · _idempotent_

Clears the console (log.read then starts from the next message).

Arguments: none.

### `log.read`

**Read Console** · _read-only_, _idempotent_

Returns console messages, oldest first: at `level` or above, from sequence `since` on, containing `contains`, the newest `limit` (default 100). `next` is the `since` for the following read. The editor://log resource (and editor://log/{level}) is the same, subscribable.

Arguments:

- `contains?`: string
- `level?`: "info" \| "warning" \| "error"
- `limit?`: integer
- `since?`: integer

Result:

- `entries`: [{level: "info" \| "warning" \| "error", message: string, sequence: integer, time: number}]
- `next`: integer

## loot

### `loot.edit`

**Edit Loot Table** · _undoable_

Changes part of a .loot file in one undoable step, in this order: fields (top-level keys), updateEntries (by entry path: "0", or "1.2" inside entry 1's group), removeEntries (paths), addEntries (appended to the top level or to the group at `addTo`). Returns the table, its outline and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addEntries?`: [{chance?: number, classes?: [string], count?: integer, entries?: object, flag?: string, item?: string, level?: integer, money?: integer, perPlayer?: boolean, pick?: integer, properties?: object, quest?: string, requires?: string, table?: string, weight?: number}]
- `addTo?`: string
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `fields?`: any — Any JSON value.
- `path?`: string
- `removeEntries?`: [string]
- `updateEntries?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `summary`: string
- `table`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}
- `warnings`: [string]

### `loot.examples`

**Loot Examples** · _read-only_, _idempotent_

Returns .loot tables to copy or adapt, written for the starter item table (item.newTable): Wolf (chances, counts, money), Common Drops (one of N by weight with a weighted nothing), Ogre Boss (a pick group, a reference to Common Drops, a per-player quest item, money), Class Loot (class, level, stat and flag conditions). Pass `name` for one; loot.new {example} writes one.

Arguments:

- `name?`: string

Result:

- `examples`: [{description: string, name: string, table: object}]

### `loot.get`

**Get Loot Table** · _read-only_, _idempotent_

Reads a .loot file as stored (defaults left out), with a summary, an outline of its entries and warnings (impossible chances and counts, entries giving two things, formulas that don't parse, referenced tables missing or the file itself, items missing from its itemTable).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `summary`: string
- `table`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}
- `warnings`: [string]

### `loot.group`

**Set Loot Group**

While playing: makes a loot group (members are Inventory owners; a member leaves any other group), its mode (freeForAll, roundRobin, masterLooter, needBeforeGreed) and quality threshold, or removes it with empty `members`. Social groups (group.state, ACRO_NEEDS 18) set their members' LootGroup themselves; this sets one by hand (tests, games without the social services). Returns loot.state.

Arguments:

- `id`: string
- `masterLooter?`: string
- `members?`: [string]
- `mode?`: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed"
- `rollTimeout?`: number
- `threshold?`: "poor" \| "common" \| "uncommon" \| "rare" \| "epic" \| "legendary" \| "artifact"

Result:

- `corpse?`: {entity: entity id, items: [string], locked: [integer], looters: [string], money: integer, personal: object, rolled: boolean, table: string, tagger: string}
- `events`: [string]
- `groups`: [{id: string, masterLooter: string, members: [string], mode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", nextRoundRobin: integer, threshold: string (7 cases)}]
- `rolls`: [{choices: object, eligible: [string], id: integer, item: string, quality: string, secondsLeft: number}]

### `loot.new`

**New Loot Table**

Writes a .loot file in `folder` (default: the Assets root) and imports it: `table` as given, else the example `example` (loot.examples), else Wolf. Returns the table, a summary, an outline of its entries and warnings. Change it with loot.edit, check its drop rates with loot.preview, and give a mob a LootDropper {table: path}. A .loot file (every key optional): name, description, itemTable (a .table, for warnings), rolls (1: times the entries roll), pick (0: each entry rolls its own chance; n: n entries chosen by weight), money (a range: 5, "10-20" or {min, max}; the smallest coin) + moneyChance (%), entries [{item | money | table (another .loot, rolled count times) | entries (a nested group, with its own pick), chance (% , default 100), weight (in a pick group, default 1; an entry with nothing is a weighted "nothing"), count (a range), properties (per-instance data), conditions on the looter: level (a range on the `level` stat), classes ("warrior, paladin" or a list), requires (a stat formula: "strength >= 20"), quest (the looter has the quest: item 12's hook, world.loot.hasQuest), flag (world.loot.hasFlag), perPlayer (each eligible player rolls it for themselves and only they see it; quest entries are per player)}]. A LootDropper component makes a mob roll it on death (shared items and money for the tagger's group, per-player items for each member); world.rollLootTable(path, for:) rolls it for chests and rewards. Problems come back as `warnings`.

Arguments:

- `example?`: string
- `folder?`: string
- `name?`: string
- `table?`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `summary`: string
- `table`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}
- `warnings`: [string]

### `loot.preview`

**Preview Loot** · _read-only_, _idempotent_

Simulates `rolls` rolls (1000) of a .loot file (or an inline `table`) and reports how often each item drops (rate 0-1), its count range and average, how often money drops and its average, and how often nothing does. Referenced tables are followed. Give level / class / stats / quests / flags to check conditions as that looter (none: every condition passes), and pass "shared" or "personal" to see only the group's or one player's part. Deterministic for a `seed`.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `class?`: string
- `flags?`: [string]
- `level?`: number
- `pass?`: string
- `path?`: string
- `quests?`: [string]
- `rolls?`: integer
- `seed?`: integer
- `stats?`: object
- `table?`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}

Result:

- `lines`: [string]
- `preview`: {averageMoney: number, emptyRate: number, items: [object], moneyRate: number, rolls: integer}
- `warnings`: [string]

### `loot.set`

**Set Loot Table** · _undoable_, _idempotent_

Replaces a .loot file's whole contents and reimports it (running games pick it up for the next corpse). Undoable. For a few changes, loot.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `table`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `summary`: string
- `table`: {description?: string, entries?: [object], itemTable?: string, money?: integer, moneyChance?: number, name?: string, pick?: integer, rolls?: integer}
- `warnings`: [string]

### `loot.state`

**Loot State**

While playing: the loot groups, rolls in progress (item, quality, who may roll, choices, seconds left), the last loot events and, with `entity`, a corpse's table, tagger, items (locked ones being rolled for or held for the master looter), per-player items, looters and money. With roll + choice + by it first makes that player's need / greed / pass choice. Players take items with world.lootItem (an index into what they see: the shared items, then their own) or, on a server, NetInventoryClient.loot.

Arguments:

- `by?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `choice?`: "need" \| "greed" \| "pass"
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `roll?`: integer

Result:

- `corpse?`: {entity: entity id, items: [string], locked: [integer], looters: [string], money: integer, personal: object, rolled: boolean, table: string, tagger: string}
- `events`: [string]
- `groups`: [{id: string, masterLooter: string, members: [string], mode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", nextRoundRobin: integer, threshold: string (7 cases)}]
- `rolls`: [{choices: object, eligible: [string], id: integer, item: string, quality: string, secondsLeft: number}]

## mail

### `mail.send`

**Send Mail**

While playing: sends a letter from a player to a character by name (online or not, on any zone server): subject, body, items (bag slots "0:3"; whole unbound stacks, up to 12), money and an optional cod (cash on delivery, with items). Postage is 30 plus 30 per item. The items and money leave the inventory in the same store transaction that stores the letter; letters go back to their sender after 30 days. Returns the sender's mailbox. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `body?`: string
- `client?`: integer
- `cod?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `items?`: [string]
- `money?`: integer
- `subject?`: string
- `to`: string

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

### `mail.state`

**Mailbox**

While playing: a player's mailbox (letters newest first: sender, subject, body, items, money, cod, sent, expires, read, returned). op read, takeItem (mail, index: into the bags; an unpaid cod is paid first and sent to the sender as a letter), takeMoney, delete (an empty letter), return (back to its sender). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `index?`: integer
- `mail?`: string
- `op?`: string

Result:

- `bank?`: {guild: string, log: [object], money: integer, revision: integer, tabs: [object], withdrawals: object}
- `channels?`: [{hasPassword: boolean, members: integer, moderators: [string], name: string, online: [string], owner: string}]
- `chat?`: [string]
- `failure?`: string
- `friends?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `group?`: {id: string, leader: string, lootMode: "freeForAll" \| "roundRobin" \| "masterLooter" \| "needBeforeGreed", masterLooter: string, members: [object], raid: boolean, readyCheck?: {answers: object, by: string, expires: number, finished: boolean, id: integer, started: number}, threshold: string (7 cases)}
- `groupInvite?`: string
- `guild?`: {id: string, info: string, leader: string, members: [object], motd: string, name: string, permissions: integer, rank: integer, ranks: [object]}
- `guildInvite?`: string
- `ignores?`: [{characterClass: string, level: integer, name: string, note: string, online: boolean, owner: string, zone: string}]
- `mailbox?`: [{body: string, cod: integer, expires: number, from: string, fromName: string, id: string, items: [object], kind: string, money: integer, read: boolean, returned: boolean, revision: integer, sent: number, subject: string, to: string, toName: string}]
- `members?`: [{dead: boolean, entity?: entity id, health: number, healthMax: number, level: integer, name: string, node: string, online: boolean, owner: string, position: [number], power: number, powerMax: number, powerType: string, zone: string}]
- `message`: string
- `messages?`: [{channel: string (12 cases), channelName: string, echo: boolean, gameMaster: boolean, id: integer, links: [object], scrambled: boolean, sender: string, senderFaction: string, senderOwner: string, target: string, text: string, time: number}]
- `mutedUntil?`: number
- `ok`: boolean
- `owner`: string

## map

### `map.bake`

**Bake Map** · _undoable_, _deferred_

Bakes a zone map (.mapzone) for the minimap and world map: a tile pyramid of `zooms` levels of `tileSize` px tiles over the zone's square `bounds`, in `style` stylized (height tints, hill shading, contour lines, water below `waterLevel`, roads, rivers, rails and walls from .path files, buildings from the scene's meshes; works headless) or realistic (a top-down orthographic render of the scene: its materials, lighting and water; needs the editor window, else a shaded albedo of the terrain). `source` scene (the open scene, its placed .terrain and .path files, footprints of meshes 1.5 m tall or more, meshes named or tagged water, flight routes from paths placed by entities tagged route / flightPath / taxi, MapIcon {kind: label} place names) or terrain (one `terrain` centered at the origin and the paths that follow it). Writes `path` (default Maps/<name>.mapzone; baking over an existing file keeps its labels and continent unless given, as one undo step). Returns the zone's summary, bounds, warnings and the level-0 tile as a PNG. A .mapzone file: name (the zone; fog of war and the world map key on it), continent (zones of one continent make the world map's continent view), style (stylized | realistic), bounds {minX, minZ, maxX, maxZ} (world meters, square; north is -Z, east +X), tileSize (pixels, a power of two 64…1024), zooms (levels: level 0 is the zone in one tile, level k has 2^k x 2^k), discoveryCells (the fog-of-war grid per side, 32), source (what it was baked from), waterLevel, labels [{text, position [x, z], size}] (place names, shown where discovered), routes [{name, kind: flight, points [[x, z]…]}] (flight routes: paths placed by an entity tagged route / flightPath / taxi), tiles {"z/x/y": base64 PNG}. The importer makes each tile a texture (asset:<id>#tile_z_x_y) that the minimap and world map widgets draw on the GPU. Undoable (one step; edit.undo reverts it).

Arguments:

- `bounds?`: [number]
- `continent?`: string
- `discoveryCells?`: integer
- `name?`: string
- `path?`: string
- `source?`: string
- `style?`: "stylized" \| "realistic"
- `terrain?`: string
- `tileSize?`: integer
- `waterLevel?`: number
- `zooms?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounds`: {maxX: number, maxZ: number, minX: number, minZ: number}
- `continent`: string
- `image?`: {data?: string, height: integer, mimeType: string, width: integer}
- `labels`: [{position?: number[2], size?: number, text?: string}]
- `name`: string
- `path`: string
- `routes`: [string]
- `style`: string
- `summary`: string
- `tileSize`: integer
- `tiles`: integer
- `warnings`: [string]
- `zooms`: integer

### `map.discovery`

**Map Discovery**

While playing: a player's discovered map areas (fog of war, the MapDiscovery component the "map" gameplay system fills as it explores; saved with the character, replicated to its owner only): per zone the share discovered. op reveal (around `position` [x, z] within `radius`, default the world's reveal radius), revealAll, reset (`zone` limits them to one zone).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `op?`: string
- `position?`: [number]
- `radius?`: number
- `zone?`: string

Result:

- `current`: string
- `zones`: [{cells: integer, discovered: number, zone: string}]

### `map.edit`

**Edit Zone Map** · _undoable_

Changes a .mapzone without baking it again (one undo step): name, continent, discoveryCells, place `labels` (replace) / `addLabels` / `removeLabels` (by text), flight `routes`, and `bounds` [minX, minZ, maxX, maxZ] (moves the tiles). Returns the result of map.get without the image. A .mapzone file: name (the zone; fog of war and the world map key on it), continent (zones of one continent make the world map's continent view), style (stylized | realistic), bounds {minX, minZ, maxX, maxZ} (world meters, square; north is -Z, east +X), tileSize (pixels, a power of two 64…1024), zooms (levels: level 0 is the zone in one tile, level k has 2^k x 2^k), discoveryCells (the fog-of-war grid per side, 32), source (what it was baked from), waterLevel, labels [{text, position [x, z], size}] (place names, shown where discovered), routes [{name, kind: flight, points [[x, z]…]}] (flight routes: paths placed by an entity tagged route / flightPath / taxi), tiles {"z/x/y": base64 PNG}. The importer makes each tile a texture (asset:<id>#tile_z_x_y) that the minimap and world map widgets draw on the GPU. Undoable (one step; edit.undo reverts it).

Arguments:

- `addLabels?`: [{position?: number[2], size?: number, text?: string}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `bounds?`: [number]
- `continent?`: string
- `discoveryCells?`: integer
- `labels?`: [{position?: number[2], size?: number, text?: string}]
- `name?`: string
- `path?`: string
- `removeLabels?`: [string]
- `routes?`: [{kind?: string, name?: string, points?: [number[2]]}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounds`: {maxX: number, maxZ: number, minX: number, minZ: number}
- `continent`: string
- `image?`: {data?: string, height: integer, mimeType: string, width: integer}
- `labels`: [{position?: number[2], size?: number, text?: string}]
- `name`: string
- `path`: string
- `routes`: [string]
- `style`: string
- `summary`: string
- `tileSize`: integer
- `tiles`: integer
- `warnings`: [string]
- `zooms`: integer

### `map.get`

**Get Zone Map** · _read-only_, _idempotent_

Reads a .mapzone: name, continent, style, bounds, tile size and levels, labels, routes, warnings (missing or unreadable tiles, bad sizes) and one tile as a PNG (`tile` "z/x/y", default the level-0 tile; "" for none). A .mapzone file: name (the zone; fog of war and the world map key on it), continent (zones of one continent make the world map's continent view), style (stylized | realistic), bounds {minX, minZ, maxX, maxZ} (world meters, square; north is -Z, east +X), tileSize (pixels, a power of two 64…1024), zooms (levels: level 0 is the zone in one tile, level k has 2^k x 2^k), discoveryCells (the fog-of-war grid per side, 32), source (what it was baked from), waterLevel, labels [{text, position [x, z], size}] (place names, shown where discovered), routes [{name, kind: flight, points [[x, z]…]}] (flight routes: paths placed by an entity tagged route / flightPath / taxi), tiles {"z/x/y": base64 PNG}. The importer makes each tile a texture (asset:<id>#tile_z_x_y) that the minimap and world map widgets draw on the GPU.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `tile?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounds`: {maxX: number, maxZ: number, minX: number, minZ: number}
- `continent`: string
- `image?`: {data?: string, height: integer, mimeType: string, width: integer}
- `labels`: [{position?: number[2], size?: number, text?: string}]
- `name`: string
- `path`: string
- `routes`: [string]
- `style`: string
- `summary`: string
- `tileSize`: integer
- `tiles`: integer
- `warnings`: [string]
- `zooms`: integer

### `map.list`

**List Zone Maps** · _read-only_, _idempotent_

Lists the project's .mapzone files: path, zone name, continent, world bounds and tile count. The world map's continent view puts a continent's zones together by their bounds.

Arguments: none.

Result:

- `zones`: [{bounds: object, continent: string, name: string, path: string, tiles: integer}]

### `map.markers`

**Map Markers** · _read-only_

While playing: the markers a player's minimap and world map show: party members (its social group's, those beyond relevance or on other zone servers at their group frames' positions; else its loot group), quest givers with quests it can take (state available), turn-in NPCs (ready / active), quest areas of unfinished objectives, vendors, flight masters (Tag flightMaster / taxi), innkeepers, trainers, gathering nodes (Tag gather / herb / ore / node), mobs (kinds all+mobs) and MapIcon entities, filtered by the player's phase.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `kinds?`: string
- `range?`: number

Result:

- `markers`: [{kind: string, label: string, position: [number], quest: string, radius: number, state: string}]

## material

### `material.get`

**Get Material** · _read-only_, _idempotent_

Reads a material: a .material file or a model's material object, with every parameter as material.set takes it.

Arguments:

- `asset`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).

Result:

- `editable`: boolean
- `material`: {addressMode?: "repeat" \| "clampToEdge" \| "mirrorRepeat", alphaCutoff?: number, alphaMode?: "opaque" \| "mask" \| "blend", bakedSurface?: boolean, baseColor?: number[4], checker?: boolean, detailNormal?: {scale?: number, strength?: number}, doubleSided?: boolean, edgeWear?: {color: number[3], crisp: number, metallic: number, noiseFrequency: number, roughness: number}, emissive?: number, emissiveColor?: number[3], emissiveStrength?: number, emissiveTexture?: asset id, eye?: {irisColor?: number[3], irisDepth?: number, irisSize?: number, limbalRing?: number, pupilSize?: number, scleraColor?: number[3], veins?: number}, filter?: "linear" \| "nearest", fur?: {flowImage?: object, groom?: object, maskImage?: object}, impostor?: boolean, metallic?: number, metallicRoughnessTexture?: asset id, mipFilter?: "linear" \| "nearest" \| "none", normalScale?: number, normalTexture?: asset id, occlusionStrength?: number, occlusionTexture?: asset id, roughness?: number, shading?: "pbr" \| "blinnPhong", shininess?: number, specular?: number, specularLobes?: {mix?: number, roughness?: number[2]}, subsurface?: {falloff?: number[3], radius?: number, strength?: number, transmission?: number}, texture?: asset id, translucency?: number, triplanar?: {grain: integer, offset: number[2], scale: number}, uvOffset?: number[2], uvRotation?: number, uvScale?: number[2], wind?: {bend?: number, flutter?: number, height?: number, origin?: number[3], up?: number[3]}}

### `material.set`

**Edit Material** · _undoable_, _idempotent_

Changes the .material file's fields and reimports it (the viewport updates). Fields left out in `material` keep their current values (`null` clears a texture); `reset: true` starts from the default material instead. A model's own materials are read-only: asset.extractMaterials makes editable .material files. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `label?`: string
- `material`: {addressMode?: "repeat" \| "clampToEdge" \| "mirrorRepeat", alphaCutoff?: number, alphaMode?: "opaque" \| "mask" \| "blend", bakedSurface?: boolean, baseColor?: number[4], checker?: boolean, detailNormal?: {scale?: number, strength?: number}, doubleSided?: boolean, edgeWear?: {color: number[3], crisp: number, metallic: number, noiseFrequency: number, roughness: number}, emissive?: number, emissiveColor?: number[3], emissiveStrength?: number, emissiveTexture?: asset id, eye?: {irisColor?: number[3], irisDepth?: number, irisSize?: number, limbalRing?: number, pupilSize?: number, scleraColor?: number[3], veins?: number}, filter?: "linear" \| "nearest", fur?: {flowImage?: object, groom?: object, maskImage?: object}, impostor?: boolean, metallic?: number, metallicRoughnessTexture?: asset id, mipFilter?: "linear" \| "nearest" \| "none", normalScale?: number, normalTexture?: asset id, occlusionStrength?: number, occlusionTexture?: asset id, roughness?: number, shading?: "pbr" \| "blinnPhong", shininess?: number, specular?: number, specularLobes?: {mix?: number, roughness?: number[2]}, subsurface?: {falloff?: number[3], radius?: number, strength?: number, transmission?: number}, texture?: asset id, translucency?: number, triplanar?: {grain: integer, offset: number[2], scale: number}, uvOffset?: number[2], uvRotation?: number, uvScale?: number[2], wind?: {bend?: number, flutter?: number, height?: number, origin?: number[3], up?: number[3]}}
- `previous?`: {addressMode?: "repeat" \| "clampToEdge" \| "mirrorRepeat", alphaCutoff?: number, alphaMode?: "opaque" \| "mask" \| "blend", bakedSurface?: boolean, baseColor?: number[4], checker?: boolean, detailNormal?: {scale?: number, strength?: number}, doubleSided?: boolean, edgeWear?: {color: number[3], crisp: number, metallic: number, noiseFrequency: number, roughness: number}, emissive?: number, emissiveColor?: number[3], emissiveStrength?: number, emissiveTexture?: asset id, eye?: {irisColor?: number[3], irisDepth?: number, irisSize?: number, limbalRing?: number, pupilSize?: number, scleraColor?: number[3], veins?: number}, filter?: "linear" \| "nearest", fur?: {flowImage?: object, groom?: object, maskImage?: object}, impostor?: boolean, metallic?: number, metallicRoughnessTexture?: asset id, mipFilter?: "linear" \| "nearest" \| "none", normalScale?: number, normalTexture?: asset id, occlusionStrength?: number, occlusionTexture?: asset id, roughness?: number, shading?: "pbr" \| "blinnPhong", shininess?: number, specular?: number, specularLobes?: {mix?: number, roughness?: number[2]}, subsurface?: {falloff?: number[3], radius?: number, strength?: number, transmission?: number}, texture?: asset id, translucency?: number, triplanar?: {grain: integer, offset: number[2], scale: number}, uvOffset?: number[2], uvRotation?: number, uvScale?: number[2], wind?: {bend?: number, flutter?: number, height?: number, origin?: number[3], up?: number[3]}}
- `reset?`: boolean
- `transient?`: boolean

## materialGraph

### `materialGraph.assign`

**Assign Material Graph** · _undoable_

Sets the MeshRenderer.material of an entity (default: the selected one), and with `children: true` of every MeshRenderer below it (a placed model or prefab), to a .material file. A Decal gets it as its `material` (it paints the graph instead of its texture). Undoable, one step. Mesh build parts use a material through their `material` key instead. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `children?`: boolean
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string

Result:

- `entities`: [entity id]
- `path`: string

### `materialGraph.edit`

**Edit Material Graph** · _undoable_

Changes a .material file's node graph in one undoable step, in this order: optional `preset` restart, `removeNodes`, `addNodes` ({type, id?, ...keys}), `params` ({nodeId: {key: value}}), `connect` ([{from, to}] with to "node.input" or "output.<pbr input>"), `disconnect` (["node.input"]), `output`, `settings`. A material without a graph gets an empty one first. Returns the full graph, the ids of added nodes and warnings. A material graph lives in a .material file's `graph` key: {"nodes": [...], "output": {...}}. A node is {"id", "type", ...keys}; an input key holds a constant (number or [2-4 numbers]) or a link "nodeId" / "nodeId.swizzle" ("tex.rgb", "n.x"); a link may also name a built-in: uv, position, normal, viewDir, vertexColor, time. Sizes convert as in GLSL (a scalar fills a vector). Node types: color, value, vector, uv, position, normal, viewDir, vertexColor, time, texture, triplanar, noise, scrollUV, rotateUV, math, blend, fresnel, combine, remap (see materialGraph.nodes for inputs and settings). `output` maps the PBR inputs baseColor (vec3, default 0.8,0.8,0.8), opacity (float, default 1), normal (vec3, default 0,0,1), metallic (float, default 0), roughness (float, default 0.5), emissive (vec3, default 0,0,0), occlusion (float, default 1); normal is tangent-space, emissive is linear light added after lighting. Colors are linear. Texture settings take a path under Assets/ (image or .proctex) or asset:<id>; up to 5 different textures. The graph compiles into a shader variant for Metal and Vulkan at import; constants are data, so changing one doesn't recompile. Opacity needs alphaMode "blend" (or "mask" with alphaCutoff). Presets: basic, lava, water, hologram, stone, pulse. Undoable (one step; edit.undo reverts it).

Arguments:

- `addNodes?`: [object]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `connect?`: [{from: any, to: string}]
- `disconnect?`: [string]
- `output?`: object
- `params?`: object
- `path?`: string
- `preset?`: string
- `removeNodes?`: [string]
- `settings?`: {addressMode?: string, alphaCutoff?: number, alphaMode?: string, doubleSided?: boolean, filter?: string}

Result:

- `added?`: [string]
- `alphaCutoff`: number
- `alphaMode`: string
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `code?`: string
- `doubleSided`: boolean
- `graph?`: {nodes?: [object], output?: object}
- `path`: string
- `warnings`: [string]

### `materialGraph.get`

**Get Material Graph** · _read-only_, _idempotent_

Reads a .material file's node graph as written, its alpha mode and sidedness, and the graph's problems (unknown nodes, missing links, cycles, missing textures). `code: true` adds the generated shader code.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `code?`: boolean
- `path?`: string

Result:

- `added?`: [string]
- `alphaCutoff`: number
- `alphaMode`: string
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `code?`: string
- `doubleSided`: boolean
- `graph?`: {nodes?: [object], output?: object}
- `path`: string
- `warnings`: [string]

### `materialGraph.new`

**New Material Graph**

Writes a .material file with a node graph in `folder` (default: the Assets root) from a `preset` (default basic) or a whole `graph`, with optional `settings` (alphaMode, alphaCutoff, doubleSided, filter, addressMode), and imports it. Returns the asset, the graph and warnings. Use it on a MeshRenderer (materialGraph.assign) or a mesh build part's `material`. A material graph lives in a .material file's `graph` key: {"nodes": [...], "output": {...}}. A node is {"id", "type", ...keys}; an input key holds a constant (number or [2-4 numbers]) or a link "nodeId" / "nodeId.swizzle" ("tex.rgb", "n.x"); a link may also name a built-in: uv, position, normal, viewDir, vertexColor, time. Sizes convert as in GLSL (a scalar fills a vector). Node types: color, value, vector, uv, position, normal, viewDir, vertexColor, time, texture, triplanar, noise, scrollUV, rotateUV, math, blend, fresnel, combine, remap (see materialGraph.nodes for inputs and settings). `output` maps the PBR inputs baseColor (vec3, default 0.8,0.8,0.8), opacity (float, default 1), normal (vec3, default 0,0,1), metallic (float, default 0), roughness (float, default 0.5), emissive (vec3, default 0,0,0), occlusion (float, default 1); normal is tangent-space, emissive is linear light added after lighting. Colors are linear. Texture settings take a path under Assets/ (image or .proctex) or asset:<id>; up to 5 different textures. The graph compiles into a shader variant for Metal and Vulkan at import; constants are data, so changing one doesn't recompile. Opacity needs alphaMode "blend" (or "mask" with alphaCutoff). Presets: basic, lava, water, hologram, stone, pulse.

Arguments:

- `folder?`: string
- `graph?`: {nodes?: [object], output?: object}
- `name?`: string
- `preset?`: string
- `settings?`: {addressMode?: string, alphaCutoff?: number, alphaMode?: string, doubleSided?: boolean, filter?: string}

Result:

- `added?`: [string]
- `alphaCutoff`: number
- `alphaMode`: string
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `code?`: string
- `doubleSided`: boolean
- `graph?`: {nodes?: [object], output?: object}
- `path`: string
- `warnings`: [string]

### `materialGraph.nodes`

**Material Graph Node Types** · _read-only_, _idempotent_

Lists every material graph node type with its inputs (sizes, defaults), settings and output size, plus the PBR outputs, built-in link names and presets.

Arguments: none.

Result:

- `builtins`: [string]
- `nodes`: [{category: string, inputs: [string], output: string, settings: [string], summary: string, type: string}]
- `outputs`: [string]
- `presets`: [string]

### `materialGraph.open`

**Open in Material Builder** · _idempotent_

Opens a .material file in the editor's Material Builder tab (live preview, node graph canvas, outputs and node form) and brings the tab to the front. Optional preview `shape` (sphere, cube, plane, selected), `light` (studio, sun, rim, dim), `background` (gray, dark, light, sky) and a `node` to select. view.screenshot {source: "panel", panel: "materialBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `background?`: string
- `light?`: string
- `node?`: string
- `path?`: string
- `shape?`: string

Result:

- `path`: string

### `materialGraph.set`

**Set Material Graph** · _undoable_, _idempotent_

Replaces a .material file's whole node graph (`graph` or a `preset`; `clear: true` removes it) and optional `settings`, then reimports it; everything using the material updates. Undoable. For a few changes, materialGraph.edit is shorter. A material graph lives in a .material file's `graph` key: {"nodes": [...], "output": {...}}. A node is {"id", "type", ...keys}; an input key holds a constant (number or [2-4 numbers]) or a link "nodeId" / "nodeId.swizzle" ("tex.rgb", "n.x"); a link may also name a built-in: uv, position, normal, viewDir, vertexColor, time. Sizes convert as in GLSL (a scalar fills a vector). Node types: color, value, vector, uv, position, normal, viewDir, vertexColor, time, texture, triplanar, noise, scrollUV, rotateUV, math, blend, fresnel, combine, remap (see materialGraph.nodes for inputs and settings). `output` maps the PBR inputs baseColor (vec3, default 0.8,0.8,0.8), opacity (float, default 1), normal (vec3, default 0,0,1), metallic (float, default 0), roughness (float, default 0.5), emissive (vec3, default 0,0,0), occlusion (float, default 1); normal is tangent-space, emissive is linear light added after lighting. Colors are linear. Texture settings take a path under Assets/ (image or .proctex) or asset:<id>; up to 5 different textures. The graph compiles into a shader variant for Metal and Vulkan at import; constants are data, so changing one doesn't recompile. Opacity needs alphaMode "blend" (or "mask" with alphaCutoff). Presets: basic, lava, water, hologram, stone, pulse. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `clear?`: boolean
- `graph?`: {nodes?: [object], output?: object}
- `path?`: string
- `preset?`: string
- `settings?`: {addressMode?: string, alphaCutoff?: number, alphaMode?: string, doubleSided?: boolean, filter?: string}

Result:

- `added?`: [string]
- `alphaCutoff`: number
- `alphaMode`: string
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `code?`: string
- `doubleSided`: boolean
- `graph?`: {nodes?: [object], output?: object}
- `path`: string
- `warnings`: [string]

## memory

### `memory.check`

**Check Memory Budgets** · _read-only_, _idempotent_

Estimates what the whole project's assets take (every asset loaded, imported first if needed; textures as the cook compresses them) and checks it against the memory budgets of `platform` (default: every platform in Project.json memory.budgets). Per platform: entries `asset.<kind>`, `gpuMB` / `cpuMB` estimates and `overBudget` (type budgets like asset.texture and per-asset maxAsset.<kind> limits, each with the asset). `ok` false when any is over. The same check as `Editor --memory-check <project>` (exit code 3 when over), for CI.

Arguments:

- `platform?`: string

Result:

- `ok`: boolean
- `platforms`: [{budget: object, cpuMB: number, driverGPUMB?: number, entries: [object], gpuMB: number, measured: boolean, overBudget: [object], platform: string}]

### `memory.get`

**Memory** · _read-only_, _idempotent_

Memory now, by entry in MB (`cpuMB`, `gpuMB`, `count`): `gpu.buffer`, `gpu.texture`, `gpu.renderTarget`, `gpu.transient` (what the backends allocated, measured; the editor's own UI included), `cpu.process` (resident memory; macOS and Linux), `asset.<kind>` (the loaded assets by kind: texture, mesh, animation, prefab, material, audio file sizes; estimated) and systems that register (`cpu.<name>`). `gpuMB` / `cpuMB` are the totals; `overBudget` lists the budgets of `platform` (default this machine's; Project.json memory.budgets, see memory.setBudget) gone over, `budget` the limits in MB. `driverGPUMB`: what Metal says the device allocated.

Arguments:

- `platform?`: string

Result:

- `budget`: object
- `cpuMB`: number
- `driverGPUMB?`: number
- `entries`: [{count?: integer, cpuMB: number, gpuMB: number, id: string}]
- `gpuMB`: number
- `measured`: boolean
- `overBudget`: [{asset?: string, budgetMB: number, key: string, platform: string, usedMB: number}]
- `platform`: string

### `memory.setBudget`

**Set Memory Budget** · _idempotent_

Changes the project's memory budgets (Project.json memory.budgets) for `platform` (macos, windows, linux, web, or default, which every platform starts from): `set` limits in MB by key (`gpu`: all GPU memory; `cpu`: the process; an entry id like `asset.texture`, `asset.mesh`, `gpu.renderTarget`; `maxAsset.<kind>`: one asset of that kind, warned at import), `remove` keys, `clear` the platform first. Returns every platform's budget. Imports warn when an asset goes over; memory.check and `Editor --memory-check` check the whole project.

Arguments:

- `clear?`: boolean
- `platform`: string
- `remove?`: [string]
- `set?`: object

Result:

- `budgets`: object

## meshBuild

### `meshBuild.cage`

**Edit Mesh Build Cage** · _undoable_

Edits a cage part (shape cage) of a .meshbuild file by operations instead of index lists, in one undoable step: `part` names it, `ops` is a list applied in order (all or nothing; a cage on `from` is written out first). Returns each op's result (`points` / `faces` it made or changed, indices after it), the point and face counts, the groups, the cage's box, the model's bounds, triangles and warnings. Ops: select, group, ungroup, extrude, inset, insertLoop, bevel, crease, corner, delete, bridge, move, scale, rotate, relax, flatten, projectTo; selections by points, faces, edges, group, box, sphere, where, plane, facing, nearest, loop, ring, boundary, all or last. Every op's arguments, the selection keys and groups are in meshBuild.docs {topic: "cage"} (with the cage part's own keys): read it first. A finger from a hand's tip face: {"op":"extrude","select":{"group":"Index Base"},"distance":[0.035,0.025,0.02],"scale":[0.95,0.9,0.75],"as":"Index Tip"}. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `ops`: [{about?: number[3], amount?: number, as?: string, at?: number \| [number], axis?: string \| number[3], by?: number \| [number], cuts?: integer, degrees?: number \| [number], depth?: number, direction?: string \| number[3], distance?: number \| [number], edge?: [integer], falloff?: number, individual?: boolean, iterations?: integer, names?: [string], offset?: number[3], on?: boolean, op: string (17 cases), plane?: object, scale?: number \| [number], segments?: integer, select?: string \| [integer] \| object, sharpness?: number, sphere?: object, steps?: integer, strength?: number, to?: number[3], twist?: integer, width?: number, with?: string \| [integer] \| object}]
- `part`: string
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `cageBounds?`: {max: number[3], min: number[3], size: number[3]}
- `faceGroups?`: object
- `faces`: integer
- `ops`: [{faces: [integer], op: string, points: [integer], removedFaces?: integer, removedPoints?: integer, warnings: [string]}]
- `part`: string
- `path`: string
- `pointGroups?`: object
- `points`: integer
- `triangles?`: integer
- `warnings`: [string]

### `meshBuild.compare`

**Compare Mesh Build** · _read-only_, _idempotent_, _deferred_

Compares a .meshbuild model with reference images and says where they differ, so you can fix the shape and compare again. `reference`: one image (a path under the project, e.g. "Assets/Refs/mug.png") for the front view; `references`: {front, right, top, back, left, persp} paths. Images: PNG, JPEG or TGA of the subject seen straight on (orthographic-like: a side photo or drawing; a 3/4 shot only as persp), on a transparent background (alpha) or a plain backdrop (`background` [r,g,b] 0-1; default: the color of the image's border; `tolerance` 0-1, default 0.15); a filled silhouette works best (outline drawings and subjects the color of the backdrop don't). Alignment: the reference's subject box is centered on the model's box horizontally and stands on the model's bottom (top view: centered); its scale comes from `referenceSize` {width (x), height (y), depth (z)} meters when given (so absolute size errors show), else it is fitted to the model's height (`fit`: "width" for its width). Scoring is on the model's exact silhouette (its triangles, rest pose, mirror/repeat copies included). persp: scored against the preview's 3/4 view (yaw about 39°, pitch about 25°: from the front right, above): the reference is fitted on the image (centered, same bottom, the model's height there or `fit` width), with IoU, proportions (width for height) and extra / missing areas by place on the image and part; it counts in the mean. Returns per view `iou` (1 = same silhouette), sizes, `issues` in words (bands where the model is wider / narrower / taller with which edge sticks out, extra and missing areas with their location and the part that draws or is nearest them; first, when the reference fits much better flipped, that the model is built mirrored and which parts to move), `profile` (both silhouettes' widths at six heights: numbers for a lathe profile or loft sections), `parts` (each part's box on the image and its world extent), the summary and `feedback` lines, plus bounds and warnings. Colors (only with the rendered tiles): `colors` per view, each part's mean rendered color against the reference's under it (OKLab ΔE, #rrggbb both, a `suggestion` color to try: the part's color scaled toward the reference, lighting included), and an issue for each part off by ΔE 0.06 or more (darker / lighter, more / less saturated, redder / greener / yellower / bluer; the reference should be a photo or painting in true colors, lit evenly). Image: a row per view; `layout` "overlay" (default: the render with the reference's outline in cyan, and a difference map: gray both, orange model only, blue reference only) or "sideBySide" (the aligned reference first); part boxes and names on both (`partBoxes`: false hides them); a persp row is the 3/4 render with the reference's outline, its difference map and the reference picture. `size`: tile pixels (default 320). The rendered tiles need the editor window; without it (headless) the image has the reference and difference tiles and every shape score, but no colors. Read-only.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `background?`: number[3] — [x, y, z]
- `fit?`: string
- `layout?`: "overlay" \| "sideBySide"
- `partBoxes?`: boolean
- `path?`: string
- `reference?`: string
- `referenceSize?`: {depth?: number, height?: number, width?: number}
- `references?`: {back?: string, front?: string, left?: string, persp?: string, right?: string, top?: string}
- `size?`: integer
- `tolerance?`: number

Result:

- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `feedback`: [string]
- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `rendered`: boolean
- `score?`: number
- `summary`: string
- `views`: [{colors?: [object], image: string, iou?: number, issues: [string], keyedBy?: string, modelSize?: [number], parts: [object], profile?: string, referenceSize?: [number], scale?: string, tiles: object, view: string}]
- `warnings`: [string]

### `meshBuild.docs`

**Mesh Build Docs** · _read-only_, _idempotent_

The mesh build reference by topic (meshBuild.new's description has the core). With no `topic`, lists the topics with a line each; `topic` (a name, a list, or "all") returns their full text. Topics: conventions, shapes, curves, symmetry, relations, sculpt, cage, looks, plants, hardSurface, animation, checks.

Arguments:

- `topic?`: string \| [string] — A topic, a list of them, or "all".

Result:

- `topics`: [{about: string, name: string, text?: string}]

### `meshBuild.edit`

**Edit Mesh Build** · _undoable_

Changes part of a .meshbuild file in one undoable step, in this order: removeParts, addParts, updateParts (name → fields to change; "name" renames), transformParts, removeAnimations, addAnimations, then addMotions / addTracks into `animation`. Edits by pattern and relative moves: an updateParts key may be a glob pattern "Leg*", "* Left" or a list "A, B", and moveBy [x,y,z] m, rotateBy [x,y,z] degrees, scaleBy (number or [x,y,z]) with about (a part or a point; default each part's origin) change parts relative to where they are, in the model's space (a child of a selected part follows it); transformParts [{parts: name, pattern or list, moveBy, rotateBy, scaleBy, about}] does the same as a list. Placed copies update. Returns the part and animation names, `bounds` and warnings (broken references and spatial problems). Parts and animations as in meshBuild.new (its description has the conventions); meshBuild.docs {topic} has the full reference: conventions, shapes, curves, symmetry, relations, sculpt, cage, looks, plants, hardSurface, animation, checks. Undoable (one step; edit.undo reverts it).

Arguments:

- `addAnimations?`: [{autoplay?: boolean, loop?: "once" \| "loop" \| "pingPong", motions?: [object], name?: string, speed?: number, tracks?: [object]}]
- `addMotions?`: [{amount?: number, axis?: "x" \| "y" \| "z", kind?: "spin" \| "bob" \| "swing" \| "pulse" \| "shake", part?: string, period?: number}]
- `addParts?`: [{align?: "left" \| "center" \| "right", along?: number[2], anchors?: object, angle?: number, attach?: string, axis?: "x" \| "y" \| "z", bake?: boolean \| object, bevel?: number, blend?: "add" \| "subtract" \| "intersect", build?: string, cardSize?: number, chamfer?: boolean, closed?: boolean, color?: number[3], cornerPoints?: [integer], count?: integer, creases?: [[number]], decal?: object, deform?: [object], density?: number, depth?: number, eye?: object, faceGroups?: object, faces?: [[integer]], font?: string, from?: "box" \| "sphere" \| "cylinder" \| "plane", glow?: number[3], glowStrength?: number, grain?: "x" \| "y" \| "z", groom?: string, height?: number, holes?: [[number[2]]], levels?: integer, lineSpacing?: number, look?: string, lookScale?: number, material?: string, metallic?: number, mirror?: "x" \| "y" \| "z" \| ["x" \| "y" \| "z"], name?: string, noise?: object, on?: [string], opacity?: number, open?: boolean, overrides?: object, paint?: [object], parent?: string, path?: [number[3]], physicsMaterial?: string, pointGroups?: object, points?: [number[3]], position?: number[3], profile?: [number[2]], radii?: [number], radius?: number, repeat?: object, resolution?: integer, ribbon?: number, rotation?: number[3], roughness?: number, sections?: [object], seed?: integer, segments?: integer, shape?: string (22 cases), simplify?: boolean \| object, size?: number[3], skin?: object, smooth?: number, straight?: boolean, subdivide?: integer, text?: string, texture?: string, textureScale?: number[2], thickness?: number, twist?: number, up?: number[3], wall?: number, wear?: number, weld?: boolean, worldUV?: boolean}]
- `addTracks?`: [{interpolation?: "linear" \| "step" \| "hermite", keys?: [object], part?: string, property?: "position" \| "rotation" \| "scale"}]
- `animation?`: string
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `removeAnimations?`: [string]
- `removeParts?`: [string]
- `transformParts?`: [{about?: string \| number[3], moveBy?: number[3], parts: string \| [string], rotateBy?: number[3], scaleBy?: number \| number[3]}]
- `updateParts?`: object

Result:

- `animations`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attached?`: [{normal: number[3], part: string, point: number[3], position: number[3], rotation?: number[3], to: string}]
- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `copies?`: [string]
- `entities?`: [entity id]
- `includes?`: object
- `lodDistances?`: [number]
- `lodTriangles?`: [integer]
- `parts`: [string]
- `path`: string
- `patterns?`: [{count: integer, kind: string, part: string, spacing: number}]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `triangles?`: integer
- `warnings`: [string]

### `meshBuild.examples`

**Mesh Build Examples** · _read-only_, _idempotent_

Small, correct mesh builds to learn from or start with (pass one's `build` to meshBuild.new; keys at their defaults are left out). Each stands on y=0, faces -Z and gives no warnings. With no arguments, lists every example's name, a line on what it shows and its `techniques` (no builds, so browsing is cheap); `name` returns that one with its build and full notes; `technique` returns the builds showing it (shapes, curves, symmetry, relations, sculpt, cage, looks, plants, hardSurface, animation: the meshBuild.docs topics of the same names); `builds`: true returns every build (large).

Arguments:

- `builds?`: boolean
- `name?`: string
- `technique?`: string

Result:

- `examples`: [{about: string, build?: any, name: string, techniques: [string]}]

### `meshBuild.get`

**Get Mesh Build** · _read-only_, _idempotent_

Reads a .meshbuild file: its parts and animations (every field, defaults included), the prefab to place, warnings (broken references; floating, buried, hidden or out-of-scale parts; a model not standing on y=0) and `bounds`: overall size, min, max and base height plus every part's world box (rest pose, meters).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `build`: {animations?: [object], ao?: boolean, impostor?: string, lod?: boolean, lodDistances?: [number], parts?: [object], wind?: number}
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `meshBuild.new`

**New Mesh Build**

Writes a .meshbuild file in `folder` (default: the Assets root) and imports it as a model (a prefab of its parts, one mesh and material per part), optionally placing it in the scene (`place`, at `position`; undoable). Returns the asset, its prefab, the part names, `bounds` and warnings. Edit it later with meshBuild.edit (small changes) or meshBuild.set (whole contents); placed copies update. A mesh build is a model made of `parts` (and optional `animations`); every key is optional. Conventions: meters; +Y is up, the model's front faces -Z (the engine's forward), +X is its right. The origin is the model's base center: it stands on y=0, so a 1 m box on the ground has position [0,0.5,0]. A part's position is its center in the parent's space; rotation [x,y,z] degrees turns it about X, then Y, then Z (fixed axes), and children inherit it. Cylinders, cones, capsules and tubes run along Y: a wheel on an axle along X (a vehicle facing -Z) needs rotation [0,0,90], one on an axle along Z [90,0,0]. Real sizes: person 1.8 m, door 2 x 0.9 m, table top 0.75 m high, chair seat 0.45 m, car about 4.5 x 1.5 x 1.8 m (long, high, wide). Shapes: group|box|sphere|hemisphere|cylinder|cone|capsule|torus|tube|plane|wedge|pyramid|lathe|extrude|sculpt|sweep|loft|foliage|cage|include|text|decal (a group has no mesh: a pivot for children). Most-used part keys: name, shape, parent, position, rotation, size, segments, color [r,g,b] 0-1, look, wear, roughness, metallic, glow, bevel, mirror, repeat, profile (lathe/extrude), path (sweep), sections (loft), blend/smooth (sculpt children), attach. Workflow: build, look at it with meshBuild.preview and measure it with meshBuild.query (raycasts, surface points, sections, gaps on the real surface), fix the result's warnings, repeat; meshBuild.compare scores it against reference images; meshBuild.examples {technique} has correct builds to copy. The full reference is in meshBuild.docs {topic} (several: {topic: ["sculpt", "looks"]}); read the topics you use before building: conventions (every basic part key, units, axes, real sizes); shapes (primitives, bevel, lathe and extrude with their options); curves (sweep, loft, twist, deformers); symmetry (mirror, repeat rows and rings); relations (attach, anchors, repeat along/on, include, pattern and relative edits); sculpt (smooth blends, subtracts, noise, per-child looks, simplify, bake); cage (subdivision cages and the meshBuild.cage ops); looks (surface looks, wear, ao, skin, lips, eyes, paint); plants (foliage, ribbons, wind, detail levels, impostors); hardSurface (exact cuts, text, decals); animation (motions and keyframe tracks); checks (results and warnings, the loop, preview, query, compare).

Arguments:

- `build?`: {animations?: [object], ao?: boolean, impostor?: string, lod?: boolean, lodDistances?: [number], parts?: [object], wind?: number}
- `folder?`: string
- `name?`: string
- `place?`: boolean
- `position?`: number[3] — [x, y, z]

Result:

- `animations`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attached?`: [{normal: number[3], part: string, point: number[3], position: number[3], rotation?: number[3], to: string}]
- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `copies?`: [string]
- `entities?`: [entity id]
- `includes?`: object
- `lodDistances?`: [number]
- `lodTriangles?`: [integer]
- `parts`: [string]
- `path`: string
- `patterns?`: [{count: integer, kind: string, part: string, spacing: number}]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `triangles?`: integer
- `warnings`: [string]

### `meshBuild.open`

**Open in Mesh Builder** · _idempotent_

Opens a .meshbuild file in the editor's Mesh Builder tab (a viewport showing just the model, with gizmos to place parts, live animation preview and the parts form) and brings the tab to the front. view.screenshot {source: "panel", panel: "meshBuilder"} shows it. The first open frames the model; opening a file again (also after another one) keeps the view it was left with. meshBuild.viewCamera sets the view's camera.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `meshBuild.preview`

**Preview Mesh Build** · _read-only_, _idempotent_, _deferred_

Returns one PNG of a .meshbuild model from fixed angles, tiled: by default front (camera at -Z, the model's front; +X is on the image's left), right (from +X), top (front up) and a 3/4 perspective; `views` picks and orders them (also back, left). Front / right / top are orthographic, each auto-framed with a ground grid (spacing in the caption; red line z=0, blue x=0) and a white ground line at y=0. `size`: tile pixels (default 384). `labels`: part names at their centers. `highlight`: part names to outline (a sculpt child outlines the surface it owns: its look's mesh). `animation` + `time`: pose that animation at `time` seconds. `environment`: what lights the model, "studio" (default: a neutral gray photo studio with a soft key light above front right, a fill and rims, and softboxes that metals reflect), "outdoor" (the procedural sky and sun) or "flat" (plain ambient light and the key, nothing to reflect). Close-ups: `focus` frames a part (its name; a sculpt child frames its sculpt's surface) or a point [x,y,z] (a 30 cm box around it) instead of the whole model; `zoom` magnifies every view (2 = half the size); `parts` draws only those parts and their children (the rest neither shows nor casts shadows); `yaw` (degrees around: 0 looks at the front from -Z, 90 from the right +X, 180 the back), `pitch` (degrees above; negative from below) and `distance` (m from the focus) place the perspective camera, and when any of them is given without `views` the picture is that one view. Face at 3/4: {focus: "Head", yaw: 35, pitch: 5}. Diagnostics: `mode` "shaded" (default), "wireframe" (every triangle edge over the faces), "normals" (faces colored by world normal, x red, y green, z blue; back faces magenta: inside-out or open parts), "xray" (every part see-through in its own color: parts hidden inside others show) or "density" (triangles per m², log scale, blue sparse to red dense, range in the caption); `section` {axis: x|y|z, at (m), keep: "below"|"above" (default: the side away from the view facing the cut)} cuts the model and draws the inside seen through the cut hatched (a solid part's cut is filled, a hollow one shows its wall), defaults the views to the one facing the cut plus the 3/4, and returns each part's outline and size there (`section`, as meshBuild.query). Also returns a summary (size in m, part count), the bounds and the same warnings as meshBuild.get. Read-only: the model is shown in a world of its own, not the scene. Shaded pictures need the editor window (the GPU, after a few frames); the diagnostic modes and sections are drawn on the CPU (flat shading, no textures), and without a window (headless) so is the shaded picture (`renderer` says which).

Arguments:

- `animation?`: string
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `distance?`: number
- `environment?`: "studio" \| "outdoor" \| "flat"
- `focus?`: string \| number[3] — A part name (its box) or a point [x, y, z] in meters (model space).
- `highlight?`: [string]
- `labels?`: boolean
- `mode?`: "shaded" \| "wireframe" \| "normals" \| "xray" \| "density"
- `parts?`: [string]
- `path?`: string
- `pitch?`: number
- `section?`: {at: number, axis: "x" \| "y" \| "z", keep?: string}
- `size?`: integer
- `time?`: number
- `views?`: ["front" \| "right" \| "top" \| "threeQuarter" \| "back" \| "left"]
- `yaw?`: number
- `zoom?`: number

Result:

- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `mode?`: "shaded" \| "wireframe" \| "normals" \| "xray" \| "density"
- `renderer?`: string
- `section?`: {at: number, axes: [string], axis: "x" \| "y" \| "z", max?: [number], min?: [number], parts: [object], size?: [number]}
- `summary`: string
- `views`: ["front" \| "right" \| "top" \| "threeQuarter" \| "back" \| "left"]
- `warnings`: [string]

### `meshBuild.query`

**Query Mesh Build** · _read-only_, _idempotent_

Answers questions about a .meshbuild model's actual geometry (each part's mesh placed through the parent chain, rest pose, mirror/repeat copies included, a sculpt as one mesh; meters, rounded to mm), so you can place things on its real surface and check proportions without guessing from boxes. Any of: `raycast` {origin, direction, parts?}: where the ray crosses the parts, nearest first (point, outward normal, `local`: the point in the part's own space, part, distance, entering). `surfacePoint` {part, near: [x,y,z]}: the closest point of that part's surface (a cage's surface lies inside its points: use this to put paint spots or attached parts on it); or {part, from: "front"|"back"|"left"|"right"|"top"|"bottom" or a direction [x,y,z] toward the eye, at: [u,v] (0-1 across the part's box on the two world axes across the view as seen, as attach's `at`: [x,y] from front/back, [z,y] from a side, [x,z] from top/bottom; default the middle) or near (the line of sight passes through it)}: the first point of the part seen from there (other parts don't block it); each gives the point, its normal and `local` (in the part's own space: use it as a paint spot's center); `surfacePoints`: a list of those. `section` {axis: x|y|z, at, parts?}: each part's outline in that plane (simplified polylines on the plane's two axes, with areas) and its size there: numbers for proportions, a lathe profile, a loft section. `measure` {a, b}: the gap between two parts' surfaces and the closest points, or, where they cross, how deep one sinks into the other and the share of each inside the other. Parts are named as in meshBuild.get (a sculpt child names its sculpt). Also returns a one-line summary per answer. Read-only; works without the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `measure?`: {a: string, b: string}
- `path?`: string
- `raycast?`: {direction: number[3], origin: number[3], parts?: [string]}
- `section?`: {at: number, axis: "x" \| "y" \| "z", parts?: [string]}
- `surfacePoint?`: {at?: [number], from?: "front" \| "back" \| "left" \| "right" \| "top" \| "bottom" \| number[3], near?: number[3], part: string}
- `surfacePoints?`: [{at?: [number], from?: "front" \| "back" \| "left" \| "right" \| "top" \| "bottom" \| number[3], near?: number[3], part: string}]

Result:

- `measure?`: {a: string, b: string, crossing: boolean, deepest?: string, depth?: number, distance: number, insideA?: number, insideB?: number, pointA: number[3], pointB: number[3]}
- `path`: string
- `raycast?`: {hits: [object], more?: integer}
- `section?`: {at: number, axes: [string], axis: "x" \| "y" \| "z", max?: [number], min?: [number], parts: [object], size?: [number]}
- `summary`: [string]
- `surfacePoints?`: [{hit?: object, note: string, part: string}]

### `meshBuild.set`

**Set Mesh Build** · _undoable_, _idempotent_

Replaces a .meshbuild file's whole contents and reimports it; placed copies update. Undoable. For a few changes, meshBuild.edit is shorter. Parts and animations as in meshBuild.new (its description has the conventions); meshBuild.docs {topic} has the full reference: conventions, shapes, curves, symmetry, relations, sculpt, cage, looks, plants, hardSurface, animation, checks. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `build`: {animations?: [object], ao?: boolean, impostor?: string, lod?: boolean, lodDistances?: [number], parts?: [object], wind?: number}
- `path?`: string

Result:

- `animations`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attached?`: [{normal: number[3], part: string, point: number[3], position: number[3], rotation?: number[3], to: string}]
- `bounds?`: {base: number, max: number[3], min: number[3], parts?: [object], size: number[3]}
- `copies?`: [string]
- `entities?`: [entity id]
- `includes?`: object
- `lodDistances?`: [number]
- `lodTriangles?`: [integer]
- `parts`: [string]
- `path`: string
- `patterns?`: [{count: integer, kind: string, part: string, spacing: number}]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `triangles?`: integer
- `warnings`: [string]

### `meshBuild.viewCamera`

**Set Mesh Builder Camera** · _idempotent_

Sets the Mesh Builder tab's view camera absolutely, in meshBuild.preview's terms: `yaw` degrees around the model (0 looks at its front from -Z, 90 from its right +X, 180 the back), `pitch` degrees above (negative from below), `distance` meters from the pivot, `focus` a part name (the pivot on its center, framed to fit unless `distance` is given) or a point [x, y, z]. What isn't given stays; no arguments just returns the camera. `path` / `asset` opens that file first (as meshBuild.open). Each file keeps its own view: opening a file again (also after another one) brings back the camera it was left with; the first open frames the model. Returns the camera (yaw, pitch, distance, pivot, eye). Then view.screenshot {source: "panel", panel: "meshBuilder"} shows it. Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `distance?`: number
- `focus?`: string \| number[3] — A part name (its box) or a point [x, y, z] in meters (model space).
- `path?`: string
- `pitch?`: number
- `yaw?`: number

Result:

- `distance`: number
- `eye`: number[3] — [x, y, z]
- `path`: string
- `pitch`: number
- `pivot`: number[3] — [x, y, z]
- `yaw`: number

## mob

### `mob.get`

**Get Mob** · _read-only_, _idempotent_

An MMO mob's settings (MobBehavior) and, while playing, its state: mode (idle, fighting, fleeing, evading, dead), home and distance from it, why it evades, level, threat victim and table size, and its recent events. With `unit`: its aggro radius against that unit (scaled by level difference), the distance, the reaction (only hostile units are pulled) and whether it would pull it now (in range, in sight).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `unit?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `aggroRadius?`: number
- `behavior`: {aggressive?: boolean, aggroMax?: number, aggroMin?: number, aggroOnNPCs?: boolean, aggroPerLevel?: number, aggroRadius?: number, assistRadius?: number, evadeSpeed?: number, evadeTimeout?: number, fleeChance?: number, fleeHealth?: number, fleeHelpRadius?: number, fleeTime?: number, group?: string, leashDistance?: number, leashTime?: number, level?: integer, lineOfSight?: boolean, patrolPath?: string, patrolWait?: number, usePerception?: boolean}
- `distanceFromHome?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `evadeReason?`: string
- `events`: [string]
- `home?`: number[3] — [x, y, z]
- `level?`: integer
- `mode?`: "idle" \| "fighting" \| "fleeing" \| "evading" \| "dead"
- `name`: string
- `threatCount`: integer
- `unitDistance?`: number
- `unitReaction?`: "hostile" \| "neutral" \| "friendly"
- `victim?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `wouldPull?`: boolean

## music

### `music.edit`

**Edit Music** · _undoable_

Changes a .music file in one undoable step, in this order: song settings (key, scale, tempo, timeSignature, swing, seed), `sections` (by name: change bars / progression / chordBeats / key / scale, `rename`, `remove`; a new name adds one at `index`), `arrangement`, `tracks` (by name: instrument, synth tweaks (merged), pattern, volume, pan, reverb, delay, octave, snapToScale, mute, `rename`, `remove`; a new name adds one), `parts` (one track in one section: pattern there ({"kind": "inherit"} restores the track's), mute, replace, and explicit notes: `clear`, `remove` indices, `removeAt` [{start, pitch?}], `add` [{pitch or degree, start, length, velocity}]), then `randomize` {track, seed} (new instrument and style for its role), `mutate` {track, amount, seed, notes} (nudge its sound, rate and style; with notes: true also move some melody notes a scale step), `fillMelody` {track, section?, density, style, seed} (write a melody that fits the chords as explicit notes), and last `changes` (top-level fields). Edits that name a missing section or track are skipped with a warning. Returns the song, its sections with chords spelled out, and warnings. Progression syntax: see music.new. Undoable (one step; edit.undo reverts it).

Arguments:

- `arrangement?`: [string]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `fillMelody?`: {amount?: number, density?: number, notes?: boolean, section?: string, seed?: integer, style?: string, track: string}
- `key?`: string
- `mutate?`: {amount?: number, density?: number, notes?: boolean, section?: string, seed?: integer, style?: string, track: string}
- `parts?`: [{add?: [object], clear?: boolean, mute?: boolean, pattern?: object, remove?: [integer], removeAt?: [object], replace?: boolean, section: string, track: string}]
- `path?`: string
- `randomize?`: {amount?: number, density?: number, notes?: boolean, section?: string, seed?: integer, style?: string, track: string}
- `scale?`: "major" \| "naturalMinor" \| "harmonicMinor" \| "melodicMinor" \| "dorian" \| "phrygian" \| "lydian" \| "mixolydian" \| "locrian" \| "pentatonicMajor" \| "pentatonicMinor" \| "blues"
- `sections?`: [{bars?: integer, chordBeats?: number, index?: integer, key?: string, name: string, progression?: string, remove?: boolean, rename?: string, scale?: string (12 cases)}]
- `seed?`: integer
- `swing?`: number
- `tempo?`: number
- `timeSignature?`: [integer]
- `tracks?`: [{delay?: number, instrument?: string, mute?: boolean, name: string, octave?: integer, pan?: number, pattern?: object, remove?: boolean, rename?: string, reverb?: number, samples?: object, snapToScale?: boolean, synth?: object, volume?: number}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.exportMidi`

**Export MIDI** · _idempotent_

Writes a .music song as a Standard MIDI File (type 1, 480 ticks per quarter) for a DAW or notation program: a conductor track with tempo, time signature, key signature and a marker naming each section where it starts, then one track per music track with every note the song plays (pattern notes and explicit notes, the whole arrangement, swing applied unless swing: false), a General MIDI program chosen from the synth preset (lead 82 saw lead, softLead 74 flute, pad 89, bass 39, subBass 40, pluck 25 nylon guitar, bell 10 glockenspiel, keys 5 electric piano, strings 49, organ 17, chip leads 81 / 80), drum kits on channel 10 with General MIDI drum notes (drums808 as kit 26, the GS TR-808), velocities, and volume / pan / reverb as controllers 7 / 10 / 91. `section` writes one section once. Default file: next to the song with .mid. Synth sounds, effects and the mix beyond volume and pan don't carry over.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `file?`: string
- `path?`: string
- `section?`: string
- `swing?`: boolean

Result:

- `bytes`: integer
- `file`: string
- `notes`: integer
- `path?`: string
- `tracks`: integer
- `warnings`: [string]

### `music.exportWav`

**Export WAV** · _idempotent_

Renders a .music song to a stereo WAV file: the whole song or one `section`, played `loops` times (repeats carry ringing notes and the reverb across the seam, like the looping music), then `tail` seconds for the last notes and the reverb to die away; 16-bit (pcm16, default) or 32-bit float (float32), at `sampleRate` (default the song's). Default file: next to the song with .wav (inside Assets/ it imports as an audio clip). The render runs before the call returns (a release build renders a 3-minute song in 1-2 s; debug builds are much slower); the Music Builder's Export WAV… renders in the background with progress instead.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `file?`: string
- `format?`: "pcm16" \| "float32"
- `loops?`: integer
- `path?`: string
- `sampleRate?`: integer
- `section?`: string
- `tail?`: number

Result:

- `bytes`: integer
- `file`: string
- `format`: "pcm16" \| "float32"
- `frames`: integer
- `path?`: string
- `peak`: number
- `sampleRate`: integer
- `seconds`: number

### `music.generate`

**Generate Music** · _undoable_

Replaces a .music file with a newly generated song (one undoable step): mood (happy, sad, tense, epic, calm, mysterious; default the file's), genre (chiptune, rock, pop, electronic, ambient, orchestral, lofi, dungeon, battle; default the file's), seed (default the file's + 1) and optional key / scale / tempo; `sampled: true` plays the tracks that suit them with built-in sampled instruments chosen for the genre and mood (see music.new and music.instruments; their samples are copied into Assets/Instruments/). The result is ordinary editable JSON: key, tempo, sections with progressions, arrangement, instruments, a melody written as notes (chord tones on strong beats, stepwise motion, repeated phrases, cadences), bass and drums. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `genre?`: "chiptune" \| "rock" \| "pop" \| "electronic" \| "ambient" \| "orchestral" \| "lofi" \| "dungeon" \| "battle"
- `key?`: string
- `mood?`: "happy" \| "sad" \| "tense" \| "epic" \| "calm" \| "mysterious"
- `path?`: string
- `sampled?`: boolean
- `scale?`: "major" \| "naturalMinor" \| "harmonicMinor" \| "melodicMinor" \| "dorian" \| "phrygian" \| "lydian" \| "mixolydian" \| "locrian" \| "pentatonicMajor" \| "pentatonicMinor" \| "blues"
- `seed?`: integer
- `tempo?`: number

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.get`

**Get Music** · _read-only_, _idempotent_

Reads a .music file: the whole song, each section's chords spelled out ("V7/ii" -> "A C# E G"), notes per track per section, where each section plays, the duration and warnings (bad Roman numerals, notes out of range, unknown instruments or styles).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.importMidi`

**Import MIDI**

Converts a Standard MIDI File (type 0 or 1) into a new .music song in `folder` and returns it with warnings for what couldn't be carried over. The first tempo, time signature and key signature become the song's (no key signature: the key is found from the notes; later tempo or meter changes are reported, not followed). Every track (and every channel of a type 0 file) with notes becomes a track of explicit notes with pattern none: General MIDI program -> the closest synth preset, channel 10 -> a drum track with drum names (kick, snare, closedHat…), controllers 7 / 10 / 91 -> volume / pan / reverb, the sustain pedal lengthens notes. Notes snap to `quantize` (default 16ths); steady swing is found and stored as the song's swing. Sections are cut at the file's markers, else every `barsPerSection` bars, and a section whose notes repeat an earlier one is reused in the arrangement. Each section gets a Roman-numeral progression guessed from its notes (best effort, informational: the tracks play notes, not patterns). Files written by music.exportMidi read back with their sections, progressions, instruments and key. Pitch bends, aftertouch, system exclusive and other controllers are skipped.

Arguments:

- `barsPerSection?`: integer
- `detectChords?`: boolean
- `detectSwing?`: boolean
- `file`: string
- `folder?`: string
- `mergeRepeats?`: boolean
- `name?`: string
- `open?`: boolean
- `quantize?`: integer
- `useMarkers?`: boolean

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.importSfz`

**Import SFZ** · _undoable_

Imports an SFZ instrument (`sfz` / `sfzPath`: an .sfz under Assets/ or an absolute path on disk) as a track's sampled instrument in a song (`asset` or `path`, `track`; the track is added if missing) in one undoable step. The samples it plays are copied into `folder` (default the song's folder + the SFZ's name; cut ones are written as WAV), so the project stays self-contained. Read: <control> (default_path, note_offset, octave_offset), <global> / <master> / <group> / <region> inheritance, #define $VARS, #include; opcodes sample, lokey / hikey / key (numbers or names like c4, f#3), lovel / hivel, pitch_keycenter, pitch_keytrack, tune, transpose, volume, pan, loop_mode / loop_start / loop_end (and loopmode / loopstart / loopend; a WAV's own loop is used otherwise), offset / end, ampeg_attack / hold / decay / sustain / release. Round robins (seq_length / seq_position) become a zone's `roundRobin` takes, played in turn; random layers (lorand / hirand) do too (played in turn, not at random: a warning). On a drum track each velocity range of a drum becomes one of its `layers`. Release-trigger regions are skipped (a warning); other opcodes are listed in `unsupported`. Samples: WAV, Ogg Vorbis or MP3 (FLAC isn't decoded: a warning). `drums` (default when the track is a drum track) maps regions to drums by General MIDI drum note (36 kick, 38 snare, 42 closed hat, 44 pedal hat, 46 open hat, 49 crash, 51 ride…). Undo restores the song; the copied files stay. A track's `samples` plays recorded sounds instead of its synth preset (the preset still plays when a sample is missing): {zones: [{sample (a WAV, Ogg, MP3 or .sfx path under Assets/), root (note the recording plays, default C4), low / high (note range, default all), velocityLow / velocityHigh (0-127), loop (default on when loopStart or loopEnd is set), loopStart / loopEnd (frames), loopUntilRelease, tune (cents), gain (dB), pan, attack, hold, decay, sustain, release, roundRobin}]} (a zone can be just its path; one sample with a root plays across the whole keyboard; roundRobin: more takes of the zone, as paths or zones, played in turn so repeated notes don't sound identical: unset settings come from the zone); on a drum track {drums: {kick: "Sounds/kick.wav", snare: {sample, gain, tune, roundRobin, layers}, …}} (drums: kick, snare, clap, closedHat, openHat, pedalHat, lowTom, midTom, highTom, crash, ride, rim; layers: more zones for the drum with their own velocityLow / velocityHigh, a hit plays the one its velocity falls in; drums without a sample use the synth kit). The track's `synth` tweaks (attack, decay, sustain, release, cutoff, resonance, filter envelope, vibrato, volume, octave) play on top. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `drums?`: boolean
- `folder?`: string
- `path?`: string
- `sfz?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `sfzPath?`: string
- `track?`: string

Result:

- `files`: [string]
- `music`: {asset: asset id, bars: integer, build: {arrangement?: [string], genre?: string, key?: string, master?: object, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}, clip: asset id, duration: number, path: string, played?: boolean, sections: [object], warnings: [string]}
- `unsupported`: [string]
- `warnings`: [string]
- `zones`: integer

### `music.importSoundFont`

**Import SoundFont** · _undoable_

Lists the presets of a SoundFont 2 (.sf2) file in the project (`soundFont` or `soundFontPath`), or, with a song (`asset` or `path`) and `track`, imports one preset (`preset` name, or `bank` + `program`; default the first) as that track's sampled instrument in one undoable step: each sample is written as a WAV file (stereo pairs as one stereo file) in `folder` and the track's `samples` gets a zone per key zone with root key, key and velocity ranges, loop points and mode, tuning, attenuation as gain, pan and the volume envelope. Not imported: modulators, the filter, LFOs, the modulation envelope, exclusive classes, key-scaled envelopes and scale tuning (listed in `unsupported`). Undo restores the song; the WAV files stay. A track's `samples` plays recorded sounds instead of its synth preset (the preset still plays when a sample is missing): {zones: [{sample (a WAV, Ogg, MP3 or .sfx path under Assets/), root (note the recording plays, default C4), low / high (note range, default all), velocityLow / velocityHigh (0-127), loop (default on when loopStart or loopEnd is set), loopStart / loopEnd (frames), loopUntilRelease, tune (cents), gain (dB), pan, attack, hold, decay, sustain, release, roundRobin}]} (a zone can be just its path; one sample with a root plays across the whole keyboard; roundRobin: more takes of the zone, as paths or zones, played in turn so repeated notes don't sound identical: unset settings come from the zone); on a drum track {drums: {kick: "Sounds/kick.wav", snare: {sample, gain, tune, roundRobin, layers}, …}} (drums: kick, snare, clap, closedHat, openHat, pedalHat, lowTom, midTom, highTom, crash, ride, rim; layers: more zones for the drum with their own velocityLow / velocityHigh, a hit plays the one its velocity falls in; drums without a sample use the synth kit). The track's `synth` tweaks (attack, decay, sustain, release, cutoff, resonance, filter envelope, vibrato, volume, octave) play on top. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `bank?`: integer
- `folder?`: string
- `path?`: string
- `preset?`: string
- `program?`: integer
- `soundFont?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `soundFontPath?`: string
- `track?`: string

Result:

- `files?`: [string]
- `imported?`: {bank: integer, index: integer, name: string, program: integer, zoneCount?: integer}
- `music?`: {asset: asset id, bars: integer, build: {arrangement?: [string], genre?: string, key?: string, master?: object, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}, clip: asset id, duration: number, path: string, played?: boolean, sections: [object], warnings: [string]}
- `presets`: [{bank: integer, index: integer, name: string, program: integer, zoneCount?: integer}]
- `unsupported?`: [string]

### `music.instruments`

**Built-in Instruments**

Lists the built-in sampled instruments (CC0 / public domain; sources in the editor's Instruments/LICENSE.md), by category: Keys (grand piano, electric piano, harpsichord, church organ), Strings (strings, pizzicato strings, solo violin, cello, contrabass, upright bass, harp), Brass (trumpet, trombone, French horn, tuba, brass section), Woodwinds (flute, clarinet, oboe, bassoon, tenor sax, recorder, harmonica), Guitars & Bass (acoustic, nylon, clean electric and overdrive guitars, electric bass), Choir (choir aahs), Percussion (glockenspiel, marimba, vibraphone, xylophone, tubular bells, timpani, a hand percussion kit), Drums (rock kit with round robins, epic percussion with timpani, orchestral drum kit) and World/FX (kalimba, steel drum, ukulele, accordion). Put one on a track with music.useInstrument (it copies the samples into Assets/Instruments/<name>/), or generate a song that uses them with music.new / music.generate `sampled: true`.

Arguments: none.

Result:

- `instruments`: [{category: string, drums: boolean, id: string, kind: string, name: string, program?: integer, range?: string, samples: integer, source: string, title: string}]

### `music.new`

**New Music**

Writes a .music file in `folder` (default: the Assets root): a whole generated song (key, tempo, sections with chord progressions, arrangement, bass, chords, arpeggio, a melody written as notes, drums) from `mood`, `genre` and `seed` (defaults happy, pop, 1; the same seed gives the same song), with optional key / scale / tempo overrides; or `build`. With `sampled: true` the tracks that suit them play built-in sampled instruments chosen for the genre and mood (rock / pop: rock kit, electric bass, guitars; lofi: piano, electric bass, a soft rock kit; dungeon / mysterious: choir, cello, bells, harp; battle / epic: brass section, choir, epic percussion with timpani; calm: acoustic guitar, flute, harp, vibraphone; orchestral: strings, piano, horn…; see music.instruments), whose samples are copied into Assets/Instruments/. It imports as an audio file, so AssetDatabase.play loops it on the music bus and an AudioEmitter's `clip` can point at it. Returns the song, its sections with their chords spelled out, duration and warnings. Change it with music.edit, hear it with music.play. A .music file is a song (every key optional): key (root note name: C, F#, Bb), scale (major, naturalMinor, harmonicMinor, melodicMinor, dorian, phrygian, lydian, mixolydian, locrian, pentatonicMajor, pentatonicMinor, blues), tempo (BPM), timeSignature [beats per bar, beat unit], swing 0-1, seed, sections (each: name (intro, verse, preChorus, chorus, bridge, outro or any), bars, progression in Roman numerals, chordBeats (beats per chord without a length, default one bar), optional key/scale change, tracks {trackName: {pattern, notes, replace, mute}}), arrangement (section names in play order; empty plays each once), tracks (each: name, instrument, synth (tweaks: wave, wave2, mix2, semitones2, detune, unison, spread, pulseWidth, fm, fmRatio, fmDecay, attack, decay, sustain, release, cutoff, resonance, filterEnv, filterAttack, filterDecay, filterSustain, keyTrack, vibrato, vibratoRate, vibratoDelay, volume, reverb, octave), pattern {kind, style, rate (beats per note), octave, velocity, fill, density, seed}, volume 0-1, pan -1..1, reverb 0-1, delay 0-1, octave, snapToScale, mute, samples (recorded sounds instead of the synth: see music.importSoundFont)), master {volume, reverbSize, reverbMix, delayBeats, delayFeedback, delayMix}. Progressions: case sets the triad (I major, i minor), ° or dim, + or aug, ø half-diminished; 7 (dominant on a major numeral), maj7, 9, sus2, sus4, add9; inversions 6, 64, 65, 43, 42 or /3 /5 /7; borrowed chords with b or # count from the major scale (bVII, bVI, bIII, iv); secondary chords V/V, V7/ii, vii°/V; a length in beats after a colon (IV:2); % repeats. Pattern kinds and styles: bass (root, rootFifth, walking, octave, pulse, sustained), chords (block, strum, stabs, offbeat, pad), arpeggio (up, down, upDown, random), melody (lyrical, busy, sparse), drums (rock, fourOnFloor, halfTime, shuffle, breakbeat, march, waltz, sparse, chip; with fills at section ends), none. Notes (a section track's explicit notes): pitch ("C4", "F#3"; on drum tracks a drum: kick, snare, clap, closedHat, openHat, pedalHat, lowTom, midTom, highTom, crash, ride, rim) or degree (1 = the key's root) with octave, start (beats from the section's start), length (beats), velocity 0-1. Instruments: lead, softLead, pad, bass, subBass, pluck, bell, keys, strings, organ, chipSquare, chipPulse, chipTriangle; drum kits drums, drums808, chipDrums. The file plays anywhere an audio file does (looped on the music bus by AssetDatabase.play, or an AudioEmitter's clip); it is rendered by a built-in synth as it streams.

Arguments:

- `build?`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `folder?`: string
- `genre?`: "chiptune" \| "rock" \| "pop" \| "electronic" \| "ambient" \| "orchestral" \| "lofi" \| "dungeon" \| "battle"
- `key?`: string
- `mood?`: "happy" \| "sad" \| "tense" \| "epic" \| "calm" \| "mysterious"
- `name?`: string
- `sampled?`: boolean
- `scale?`: "major" \| "naturalMinor" \| "harmonicMinor" \| "melodicMinor" \| "dorian" \| "phrygian" \| "lydian" \| "mixolydian" \| "locrian" \| "pentatonicMajor" \| "pentatonicMinor" \| "blues"
- `seed?`: integer
- `tempo?`: number

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.open`

**Open in Music Builder** · _idempotent_

Opens a .music file in the editor's Music Builder tab (arrangement timeline, piano roll, song and section forms, Play / Generate / Randomize / Mutate) and brings the tab to the front. view.screenshot {source: "panel", panel: "musicBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `music.play`

**Play Music** · _read-only_

Plays a .music file through the editor's audio output on the music bus (a new preview replaces the one playing): the whole song, one `section`, or `from` an arrangement entry on, once or with `loop`. It renders as it streams, so it starts at once. stop: true stops it. `played` is false when the editor has no audio device.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `from?`: integer
- `loop?`: boolean
- `path?`: string
- `section?`: string
- `stop?`: boolean

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.set`

**Set Music** · _undoable_, _idempotent_

Replaces a .music file's whole contents and reimports it. Undoable. For targeted changes music.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bars`: integer
- `build`: {arrangement?: [string], genre?: string, key?: string, master?: {delayBeats?: number, delayFeedback?: number, delayMix?: number, reverbMix?: number, reverbSize?: number, volume?: number}, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `played?`: boolean
- `sections`: [{bars: integer, beats: number, chords: [object], key: string, name: string, notes: object, startsAt: [number]}]
- `warnings`: [string]

### `music.suggestChords`

**Suggest Chords** · _read-only_, _idempotent_

Suggests chords to follow a progression, best first, each with its notes and why ("V to vi: the deceptive cadence"): the progression of `section` in a .music file (asset or path), or `after` in `key` / `scale` (default C major). Append one to a section with music.edit {sections: [{name, progression}]}.

Arguments:

- `after?`: string
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `count?`: integer
- `key?`: string
- `path?`: string
- `scale?`: "major" \| "naturalMinor" \| "harmonicMinor" \| "melodicMinor" \| "dorian" \| "phrygian" \| "lydian" \| "mixolydian" \| "locrian" \| "pentatonicMajor" \| "pentatonicMinor" \| "blues"
- `section?`: string

Result:

- `after`: string
- `key`: string
- `suggestions`: [{chord: string, notes: string, reason: string}]

### `music.useInstrument`

**Use Built-in Instrument** · _undoable_

Plays a built-in sampled instrument (see music.instruments) on a track of a song (`asset` or `path`, `track`; the track is added if missing) in one undoable step. Its samples are copied into Assets/Instruments/<name>/ (once), so the project stays self-contained and packs as usual; the track's `samples` points at them, with the instrument's General MIDI program for MIDI export. A drum kit needs a drum track and a pitched instrument a pitched one. Undo restores the song; the copied files stay. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `instrument`: string
- `path?`: string
- `track`: string

Result:

- `files`: [string]
- `music`: {asset: asset id, bars: integer, build: {arrangement?: [string], genre?: string, key?: string, master?: object, mood?: string, sampleRate?: integer, scale?: string (12 cases), sections?: [object], seed?: integer, swing?: number, tempo?: number, timeSignature?: [integer], tracks?: [object]}, clip: asset id, duration: number, path: string, played?: boolean, sections: [object], warnings: [string]}

## navigation

### `navigation.bake`

**Bake Navigation** · _read-only_

Bakes the navmesh behavior trees and `world.findPath` walk on from the static colliders of the current world (the play world while playing): voxelized, eroded by the agent radius, cut into layer regions and convex polygons with detail heights, so floors above one another, ramps and bridges work; NavigationLink components add off-mesh links (jumps, drops, ladders). A NavigationArea component sets the box and the agent (radius, height, step, slope, voxelSize, maxPolygonSize). Reports the polygon count, bake time and warnings (areas the largest can't reach, links off the mesh). Bakes are cached in the project's Library/Navigation by what they were baked from (`force` bakes anyway) and cooked into exported games, which load them instead of baking. The grid fallback is baked too. Game code: `world.bakeNavMesh()`.

Arguments:

- `force?`: boolean
- `overlay?`: boolean

Result:

- `area`: number
- `baked`: boolean
- `boundsMax?`: number[3] — [x, y, z]
- `boundsMin?`: number[3] — [x, y, z]
- `cacheFile?`: string
- `cached`: boolean
- `islands`: integer
- `milliseconds`: number
- `offMeshLinks`: integer
- `polygons`: integer
- `regions`: integer
- `voxelSize`: number
- `warnings`: [string]

### `navigation.overlay`

**Show Navigation** · _idempotent_

Shows or hides the navmesh in the Scene view: polygons tinted by region (areas the largest can't reach in red), their outlines, off-mesh links as arcs, the paths behavior tree agents are walking and the last `navigation.query` path. It draws the current world's navmesh as last baked (`navigation.bake`). view.screenshot shows it with gizmos on.

Arguments:

- `show?`: boolean

Result:

- `polygons`: integer
- `shown`: boolean

### `navigation.query`

**Query Navigation** · _read-only_

Tests navigation in the current world (baking it first if it has none): with `from` and `to`, the path an agent would walk (on the navmesh when there is one, else the grid; `partial` returns the way to the nearest reachable point), how each segment is crossed (walk, jump, drop, ladder), its length, and whether the ends are on the mesh and connected; with `point`, whether the point is walkable and the nearest walkable point. The navigation overlay (`navigation.overlay`) draws the last path found.

Arguments:

- `from?`: number[3] — [x, y, z]
- `partial?`: boolean
- `point?`: number[3] — [x, y, z]
- `to?`: number[3] — [x, y, z]

Result:

- `baked`: boolean
- `connected?`: boolean
- `found`: boolean
- `fromOnMesh?`: boolean
- `length`: number
- `nearest?`: number[3] — [x, y, z]
- `path`: [number[3]]
- `pointOnMesh?`: boolean
- `segments`: [string]
- `surface`: string
- `toOnMesh?`: boolean

## net

### `net.bandwidth`

**Network Bandwidth** · _read-only_, _idempotent_

Where one client's snapshot bytes go during network play (the network debugger, as the Network panel shows it): bytes per second (smoothed over about a second) and in total by component (entity headers as "(entity)", removals as "(removed)") and by entity (named, most first, at most `limit`, default 50), plus the client's relevant entities and the changed entities its bandwidth budget dropped. An entity counts from when it last entered the client's view. net.stats has every client's totals; net.relevance one client's view.

Arguments:

- `client?`: integer
- `limit?`: integer

Result:

- `client`: integer
- `components`: [{bytes: integer, bytesPerSecond: number, component: string}]
- `droppedByBudget`: integer
- `entities`: [{bytes: integer, bytesPerSecond: number, id: string, name?: string}]
- `relevantEntities`: integer
- `snapshotBytesPerSecond`: number
- `truncated`: boolean
- `wireBytesPerSecond`: number

### `net.desync.report`

**Desync Report** · _read-only_

Compares desync replay's recordings (net.desync.start): pairs the server's and the client's frames by snapshot tick, compares their world hashes (the server's restricted to what the client was sent), and for the first tick that differs names the entity (id and Name), the component ("$parent" for the parent link), how ("value", "missingOnClient", "missingOnServer"), both values, the top-level fields that differ, every other entity and component differing at that tick, and the component on both sides over the ticks around it. Frames compared and matching, and values that were only behind (the server had them within `lagFrames` ticks, default 30: the bandwidth budget or a distance band held them) are counted. Transforms are compared as replicated at the tick; what a client lacks by design (entities outside its relevance, others' owner-only components) isn't a desync. Works while recording and after net.desync.stop.

Arguments:

- `lagFrames?`: integer

Result:

- `report`: {clientFrames: integer, comparedFrames: integer, divergence?: {client?: string, component: string, entity: entity id, fields?: [string], kind: string, name?: string, others: [object], server?: string, tick: integer, time: number, timeline: [object]}, firstTick?: integer, inSync: boolean, lagFrames: integer, laggingValues: integer, lastTick?: integer, matchingFrames: integer, serverFrames: integer}
- `state`: {client?: integer, clientFrames: integer, maxFrames?: integer, recording: boolean, serverFrames: integer}
- `summary`: string

### `net.desync.start`

**Record Desync**

Desync replay during network play: records, frame by frame (one frame per snapshot tick), the server's replicated state and what `client`'s world holds of it (every replicated component it was sent, read back from its world and encoded the same way). Drops an earlier recording. Then play (play.step), and net.desync.report compares the two and names the first diverging tick, entity and component; net.desync.stop stops recording.

Arguments:

- `client?`: integer
- `frames?`: integer

Result:

- `client?`: integer
- `clientFrames`: integer
- `maxFrames?`: integer
- `recording`: boolean
- `serverFrames`: integer

### `net.desync.stop`

**Stop Recording Desync** · _idempotent_

Stops desync replay's recording (net.desync.start); what was recorded stays for net.desync.report until network play ends or recording starts again.

Arguments: none.

Result:

- `client?`: integer
- `clientFrames`: integer
- `maxFrames?`: integer
- `recording`: boolean
- `serverFrames`: integer

### `net.overlay`

**Network Stats Overlay**

Whether the viewport shows the network stats overlay during network play (RTT, loss, kbit/s, interpolation buffer per client). On by default.

Arguments:

- `enabled?`: boolean

Result:

- `active`: boolean
- `clients`: [{connected: boolean, down: object, entities: integer, index: integer, player?: entity id, services: [string], up: object}]
- `overlay`: boolean
- `replicatesAll`: boolean
- `view`: string

### `net.relevance`

**Client Relevance**

What `client` gets during network play (the network debugger): each entity in its view, closest first, with its name, distance from the viewpoint (m), why it is relevant ("radius", "always", "own", "relevantTo", "parent"; "everything" without interest management), the components it receives (owner-only ones only for the owner), its update interval by distance band and whether the client acknowledged it; plus the client's relevance stats (relevant count, spawns and despawns, entities dropped by the bandwidth budget or held by their band, snapshot bytes per second by component). `viewpoint` [x, y, z] moves the client's viewpoint (it follows the scene's camera otherwise). Turn interest management on with net.start {relevanceRadius}.

Arguments:

- `client`: integer
- `limit?`: integer
- `viewpoint?`: [number]

Result:

- `client`: integer
- `entities`: [{acknowledged: boolean, components: [string], distance?: number, id: string, name?: string, reason: string, updateInterval: number}]
- `radius?`: number
- `relevance`: boolean
- `stats`: {bytesByComponent: object, bytesPerSecondByComponent: object, droppedByBudget: integer, entered: integer, heldByRate: integer, lastDroppedByBudget: integer, left: integer, relevantEntities: integer, topEntities?: [object]}
- `truncated`: boolean
- `viewpoint?`: [number]

### `net.replicate`

**Replicate** · _undoable_

Marks what an entity replicates in network play, as the inspector's Replication section does (one undo step): `component` with `replicated` (default true) adds it to or removes it from the entity's Replicated component (made with Transform if the entity has none; removing the last component keeps it), `fields` sends only those top-level fields of it (a client keeps its own value of the others; [] every field, omitted the type's default: whole unless the type marks fields in code with ReplicatedFields; Transform and components with their own network encoding always go whole), `priority` sets Replicated.priority. Without `component`, `replicated` false removes the Replicated component and true adds one. Saved in the scene file as the Replicated component's `components` and `fields`. Returns every component of the entity: replicated or not, the fields sent, the fields it has, and whether only its owner gets it. Undoable (one step; edit.undo reverts it).

Arguments:

- `component?`: string
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `fields?`: [string]
- `priority?`: number
- `replicated?`: boolean

Result:

- `components`: [{availableFields: [string], component: string, defaultFields?: [string], fields?: [string], onEntity: boolean, ownerOnly: boolean, replicated: boolean}]
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `priority?`: number
- `replicated`: boolean

### `net.setConditions`

**Set Network Conditions** · _idempotent_

Simulated link between the server and `client` (omitted: every client), `direction` "both" (default), "down" (server to client) or "up": `latencyMs` one way (0-5000), `jitterMs` (extra delay, uniform, so packets reorder), `loss` and `duplicate` (fractions 0-1). Omitted fields keep their value. Applies to packets sent from now on. Returns the network play state with every client's conditions.

Arguments:

- `client?`: integer
- `direction?`: string
- `duplicate?`: number
- `jitterMs?`: number
- `latencyMs?`: number
- `loss?`: number

Result:

- `active`: boolean
- `clients`: [{connected: boolean, down: object, entities: integer, index: integer, player?: entity id, services: [string], up: object}]
- `overlay`: boolean
- `replicatesAll`: boolean
- `view`: string

### `net.start`

**Play with Clients**

Plays the scene as a server with `clients` client worlds (1-8, default 2) in the game's process (the editor's own with in-process play), on a simulated network (`latencyMs` one way, `jitterMs`, `loss` and `duplicate` fractions; default perfect). Starts play mode if needed; each client loaded the scene as play started, so entities are matched by id, and what the server does reaches them as snapshots (30 Hz, interpolated 100 ms behind). Clients only display: systems, physics and input run on the server. `replicate`: "marked" sends entities with a Replicated component; "all" gives every entity with a Transform one (Transform, MeshRenderer, Name), also ones spawned later; "auto" (default) is "marked" when the scene has Replicated components, else "all". `relevanceRadius` turns on interest management (each client gets the entities within that many meters of its viewpoint, its player or the scene's camera unless net.relevance sets one; 20/10/5 Hz by distance); `bandwidth` caps snapshot bytes per second per client. Restarts network play when it runs. Typed messages and the networked gameplay services (abilities, targeting, inventory, loot, vendors, quests) run on both sides as on a dedicated server (the game module's protocol, handlers and `netGameplay` configuration). Each client gets a player entity on the server as it connects: `players` (entity ids, in client order), else the scene's entities with an Inventory in order, else with `avatars: true` a spawned "Player N" cube (else it has none); the server adds the Inventory, Attributes, Caster, Target and Health it lacks. Tools act as a client with their `client` argument (quest.state, inventory.move, inventory.equip, target.set, ability.cast, vendor.trade). Then: net.view, net.setConditions, net.stats, net.relevance; play.stop ends it.

Arguments:

- `avatars?`: boolean
- `bandwidth?`: integer
- `clients?`: integer
- `duplicate?`: number
- `jitterMs?`: number
- `latencyMs?`: number
- `loss?`: number
- `players?`: [entity id]
- `relevanceRadius?`: number
- `replicate?`: string

Result:

- `active`: boolean
- `clients`: [{connected: boolean, down: object, entities: integer, index: integer, player?: entity id, services: [string], up: object}]
- `overlay`: boolean
- `replicatesAll`: boolean
- `view`: string

### `net.stats`

**Network Stats** · _read-only_, _idempotent_

Every connection's numbers during network play: for each client as the server sees it and as the client does, RTT (ms), loss (%), bytes in / out per second (last second) and in total, packets, snapshots, the last snapshot's size and deferred entities (server), the interpolation delay, what is buffered and starved frames (client), its replicated entities and those waiting for their parent; plus the simulated network's totals. The server's side is the network debugger: entities relevant to the client, changed entities dropped by the bandwidth budget, and snapshot bytes per second by component. net.relevance lists one client's entities.

Arguments: none.

Result:

- `clients`: [{bufferedMs?: number, bufferedSnapshots?: integer, bytesIn: integer, bytesInPerSecond: number, bytesOut: integer, bytesOutPerSecond: number, bytesPerSecondByComponent?: object, connected: boolean, corrections?: integer, deferredEntities?: integer, droppedByBudget?: integer, entities?: integer, interpolationDelayMs?: number, lastCorrection?: number, lastSnapshotBytes?: integer, lossPercent: number, missingBaseline?: integer, name: string, packetsIn: integer, packetsOut: integer, reconciliations?: integer, relevantEntities?: integer, rttMs?: number, snapshots: integer, starvedFrames?: integer, topEntities?: [object], unresolvedParents?: integer}]
- `network`: {bytesSent: integer, packetsDelivered: integer, packetsDropped: integer, packetsSent: integer}
- `server`: [{bufferedMs?: number, bufferedSnapshots?: integer, bytesIn: integer, bytesInPerSecond: number, bytesOut: integer, bytesOutPerSecond: number, bytesPerSecondByComponent?: object, connected: boolean, corrections?: integer, deferredEntities?: integer, droppedByBudget?: integer, entities?: integer, interpolationDelayMs?: number, lastCorrection?: number, lastSnapshotBytes?: integer, lossPercent: number, missingBaseline?: integer, name: string, packetsIn: integer, packetsOut: integer, reconciliations?: integer, relevantEntities?: integer, rttMs?: number, snapshots: integer, starvedFrames?: integer, topEntities?: [object], unresolvedParents?: integer}]
- `time`: number

### `net.stop`

**Stop Network Play**

Disconnects the clients and drops their worlds; play mode goes on with the server's world alone (play.stop ends both).

Arguments: none.

Result:

- `active`: boolean
- `clients`: [{connected: boolean, down: object, entities: integer, index: integer, player?: entity id, services: [string], up: object}]
- `overlay`: boolean
- `replicatesAll`: boolean
- `view`: string

### `net.view`

**Game View Source** · _idempotent_

Which world the Game View (view.gameCamera) and view.screenshot {source: "game"} show during network play: "server" (the scene's world) or a client ("client 2", or "2"), through that world's Camera entity. The scene view (Game View off) always shows the server.

Arguments:

- `target`: string

Result:

- `active`: boolean
- `clients`: [{connected: boolean, down: object, entities: integer, index: integer, player?: entity id, services: [string], up: object}]
- `overlay`: boolean
- `replicatesAll`: boolean
- `view`: string

## panel

### `panel.close`

**Close Panel** · _idempotent_

Closes a panel (its tab's close button); panel.open or layout.reset bring it back. The viewport can't be closed.

Arguments:

- `panel`: string

### `panel.dock`

**Dock Panel**

Moves a panel (as dragging its tab does): as a tab with `tabWith`, to an `edge` (left, right, top, bottom) of `beside` or of the whole dock taking `fraction`, or into a `floating` window. The layout is saved; layout.reset restores the default.

Arguments:

- `beside?`: string
- `edge?`: "left" \| "right" \| "top" \| "bottom"
- `floating?`: [number]
- `fraction?`: number
- `panel`: string
- `tabWith?`: string

### `panel.focus`

**Show Panel** · _idempotent_

Brings a panel's tab to the front (opening it where the default layout has it when closed), as clicking its tab does.

Arguments:

- `panel`: string

### `panel.list`

**Panels** · _read-only_, _idempotent_

The editor's dock panels (viewport, hierarchy, inspector, assets, console, activity, stats): open, selected (its tab in front), floating, closable and the content's rect.

Arguments: none.

Result:

- `panels`: [{closable: boolean, floating: boolean, id: string, open: boolean, rect?: [number], selected: boolean, title: string, window?: boolean}]

### `panel.open`

**Open Panel** · _idempotent_

Opens a closed panel (where the default layout has it — builder tabs tabbed with the Scene view, as opening a file puts them — or at `placement`) and brings it to the front; an open one just comes to the front.

Arguments:

- `panel`: string
- `placement?`: {beside?: string, edge?: "left" \| "right" \| "top" \| "bottom", floating?: [number], fraction?: number, tabWith?: string}

### `panel.popOut`

**Pop Out Panel** · _idempotent_

Pops a panel out into an OS window of its own (centered on the editor; later ones cascade), which can go on another display, and brings it to the front, so it stays in view while you work in other tabs. A popped-out builder keeps its side panel in the window instead of the Inspector. Closing the window docks the panel again; panel.dock docks it elsewhere, panel.close closes it. Where no OS window can open (headless) and for the Scene and Game views, it floats over the editor instead. One already popped out just comes to the front.

Arguments:

- `panel`: string

## path

### `path.edit`

**Edit Path** · _undoable_

Changes a .path file in one undoable step, in this order: kind (applies that preset's profiles and pieces), points (replace all), removePoints, insertPoints, addPoints, updatePoints ({index, position?, bank?, width?}), the curve settings (closed, smooth, spacing, bank, autoBank), profile (fields to change on `profileName` or the first profile), removeProfiles, addProfiles, updateProfiles (name → fields), removePieces, addPieces, updatePieces, terrain (fields: asset, offset, height), removeJunctions (other paths' paths), addJunctions ({path, radius, offset}; replaces one with the same path). Placed copies update. Returns the length, piece counts and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addJunctions?`: [{offset?: number[3], path?: string, radius?: number}]
- `addPieces?`: [{asset?: string, collider?: boolean, color?: number[3], material?: string, metallic?: number, mirror?: boolean, name?: string, offset?: number[3], rotation?: number[3], roughness?: number, scale?: number, shape?: string (22 cases), size?: number[3], spacing?: number, start?: number, upright?: boolean}]
- `addPoints?`: [number[3]]
- `addProfiles?`: [{closedShape?: boolean, collider?: boolean, color?: number[3], glow?: number[3], height?: number, material?: string, metallic?: number, name?: string, offset?: number[2], opacity?: number, points?: [number[2]], roughness?: number, sag?: number, shape?: "flat" \| "box" \| "tube" \| "custom", sides?: integer, texture?: string, textureScale?: number[2], width?: number}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `autoBank?`: number
- `bank?`: number
- `closed?`: boolean
- `insertPoints?`: [{index: integer, points: [number[3]]}]
- `kind?`: "road" \| "rail" \| "river" \| "fence" \| "cable" \| "wall" \| "custom"
- `path?`: string
- `points?`: [number[3]]
- `profile?`: any — Any JSON value.
- `profileName?`: string
- `removeJunctions?`: [string]
- `removePieces?`: [string]
- `removePoints?`: [integer]
- `removeProfiles?`: [string]
- `smooth?`: boolean
- `spacing?`: number
- `terrain?`: any — Any JSON value.
- `updatePieces?`: object
- `updatePoints?`: [{bank?: number, index: integer, position?: number[3], width?: number}]
- `updateProfiles?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `entities?`: [entity id]
- `kind`: "road" \| "rail" \| "river" \| "fence" \| "cable" \| "wall" \| "custom"
- `length`: number
- `path`: string
- `pieceCounts`: [integer]
- `pieces`: [string]
- `points`: integer
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `profiles`: [string]
- `terrain?`: string
- `warnings`: [string]

### `path.flattenTerrain`

**Flatten Terrain Under Path**

Shapes a .terrain's heights to a .path, writing them into the .terrain file as one undo step: under the path (`width` meters across, default the widest profile) the ground is set to the path's ground level (the centerline on the followed terrain averaged over `smoothing` meters, less `depth`; or the path's own heights when it doesn't follow that terrain), blending back over `shoulder` meters each side. mode: flatten (cut and fill), carve (only lower: cuttings, river beds with `depth`) or raise (only raise: embankments). The terrain is the one the path follows unless `terrain` names another. The path then reimports onto the new ground. Cross-sections come out level (banking is ignored).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `depth?`: number
- `mode?`: "flatten" \| "carve" \| "raise"
- `path?`: string
- `shoulder?`: number
- `smoothing?`: number
- `terrain?`: string
- `width?`: number

Result:

- `changedSamples`: integer
- `clampedSamples`: integer
- `largestChange`: number
- `terrain`: string

### `path.get`

**Get Path** · _read-only_, _idempotent_

Reads a .path file: every field (defaults included) and a summary (length, piece counts, the followed terrain, problems). path.sample returns points along it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `build`: {autoBank?: number, bank?: number, closed?: boolean, junctions?: [object], kind?: string (7 cases), pieces?: [object], points?: [number[3]], profiles?: [object], smooth?: boolean, spacing?: number, terrain?: {asset?: string, height?: number, offset?: number[3]}}
- `summary`: {asset: asset id, entities?: [entity id], kind: string (7 cases), length: number, path: string, pieceCounts: [integer], pieces: [string], points: integer, prefab: asset id, profiles: [string], terrain?: string, warnings: [string]}

### `path.new`

**New Path**

Writes a .path file in `folder` (default: the Assets root) from a `kind` preset (road: a road bed with a center line and a collider; rail: ballast, two rails and sleepers; river: water over a bed; fence: posts and two rails; cable: a sagging wire 6 m up; wall: a wall with a cap), through `points` (default an S curve), optionally following a terrain and placed in the scene. Then reshape it with path.edit. A path is a spline through `points` (each [x,y,z] meters, or {position, bank (degrees, positive lowers the right side), width (multiplies the profiles' widths there)}), `closed` (a loop), `smooth` (Catmull-Rom; false: straight lines), `spacing` (meters between samples), `bank` (degrees added everywhere), `autoBank` (extra degrees in tight turns), `kind` (road, rail, river, fence, cable, wall, custom), `profiles` (cross-sections swept into meshes; each: name, shape flat|box|tube|custom, width, height, offset [right, up] meters from the centerline, sides (tube), points (custom outline [right, up], counter-clockwise seen along the path), closedShape, sag (cables hang this far between control points), color [r,g,b] 0-1 sRGB, opacity, metallic, roughness, glow, texture, textureScale [across, per meter along], material, collider), `pieces` (repeated along the path; each: name, asset (a .meshbuild path or "asset:<id>#mesh/<name>"; empty uses shape/size/color, a Mesh Builder shape such as box or cylinder), spacing meters, start, offset [right, up, forward], rotation degrees, scale, upright, mirror (also on the other side), collider) and `terrain` {asset (a .terrain path), offset (the terrain's origin in the path's space), height (meters above the ground)}: with a terrain every sample and piece sits on its surface (point y is ignored). `junctions` (other paths this one meets; each: path (a .path under Assets/ or "asset:<id>"), radius (meters of corner rounding, default 3), offset (the other path's origin in this path's space)): where this path's end stops at, just short of or just past the other road it makes a T, where it crosses the other road it makes an X; this path is cut back from the other road's edges (its profiles and pieces leave a gap) and a patch with rounded corners paves the gap with its widest flat or box profile, at both roads' heights. The other road stays whole. Forward is the direction of travel, right is level with the ground. Every key is optional.

Arguments:

- `closed?`: boolean
- `folder?`: string
- `kind?`: "road" \| "rail" \| "river" \| "fence" \| "cable" \| "wall" \| "custom"
- `name?`: string
- `place?`: boolean
- `points?`: [number[3]]
- `position?`: number[3] — [x, y, z]
- `terrain?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `entities?`: [entity id]
- `kind`: "road" \| "rail" \| "river" \| "fence" \| "cable" \| "wall" \| "custom"
- `length`: number
- `path`: string
- `pieceCounts`: [integer]
- `pieces`: [string]
- `points`: integer
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `profiles`: [string]
- `terrain?`: string
- `warnings`: [string]

### `path.open`

**Open in Path Builder** · _idempotent_

Opens a .path file in the editor's Path Builder tab (a viewport showing the path over the terrain it follows, control-point handles you click and drag with the Move gizmo, and the points, profiles and pieces forms) and brings the tab to the front. view.screenshot {source: "panel", panel: "pathBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `path.sample`

**Sample Path** · _read-only_, _idempotent_

Returns points along a .path's centerline (on its terrain when it follows one), in the path's space: position, forward (direction of travel), right and up (after banking), and the distance in meters. Use it to place things along a road or river (add the placed path entity's position). To move an entity along the path at run time, give it a PathFollower component (path: "asset:<id>", speed, mode once | loop | pingPong, orient, placedAt: the placed path entity's name).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `count?`: integer
- `distances?`: [number]
- `path?`: string

Result:

- `length`: number
- `points`: [{distance: number, forward: number[3], position: number[3], right: number[3], up: number[3]}]

### `path.set`

**Set Path** · _undoable_, _idempotent_

Replaces a .path file's whole contents and reimports it; placed copies update. Undoable. For a few changes path.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `build`: {autoBank?: number, bank?: number, closed?: boolean, junctions?: [object], kind?: string (7 cases), pieces?: [object], points?: [number[3]], profiles?: [object], smooth?: boolean, spacing?: number, terrain?: {asset?: string, height?: number, offset?: number[3]}}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `entities?`: [entity id]
- `kind`: "road" \| "rail" \| "river" \| "fence" \| "cable" \| "wall" \| "custom"
- `length`: number
- `path`: string
- `pieceCounts`: [integer]
- `pieces`: [string]
- `points`: integer
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `profiles`: [string]
- `terrain?`: string
- `warnings`: [string]

## physics

### `physics.materialAt`

**Material Under Point** · _read-only_, _idempotent_

Returns the physics material of the collider under `point` (a ray straight down up to `distance`, default 2 m): its name, friction, bounce and whether characters climb it, the entity and the surface point. Terrain colliders answer per painted layer. Works while playing and while editing (then from the scene's colliders as they are).

Arguments:

- `distance?`: number
- `point`: number[3] — [x, y, z]

Result:

- `bounce?`: number
- `climbable?`: boolean
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `friction?`: number
- `hit`: boolean
- `material?`: string
- `normal?`: number[3] — [x, y, z]
- `point?`: number[3] — [x, y, z]

## physicsMaterial

### `physicsMaterial.edit`

**Edit Physics Material** · _undoable_

Changes some keys of a .physmat file in one undoable step (`changes`: key → new value, null to unset it; whole objects replace, e.g. `impact`). Returns the new contents, the numbers colliders get and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes`: any — Any JSON value.
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounce`: number
- `density`: number
- `friction`: number
- `material`: {bounce?: number, climbable?: boolean, density?: number, footstep?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, friction?: number, impact?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, minImpactSpeed?: number, minScrapeSpeed?: number, pairs?: object, scrape?: {pitch?: number, sound?: string, vfx?: string, volume?: number}}
- `name`: string
- `path`: string
- `warnings`: [string]

### `physicsMaterial.get`

**Get Physics Material** · _read-only_, _idempotent_

Reads a .physmat file: its keys, the friction, bounce and density colliders get, and warnings.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounce`: number
- `density`: number
- `friction`: number
- `material`: {bounce?: number, climbable?: boolean, density?: number, footstep?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, friction?: number, impact?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, minImpactSpeed?: number, minScrapeSpeed?: number, pairs?: object, scrape?: {pitch?: number, sound?: string, vfx?: string, volume?: number}}
- `name`: string
- `path`: string
- `warnings`: [string]

### `physicsMaterial.list`

**List Physics Materials** · _read-only_, _idempotent_

Lists the physics materials a PhysicsSurface can name: the built-ins and the project's .physmat files, with friction, bounce, density, climbable and which effects each has.

Arguments: none.

Result:

- `materials`: [{bounce?: number, builtIn: boolean, climbable?: boolean, density?: number, effects: [string], friction?: number, name: string, pairs: integer}]

### `physicsMaterial.new`

**New Physics Material**

Writes a .physmat file in `folder` (default: the Assets root) from `preset` (a built-in's friction, bounce and density) or `material`. Returns the asset, the name to put in a PhysicsSurface, the effective numbers and warnings (out-of-range values, sounds or effects that don't exist, unknown pair materials). A physics material (.physmat, every key optional) says what a surface is made of: friction (Coulomb, a pair uses the geometric mean; ice 0.03, rubber 1), bounce (restitution 0-1, a pair uses the larger), density (kg/m³, for dynamic bodies), climbable (characters climb walls of it), footstep / impact / scrape effects ({sound, vfx, volume, pitch}: sound an audio file or .sfx path, vfx a .vfx or prefab path), minImpactSpeed (m/s, default 1.5), minScrapeSpeed (default 0.5) and pairs ({"<other material>": {impact: {...}, scrape: {...}, footstep: {...}}}, used instead of either material's own effects). Unset friction, bounce or density keep the Collider's own. Use it by adding a PhysicsSurface component {material: "<path or built-in>"} to an entity with a Collider (or an ancestor of one), a Mesh Builder part's `physicsMaterial` or a terrain layer's `physicsMaterial`. Built-ins: brick, ceramic, climbingWall, concrete, default, dirt, fabric, glass, grass, ice, metal, mud, plastic, rubber, sand, stone, wood.

Arguments:

- `folder?`: string
- `material?`: {bounce?: number, climbable?: boolean, density?: number, footstep?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, friction?: number, impact?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, minImpactSpeed?: number, minScrapeSpeed?: number, pairs?: object, scrape?: {pitch?: number, sound?: string, vfx?: string, volume?: number}}
- `name?`: string
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounce`: number
- `density`: number
- `friction`: number
- `material`: {bounce?: number, climbable?: boolean, density?: number, footstep?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, friction?: number, impact?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, minImpactSpeed?: number, minScrapeSpeed?: number, pairs?: object, scrape?: {pitch?: number, sound?: string, vfx?: string, volume?: number}}
- `name`: string
- `path`: string
- `warnings`: [string]

### `physicsMaterial.set`

**Set Physics Material** · _undoable_, _idempotent_

Replaces a .physmat file's whole contents and reimports it. Undoable. While playing, bodies pick the change up on their next sync. For a few changes, physicsMaterial.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `material`: {bounce?: number, climbable?: boolean, density?: number, footstep?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, friction?: number, impact?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, minImpactSpeed?: number, minScrapeSpeed?: number, pairs?: object, scrape?: {pitch?: number, sound?: string, vfx?: string, volume?: number}}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `bounce`: number
- `density`: number
- `friction`: number
- `material`: {bounce?: number, climbable?: boolean, density?: number, footstep?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, friction?: number, impact?: {pitch?: number, sound?: string, vfx?: string, volume?: number}, minImpactSpeed?: number, minScrapeSpeed?: number, pairs?: object, scrape?: {pitch?: number, sound?: string, vfx?: string, volume?: number}}
- `name`: string
- `path`: string
- `warnings`: [string]

## play

### `play.continue`

**Continue (Debug Play)**

Debug Play: lets the game's process, waiting for a debugger since play.start {debug: true}, load the scene and play (attach first with the `lldb -p <pid>` the console gave). Returns the play state.

Arguments: none.

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `play.pause`

**Pause**

Pauses play mode (`paused` true), resumes it (false) or toggles (omitted). Paused, the world doesn't update and scheduled input waits; edits still apply.

Arguments:

- `paused?`: boolean

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `play.setTimeScale`

**Set Time Scale** · _idempotent_

Multiplies play mode's dt by `scale` (0 to 100; 1 is real time). Steps use their own dt.

Arguments:

- `scale`: number

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `play.start`

**Play** · _idempotent_

Snapshots the scene and runs its systems (with physics when it has colliders); edits while playing apply to the live world (in the game's process when it has its own) and are discarded on stop. `paused` starts paused, for play.step. `debug` (Debug Play) starts the game's process waiting for a debugger: the console and play.state give its pid and an `lldb -p <pid>` line; play.continue lets it go on. Game code is never left out silently: while it builds (or the engine modules are prepared for this Swift toolchain, game.modules) play waits and starts by itself (`waitingForGameCode` says why; play.state shows when it started); when it can't be loaded, play runs without it and `withoutGameCode` says why (also an error on the console).

Arguments:

- `debug?`: boolean
- `paused?`: boolean

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `play.state`

**Play State** · _read-only_, _idempotent_

Returns whether the editor is playing and paused, the time scale, game frames and seconds run, scheduled input, keys and buttons down in the game, and whether physics runs.

Arguments: none.

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `play.step`

**Step**

Pauses play mode and runs `frames` game frames now (default 1), each `dt` seconds (default 1/60), with the input scheduled for them. Deterministic: the same scene, input and steps give the same result. With `until` {entity, stopped: true, epsilon?, window?} it runs frames (at most `maxFrames`, default 600) until the entity's world position moved less than `epsilon` (default 0.001) over the last `window` frames (default 10), i.e. it came to rest. Returns the play state with `stepped` (frames run) and `reason`: "frames" (ran them all), "stopped" (the condition held) or "maxFrames" (it never did: the entity is still moving).

Arguments:

- `dt?`: number
- `frames?`: integer
- `maxFrames?`: integer
- `until?`: {entity: entity id, epsilon?: number, stopped: boolean, window?: integer}

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `play.stop`

**Stop** · _idempotent_

Leaves play mode, restoring the scene as it was when Play was pressed.

Arguments: none.

### `play.toggle`

**Play / Stop**

Play when editing, Stop when playing.

Arguments: none.

### `play.touchSimulation`

**Simulate Touch**

Whether the mouse acts as a touch screen in the Game view while playing: the left button is a finger (touch 0), and Option / Alt held while dragging adds a second finger mirrored around the view's center, to pinch and twist. The game sees touches and gestures (Input.touches, Input.gestures, touch bindings) instead of the left button, and the .ui layouts' virtual sticks and buttons take them. Agents can also inject touches with input.inject's `touch` steps. Off by default.

Arguments:

- `enabled?`: boolean

Result:

- `enabled`: boolean

## playtest

### `playtest.assert`

**Assert**

Checks the world now and records pass / fail in the playtest session (made if there is none). The value: `entity` (a name, a path "Level/Door" or an id) alone checks it exists; with `component` and `field` a component field ("position.x", "linearVelocity"); with `variable` a visual script variable; with only `field` its world transform ("position", "position.y", "rotation", "scale"); or `count` {name?, component?} of entities. Compared with `exists`, `equals` (numbers within `tolerance`, default 1e-4), `min` / `max`, or `near` [x, y, z] within `tolerance` (default 0.01). Returns the check: passed, message, the actual value. A failing assertion is a result, not a tool error.

Arguments:

- `component?`: string
- `count?`: {component?: string, name?: string}
- `entity?`: string
- `equals?`: any — Any JSON value.
- `exists?`: boolean
- `field?`: string
- `label?`: string
- `max?`: number
- `min?`: number
- `near?`: [number]
- `tolerance?`: number
- `variable?`: string

Result:

- `actual?`: any — Any JSON value.
- `frame`: integer
- `label`: string
- `message`: string
- `passed`: boolean
- `step?`: integer
- `time`: number

### `playtest.result`

**Playtest Result** · _read-only_, _idempotent_

Returns the playtest session's result: every assertion so far (label, passed, message, actual value, frame), `passed` (none failed and no step errored), step errors, frames run and how many steps are recorded. Still readable after playtest.stop.

Arguments: none.

Result:

- `checks`: [{actual?: any, frame: integer, label: string, message: string, passed: boolean, step?: integer, time: number}]
- `errors`: [string]
- `failedCount`: integer
- `frames`: integer
- `name?`: string
- `passed`: boolean
- `passedCount`: integer
- `recordedSteps`: integer
- `recording`: boolean
- `time`: number

### `playtest.run`

**Run Playtest**

Replays a playtest (`path` to a .playtest.json file, or the `playtest` itself) in play mode: opens its `scene` when another one is open (refused while that one has unsaved changes), plays from the start paused, runs every step at the fixed dt and checks its assertions, then stops (`keepPlaying` keeps the end state). Returns the result; `passed` is false when an assertion failed or a step couldn't run.

Arguments:

- `keepPlaying?`: boolean
- `path?`: string
- `playtest?`: {actions?: object, dt?: number, format?: string, name?: string, scene?: string, steps?: [object], version?: integer}

Result:

- `checks`: [{actual?: any, frame: integer, label: string, message: string, passed: boolean, step?: integer, time: number}]
- `errors`: [string]
- `failedCount`: integer
- `frames`: integer
- `name?`: string
- `passed`: boolean
- `passedCount`: integer
- `recordedSteps`: integer
- `recording`: boolean
- `time`: number

### `playtest.save`

**Save Playtest**

Writes what the playtest session recorded since playtest.start (input, frames and assertions, with the scene) as a playtest JSON file: `path` relative to the project folder (".playtest.json" added when missing). Replay it with playtest.run, or headless with `GameRunner <module> --playtest <file>` (exit code 1 when an assertion fails). Overwrites an existing file. Works during play and after playtest.stop.

Arguments:

- `path`: string

Result:

- `assertions`: integer
- `frames`: integer
- `path`: string
- `steps`: integer

### `playtest.start`

**Start Playtest**

Starts a playtest session: Play from the scene as saved in the editor (stopping play first if it runs), paused at frame 0, recording (unless `record` is false) every input.action, input.gamepad, input.inject, input.clear, play.step and playtest.assert for playtest.save. `actions` adds input actions (name → sources such as "key.space", "pad.south", "axis.leftStickX") to the scene's visual scripts' ones. Assertions collect in playtest.result. With out-of-process play (the default in the editor) the session runs in the game's process; a crash ends it with the crash report in the result.

Arguments:

- `actions?`: object
- `name?`: string
- `record?`: boolean

Result:

- `buttons`: ["left" \| "right" \| "middle" \| "back" \| "forward"]
- `crashes?`: integer
- `debug?`: boolean
- `debuggerAttached?`: boolean
- `frame`: integer
- `gameCamera`: boolean
- `host?`: {bytes: integer, edits: integer, firstFrameBytes: integer, frames: integer, game?: {entities: integer, frameMS: number, frames: integer, maxFrameMS: number, mirrorMS: number, residentMB?: number, systems: [object]}, importRequests: integer, lastFrameBytes: integer, lastRoundTrip: number, maxFrameBytes: integer, maxRoundTrip: number, meanRoundTrip: number, mirrorBytes: integer, nextFrame: integer, sameFrame: integer, startSeconds: number}
- `hostPID?`: integer
- `inputPending`: integer
- `inputSeconds`: number
- `keys`: [string (97 cases)]
- `lastCrash?`: {backtrace: [string], exitStatus?: integer, frame: integer, gameFrames: [string], kind: string, message?: string, output: [string], reason: string, reportFile?: string, signal?: integer}
- `paused`: boolean
- `physics`: boolean
- `playing`: boolean
- `reason?`: string
- `separateProcess?`: boolean
- `stepped?`: integer
- `time`: number
- `timeScale`: number
- `waitingForDebugger?`: boolean
- `waitingForGameCode?`: string
- `withoutGameCode?`: string

### `playtest.stop`

**Stop Playtest**

Ends the playtest session's recording and stops play mode (the scene is restored; `keepPlaying` keeps it running). Returns the session's result; playtest.save still saves the recording.

Arguments:

- `keepPlaying?`: boolean

Result:

- `checks`: [{actual?: any, frame: integer, label: string, message: string, passed: boolean, step?: integer, time: number}]
- `errors`: [string]
- `failedCount`: integer
- `frames`: integer
- `name?`: string
- `passed`: boolean
- `passedCount`: integer
- `recordedSteps`: integer
- `recording`: boolean
- `time`: number

## postfx

### `postfx.assign`

**Assign Post-FX** · _undoable_

Assigns a .postfx profile to a camera (sets Camera.postFX; default: the active camera) or to a PostFXVolume entity (sets its profile). Undoable. A camera's profile replaces the scene's PostProcess component; volumes blend over it by priority. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `clear?`: boolean
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string

Result:

- `path`: string

### `postfx.edit`

**Edit Post-FX** · _undoable_

Changes some settings of a .postfx profile in one undoable step: optionally restart from a `preset`, then set the keys in `changes` (others keep their values). Returns the full contents and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `path?`: string
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `settings`: {adaptationSpeed?: number, ambientOcclusion?: boolean, ambientOcclusionIntensity?: number, ambientOcclusionRadius?: number, aperture?: number, autoExposure?: boolean, autoExposureMax?: number, autoExposureMin?: number, bloom?: boolean, bloomIntensity?: number, chromaticAberration?: number, colorblind?: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindSimulate?: boolean, colorblindStrength?: number, contrast?: number, depthOfField?: boolean, exposure?: number, filmGrain?: number, focalLength?: number, focusDistance?: number, focusRange?: number, focusTarget?: string, gain?: number[3], gamma?: number[3], lift?: number[3], lut?: string, lutIntensity?: number, maxBlur?: number, rainOnLens?: number, saturation?: number, screenSpaceGI?: boolean, screenSpaceGIDistance?: number, screenSpaceGIIntensity?: number, screenSpaceReflections?: boolean, screenSpaceReflectionsDistance?: number, screenSpaceReflectionsIntensity?: number, screenSpaceReflectionsMaxRoughness?: number, tonemapper?: "none" \| "reinhard" \| "neutral" \| "aces", vignette?: number, vignetteSoftness?: number}
- `warnings`: [string]

### `postfx.get`

**Get Post-FX** · _read-only_, _idempotent_

Reads a .postfx profile: every setting (defaults included) and warnings about out-of-range values.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `settings`: {adaptationSpeed?: number, ambientOcclusion?: boolean, ambientOcclusionIntensity?: number, ambientOcclusionRadius?: number, aperture?: number, autoExposure?: boolean, autoExposureMax?: number, autoExposureMin?: number, bloom?: boolean, bloomIntensity?: number, chromaticAberration?: number, colorblind?: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindSimulate?: boolean, colorblindStrength?: number, contrast?: number, depthOfField?: boolean, exposure?: number, filmGrain?: number, focalLength?: number, focusDistance?: number, focusRange?: number, focusTarget?: string, gain?: number[3], gamma?: number[3], lift?: number[3], lut?: string, lutIntensity?: number, maxBlur?: number, rainOnLens?: number, saturation?: number, screenSpaceGI?: boolean, screenSpaceGIDistance?: number, screenSpaceGIIntensity?: number, screenSpaceReflections?: boolean, screenSpaceReflectionsDistance?: number, screenSpaceReflectionsIntensity?: number, screenSpaceReflectionsMaxRoughness?: number, tonemapper?: "none" \| "reinhard" \| "neutral" \| "aces", vignette?: number, vignetteSoftness?: number}
- `warnings`: [string]

### `postfx.new`

**New Post-FX**

Writes a .postfx profile in `folder` (default: the Assets root) from a `preset` (default neutral) with optional `settings` overrides, and imports it. Returns the asset, its contents and warnings. Assign it with postfx.assign, tweak it with postfx.edit. A post-fx profile is a camera look; every key is optional (missing = neutral): tonemapper none|reinhard|neutral|aces, exposure (EV stops, -10..10), autoExposure (bool), autoExposureMin/autoExposureMax (EV), adaptationSpeed, bloom (bool), bloomIntensity (0..1), color grading applied after tonemapping: contrast (0.5..1.5, 1 = unchanged), lift [r,g,b] (adds to shadows, 0 = unchanged), gamma [r,g,b] (midtone, 1 = unchanged), gain [r,g,b] (multiplier, 1 = unchanged), saturation (0..2, 1 = unchanged), vignette (0..1), vignetteSoftness (0..1), chromaticAberration (0..1), filmGrain (0..1); depth of field: depthOfField (bool), focusDistance (m), focusRange (m kept fully sharp around it), aperture (f-number, lower blurs more), focalLength (mm, longer blurs more; the view's field of view is unchanged), maxBlur (largest blur radius, % of the height, 0..10), focusTarget (entity name to auto-focus on); LUT grading: lut (path under Assets/ of a .cube file, or of an N²×N strip image whose sidecar importer is "lut"), lutIntensity (0..1); screen-space lighting (off on the low quality preset, half resolution below ultra): ambientOcclusion (bool, GTAO), ambientOcclusionIntensity (0..4), ambientOcclusionRadius (m, 0..5), screenSpaceGI (bool, one bounce of the lit image, probes off screen), screenSpaceGIIntensity (0..2), screenSpaceGIDistance (m, 0..50), screenSpaceReflections (bool, reflection probes where the trace misses), screenSpaceReflectionsIntensity (0..1), screenSpaceReflectionsMaxRoughness (0..1), screenSpaceReflectionsDistance (m, 0..200); rainOnLens (0..1, raindrops on the lens while the camera is under the open sky in a WeatherVolume's rain, 0 off; off on low quality). Presets: neutral, cinematic, warm, cold, noir, retro. Assign a profile to a camera (Camera.postFX) or a PostFXVolume component (profile, shape box|sphere, size, radius, blendDistance, priority, weight, isGlobal) with postfx.assign.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: string
- `settings?`: any — Any JSON value.

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `settings`: {adaptationSpeed?: number, ambientOcclusion?: boolean, ambientOcclusionIntensity?: number, ambientOcclusionRadius?: number, aperture?: number, autoExposure?: boolean, autoExposureMax?: number, autoExposureMin?: number, bloom?: boolean, bloomIntensity?: number, chromaticAberration?: number, colorblind?: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindSimulate?: boolean, colorblindStrength?: number, contrast?: number, depthOfField?: boolean, exposure?: number, filmGrain?: number, focalLength?: number, focusDistance?: number, focusRange?: number, focusTarget?: string, gain?: number[3], gamma?: number[3], lift?: number[3], lut?: string, lutIntensity?: number, maxBlur?: number, rainOnLens?: number, saturation?: number, screenSpaceGI?: boolean, screenSpaceGIDistance?: number, screenSpaceGIIntensity?: number, screenSpaceReflections?: boolean, screenSpaceReflectionsDistance?: number, screenSpaceReflectionsIntensity?: number, screenSpaceReflectionsMaxRoughness?: number, tonemapper?: "none" \| "reinhard" \| "neutral" \| "aces", vignette?: number, vignetteSoftness?: number}
- `warnings`: [string]

### `postfx.open`

**Open in Post-FX Builder** · _idempotent_

Opens a .postfx file in the editor's Post-FX tab (a sample scene run through the profile, with presets, sliders and a before/after split) and brings the tab to the front. view.screenshot {source: "panel", panel: "postFXBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `postfx.set`

**Set Post-FX** · _undoable_, _idempotent_

Replaces a .postfx profile's whole contents (`settings`, or a `preset`) and reimports it; cameras and volumes using it update. Undoable. For a few changes, postfx.edit is shorter. A post-fx profile is a camera look; every key is optional (missing = neutral): tonemapper none|reinhard|neutral|aces, exposure (EV stops, -10..10), autoExposure (bool), autoExposureMin/autoExposureMax (EV), adaptationSpeed, bloom (bool), bloomIntensity (0..1), color grading applied after tonemapping: contrast (0.5..1.5, 1 = unchanged), lift [r,g,b] (adds to shadows, 0 = unchanged), gamma [r,g,b] (midtone, 1 = unchanged), gain [r,g,b] (multiplier, 1 = unchanged), saturation (0..2, 1 = unchanged), vignette (0..1), vignetteSoftness (0..1), chromaticAberration (0..1), filmGrain (0..1); depth of field: depthOfField (bool), focusDistance (m), focusRange (m kept fully sharp around it), aperture (f-number, lower blurs more), focalLength (mm, longer blurs more; the view's field of view is unchanged), maxBlur (largest blur radius, % of the height, 0..10), focusTarget (entity name to auto-focus on); LUT grading: lut (path under Assets/ of a .cube file, or of an N²×N strip image whose sidecar importer is "lut"), lutIntensity (0..1); screen-space lighting (off on the low quality preset, half resolution below ultra): ambientOcclusion (bool, GTAO), ambientOcclusionIntensity (0..4), ambientOcclusionRadius (m, 0..5), screenSpaceGI (bool, one bounce of the lit image, probes off screen), screenSpaceGIIntensity (0..2), screenSpaceGIDistance (m, 0..50), screenSpaceReflections (bool, reflection probes where the trace misses), screenSpaceReflectionsIntensity (0..1), screenSpaceReflectionsMaxRoughness (0..1), screenSpaceReflectionsDistance (m, 0..200); rainOnLens (0..1, raindrops on the lens while the camera is under the open sky in a WeatherVolume's rain, 0 off; off on low quality). Presets: neutral, cinematic, warm, cold, noir, retro. Assign a profile to a camera (Camera.postFX) or a PostFXVolume component (profile, shape box|sphere, size, radius, blendDistance, priority, weight, isGlobal) with postfx.assign. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `preset?`: string
- `settings?`: {adaptationSpeed?: number, ambientOcclusion?: boolean, ambientOcclusionIntensity?: number, ambientOcclusionRadius?: number, aperture?: number, autoExposure?: boolean, autoExposureMax?: number, autoExposureMin?: number, bloom?: boolean, bloomIntensity?: number, chromaticAberration?: number, colorblind?: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindSimulate?: boolean, colorblindStrength?: number, contrast?: number, depthOfField?: boolean, exposure?: number, filmGrain?: number, focalLength?: number, focusDistance?: number, focusRange?: number, focusTarget?: string, gain?: number[3], gamma?: number[3], lift?: number[3], lut?: string, lutIntensity?: number, maxBlur?: number, rainOnLens?: number, saturation?: number, screenSpaceGI?: boolean, screenSpaceGIDistance?: number, screenSpaceGIIntensity?: number, screenSpaceReflections?: boolean, screenSpaceReflectionsDistance?: number, screenSpaceReflectionsIntensity?: number, screenSpaceReflectionsMaxRoughness?: number, tonemapper?: "none" \| "reinhard" \| "neutral" \| "aces", vignette?: number, vignetteSoftness?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `settings`: {adaptationSpeed?: number, ambientOcclusion?: boolean, ambientOcclusionIntensity?: number, ambientOcclusionRadius?: number, aperture?: number, autoExposure?: boolean, autoExposureMax?: number, autoExposureMin?: number, bloom?: boolean, bloomIntensity?: number, chromaticAberration?: number, colorblind?: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia", colorblindSimulate?: boolean, colorblindStrength?: number, contrast?: number, depthOfField?: boolean, exposure?: number, filmGrain?: number, focalLength?: number, focusDistance?: number, focusRange?: number, focusTarget?: string, gain?: number[3], gamma?: number[3], lift?: number[3], lut?: string, lutIntensity?: number, maxBlur?: number, rainOnLens?: number, saturation?: number, screenSpaceGI?: boolean, screenSpaceGIDistance?: number, screenSpaceGIIntensity?: number, screenSpaceReflections?: boolean, screenSpaceReflectionsDistance?: number, screenSpaceReflectionsIntensity?: number, screenSpaceReflectionsMaxRoughness?: number, tonemapper?: "none" \| "reinhard" \| "neutral" \| "aces", vignette?: number, vignetteSoftness?: number}
- `warnings`: [string]

## prefab

### `prefab.apply`

**Apply to Prefab** · _undoable_

Writes an instance's change into its .prefab file, so every instance (in open scenes and when scenes open) gets it: one component of one entity, or with no component the whole instance (its overrides, added and removed entities). One undo step (undo writes the old file back). A model's prefab can't be changed; neither can the root's Transform. Undoable (one step; edit.undo reverts it).

Arguments:

- `component?`: string
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

### `prefab.create`

**Create Prefab** · _undoable_

Saves an entity and its subtree as a .prefab file and makes the entity an instance of it (linking it is one undo step; the file stays). Instances inside the subtree become nested prefabs. Returns the prefab. Undoable (one step; edit.undo reverts it).

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `folder?`: string
- `name?`: string

Result:

- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).

### `prefab.createVariant`

**Create Prefab Variant** · _undoable_

Creates a variant: a new .prefab based on another prefab (`asset`) or on an instance's prefab (`entity`, taking the instance's overrides, added children and removals into the variant and linking the instance to it; one undo step, the file stays). Changes to the base flow into the variant and its instances unless the variant overrides them. Variants of variants work; cycles are rejected. Returns the new prefab. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `folder?`: string
- `name?`: string

Result:

- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).

### `prefab.overrides`

**Prefab Overrides** · _read-only_, _idempotent_

The prefab instance an entity belongs to: its prefab (and its base, for a variant), root, overrides (changed fields and array elements, added and removed components, added children, removed prefab entities) and added children, and whether prefab.apply can write the prefab.

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `added`: [entity id]
- `base?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `canApply`: boolean
- `overrides`: [{component?: string, entity?: entity id, kind: "field" \| "addedComponent" \| "removedComponent" \| "removedEntity" \| "addedEntity" \| "removedElement", path?: string, prefabEntity: string, value?: any}]
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `prefabEntity?`: string
- `root`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

### `prefab.revert`

**Revert to Prefab** · _undoable_

Puts an instance back to its prefab: one component of one entity (added, removed or changed), with `path` one overridden field or array element of it, with `child` one added child (deleted) or removed child (restored), or with none of them the whole instance (every override goes, added children are deleted). One undo step. Undoable (one step; edit.undo reverts it).

Arguments:

- `child?`: string
- `component?`: string
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string

### `prefab.unpack`

**Unpack Prefab** · _undoable_

Unlinks a prefab instance from its prefab: its entities stay, but no longer follow the prefab. One undo step. Undoable (one step; edit.undo reverts it).

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

## profiler

### `profiler.capture`

**Capture GPU Profile** · _read-only_, _deferred_

Records the next `frames` frames (default 120) and returns per-pass GPU statistics: `passes` slowest first, each with `ms` (median GPU milliseconds), `mean`, `p95`, `share` of the frame's GPU time and the `frames` it ran in; totals `gpu` (sum of the passes), CPU `update` and `render`, `frame` (wall time, capped by presentation on macOS: not GPU cost), `draws`, `triangles` (median, mean, p95, max) and the most `gpuMemoryMB`. Pass times are the backends' per-pass GPU timestamps (Metal, Vulkan, WebGPU, WebGL 2 with the timer extension; `timed` false when the backend reported none); repeated pass names are numbered (shadow, shadow#2). Kept by `name` (default capture-N) and saved to the project's Library/Profiles/<name>.json, so profiler.compare can use it after the editor restarts. Needs the editor window; the editor's own UI passes are part of the frame.

Arguments:

- `frames?`: integer
- `name?`: string

Result:

- `capture`: {backend: string, device: string, draws: {max: number, mean: number, ms: number, p95: number}, frame: {max: number, mean: number, ms: number, p95: number}, frames: integer, gpu: {max: number, mean: number, ms: number, p95: number}, gpuMemoryMB: number, name: string, passes: [object], render: {max: number, mean: number, ms: number, p95: number}, timed: boolean, triangles: {max: number, mean: number, ms: number, p95: number}, update: {max: number, mean: number, ms: number, p95: number}}
- `path?`: string

### `profiler.compare`

**Compare GPU Profiles** · _read-only_, _deferred_

Which pass got slower: compares capture `before` with `after` (names from profiler.capture, saved ones in Library/Profiles, or .json paths such as ENGINE_GPU_PROFILE writes), or with `frames` frames captured now when `after` is omitted (saved as `name`). Returns `summary` (one line naming the pass that got slower the most, with before -> after median ms and the change), `slower` and `faster` (passes whose median moved more than `thresholdMs` (0.05) and `thresholdPercent` (5), biggest first, new and removed passes included), `unchanged` (count), `gpu` (sum of passes), `draws`, `triangles` and `gpuMemoryMB` as [before, after], and `warnings` when the captures came from different backends or GPUs or have no pass times.

Arguments:

- `after?`: string
- `before`: string
- `frames?`: integer
- `name?`: string
- `thresholdMs?`: number
- `thresholdPercent?`: number

Result:

- `after`: string
- `before`: string
- `draws`: [number]
- `faster`: [{after?: number, before?: number, delta: number, pass: string, percent?: number}]
- `gpu`: {after?: number, before?: number, delta: number, pass: string, percent?: number}
- `gpuMemoryMB`: [number]
- `slower`: [{after?: number, before?: number, delta: number, pass: string, percent?: number}]
- `summary`: string
- `thresholdMs`: number
- `thresholdPercent`: number
- `triangles`: [number]
- `unchanged`: integer
- `warnings`: [string]

### `profiler.list`

**List GPU Profiles** · _read-only_, _idempotent_

The GPU profile captures profiler.compare and profiler.top can name: this session's, then those saved in the project's Library/Profiles. Also how many frames the recorder holds and the backend.

Arguments: none.

Result:

- `backend?`: string
- `captures`: [string]
- `recordedFrames`: integer

### `profiler.systems`

**Show System Schedule** · _read-only_, _idempotent_

The staged scheduler's plan for the open world (the play world while playing): each stage's levels in run order, each level's systems (run in parallel when a level has several), and what each declared it reads and writes (null: undeclared, so it runs alone in registration order). Per-system times are in the CPU profiler and server.profile.

Arguments: none.

Result:

- `declared`: integer
- `parallel`: boolean
- `stages`: [{levels: [[object]], stage: string}]
- `systems`: integer
- `threads`: integer

### `profiler.top`

**Slowest GPU Passes** · _read-only_, _idempotent_

The `count` slowest GPU passes (default 5) over the newest `frames` frames already recorded (default 120; answers at once), or of a capture (`capture`: a name from profiler.capture or a .json path). Same fields as profiler.capture with `passes` cut to the slowest; `name` is "recent" for the recent frames.

Arguments:

- `capture?`: string
- `count?`: integer
- `frames?`: integer

Result:

- `backend`: string
- `device`: string
- `draws`: {max: number, mean: number, ms: number, p95: number}
- `frame`: {max: number, mean: number, ms: number, p95: number}
- `frames`: integer
- `gpu`: {max: number, mean: number, ms: number, p95: number}
- `gpuMemoryMB`: number
- `name`: string
- `passes`: [{frames: integer, mean: number, ms: number, p95: number, pass: string, share: number}]
- `render`: {max: number, mean: number, ms: number, p95: number}
- `timed`: boolean
- `triangles`: {max: number, mean: number, ms: number, p95: number}
- `update`: {max: number, mean: number, ms: number, p95: number}

## project

### `project.close`

**Close Project** · _idempotent_

Closes the open project. The scene stays open; its asset references stay as they are (they draw again when the project is reopened).

Arguments: none.

### `project.new`

**New Project** · _destructive_

Creates a project (Project.json, Assets/, Library/) at `path`, or in `location` as a folder called `name`, and opens it (it goes to the top of project.recent.list and the launcher closes). With `template` (empty, starter, game, action, platformer) it is filled from the template and its first scene opened; action and platformer are playable game templates (a third-person action arena, a 2D platformer level) with their Swift game code and agent playtests. Paths outside the project folder (the editor's start folder without one) are refused for AI clients. Returns its root folder. Destructive only when a `template` is given and the open scene has unsaved changes (the template's scene replaces it): then pass confirm: true.

Arguments:

- `confirm?`: true — Required only when a `template` is given and the open scene has unsaved changes (the template's scene replaces it): that can lose work that undo can't bring back.
- `location?`: string
- `name?`: string
- `path?`: string
- `template?`: "empty" \| "starter" \| "game" \| "action" \| "platformer"

Result:

- `path`: string

### `project.open`

**Open Project** · _destructive_, _idempotent_

Opens the project at `path` (or a recent project by name), scans its assets and imports what changed (in the background); the project goes to the top of project.recent.list and the launcher closes. The scene stays open unless `openLastScene` is true. A project whose Project.json records another engine version (`engineVersion`) is refused unless `allowVersionMismatch` is true; opened, it is stamped with this engine's version, which the MCP server reports in its initialize response. Returns the project's root folder. Destructive only when `openLastScene` is true and the open scene has unsaved changes: then pass confirm: true.

Arguments:

- `allowVersionMismatch?`: boolean
- `confirm?`: true — Required only when `openLastScene` is true and the open scene has unsaved changes: that can lose work that undo can't bring back.
- `openLastScene?`: boolean
- `path`: string

Result:

- `path`: string

### `project.recent.list`

**Recent Projects** · _read-only_, _idempotent_

The recent projects as the launcher lists them (pinned first, then by last opened; at most 20 besides the pinned): name, folder, when last opened, pinned, whether it has game code, whether its folder is missing, its thumbnail and last scene. project.open {path, openLastScene: true} opens one as the launcher does.

Arguments:

- `query?`: string

Result:

- `launcherShown`: boolean
- `openProject?`: string
- `projects`: [{game: boolean, lastOpened: string, lastOpenedText: string, lastScene?: string, missing: boolean, name: string, path: string, pinned: boolean, thumbnail?: string}]
- `reopenLastProject`: boolean

### `project.recent.locate`

**Locate Project** · _idempotent_

Points a recent project whose folder moved (missing in project.recent.list) at its new folder, keeping its place, pin and last scene. `newPath` must hold a Project.json.

Arguments:

- `newPath`: string
- `path`: string

Result:

- `game`: boolean
- `lastOpened`: string
- `lastOpenedText`: string
- `lastScene?`: string
- `missing`: boolean
- `name`: string
- `path`: string
- `pinned`: boolean
- `thumbnail?`: string

### `project.recent.pin`

**Pin Project** · _idempotent_

Pins a recent project to the top of the list (`pinned: false` unpins it). Pinned projects are never dropped from the list.

Arguments:

- `path`: string
- `pinned?`: boolean

Result:

- `game`: boolean
- `lastOpened`: string
- `lastOpenedText`: string
- `lastScene?`: string
- `missing`: boolean
- `name`: string
- `path`: string
- `pinned`: boolean
- `thumbnail?`: string

### `project.recent.remove`

**Remove from List**

Takes a project off the recent projects list (the folder isn't touched).

Arguments:

- `path`: string

Result:

- `path`: string

### `project.recent.reveal`

**Show in Finder** · _idempotent_

Shows a recent project's folder in the Finder (macOS; elsewhere it only returns the folder's path, which the launcher's Copy Path puts on the clipboard).

Arguments:

- `path`: string

Result:

- `path`: string

## quest

### `quest.edit`

**Edit Quest** · _undoable_

Changes part of a .quest file in one undoable step, in this order: fields (top-level keys), rewards (reward keys), updateObjectives (by index), removeObjectives (indices), addObjectives (appended). Returns the quest, its outline and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addObjectives?`: [{area?: string, count?: integer, event?: string, groupCredit?: boolean, item?: string, keep?: boolean, optional?: boolean, position?: number[3], radius?: number, range?: number, target?: string, text?: string, type?: string (9 cases)}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `fields?`: any — Any JSON value.
- `id?`: string
- `path?`: string
- `removeObjectives?`: [integer]
- `rewards?`: any — Any JSON value.
- `updateObjectives?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `quest`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}
- `summary`: string
- `warnings`: [string]

### `quest.examples`

**Quest Examples** · _read-only_, _idempotent_

Returns .quest files to copy or adapt, written for the starter item table (item.newTable): a three-step chain (Wolf Cull: kill; Pelts for Ilsa: collect a quest drop, a reward choice, auto-accepting the next; Brann's Delivery: deliver to an NPC phased in after step 2), Errands (gather, interact, reach, an optional use item), Escort, Daily Bounty (a daily with class / faction requirements and a custom event). Pass `name` for one; quest.new {example} writes one.

Arguments:

- `name?`: string

Result:

- `examples`: [{description: string, name: string, quest: object}]

### `quest.get`

**Get Quest** · _read-only_, _idempotent_

Reads a .quest file (by asset, path or quest id) as stored (defaults left out), with a summary, an outline and warnings (no objectives, impossible counts, objectives missing a target / item / area, formulas that don't parse, items missing from its itemTable, files and quests that aren't in the project, a duplicate id, a dialogue without quest.accept / quest.turnIn nodes for it). quest.preview also checks the names it uses against the open scene.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `id?`: string
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `quest`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}
- `summary`: string
- `warnings`: [string]

### `quest.new`

**New Quest**

Writes a .quest file in `folder` (default: the Assets root) and imports it: `quest` as given, else the example `example` (quest.examples), else Wolf Cull. Returns the quest, a summary, an outline and warnings (including next / prerequisite quests no file defines yet: make the chain's files and the warnings go). Change it with quest.edit, check it with quest.preview. A .quest file (every key optional): id (what loot `quest` entries, Phase components, dialogues and other quests call it; default the file name), title, description, summary, completion, itemTable (for warnings), giver (the NPC offering it: a Name or Tag; empty: anywhere), turnIn (default the giver), dialogue (a .dialogue whose event nodes quest.accept / quest.turnIn {quest} offer and complete it), objectives [{type: kill (target: a creature's name, tag or spawner prefab) | collect (item; counted from the bags, taken at turn-in unless keep) | gather (target interactable, optional item given per use) | interact (target) | deliver (item to the NPC target; at turn-in when it is the turn-in NPC) | escort (target NPC to area; its death fails the quest) | reach (area entity or position, radius 5) | useItem (item, optionally near area) | event (event: fired by world.questEvent / Visual Script), count (1), text, optional, groupCredit (true: kills and events count for group members near)}], prerequisites (quest ids turned in), level, classes, factions (Health.team), flags ("name" or "!name"), requires (a stat formula), next (the chain's next quest), autoAcceptNext, repeatable, daily, shareable (true), rewards {xp (the xp pool, else xp base stat), money, items [{item, count}], choices [{item, count}] (pick one at turn-in), reputation {faction: amount} (reputation.<faction> base stat), loot (a .loot rolled for the player), flags (set at turn-in)}. A Phase component {quest, state: inLog/notInLog/active/ready/turnedIn/notTurnedIn/accepted/notAccepted, flag, requires} shows an entity only to players who meet it. Problems come back as `warnings`.

Arguments:

- `example?`: string
- `folder?`: string
- `name?`: string
- `quest?`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `quest`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}
- `summary`: string
- `warnings`: [string]

### `quest.open`

**Open Quest** · _idempotent_

Selects a .quest file in the asset browser and shows it in the Inspector: its summary, objectives, requirements, rewards, chain, the names it uses and where they are in the open scene, warnings and a Preview button. Edit it with quest.edit / quest.set or the JSON. view.screenshot {source: "panel", panel: "inspector"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `id?`: string
- `path?`: string

Result:

- `path`: string

### `quest.preview`

**Preview Quest** · _read-only_, _idempotent_

Checks a quest (by asset, path or id, or an inline `quest`) without playing: its chain through prerequisites and next with the total xp and money, each collect or deliver objective's quest drops (.loot tables with a per-player entry for this quest and item: items per kill and kills expected, simulated), where every NPC, creature and area name it uses is found (entities in the open scene by name or tag, spawners and prefabs; phased ones say so), and warnings, including names found nowhere.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `id?`: string
- `path?`: string
- `quest?`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}
- `rolls?`: integer

Result:

- `chain`: [string]
- `chainMoney`: integer
- `chainXP`: integer
- `drops`: [{expectedKills: number, item: string, objective: integer, perKill: number, table: string}]
- `outline`: [string]
- `references`: [{found: [string], name: string, role: string}]
- `summary`: string
- `warnings`: [string]

### `quest.set`

**Set Quest** · _undoable_, _idempotent_

Replaces a .quest file's whole contents and reimports it (a running game reads it for the next request; players' progress is kept by objective index). Undoable. For a few changes, quest.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `id?`: string
- `path?`: string
- `quest`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `outline`: [string]
- `path`: string
- `quest`: {autoAcceptNext?: boolean, classes?: [string], completion?: string, daily?: boolean, description?: string, dialogue?: string, factions?: [string], flags?: [string], giver?: string, id?: string, itemTable?: string, level?: integer, next?: string, objectives?: [object], prerequisites?: [string], repeatable?: boolean, requires?: string, rewards?: {choices?: [object], flags?: [string], items?: [object], loot?: string, money?: integer, reputation?: object, xp?: integer}, shareable?: boolean, summary?: string, title?: string, turnIn?: string}
- `summary`: string
- `warnings`: [string]

### `quest.state`

**Quest State**

While playing: a player's quest log (status and each objective's progress), what it turned in, its flags, every quest's status for it (unavailable, available, active, ready, failed, done) and its last quest events. With `op` it first acts as that player through the same World API a server runs: accept (quest, at npc or any giver in range), abandon, turnIn (quest, choice, at npc), share (to its loot group), event (name: a custom objective event), flag (name, on), interact (npc: credits interact / gather / deliver). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. (ops accept, abandon, turnIn, share and interact; event and flag are server-side only).

Arguments:

- `choice?`: integer
- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name?`: string
- `npc?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `on?`: boolean
- `op?`: string
- `quest?`: string

Result:

- `completed`: object
- `events`: [string]
- `failure?`: string
- `flags`: [string]
- `granted`: [string]
- `log`: [{objectives: [string], quest: string, status: string}]
- `message`: string
- `ok`: boolean
- `owner`: string
- `statuses`: object

## queue

### `queue.join`

**Join Queue**

While playing: queues a player (or, as its group's leader, the group) for the dungeon finder (dungeon, dungeon:<map>; roles tank/healer/dps), a battleground (battleground:<map>; teams by faction) or rated arena (arena:2, arena:3; whole groups, matched by rating). A match pops with a ready check (queue.state op ready), then everyone is moved in. Refused while in an instance, queued already, with the deserter debuff (PvP), outside the level range or with roles that can't fit. Answered by the realm's instance director (a world service); the editor's own realm has none and refuses with unavailable. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `memberRoles?`: string
- `queue`: string
- `roles?`: string

Result:

- `failure?`: string
- `message`: string
- `ok`: boolean
- `owner`: string
- `state`: {current?: {addresses: [string], created: number, emptySince?: number, group: string, host: string, id: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, players: [string], state: string}, denials: integer, deniedFailure?: string, deniedMessage: string, deserterUntil: number, lastMatch?: {duration: number, map: string, reason: string, scores: [integer], teams: [[string]], winner: integer}, lastProposalResult?: string, lastTicket?: {addresses: [string], instance: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, reason: string, team: integer}, lockouts: [object], proposal?: {expires: number, group: string, id: integer, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, queue: string, role: integer, team: integer}, queues: [object], ratings: object, transfers: integer}

### `queue.state`

**Queue State**

While playing: a player's queues (queue, joined, roles, entries ahead, as a group), a pending pop (map, role, team, the group whose ready check answers it, when it expires) and how the last pop went. op status (refresh), leave (queue: one, omitted: all), ready / decline (answer the pop's ready check: the hub's group ready check). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `op?`: string
- `queue?`: string

Result:

- `failure?`: string
- `message`: string
- `ok`: boolean
- `owner`: string
- `state`: {current?: {addresses: [string], created: number, emptySince?: number, group: string, host: string, id: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, players: [string], state: string}, denials: integer, deniedFailure?: string, deniedMessage: string, deserterUntil: number, lastMatch?: {duration: number, map: string, reason: string, scores: [integer], teams: [[string]], winner: integer}, lastProposalResult?: string, lastTicket?: {addresses: [string], instance: string, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, reason: string, team: integer}, lockouts: [object], proposal?: {expires: number, group: string, id: integer, kind: "dungeon" \| "raid" \| "battleground" \| "arena", map: string, queue: string, role: integer, team: integer}, queues: [object], ratings: object, transfers: integer}

## race

### `race.get`

**Get Race** · _read-only_, _idempotent_

Reads a race's whole definition (the .race JSON): template and style, bodyTypes (name, proportions, face amounts: eyes, ears, earTips, jaw, nose), sliders (name → [min, max] at slider 0 and 1; the body type's value sits at 0.5), skinTones / hairColors / eyeColors (sRGB palettes), outfit colors, parts ({id, slot, bone, position, rotation, scale, build (an inline mesh build) or asset (.meshbuild), scalp (a hair cap's thickness), shells (regions of the body pushed out: beards), color: hair|skin|eyes|marking|fixed, bodies}), markings ({id, color, strokes: ellipsoids in a bone's space}), presets and animationGraph, plus warnings.

Arguments:

- `race`: string

Result:

- `info`: {bodyTypes: [string], id: string, markings: [string], name: string, presets: [string], slots: object, source: string, warnings: [string]}
- `race`: {animationGraph?: string, bodyTypes?: [object], description?: string, eyeColors?: [number[3]], hairColors?: [number[3]], markings?: [object], name?: string, outfit?: {accent?: number[3], body?: number[3], eyes?: number[3], legs?: number[3], skin?: number[3]}, parts?: [object], presets?: [object], skinTones?: [number[3]], sliders?: object, style?: "toy", template?: "humanoid" \| "quadruped" \| "bird" \| "blob"}

### `race.list`

**List Races** · _read-only_, _idempotent_

Lists the races characters can be: the 8 built-in ones (human, elf, dwarf, orc, halfling, troll, beastkin, draconid, each with two body types) and the project's .race files (a file named like a built-in race replaces it; the id is the file name in lower case). Each with its body types, part ids by slot (hair, facialHair, ears, horns, tusks, tail…), markings, presets and warnings.

Arguments: none.

### `race.new`

**New Race**

Writes a .race file (JSON) copied from a race (`from`, default human; built-in or the project's) to `folder`/`name`.race and imports it; its id is the file name in lower case, so naming it like a built-in race (Elf.race) replaces that race. Edit the JSON (race.get describes the fields) and reimport: warnings list sliders whose range misses a body type's value, unknown bones, parts that show nothing, presets naming parts the race lacks, missing assets.

Arguments:

- `folder?`: string
- `from?`: string
- `name?`: string

Result:

- `info`: {bodyTypes: [string], id: string, markings: [string], name: string, presets: [string], slots: object, source: string, warnings: [string]}
- `race`: {animationGraph?: string, bodyTypes?: [object], description?: string, eyeColors?: [number[3]], hairColors?: [number[3]], markings?: [object], name?: string, outfit?: {accent?: number[3], body?: number[3], eyes?: number[3], legs?: number[3], skin?: number[3]}, parts?: [object], presets?: [object], skinTones?: [number[3]], sliders?: object, style?: "toy", template?: "humanoid" \| "quadruped" \| "bird" \| "blob"}

## rollback

### `rollback.report`

**Rollback Report** · _read-only_

The open world's systems with their rollback safety (safe, unsafe, unknown: a game system nobody marked with `markRollbackSafe`, presentation: runs per frame and mustn't write simulation state), which are left out of ticks in deterministic mode, the state rollback snapshots save besides components (physics, visual scripts), and a running rollback session's numbers. Read-only.

Arguments: none.

Result:

- `deterministic`: boolean
- `rollbackStates`: [string]
- `session?`: {confirmedTick: integer, desync?: string, phase: string, players: integer, stats: {bytesSent: integer, hashChecks: integer, lastRollbackSeconds: number, lastRollbackTicks: integer, maxRollbackSeconds: number, maxRollbackTicks: integer, packetsReceived: integer, packetsSent: integer, predictedTicks: integer, resimulatedTicks: integer, rollbackSeconds: number, rollbacks: integer, snapshotSeconds: number, snapshots: integer, stalledFrames: integer, syncTestChecks: integer, ticks: integer, timeSyncWaits: integer}}
- `systems`: [{excluded: boolean, name: string, reason?: string, safety: string, stage: string}]
- `tick`: integer

### `rollback.syncTest`

**Rollback Sync Test**

Play mode: runs the playing scene in deterministic mode for `ticks` ticks (default 180) with neutral inputs, rolling back `distance` ticks (default 2) after every tick and resimulating them, and compares state hashes. `passed` false names the first tick that differed and the entities and components (`desync.differences`): nondeterminism a rollback match would desync on. Also times a rollback of `distance` ticks. The scene keeps playing afterwards, in normal mode.

Arguments:

- `distance?`: integer
- `seed?`: integer
- `ticks?`: integer

Result:

- `checks`: integer
- `desync?`: {kind: string}
- `distance`: integer
- `excluded`: [string]
- `passed`: boolean
- `rollbackMilliseconds`: number
- `summary`: string
- `ticks`: integer
- `unknown`: [string]

## scene

### `scene.discardRecovery`

**Discard Recoverable Work** · _destructive_, _idempotent_

Deletes the work a crashed or closed session left behind (`id`, default every session in scene.listRecovery). Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `id?`: string

Result:

- `enabled`: boolean
- `folder?`: string
- `sessions`: [{date: number, entities: integer, gameModule?: string, hasPlayState: boolean, id: string, reason: string, sceneName: string, scenePath?: string, unsaved: boolean}]

### `scene.hierarchy`

**Hierarchy** · _read-only_, _idempotent_

Returns the entity tree as the hierarchy panel shows it (roots in order, children in sibling order): each node's id, name, component names and children. `root` limits it to one subtree, `depth` to that many levels.

Arguments:

- `depth?`: integer
- `root?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `entities`: [{children: [object], components: [string], id: entity id, more?: integer, name: string}]
- `mode`: "2d" \| "isometric2d" \| "isometric" \| "3d"

### `scene.listRecovery`

**List Recoverable Work** · _read-only_, _idempotent_

Work that earlier editor sessions left behind because they crashed (game code included) or were closed with unsaved changes: per session the scene, why it ended, whether it had unsaved changes and a play state. Open one with scene.recover, delete with scene.discardRecovery.

Arguments: none.

Result:

- `enabled`: boolean
- `folder?`: string
- `sessions`: [{date: number, entities: integer, gameModule?: string, hasPlayState: boolean, id: string, reason: string, sceneName: string, scenePath?: string, unsaved: boolean}]

### `scene.new`

**New Scene** · _destructive_

Replaces the open scene with a new one: an empty scene with no entities (default) or, with `template: "starter"`, the starter scene (a camera, a sun, a floor and a few primitives), or with "2d" a 2D scene (an orthographic camera looking at the XY plane; see scene.setMode) "isometric2d" a 2D scene on a diamond grid or "isometric" one for 3D objects seen from the isometric angle. Clears the undo history; unsaved changes are lost. Not while playing. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `template?`: string

### `scene.open`

**Open Scene** · _destructive_, _idempotent_

Replaces the open scene with the scene file at `path` and clears the undo history. Not while playing. With a project open, `path` is relative to the project folder (Assets/Scenes/Main.scene) or to Assets/ (Scenes/Main.scene, the form Project.json's build.scenes uses); only scenes inside the project folder can be opened. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `path`: string

Result:

- `path`: string

### `scene.raycast`

**Raycast** · _read-only_, _idempotent_

Casts a ray from world-space `origin` along `direction` and returns the first entity it hits exactly (against its triangles), with the point, normal and distance.

Arguments:

- `direction`: number[3] — [x, y, z]
- `maxDistance?`: number
- `origin`: number[3] — [x, y, z]

Result:

- `direction`: number[3] — [x, y, z]
- `distance?`: number
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `hit`: boolean
- `name?`: string
- `normal?`: number[3] — [x, y, z]
- `origin`: number[3] — [x, y, z]
- `point?`: number[3] — [x, y, z]

### `scene.recover`

**Recover Unsaved Work** · _destructive_

Opens the work a crashed or closed session left behind (scene.listRecovery) as the document: unsaved, saving to the scene's original file; `playState` opens the play world at the crash instead, as a new scene. Replaces the open scene and clears the undo history. Not while playing. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `id?`: string
- `playState?`: boolean

Result:

- `date`: number
- `entities`: integer
- `gameModule?`: string
- `hasPlayState`: boolean
- `id`: string
- `reason`: string
- `sceneName`: string
- `scenePath?`: string
- `unsaved`: boolean

### `scene.save`

**Save Scene** · _destructive_, _idempotent_

Saves the scene to its file, or to `path` when it has never been saved. Not while playing. Scenes are only saved inside the project folder (or the editor's start folder without a project); relative paths are relative to it, and a scene opened from elsewhere must be saved with scene.saveAs. Destructive only when `path` names an existing file that isn't the scene's own (saving to the scene's own file or to a new file needs no confirm): then pass confirm: true.

Arguments:

- `confirm?`: true — Required only when `path` names an existing file that isn't the scene's own (saving to the scene's own file or to a new file needs no confirm): that can lose work that undo can't bring back.
- `path?`: string

Result:

- `path`: string

### `scene.saveAs`

**Save Scene As** · _destructive_, _idempotent_

Saves the scene to `path`, which becomes its file. Not while playing. `path` must be inside the project folder (or the editor's start folder without a project); relative paths are relative to it. Destructive only when `path` is an existing file that isn't the scene's own (a new file or the scene's own file needs no confirm): then pass confirm: true.

Arguments:

- `confirm?`: true — Required only when `path` is an existing file that isn't the scene's own (a new file or the scene's own file needs no confirm): that can lose work that undo can't bring back.
- `path`: string

Result:

- `path`: string

### `scene.setMode`

**Set Scene Mode** · _undoable_, _idempotent_

Makes the scene 2D, 2D isometric, 3D isometric or 3D (the toolbar's mode button). The Scene view of a 2D scene looks straight at the XY plane (x right, y up) without perspective, over an XY grid: drags pan, the wheel zooms at the pointer. An "isometric2d" one is a 2D scene for flat isometric sprites and tilemaps: its grid is diamonds, one centered on the origin (the cells of the first isometric tilemap placed, else 1 x 0.5 units), snapping moves to their centers, and its camera draws lower sprites in front (Camera.sortsSpritesByY). An "isometric" one is for 3D objects: it works the same but looks down at the ground (XZ) along [-1, -1, -1]. The scene's main camera changes too unless `convertCamera` is false: orthographic (Camera.isOrthographic, orthographicHeight) and facing -Z for both 2D modes or [-1, -1, -1] for isometric, keeping what it looked at in the middle; perspective for 3D, showing as much. Saved in the scene file; one undo step. Nothing else in the scene moves. Not while playing. Undoable (one step; edit.undo reverts it).

Arguments:

- `convertCamera?`: boolean
- `mode`: "2d" \| "isometric2d" \| "isometric" \| "3d"

Result:

- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `mode`: "2d" \| "isometric2d" \| "isometric" \| "3d"

## script

### `script.list`

**List Scripts** · _read-only_, _idempotent_

Lists the project's own Swift game scripts (game target, project Scripts/ and Assets/ folders); engine and editor sources are never included.

Arguments: none.

Result:

- `scripts`: [string]

### `script.new`

**New Script**

Creates a Swift game script: a component with an update(_ context:) that runs every frame for each entity that has it (the Script protocol). Scripts need no registration: the game target's Script types are found before every build and registered by a generated ScriptRegistry.generated.swift (registeredIn), so it shows in Add Component after the next reload (game.reload). Refuses to overwrite an existing file.

Arguments:

- `name`: string
- `template?`: string

Result:

- `created`: boolean
- `note?`: string
- `path`: string
- `registeredIn?`: string
- `typeName`: string

### `script.open`

**Open Script**

Opens a project Swift game script by file path, reading its content and showing it in the editor. Only files listed by script.list can be opened.

Arguments:

- `path`: string

Result:

- `content`: string
- `lineCount`: integer
- `path`: string

### `script.save`

**Save Script**

Saves code to a project Swift game script and starts a rebuild and hot reload (reload: false skips it). The build runs in the background; if it fails, game.info's diagnostics list each error's file, line and message. Only project script folders can be written.

Arguments:

- `content`: string
- `path`: string
- `reload?`: boolean

Result:

- `path`: string
- `reloadNote?`: string
- `reloaded`: boolean
- `saved`: boolean

## selection

### `selection.clear`

**Clear Selection** · _idempotent_

Deselects everything.

Arguments: none.

### `selection.get`

**Get Selection** · _read-only_, _idempotent_

Returns the selected entities and the primary one (shown in the inspector).

Arguments: none.

Result:

- `entities`: [entity id]
- `primary?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

### `selection.set`

**Select** · _idempotent_

Selects exactly `entities` (empty clears), with `primary` shown in the inspector.

Arguments:

- `entities`: [entity id]
- `primary?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

## server

### `server.profile`

**Server Profile**

The server profiler during network play (the same report a dedicated server serves at /profile): over the last 200 frames, the server tick's mean / p95 / max milliseconds, its phases ("simulation": the world's systems; the network's "receive", "capture", "relevance", "encode" (deltas, bandwidth budget, encoding on the job system) and "send") and every system's time per tick, slowest first; the job system's threads, clients and entities. `reset` starts a fresh window. Start network play with net.start.

Arguments:

- `reset?`: boolean

Result:

- `clients`: integer
- `entities`: integer
- `phases`: [{maxMs: number, meanMs: number, name: string, p95Ms: number}]
- `systems`: [{maxMs: number, meanMs: number, name: string, p95Ms: number}]
- `threads`: integer
- `tick`: {maxMs: number, meanMs: number, name: string, p95Ms: number}
- `ticks`: integer

## settings

### `settings.get`

**Get Settings** · _read-only_, _idempotent_

The editor settings (`editor`: snap steps, viewport camera; `appearance`: theme and UI zoom, with the editor window) and the open project's settings (`project`, its Project.json: name, `game`, `build`, `runtime`). Change them with settings.setEditor, view.appearance and settings.setProject. With a project, `gameTargets` lists the package's game module targets (the choices for game.target) and `scenes` its scene files (for build.scenes).

Arguments: none.

Result:

- `appearance?`: {effectiveUIScale: number, theme: string, themes: [string], uiScale: number}
- `editor`: {cameraFieldOfView?: number, cameraFlySpeed?: number, checkForUpdates?: boolean, codeEditor?: string (7 cases), codeEditorCommand?: string, playInSeparateProcess?: boolean, playWatchdogSeconds?: number, reloadGameOnSave?: boolean, snapRotateDegrees?: number, snapScale?: number, snapTranslate?: number}
- `gameTargets?`: [string]
- `project?`: {build?: {android?: object, enginePackage?: string, include?: [string], ios?: object, mobile?: object, name?: string, output?: string, scenes?: [string], steam?: object, textureFamily?: "bc" \| "astc", textures?: "compress" \| "asImported", web?: object}, engineVersion?: string, game?: {buildCommand?: [string], library?: string, package?: string, target?: string, watch?: boolean}, memory?: {budgets: object}, name?: string, runtime?: {achievements?: object, network?: object, physics?: object, steam?: object, ui?: object, window?: object}, version?: integer}
- `projectPath?`: string
- `scenes?`: [string]

### `settings.setEditor`

**Editor Settings** · _idempotent_

Changes the user's editor settings (the Settings window's Editor pages) and saves them in the prefs: gizmo snap steps (`snapTranslate`, `snapRotateDegrees`, `snapScale`; tool.snapping turns snapping on) and the viewport camera (`cameraFlySpeed`, `cameraFieldOfView`) and the code editor file.openInCodeEditor uses (`codeEditor`; `codeEditorCommand` for custom, which AI clients can't change), and whether saving the game's Swift sources reloads the game code (`reloadGameOnSave`, default true), and whether the editor looks for a newer engine release once a day at startup (`checkForUpdates`, default true), and whether play mode runs the game in a separate process (`playInSeparateProcess`, default true: a crash in game code ends play, not the editor) and how long it may stop answering before it is stopped (`playWatchdogSeconds`, 1-600, default 10). Only the fields given change; `reset: true` goes back to the defaults first. A value outside its range is refused. Returns all of them.

Arguments:

- `cameraFieldOfView?`: number
- `cameraFlySpeed?`: number
- `checkForUpdates?`: boolean
- `codeEditor?`: "system" \| "vscode" \| "cursor" \| "xcode" \| "zed" \| "sublime" \| "custom"
- `codeEditorCommand?`: string
- `playInSeparateProcess?`: boolean
- `playWatchdogSeconds?`: number
- `reloadGameOnSave?`: boolean
- `reset?`: boolean
- `snapRotateDegrees?`: number
- `snapScale?`: number
- `snapTranslate?`: number

Result:

- `cameraFieldOfView?`: number
- `cameraFlySpeed?`: number
- `checkForUpdates?`: boolean
- `codeEditor?`: "system" \| "vscode" \| "cursor" \| "xcode" \| "zed" \| "sublime" \| "custom"
- `codeEditorCommand?`: string
- `playInSeparateProcess?`: boolean
- `playWatchdogSeconds?`: number
- `reloadGameOnSave?`: boolean
- `snapRotateDegrees?`: number
- `snapScale?`: number
- `snapTranslate?`: number

### `settings.setProject`

**Project Settings** · _idempotent_

Changes the open project's settings (the Settings window's Project pages) and writes Project.json. `name` sets the display name; `game`, `build` and `runtime` each replace their whole section (read it with settings.get, change it, send it back); `clear` removes sections. `runtime.window` (title, width, height, vsync, quality low|medium|high|ultra, showDebugOverlay, renderResolution native|720p|1080p|4k|<w>x<h>|quality|balanced|performance|ultraperformance|<factor>x, upscaler bilinear|fsr1|metalfx|metalfx-temporal|taau|fsr3, upscalerSharpness 0-4 stops, msaa 1|2|4|8, backend metal|vulkan, minWidth, minHeight, allowLargerThanScreen) applies to exported games; `runtime.physics` (gravity [x,y,z], gravity2D [x,y], fixedTimestep in seconds) applies in play mode and exported games; `runtime.network.serverURL` (ws://host:7778, wss://host:7778 or host:7777) makes exported games join that dedicated server as clients (web builds need ws:// or wss://). `runtime.achievements` (table, toastLayout, toasts, toastSeconds 0.5-30) and `runtime.steam` (enabled, appID, cloudSaves, richPresence, pauseOnOverlay, restartThroughSteam, steamInput) set up achievements and Steam in play mode and exported games; `build.steam` (appID, depots {windows, macos, linux}, description, branch, output) is what steam.depots lays out (Roadmap 7C). AI clients can't change `game`, `build.enginePackage`, `build.output` or `build.steam.output` (they decide what code runs and where files go): change those in the editor. Not while playing.

Arguments:

- `build?`: {android?: {avd?: string, device?: string, format?: "apk" \| "aab" \| "both", keyAlias?: string, keyPasswordVariable?: string, keystore?: string, keystorePasswordVariable?: string, minSdk?: integer, targetSdk?: integer, versionCode?: integer}, enginePackage?: string, include?: [string], ios?: {device?: string, provisioningProfile?: string, signingIdentity?: string, simulator?: string, teamID?: string}, mobile?: {buildNumber?: string, displayName?: string, icon?: string, identifier?: string, orientation?: "landscape" \| "portrait" \| "both", showsStatusBar?: boolean, version?: string}, name?: string, output?: string, scenes?: [string], steam?: {appID?: integer, branch?: string, depots?: object, description?: string, output?: string}, textureFamily?: "bc" \| "astc", textures?: "compress" \| "asImported", web?: {device?: string, lan?: boolean, open?: "browser" \| "android" \| "network", port?: integer, renderer?: "auto" \| "webgpu" \| "webgl2", textureFamilies?: ["bc" \| "astc"]}}
- `clear?`: [string]
- `game?`: {buildCommand?: [string], library?: string, package?: string, target?: string, watch?: boolean}
- `name?`: string
- `runtime?`: {achievements?: {table?: string, toastLayout?: string, toastSeconds?: number, toasts?: boolean}, network?: {serverURL?: string}, physics?: {fixedTimestep?: number, gravity?: number[3], gravity2D?: number[2]}, steam?: {appID?: integer, cloudSaves?: boolean, enabled?: boolean, pauseOnOverlay?: boolean, restartThroughSteam?: boolean, richPresence?: boolean, steamInput?: boolean}, ui?: {colors?: object, fontSize?: number, theme?: string}, window?: {allowLargerThanScreen?: boolean, backend?: "metal" \| "vulkan" \| "webgpu" \| "webgl2" \| "null", height?: integer, minHeight?: integer, minWidth?: integer, msaa?: integer, quality?: "low" \| "medium" \| "high" \| "ultra", renderResolution?: string, showDebugOverlay?: boolean, title?: string, upscaler?: string, upscalerSharpness?: number, vsync?: boolean, width?: integer}}

Result:

- `path`: string
- `project`: {build?: {android?: object, enginePackage?: string, include?: [string], ios?: object, mobile?: object, name?: string, output?: string, scenes?: [string], steam?: object, textureFamily?: "bc" \| "astc", textures?: "compress" \| "asImported", web?: object}, engineVersion?: string, game?: {buildCommand?: [string], library?: string, package?: string, target?: string, watch?: boolean}, memory?: {budgets: object}, name?: string, runtime?: {achievements?: object, network?: object, physics?: object, steam?: object, ui?: object, window?: object}, version?: integer}

## sfx

### `sfx.edit`

**Edit Sound** · _undoable_

Changes a .sfx file in one undoable step, in this order: `preset` (load it; `randomize` with `seed` for a variation), `mutate` (jitter every continuous parameter by that fraction), then `changes` (field name → new value). Returns the new parameters, duration, waveform summary and warnings. Hear the result with sfx.play. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `mutate?`: number
- `path?`: string
- `preset?`: "jump" \| "coin" \| "laser" \| "explosion" \| "hit" \| "powerUp" \| "blip"
- `randomize?`: boolean
- `seed?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `build`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `peaks`: [number]
- `played?`: boolean
- `warnings`: [string]

### `sfx.exportWav`

**Export Sound as WAV** · _idempotent_

Renders a .sfx sound to a mono WAV file, 16-bit (pcm16, default) or 32-bit float (float32), at the sound's sample rate. `file` is an absolute path or relative to Assets/ (default next to the sound with .wav; inside Assets/ it imports as an audio clip).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `file?`: string
- `format?`: "pcm16" \| "float32"
- `path?`: string

Result:

- `bytes`: integer
- `file`: string
- `path?`: string
- `sampleRate`: integer
- `seconds`: number

### `sfx.get`

**Get Sound** · _read-only_, _idempotent_

Reads a .sfx file: every parameter (defaults included), its duration, a waveform summary (peak loudness across the sound) and warnings.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `build`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `peaks`: [number]
- `played?`: boolean
- `warnings`: [string]

### `sfx.new`

**New Sound**

Writes a .sfx file in `folder` (default: the Assets root): a synthesized sound effect from `preset` (jump, coin, laser, explosion, hit, powerUp, blip) with an optional `seed` for a random variation, or from `build`. It imports as an audio file, so an AudioEmitter's `clip` can point at it. Returns the asset, its parameters, duration, a waveform summary and warnings. Change it with sfx.edit or sfx.set, hear it with sfx.play. A sound build is a synthesized effect (every key optional): waveform square|saw|sine|noise, frequency Hz, slide (octaves/second, negative falls), slideAcceleration, minFrequency (the sound ends when the pitch falls below it), vibratoDepth (semitones) and vibratoRate (Hz), arpeggio (semitone jump after arpeggioTime seconds), duty and dutySweep (square pulse width), attack / sustain / decay (seconds), punch 0-1, lowPass / highPass (Hz, 0 = off), bitCrush (bits 1-15, 0 = off), volume 0-1, sampleRate, seed (drives the noise: the same parameters and seed give identical samples). Presets: jump|coin|laser|explosion|hit|powerUp|blip. The file plays anywhere an audio file does: set an AudioEmitter's `clip` to it.

Arguments:

- `build?`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `folder?`: string
- `name?`: string
- `preset?`: "jump" \| "coin" \| "laser" \| "explosion" \| "hit" \| "powerUp" \| "blip"
- `seed?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `build`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `peaks`: [number]
- `played?`: boolean
- `warnings`: [string]

### `sfx.open`

**Open in Sound Builder** · _idempotent_

Opens a .sfx file in the editor's Sound Builder tab (waveform view, play button, presets with Randomize and Mutate, and the parameters form) and brings the tab to the front. view.screenshot {source: "panel", panel: "soundBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `sfx.play`

**Play Sound** · _read-only_

Plays a .sfx file once through the editor's audio output (a new preview replaces the one playing). Returns its duration and waveform summary; `played` is false when the editor has no audio device.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `build`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `peaks`: [number]
- `played?`: boolean
- `warnings`: [string]

### `sfx.set`

**Set Sound** · _undoable_, _idempotent_

Replaces a .sfx file's whole contents and reimports it. Undoable. For a few changes, sfx.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `build`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `build`: {arpeggio?: number, arpeggioTime?: number, attack?: number, bitCrush?: integer, caption?: string, captionKey?: string, decay?: number, duty?: number, dutySweep?: number, frequency?: number, highPass?: number, lowPass?: number, minFrequency?: number, punch?: number, sampleRate?: integer, seed?: integer, slide?: number, slideAcceleration?: number, sustain?: number, tags?: [string], vibratoDepth?: number, vibratoRate?: number, volume?: number, waveform?: "square" \| "saw" \| "sine" \| "noise"}
- `clip`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration`: number
- `path`: string
- `peaks`: [number]
- `played?`: boolean
- `warnings`: [string]

## sky

### `sky.assign`

**Assign Sky** · _undoable_

Uses a .sky profile (or `preset`) for the scene: sets SceneEnvironment.skyProfile and sky = atmosphere on the scene's environment entity (made when missing), or SkyVolume.profile when `entity` has a SkyVolume. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string
- `preset?`: string

Result:

- `path`: string

### `sky.edit`

**Edit Sky** · _undoable_

Changes some keys of a .sky profile in one undoable step: optionally restart from a `preset`, then merge `changes` (nested objects merge; `tints` replaces the whole list). Returns the full contents and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `path?`: string
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {atmosphere?: {aerialPerspectiveScale?: number, atmosphereHeight?: number, groundAlbedo?: number[3], mieAbsorption?: number, mieAnisotropy?: number, mieColor?: number[3], mieScaleHeight?: number, mieScattering?: number, moonColor?: number[3], moonDiameter?: number, moonIlluminance?: number, multipleScattering?: number, nightSkyColor?: number[3], ozoneAbsorption?: number[3], planetRadius?: number, rayleighScaleHeight?: number, rayleighScattering?: number[3], starBrightness?: number, sunColor?: number[3], sunDiameter?: number, sunDiskIntensity?: number, sunIlluminance?: number}, clouds?: {bottom?: number, color?: number[3], coverage?: number, density?: number, detail?: number, enabled?: boolean, seed?: integer, shadowStrength?: number, silverLining?: number, top?: number, type?: number, weatherScale?: number, windDirection?: number[2], windSpeed?: number}, nightExposure?: number, tints?: [object]}
- `warnings`: [string]

### `sky.examples`

**Sky Examples** · _read-only_, _idempotent_

Lists the sky presets (earth, clear, overcast, stormy, pale: the Pale Reaches, red: the Blackglass Waste, golden) with what each looks like; with `preset`, returns that preset's whole profile to copy into sky.new/sky.set.

Arguments:

- `preset?`: string

### `sky.get`

**Get Sky** · _read-only_, _idempotent_

Reads a .sky profile: every key (defaults included) and warnings about out-of-range values.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {atmosphere?: {aerialPerspectiveScale?: number, atmosphereHeight?: number, groundAlbedo?: number[3], mieAbsorption?: number, mieAnisotropy?: number, mieColor?: number[3], mieScaleHeight?: number, mieScattering?: number, moonColor?: number[3], moonDiameter?: number, moonIlluminance?: number, multipleScattering?: number, nightSkyColor?: number[3], ozoneAbsorption?: number[3], planetRadius?: number, rayleighScaleHeight?: number, rayleighScattering?: number[3], starBrightness?: number, sunColor?: number[3], sunDiameter?: number, sunDiskIntensity?: number, sunIlluminance?: number}, clouds?: {bottom?: number, color?: number[3], coverage?: number, density?: number, detail?: number, enabled?: boolean, seed?: integer, shadowStrength?: number, silverLining?: number, top?: number, type?: number, weatherScale?: number, windDirection?: number[2], windSpeed?: number}, nightExposure?: number, tints?: [object]}
- `warnings`: [string]

### `sky.new`

**New Sky**

Writes a .sky profile in `folder` (default: the Assets root) from a `preset` (default earth) with optional `settings` overrides (nested objects merge), and imports it. Returns the asset, its contents and warnings. Use it with sky.assign, tweak it with sky.edit. A .sky profile is the physically based sky of SceneEnvironment.sky = "atmosphere" (every key optional): atmosphere {planetRadius km (6360), atmosphereHeight km (100), rayleighScattering [r,g,b] per Mm (5.802, 13.558, 33.1: a blue sky; more red: a red sky), rayleighScaleHeight km (8), mieScattering per Mm (3.996; higher = hazier, paler), mieAbsorption (0.444; higher = smoggy), mieColor [r,g,b], mieScaleHeight km (1.2), mieAnisotropy (0.8: glow around the sun), ozoneAbsorption [r,g,b], groundAlbedo [r,g,b], multipleScattering (1), sunIlluminance (3 = a bright day, the light's intensity), sunColor, sunDiameter degrees (0.9), sunDiskIntensity, moonIlluminance (0.08), moonColor, moonDiameter degrees, starBrightness, nightSkyColor, aerialPerspectiveScale (4: haze over distant geometry, x world distance)}; clouds {enabled, coverage 0..1, type 0 stratus..1 cumulus, density, bottom/top meters (1500/4000), windDirection [x,z], windSpeed m/s, weatherScale km per weather tile, detail 0..1 (wispy edges), color, shadowStrength 0..1, silverLining, seed}; tints [{hour 0..24, sky, sun, ambient, fog, clouds (rgb multipliers), exposure EV, saturation, contrast, gain [r,g,b]}] interpolated by hour (wrapping at midnight); nightExposure EV (2.5) added at full night. Presets: earth (Earth's air, fair-weather cumulus, warm dawn and dusk grading); clear (Earth's air without clouds); overcast (a low grey stratus deck, soft light, no sun shadows to speak of); stormy (towering dark cumulus, strong wind, dim cold light); pale (the Pale Reaches: thin, hazy, washed-out sky, cold light, low saturation); red (the Blackglass Waste: red dusty air, ash haze, orange sun, red grading); golden (stylized golden hour: warm sun, saturated, soft haze). The scene uses it with SceneEnvironment.skyProfile (path, "asset:<id>" or "preset:<name>"); SkyVolume components (profile, shape box|sphere, size, radius, blendDistance, priority, weight, isGlobal) blend zone skies over it; a TimeOfDay component (time, dayLength s, speed, startTime, latitude, dayOfYear, northAngle, moonPhase, moonCycleDays, drivesLight) moves the sun and moon and drives the first DirectionalLight.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: string
- `settings?`: any — Any JSON value.

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {atmosphere?: {aerialPerspectiveScale?: number, atmosphereHeight?: number, groundAlbedo?: number[3], mieAbsorption?: number, mieAnisotropy?: number, mieColor?: number[3], mieScaleHeight?: number, mieScattering?: number, moonColor?: number[3], moonDiameter?: number, moonIlluminance?: number, multipleScattering?: number, nightSkyColor?: number[3], ozoneAbsorption?: number[3], planetRadius?: number, rayleighScaleHeight?: number, rayleighScattering?: number[3], starBrightness?: number, sunColor?: number[3], sunDiameter?: number, sunDiskIntensity?: number, sunIlluminance?: number}, clouds?: {bottom?: number, color?: number[3], coverage?: number, density?: number, detail?: number, enabled?: boolean, seed?: integer, shadowStrength?: number, silverLining?: number, top?: number, type?: number, weatherScale?: number, windDirection?: number[2], windSpeed?: number}, nightExposure?: number, tints?: [object]}
- `warnings`: [string]

### `sky.open`

**Open in Sky Builder** · _idempotent_

Opens a .sky file in the editor's Sky tab (a sample plain under the profile, a time-of-day scrubber and Play, presets and the profile's keys) and brings the tab to the front; `time` sets the hour shown. view.screenshot {source: "panel", panel: "skyBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `time?`: number

Result:

- `path`: string

### `sky.preview`

**Preview Sky** · _read-only_, _idempotent_, _deferred_

Returns one PNG of a .sky profile (or `preset`) over a sample plain with spheres, pillars and distant mountains, one tile per hour (`hours`, default dawn 6, noon 12, sunset 18.5, night 23; `size` tile width, default 384). Clouds take a few frames to settle, so tiles are a little noisier than the game. Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `hours?`: [number]
- `path?`: string
- `preset?`: string
- `size?`: integer

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `summary`: string
- `warnings`: [string]

### `sky.set`

**Set Sky** · _undoable_, _idempotent_

Replaces a .sky profile's whole contents (`profile`, or a `preset`) and reimports it; scenes and volumes using it update. Undoable. For a few changes, sky.edit is shorter. A .sky profile is the physically based sky of SceneEnvironment.sky = "atmosphere" (every key optional): atmosphere {planetRadius km (6360), atmosphereHeight km (100), rayleighScattering [r,g,b] per Mm (5.802, 13.558, 33.1: a blue sky; more red: a red sky), rayleighScaleHeight km (8), mieScattering per Mm (3.996; higher = hazier, paler), mieAbsorption (0.444; higher = smoggy), mieColor [r,g,b], mieScaleHeight km (1.2), mieAnisotropy (0.8: glow around the sun), ozoneAbsorption [r,g,b], groundAlbedo [r,g,b], multipleScattering (1), sunIlluminance (3 = a bright day, the light's intensity), sunColor, sunDiameter degrees (0.9), sunDiskIntensity, moonIlluminance (0.08), moonColor, moonDiameter degrees, starBrightness, nightSkyColor, aerialPerspectiveScale (4: haze over distant geometry, x world distance)}; clouds {enabled, coverage 0..1, type 0 stratus..1 cumulus, density, bottom/top meters (1500/4000), windDirection [x,z], windSpeed m/s, weatherScale km per weather tile, detail 0..1 (wispy edges), color, shadowStrength 0..1, silverLining, seed}; tints [{hour 0..24, sky, sun, ambient, fog, clouds (rgb multipliers), exposure EV, saturation, contrast, gain [r,g,b]}] interpolated by hour (wrapping at midnight); nightExposure EV (2.5) added at full night. Presets: earth (Earth's air, fair-weather cumulus, warm dawn and dusk grading); clear (Earth's air without clouds); overcast (a low grey stratus deck, soft light, no sun shadows to speak of); stormy (towering dark cumulus, strong wind, dim cold light); pale (the Pale Reaches: thin, hazy, washed-out sky, cold light, low saturation); red (the Blackglass Waste: red dusty air, ash haze, orange sun, red grading); golden (stylized golden hour: warm sun, saturated, soft haze). The scene uses it with SceneEnvironment.skyProfile (path, "asset:<id>" or "preset:<name>"); SkyVolume components (profile, shape box|sphere, size, radius, blendDistance, priority, weight, isGlobal) blend zone skies over it; a TimeOfDay component (time, dayLength s, speed, startTime, latitude, dayOfYear, northAngle, moonPhase, moonCycleDays, drivesLight) moves the sun and moon and drives the first DirectionalLight. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `preset?`: string
- `profile?`: {atmosphere?: {aerialPerspectiveScale?: number, atmosphereHeight?: number, groundAlbedo?: number[3], mieAbsorption?: number, mieAnisotropy?: number, mieColor?: number[3], mieScaleHeight?: number, mieScattering?: number, moonColor?: number[3], moonDiameter?: number, moonIlluminance?: number, multipleScattering?: number, nightSkyColor?: number[3], ozoneAbsorption?: number[3], planetRadius?: number, rayleighScaleHeight?: number, rayleighScattering?: number[3], starBrightness?: number, sunColor?: number[3], sunDiameter?: number, sunDiskIntensity?: number, sunIlluminance?: number}, clouds?: {bottom?: number, color?: number[3], coverage?: number, density?: number, detail?: number, enabled?: boolean, seed?: integer, shadowStrength?: number, silverLining?: number, top?: number, type?: number, weatherScale?: number, windDirection?: number[2], windSpeed?: number}, nightExposure?: number, tints?: [object]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {atmosphere?: {aerialPerspectiveScale?: number, atmosphereHeight?: number, groundAlbedo?: number[3], mieAbsorption?: number, mieAnisotropy?: number, mieColor?: number[3], mieScaleHeight?: number, mieScattering?: number, moonColor?: number[3], moonDiameter?: number, moonIlluminance?: number, multipleScattering?: number, nightSkyColor?: number[3], ozoneAbsorption?: number[3], planetRadius?: number, rayleighScaleHeight?: number, rayleighScattering?: number[3], starBrightness?: number, sunColor?: number[3], sunDiameter?: number, sunDiskIntensity?: number, sunIlluminance?: number}, clouds?: {bottom?: number, color?: number[3], coverage?: number, density?: number, detail?: number, enabled?: boolean, seed?: integer, shadowStrength?: number, silverLining?: number, top?: number, type?: number, weatherScale?: number, windDirection?: number[2], windSpeed?: number}, nightExposure?: number, tints?: [object]}
- `warnings`: [string]

### `sky.time`

**Set Time of Day** · _undoable_

Reads or sets the scene's TimeOfDay (made on the environment entity when missing): time (hour 0-24), speed, dayLength (s), latitude, dayOfYear, moonPhase. Returns the clock and the sun's elevation and the sun and moon directions. With no arguments, only reads. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `dayLength?`: number
- `dayOfYear?`: integer
- `latitude?`: number
- `moonPhase?`: number
- `speed?`: number
- `time?`: number

Result:

- `clock`: {day?: integer, dayLength?: number, dayOfYear?: integer, drivesLight?: boolean, latitude?: number, moonCycleDays?: number, moonPhase?: number, northAngle?: number, speed?: number, startTime?: number, time?: number}
- `moonDirection`: number[3] — [x, y, z]
- `sunDirection`: number[3] — [x, y, z]
- `sunElevation`: number

## spawner

### `spawner.get`

**Get Spawner** · _read-only_, _idempotent_

A spawner's settings (from its .spawner file when it uses one), position, spawn spots, warnings (no prefab, prefabs or paths missing from the project, impossible numbers) and, while playing, its live state: spawns alive, each slot (its mob, rare or not, seconds to respawn), players nearby and the respawn time that gives, the rare and its timer.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `alive?`: integer
- `asset`: string
- `currentRespawnTime?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name`: string
- `playersNearby?`: integer
- `position`: number[3] — [x, y, z]
- `rareAlive?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `rareReadyIn?`: number
- `settings`: {behavior?: string, count?: integer, dynamicRespawn?: {minimum?: number, perPlayer?: number, radius?: number, threshold?: integer}, group?: string, maxLevel?: integer, minLevel?: integer, patrolPath?: string, points?: [number[3]], prefab?: string, radius?: number, rare?: {chance?: number, points?: [number[3]], prefab?: string, timer?: number}, respawnTime?: number}
- `slots?`: [{alive: boolean, entity?: entity id, rare: boolean, respawnIn?: number}]
- `spots`: [number[3]]
- `warnings`: [string]

### `spawner.new`

**New Spawner** · _undoable_

Places a spawner in the scene (an entity with a Spawner component at `position`), as one undoable step: while playing it keeps `count` copies of a prefab alive around it, respawning each after it dies (faster with players near), with an optional rare and social pack. Spawned mobs get MobBehavior (aggro, social aggro, leash and evade at 60 m), Threat, Target and the stock "MMO Mob" behavior tree when the prefab has none. `file` also writes the settings to a .spawner file the component uses (shared by many spawners); `asset` uses an existing one. The Scene view shows its radius and points. Returns spawner.get's result. Spawner settings (every key optional): prefab (path under Assets/ or asset:<id>), count (1), radius (5 m; random spots), points ([[x, y, z]] offsets used in turn instead of the radius), respawnTime (300 s), minLevel / maxLevel (0: the prefab's), group (social pack id), patrolPath (a .path), behavior (tree for spawns without one; default "MMO Mob"), rare {prefab, chance (0.1 per (re)spawn once its timer passed), timer (seconds after start or its death), points}, dynamicRespawn {radius (0: off), perPlayer (0.1 faster per player), threshold (1 player), minimum (0.25 of respawnTime)}. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: string
- `file?`: string
- `name?`: string
- `parent?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `position?`: number[3] — [x, y, z]
- `settings?`: any — Any JSON value.

Result:

- `alive?`: integer
- `asset`: string
- `currentRespawnTime?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name`: string
- `playersNearby?`: integer
- `position`: number[3] — [x, y, z]
- `rareAlive?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `rareReadyIn?`: number
- `settings`: {behavior?: string, count?: integer, dynamicRespawn?: {minimum?: number, perPlayer?: number, radius?: number, threshold?: integer}, group?: string, maxLevel?: integer, minLevel?: integer, patrolPath?: string, points?: [number[3]], prefab?: string, radius?: number, rare?: {chance?: number, points?: [number[3]], prefab?: string, timer?: number}, respawnTime?: number}
- `slots?`: [{alive: boolean, entity?: entity id, rare: boolean, respawnIn?: number}]
- `spots`: [number[3]]
- `warnings`: [string]

### `spawner.preview`

**Preview Spawner** · _read-only_, _idempotent_

What a spawner will do, without playing: how many it keeps, where, its respawn time with 0…`players` players near (dynamic respawn), the most kills per hour it allows, its level range, and how long its rare takes to show on average once its timer passed (count spawns respawning, each rolling the chance). The Scene view draws its radius and points (rare points in gold).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `players?`: integer

Result:

- `count`: integer
- `killsPerHour`: number
- `killsPerHourBusy`: number
- `levels`: string
- `rare?`: {chance?: number, points?: [number[3]], prefab?: string, timer?: number}
- `rareExpectedWait?`: number
- `respawnTimes`: [{players: integer, seconds: number}]
- `spawner`: {alive?: integer, asset: string, currentRespawnTime?: number, entity: entity id, name: string, playersNearby?: integer, position: number[3], rareAlive?: entity id, rareReadyIn?: number, settings: {behavior?: string, count?: integer, dynamicRespawn?: object, group?: string, maxLevel?: integer, minLevel?: integer, patrolPath?: string, points?: [number[3]], prefab?: string, radius?: number, rare?: object, respawnTime?: number}, slots?: [object], spots: [number[3]], warnings: [string]}
- `spots`: [number[3]]
- `warnings`: [string]

### `spawner.set`

**Set Spawner** · _undoable_

Changes some of a spawner's settings (the keys given; others stay) as one undoable step, or points it at a .spawner file with `asset`. A spawner that uses a .spawner file has the file changed instead (every spawner using it picks it up, while playing too). Returns spawner.get's result. Spawner settings (every key optional): prefab (path under Assets/ or asset:<id>), count (1), radius (5 m; random spots), points ([[x, y, z]] offsets used in turn instead of the radius), respawnTime (300 s), minLevel / maxLevel (0: the prefab's), group (social pack id), patrolPath (a .path), behavior (tree for spawns without one; default "MMO Mob"), rare {prefab, chance (0.1 per (re)spawn once its timer passed), timer (seconds after start or its death), points}, dynamicRespawn {radius (0: off), perPlayer (0.1 faster per player), threshold (1 player), minimum (0.25 of respawnTime)}. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: string
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `settings?`: any — Any JSON value.

Result:

- `alive?`: integer
- `asset`: string
- `currentRespawnTime?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name`: string
- `playersNearby?`: integer
- `position`: number[3] — [x, y, z]
- `rareAlive?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `rareReadyIn?`: number
- `settings`: {behavior?: string, count?: integer, dynamicRespawn?: {minimum?: number, perPlayer?: number, radius?: number, threshold?: integer}, group?: string, maxLevel?: integer, minLevel?: integer, patrolPath?: string, points?: [number[3]], prefab?: string, radius?: number, rare?: {chance?: number, points?: [number[3]], prefab?: string, timer?: number}, respawnTime?: number}
- `slots?`: [{alive: boolean, entity?: entity id, rare: boolean, respawnIn?: number}]
- `spots`: [number[3]]
- `warnings`: [string]

## sprite

### `sprite.draw`

**Draw Sprite** · _undoable_

Draws on one cel (`frame`, `layer`) of a .sprite file in one undoable step: `pixels` (row strings stamped at `x`, `y`; "." keeps the pixel, or erases with `clear`) then `ops` in order: drawing ({tool pencil|line|rect|fill|eraser, points [[x, y], …], color, filled}, optionally mirrored with `mirrorX` / `mirrorY`) and selections ({tool move, rect [x, y, w, h], to [x, y]} cuts and pastes; {tool copy, rect, to, fromFrame, fromLayer, merged} pastes pixels from this or another cel, `merged` takes the frame's visible pixels; {tool clear, rect} erases). Transparent pixels don't cover when pasted. A color is a palette index (0 = first), a row character ("3", "a", "." transparent) or a hex color (added to the palette if missing). Returns `preview`: the frame's visible pixels as rows. Rows: "." transparent, 0-9 a-z A-Z palette entries 0-61. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `clear?`: boolean
- `color?`: any — Any JSON value.
- `frame?`: integer
- `layer?`: any — Any JSON value.
- `mirrorX?`: boolean
- `mirrorY?`: boolean
- `ops?`: [{color?: any, filled?: boolean, fromFrame?: integer, fromLayer?: any, merged?: boolean, points?: [integer[2]], rect?: integer[4], to?: integer[2], tool: string (9 cases)}]
- `path?`: string
- `pixels?`: [string]
- `x?`: integer
- `y?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `atlasColumns`: integer
- `clips`: [{events?: [string], fps: number, frames: [integer], mode: string, name: string}]
- `frames`: [integer]
- `height`: integer
- `layers`: [{blend: string, name: string, opacity: number, visible: boolean}]
- `palette`: [string]
- `path`: string
- `preview?`: [string]
- `previewFrame?`: integer
- `sheet?`: {colorsFound: integer, columns: integer, quantized: boolean, rows: integer}
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `tags`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `texture`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]
- `width`: integer

### `sprite.edit`

**Edit Sprite** · _undoable_

Changes a .sprite file's structure in one undoable step, in this order: `palette` / `addColors`, canvas `width` / `height`, layers (`addLayers`, `removeLayers`, `updateLayers` [{name, rename, visible, opacity, blend normal|multiply|add|screen|overlay}]), frames (`addFrames` blank or copies of `copyFrame` at `insertAt`, `removeFrames`), timing (`duration` for all, `durations` per frame, ms), `copyCels` ([{fromFrame, fromLayer, toFrame, toLayer, rect [x, y, w, h], x, y, merged, replace}]: copy / paste pixels between cels; default the whole cel to the same place, transparent pixels don't cover unless `replace`), tags (`tags` replaces all, `addTags`, `removeTags`; a tag {name, from, to, mode loop|once|pingPong, events [{frame, name}]} becomes a SpriteAnimator clip whose events fire when it reaches those frames), frame events (`addEvents` / `removeEvents` [{tag, frame, name}]), then `pivot` and `pixelsPerUnit`. Returns the summary and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addColors?`: [string]
- `addEvents?`: [{frame?: integer, name?: string, tag: string}]
- `addFrames?`: integer
- `addLayers?`: [string]
- `addTags?`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `copyCels?`: [{fromFrame: integer, fromLayer?: any, merged?: boolean, rect?: integer[4], replace?: boolean, toFrame: integer, toLayer?: any, x?: integer, y?: integer}]
- `copyFrame?`: integer
- `duration?`: integer
- `durations?`: [integer]
- `height?`: integer
- `insertAt?`: integer
- `palette?`: any — Any JSON value.
- `path?`: string
- `pivot?`: number[2] — [x, y]
- `pixelsPerUnit?`: number
- `removeEvents?`: [{frame?: integer, name?: string, tag: string}]
- `removeFrames?`: [integer]
- `removeLayers?`: [string]
- `removeTags?`: [string]
- `tags?`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `updateLayers?`: [{blend?: "normal" \| "multiply" \| "add" \| "screen" \| "overlay", name: string, opacity?: number, rename?: string, visible?: boolean}]
- `width?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `atlasColumns`: integer
- `clips`: [{events?: [string], fps: number, frames: [integer], mode: string, name: string}]
- `frames`: [integer]
- `height`: integer
- `layers`: [{blend: string, name: string, opacity: number, visible: boolean}]
- `palette`: [string]
- `path`: string
- `preview?`: [string]
- `previewFrame?`: integer
- `sheet?`: {colorsFound: integer, columns: integer, quantized: boolean, rows: integer}
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `tags`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `texture`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]
- `width`: integer

### `sprite.get`

**Get Sprite** · _read-only_, _idempotent_

Reads a .sprite file: the whole contents (`sprite`, cels as row strings), a summary (layers, frame durations, tags, the clips they become, atlas columns), the texture reference and warnings. With `frame`, also `preview`: that frame's visible pixels as rows.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `frame?`: integer
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `atlasColumns`: integer
- `clips`: [{events?: [string], fps: number, frames: [integer], mode: string, name: string}]
- `frames`: [integer]
- `height`: integer
- `layers`: [{blend: string, name: string, opacity: number, visible: boolean}]
- `palette`: [string]
- `path`: string
- `preview?`: [string]
- `previewFrame?`: integer
- `sheet?`: {colorsFound: integer, columns: integer, quantized: boolean, rows: integer}
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `tags`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `texture`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]
- `width`: integer

### `sprite.importSheet`

**Import Sprite Sheet**

Turns a sprite sheet image (`image` asset, `imagePath` under Assets/, or a `file` anywhere; PNG, JPEG or TGA) into a .sprite: cells of `frameWidth` x `frameHeight` (or the size that gives `columns` x `rows`), after `margin` around the sheet and `spacing` between cells, read left to right, top to bottom, become frames (at most `frames`; empty cells at the end are dropped). Pixels map to `palette` (a preset or hex colors, nearest color) or, by default, to the sheet's own colors, reduced to `maxColors` (default 62) by median cut. Pixels less opaque than `alphaThreshold` (default 128) become transparent. Every frame lasts `duration` ms (default 100); `tags`, `pivot` and `pixelsPerUnit` are set as given. Writes a new file (`folder`, `name`; default next to the image, named after it) or replaces the .sprite at `into` (undoable). Returns the sprite summary, `sheet` {columns, rows, colorsFound, quantized} and warnings.

Arguments:

- `alphaThreshold?`: integer
- `columns?`: integer
- `duration?`: integer
- `file?`: string
- `folder?`: string
- `frameHeight?`: integer
- `frameWidth?`: integer
- `frames?`: integer
- `image?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `imagePath?`: string
- `into?`: string
- `margin?`: integer
- `maxColors?`: integer
- `name?`: string
- `palette?`: any — Any JSON value.
- `pivot?`: number[2] — [x, y]
- `pixelsPerUnit?`: number
- `rows?`: integer
- `spacing?`: integer
- `tags?`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `atlasColumns`: integer
- `clips`: [{events?: [string], fps: number, frames: [integer], mode: string, name: string}]
- `frames`: [integer]
- `height`: integer
- `layers`: [{blend: string, name: string, opacity: number, visible: boolean}]
- `palette`: [string]
- `path`: string
- `preview?`: [string]
- `previewFrame?`: integer
- `sheet?`: {colorsFound: integer, columns: integer, quantized: boolean, rows: integer}
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `tags`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `texture`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]
- `width`: integer

### `sprite.new`

**New Sprite**

Writes a .sprite file in `folder` (default: the Assets root): a blank `width` x `height` canvas with `palette` and `frames` blank frames, or `sprite`. Draw on it with sprite.draw, add frames, layers and tags with sprite.edit. Returns the asset, its texture reference, layers, frames, clips and warnings. A .sprite file is pixel art (every key optional): width and height (1-256, default 16), palette (hex colors, up to 62), layers (bottom first: name, visible, opacity 0-1, blend normal|multiply|add|screen|overlay, cels: one list of row strings per frame), frames ({duration} in ms), tags ({name, from, to, mode loop|once|pingPong, events [{frame, name}]}: inclusive frame ranges, one animation clip each, firing its events when it reaches those frames), pivot ([x, y] 0-1 from the bottom-left, default [0.5, 0]) and pixelsPerUnit (default 16). In a row string each character is one pixel: "." is transparent and 0-9, a-z, A-Z are palette entries 0-61 ("0" is the first color, "a" the 11th). It imports as a texture (sub-asset "texture"): the frames in a grid, frame i in cell i, so indices stay stable for SpriteAnimator clips and tile sets. Palette presets: pico8, db16, db32, gameboy, grayscale.

Arguments:

- `folder?`: string
- `frames?`: integer
- `height?`: integer
- `name?`: string
- `palette?`: any — Any JSON value.
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `width?`: integer

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `atlasColumns`: integer
- `clips`: [{events?: [string], fps: number, frames: [integer], mode: string, name: string}]
- `frames`: [integer]
- `height`: integer
- `layers`: [{blend: string, name: string, opacity: number, visible: boolean}]
- `palette`: [string]
- `path`: string
- `preview?`: [string]
- `previewFrame?`: integer
- `sheet?`: {colorsFound: integer, columns: integer, quantized: boolean, rows: integer}
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `tags`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `texture`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]
- `width`: integer

### `sprite.open`

**Open in Pixel Sprite Builder** · _idempotent_

Opens a .sprite file in the editor's Pixel Sprite Builder tab (canvas with drawing tools, palette, layers, frames with onion skin, tags and an animation preview) and brings the tab to the front. view.screenshot {source: "panel", panel: "spriteBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `sprite.set`

**Set Sprite** · _undoable_, _idempotent_

Replaces a .sprite file's whole contents and reimports it. Undoable. To draw, sprite.draw is shorter; for frames, layers, tags and the palette, sprite.edit. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `sprite`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `atlasColumns`: integer
- `clips`: [{events?: [string], fps: number, frames: [integer], mode: string, name: string}]
- `frames`: [integer]
- `height`: integer
- `layers`: [{blend: string, name: string, opacity: number, visible: boolean}]
- `palette`: [string]
- `path`: string
- `preview?`: [string]
- `previewFrame?`: integer
- `sheet?`: {colorsFound: integer, columns: integer, quantized: boolean, rows: integer}
- `sprite?`: {frames?: [object], height?: integer, layers?: [object], palette?: [string], pivot?: number[2], pixelsPerUnit?: number, tags?: [object], width?: integer}
- `tags`: [{events?: [object], from?: integer, mode?: "loop" \| "once" \| "pingPong", name?: string, to?: integer}]
- `texture`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]
- `width`: integer

## stats

### `stats.get`

**Stats** · _read-only_, _idempotent_

Returns the stats panel's numbers: FPS, frame / CPU / GPU times in milliseconds with each GPU pass, draw calls, triangles, the viewport's size and culling, entity count, undo depth and play state. Frame numbers are missing headless.

Arguments: none.

Result:

- `backend?`: string
- `device?`: string
- `drawCalls?`: integer
- `entities`: integer
- `fps?`: number
- `frameMilliseconds?`: number
- `gpuMilliseconds?`: number
- `gpuPasses`: [{milliseconds: number, name: string}]
- `playing`: boolean
- `redoDepth`: integer
- `renderMilliseconds?`: number
- `triangles?`: integer
- `uiPaintMilliseconds?`: number
- `undoDepth`: integer
- `updateMilliseconds?`: number
- `viewport?`: [integer]
- `viewportCulled?`: integer
- `viewportDrawn?`: integer

## steam

### `steam.depots`

**Lay Out Steam Depots**

Lays out the project's exported builds as Steam depots for steamcmd (Roadmap 7C), without running it or uploading: under build.steam.output (default Build/steam) scripts/app_build_<app>.vdf (AppID, Desc, SetLive for build.steam.branch unless it is default, the depots), scripts/depot_build_<depot>.vdf per platform (ContentRoot, a recursive FileMapping, FileExclusions for steam_appid.txt and debug symbols), content/<platform>/ (a copy of Build/<platform>-<arch>/ from game.build) and README.txt with the steamcmd command. Set build.steam {appID, depots: {windows, macos, linux}, description, branch} with settings.setProject first (IDs from the Steamworks partner site; never commit real ones to a public repository). The Steamworks redistributable is copied into each depot from STEAMWORKS_SDK when the editor has it set; otherwise a warning says the game will run without Steam. Exported builds of projects with runtime.steam on carry steam_appid.txt for development runs; depots leave it out. Returns the scripts, content folders, file counts, warnings and the upload command.

Arguments:

- `configuration?`: "release" \| "debug"
- `platforms?`: [string]

Result:

- `appBuildScript`: string
- `command`: string
- `contentFolders`: object
- `depotScripts`: object
- `fileCounts`: object
- `output`: string
- `steamLibraries`: [string]
- `warnings`: [string]

## strings

### `strings.check`

**Check Localization** · _read-only_, _idempotent_

Checks the project's localization: every Dialogue line/option key, UI widget textKey and Timeline subtitle key against the .strings files. Returns the keys no table has (missingKeys), the ones each language doesn't translate, table keys nothing names (unusedKeys; game code may use them), each file's warnings (the string tables' own included) and translation progress per language.

Arguments: none.

Result:

- `files`: [{keys: integer, path: string, warnings: [string]}]
- `missingKeys`: [string]
- `progress`: [string]
- `untranslated`: object
- `unusedKeys`: [string]

### `strings.edit`

**Edit String Table** · _undoable_

Changes part of a .strings file in one undoable step, in this order: baseLanguage, addLanguages, removeLanguages, fonts, renameKeys, removeKeys, strings (add or merge by key), set (key → language → text; "" clears; unknown keys are added). Languages that values are written in join `languages`. Returns progress and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addLanguages?`: [string]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `baseLanguage?`: string
- `fonts?`: object
- `path?`: string
- `removeKeys?`: [string]
- `removeLanguages?`: [string]
- `renameKeys?`: object
- `set?`: object
- `strings?`: [{comment?: string, key?: string, values?: object}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `baseLanguage`: string
- `keyCount`: integer
- `languages`: [string]
- `path`: string
- `progress`: [string]
- `warnings`: [string]

### `strings.examples`

**String Table Examples** · _read-only_, _idempotent_

Lists example .strings tables to copy or adapt: menu (a main menu in English, French, German and Japanese, with a Japanese fallback font), plurals (counts in English, French, Russian, Polish, Arabic and Japanese, showing each language's plural forms), dialogue (keys for the starter dialogue's lines, as Make Keys names them). With `name`, returns that table; strings.new {example} writes one.

Arguments:

- `name?`: string

### `strings.export`

**Export Strings as CSV** · _idempotent_

Returns a .strings file as CSV for translators (RFC 4180: header key,comment,<base language>,<other languages>; fields with commas, quotes or line breaks are quoted with quotes doubled; a plural takes one row per form, keyed "key#one", "key#few"…), and writes it to `file` when given. `languages` picks columns; `untranslatedOnly` keeps keys still missing one of them. Bring the translation back with strings.import.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `file?`: string
- `languages?`: [string]
- `path?`: string
- `untranslatedOnly?`: boolean

Result:

- `csv`: string
- `file?`: string
- `rows`: integer

### `strings.get`

**Get String Table** · _read-only_, _idempotent_

Reads a .strings file: languages, fonts and strings as stored (optionally only keys with a `prefix`, or `untranslatedIn` a language), translation progress per language and warnings.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `prefix?`: string
- `untranslatedIn?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `progress`: [string]
- `table`: {baseLanguage?: string, fonts?: object, languages?: [string], strings?: [object]}
- `warnings`: [string]

### `strings.import`

**Import CSV into Strings** · _undoable_

Reads a translator's CSV (from `csv` or `file`) into a .strings file as one undoable step: a `key` column, an optional `comment` column and one column per language code (new languages are added); "key#one" rows are plural forms. RFC 4180 quoting (commas, doubled quotes, line breaks inside quotes; \r\n or \n; a byte order mark is skipped). Mode merge (default: empty cells keep the old text) or replace. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `csv?`: string
- `file?`: string
- `mode?`: "merge" \| "replace"
- `path?`: string

Result:

- `added`: [string]
- `addedLanguages`: [string]
- `importWarnings`: [string]
- `strings`: {asset: asset id, baseLanguage: string, keyCount: integer, languages: [string], path: string, progress: [string], warnings: [string]}
- `updatedCells`: integer

### `strings.language`

**Preview Language**

Reads or sets the language the editor shows game text in (Localization.current: play mode, the Game view's UI layouts, dialogue boxes, subtitles, the UI Builder and Dialogue previews). Games pick the system's language at startup (the best match among the project's languages) unless game code calls Localization.current.setLanguage. `language: "system"` goes back to the system's choice.

Arguments:

- `language?`: string

Result:

- `baseLanguage`: string
- `keyCount`: integer
- `language`: string
- `languages`: [string]
- `systemLanguages`: [string]

### `strings.new`

**New String Table**

Writes a .strings file in `folder` (default: the Assets root) from the starter (English and French, one key), an `example`, or the given baseLanguage / languages / fonts / strings, and imports it. Returns the languages, translation progress and warnings. Change it with strings.edit, strings.set or strings.import (CSV). A .strings file is a localization string table (every key optional): baseLanguage ("en": every key should have it; lookups fall back to it), languages ["en", "fr", "ja", "pt-BR"...] (BCP 47 codes), fonts {language: font file under Assets/ or absolute path} (a fallback font searched first for that language's scripts the main font lacks: CJK, Thai...), strings [{key, comment (for translators), values {language: "text" | plural forms {"one": "{count} item", "other": "{count} items"}}}]. Plural categories are CLDR's (zero one two few many other); each language needs the ones it uses (en: one other; fr: one many other; ru/pl: one few many other; ar: all six; ja/zh/ko: other). {name} placeholders are filled by game code (Localization.current.text(key, count:arguments:)), {count} by the count. Lookup falls back language -> parent ("pt-BR" -> "pt") -> base language -> the text written in the builder (or the key). Dialogue lines/options (`key`), UI widgets (`textKey`) and Timeline subtitle keys (`key`) name keys instead of text. Every .strings file in the project is merged (first file by path wins a duplicate key). Warnings: untranslated strings per language, missing plural forms, placeholders a translation drops, duplicate keys, missing fonts.

Arguments:

- `baseLanguage?`: string
- `example?`: string
- `folder?`: string
- `fonts?`: object
- `languages?`: [string]
- `name?`: string
- `strings?`: [{comment?: string, key?: string, values?: object}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `baseLanguage`: string
- `keyCount`: integer
- `languages`: [string]
- `path`: string
- `progress`: [string]
- `warnings`: [string]

### `strings.open`

**Open in Strings** · _idempotent_

Opens a .strings file in the editor's Strings tab (a table: one row per key, one column per language, untranslated cells marked; filter, add keys and languages, CSV import/export) and brings the tab to the front. view.screenshot {source: "panel", panel: "strings"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `language?`: string
- `path?`: string

Result:

- `path`: string

### `strings.preview`

**Preview Strings** · _read-only_, _idempotent_

Returns a PNG of a .strings file as players see it: one row per key, one column per language, each drawn with the engine's UI font and that language's fallback font (`fonts`), so missing glyphs (boxes) and overlong translations show. Untranslated cells show the fallback text in grey on red. Plurals show the form for `count` (default 1). Works without the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `count?`: number
- `keys?`: [string]
- `languages?`: [string]
- `limit?`: integer
- `path?`: string

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `rows`: object
- `warnings`: [string]

### `strings.set`

**Set String Table** · _undoable_, _idempotent_

Replaces a .strings file's whole contents and reimports it (running games and play mode show the new text). Undoable. For a few changes, strings.edit is shorter. A .strings file is a localization string table (every key optional): baseLanguage ("en": every key should have it; lookups fall back to it), languages ["en", "fr", "ja", "pt-BR"...] (BCP 47 codes), fonts {language: font file under Assets/ or absolute path} (a fallback font searched first for that language's scripts the main font lacks: CJK, Thai...), strings [{key, comment (for translators), values {language: "text" | plural forms {"one": "{count} item", "other": "{count} items"}}}]. Plural categories are CLDR's (zero one two few many other); each language needs the ones it uses (en: one other; fr: one many other; ru/pl: one few many other; ar: all six; ja/zh/ko: other). {name} placeholders are filled by game code (Localization.current.text(key, count:arguments:)), {count} by the count. Lookup falls back language -> parent ("pt-BR" -> "pt") -> base language -> the text written in the builder (or the key). Dialogue lines/options (`key`), UI widgets (`textKey`) and Timeline subtitle keys (`key`) name keys instead of text. Every .strings file in the project is merged (first file by path wins a duplicate key). Warnings: untranslated strings per language, missing plural forms, placeholders a translation drops, duplicate keys, missing fonts. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `table`: {baseLanguage?: string, fonts?: object, languages?: [string], strings?: [object]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `baseLanguage`: string
- `keyCount`: integer
- `languages`: [string]
- `path`: string
- `progress`: [string]
- `warnings`: [string]

## style

### `style.apply`

**Apply Project Style** · _undoable_

Fixes assets to match the project style: writes each style.check fix into its file (only that value; the rest of the file stays) for one `path`, a list of `paths` or every styled asset, optionally only some `rules`, as one undo step. Returns the files changed, the fixes and what the check still finds (excluded assets are left alone). Undoable (one step; edit.undo reverts it).

Arguments:

- `path?`: string
- `paths?`: [string]
- `rules?`: [string]

Result:

- `changed`: [string]
- `fixed`: integer
- `fixes`: object
- `remaining`: integer
- `summary`: string
- `warnings`: [string]

### `style.check`

**Check Project Style** · _read-only_, _idempotent_

Reports the assets that don't match the project style: per value its `asset`, `field` ("parts[2].color"), `rule` (palette, saturation, value, roughness, metalness, edgeWear, texelDensity, pixelsPerUnit, pixelGrid, paletteLock), `severity` (info: small, the importer applies it anyway; warning; error: far off), a `message` naming the nearest palette color or the range, the file's `value` and the `fix` style.apply writes. Excluded assets (the style's `exclude`) are listed apart. `preset` checks against a preset without changing the project. Read-only.

Arguments:

- `limit?`: integer
- `path?`: string
- `paths?`: [string]
- `preset?`: string
- `severity?`: string

Result:

- `checked`: integer
- `counts`: object
- `excluded`: [string]
- `issues`: [{asset: string, field: string, fix: any, message: string, path: [integer], rule: string (10 cases), severity: "info" \| "warning" \| "error", value: any}]
- `more`: integer
- `summary`: string

### `style.get`

**Get Project Style** · _read-only_, _idempotent_

Reads the project style (Assets/Project.style): its keys, how colors are styled, problems with it and the style check's one-line summary. `exists` false: the project has no style (style.set makes one). Assets/Project.style (every key optional): preset (informational), colors free|range|palette (default: palette when there is one, else range), palette {"name": "#rrggbb" or [r,g,b] sRGB}, palettes {category: {name: color}} (categories: a mesh build part's look name or "metal", a character's skin|body|legs|accent|eyes, hair (grooms), cloth, terrain, water and sky (these two only with a palette of their own)), saturation [min, max] and value [min, max] (HSV 0..1, range colors), roughness [min, max], metalness any|binary|none, edgeWear 0..1 (mesh build look parts without a wear), texelDensity px/m (look textures and automatic terrain albedo are generated at it; worldUV textures and terrain sizes more than 2x off are reported), pixelArt {pixelsPerUnit, paletteLock (sprite palettes snap to palette)} (sprite pivots must sit on whole pixels), applyOnImport (default true; false only checks), exclude [paths under Assets/, * wildcards] (the per-asset opt-out). Styled files: .meshbuild, .material (plain), .proctex, .character, .groom, .cloth, .sprite, .tilemap, .terrain, .path, .water, .weather.

Arguments: none.

Result:

- `check?`: string
- `colorMode?`: string
- `exists`: boolean
- `path`: string
- `style?`: {applyOnImport?: boolean, colors?: "free" \| "range" \| "palette", edgeWear?: number, exclude?: [string], metalness?: "any" \| "binary" \| "none", palette?: object, palettes?: object, pixelArt?: {paletteLock?: boolean, pixelsPerUnit?: number}, preset?: string, roughness?: number[2], saturation?: number[2], texelDensity?: number, value?: number[2]}
- `warnings`: [string]

### `style.presets`

**Project Style Presets** · _read-only_, _idempotent_

Lists the style presets (realistic, stylized: hand-painted, lowPoly: flat, pixelArt) with a summary and their full style; style.set {preset} starts the project's style from one. Read-only.

Arguments: none.

### `style.set`

**Set Project Style** · _undoable_

Writes the project style in one undoable step: a `preset` or a whole `style`, then `changes` (keys over it; palette and palettes merge by name, null removes), `optOut` / `optIn` asset paths (the per-asset opt-out, `exclude`), or `remove: true` to delete it. Every asset the style covers is reimported with it. Returns the style, its problems and the check's summary; run style.check for the assets that don't match and style.apply to fix them. Assets/Project.style (every key optional): preset (informational), colors free|range|palette (default: palette when there is one, else range), palette {"name": "#rrggbb" or [r,g,b] sRGB}, palettes {category: {name: color}} (categories: a mesh build part's look name or "metal", a character's skin|body|legs|accent|eyes, hair (grooms), cloth, terrain, water and sky (these two only with a palette of their own)), saturation [min, max] and value [min, max] (HSV 0..1, range colors), roughness [min, max], metalness any|binary|none, edgeWear 0..1 (mesh build look parts without a wear), texelDensity px/m (look textures and automatic terrain albedo are generated at it; worldUV textures and terrain sizes more than 2x off are reported), pixelArt {pixelsPerUnit, paletteLock (sprite palettes snap to palette)} (sprite pivots must sit on whole pixels), applyOnImport (default true; false only checks), exclude [paths under Assets/, * wildcards] (the per-asset opt-out). Styled files: .meshbuild, .material (plain), .proctex, .character, .groom, .cloth, .sprite, .tilemap, .terrain, .path, .water, .weather. Undoable (one step; edit.undo reverts it).

Arguments:

- `changes?`: any — Any JSON value.
- `optIn?`: [string]
- `optOut?`: [string]
- `preset?`: string
- `remove?`: boolean
- `style?`: {applyOnImport?: boolean, colors?: "free" \| "range" \| "palette", edgeWear?: number, exclude?: [string], metalness?: "any" \| "binary" \| "none", palette?: object, palettes?: object, pixelArt?: {paletteLock?: boolean, pixelsPerUnit?: number}, preset?: string, roughness?: number[2], saturation?: number[2], texelDensity?: number, value?: number[2]}

Result:

- `check?`: string
- `colorMode?`: string
- `exists`: boolean
- `path`: string
- `style?`: {applyOnImport?: boolean, colors?: "free" \| "range" \| "palette", edgeWear?: number, exclude?: [string], metalness?: "any" \| "binary" \| "none", palette?: object, palettes?: object, pixelArt?: {paletteLock?: boolean, pixelsPerUnit?: number}, preset?: string, roughness?: number[2], saturation?: number[2], texelDensity?: number, value?: number[2]}
- `warnings`: [string]

## table

### `table.edit`

**Edit Data Table** · _undoable_

Changes part of a .table file in one undoable step, in this order: renameColumns, columns (add or replace by name), removeColumns, removeRows, addRows, updateRows (row id → cells; null clears; "id" renames). Running games read the new data. Returns column names, row ids and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addRows?`: [boolean]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `columns?`: [{default?: any, max?: number, min?: number, name?: string, options?: [string], table?: string, type?: string (7 cases)}]
- `path?`: string
- `removeColumns?`: [string]
- `removeRows?`: [string]
- `renameColumns?`: object
- `updateRows?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

### `table.exportCsv`

**Export Data Table as CSV** · _idempotent_

Returns a .table file as CSV text (header `id` plus the column names; fields with commas, quotes or line breaks are quoted), and writes it to `file` when given.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `file?`: string
- `path?`: string

Result:

- `csv`: string
- `file?`: string

### `table.get`

**Get Data Table** · _read-only_, _idempotent_

Reads a .table file: its columns and rows as stored, and the problems with its values and references. For filtered or sorted rows use table.query.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `table`: {columns?: [object], rows?: [boolean]}
- `warnings`: [string]

### `table.importCsv`

**Import CSV into Data Table** · _undoable_

Reads CSV (RFC 4180: quoted fields, doubled quotes, line breaks inside quotes; the header is `id` plus column names, matched by name) from `csv` or `file` into a .table file as one undoable step. Modes: replace, merge (by id), append. Cells that don't fit their column are kept and reported in the table's warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `createColumns?`: boolean
- `csv?`: string
- `file?`: string
- `mode?`: "replace" \| "merge" \| "append"
- `path?`: string

Result:

- `added`: integer
- `createdColumns`: [string]
- `importWarnings`: [string]
- `skippedColumns`: [string]
- `table`: {asset: asset id, columns: [string], path: string, rowCount: integer, rows: [string], warnings: [string]}
- `updated`: integer

### `table.new`

**New Data Table**

Writes a .table file in `folder` (default: the Assets root) with the given `columns` and optional `rows`, and imports it. Returns the asset, column names, row ids and warnings. Change it later with table.edit (add/update/remove rows and columns), table.set (whole contents) or table.importCsv. A data table is a typed spreadsheet for game data: `columns` (each: name, type number|text|bool|color|enum|asset|row, default (value of a row without that cell), options [..] for enum, table (for a row column: another .table path under Assets/; empty means this table), min/max for number) and `rows` (flat objects: {"id": "goblin", "hp": 30, ...}; ids are unique and are how game code finds a row). Values: number, text, bool, color ("#RRGGBB[AA]" or [r,g,b,a] sRGB 0-1), enum (one of options), asset (path under Assets/ or "asset:<id>"), row (a row id). Wrong values are kept and reported in `warnings` (wrong type, unknown enum case, dangling asset or row reference, duplicate ids). Game code reads it with assets.dataTable(path: "Data/enemies.table")?.row("goblin")?.number("hp").

Arguments:

- `columns?`: [{default?: any, max?: number, min?: number, name?: string, options?: [string], table?: string, type?: string (7 cases)}]
- `folder?`: string
- `name?`: string
- `rows?`: [boolean]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

### `table.open`

**Open in Data Table** · _idempotent_

Opens a .table file in the editor's Data Table tab (a grid with sort, filter, bulk edit and CSV import/export) and brings the tab to the front. view.screenshot {source: "panel", panel: "dataTable"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `table.query`

**Query Data Table** · _read-only_, _idempotent_

Finds rows of a .table file by a text `filter` (see its format), optionally sorted and limited. Rows come back as game code reads them: id plus each column's value with defaults filled in.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `columns?`: [string]
- `descending?`: boolean
- `filter?`: string
- `limit?`: integer
- `path?`: string
- `sort?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `matched`: integer
- `path`: string
- `rows`: [any]

### `table.set`

**Set Data Table** · _undoable_, _idempotent_

Replaces a .table file's whole contents and reimports it (running games read the new data). Undoable. For a few changes, table.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `table`: {columns?: [object], rows?: [boolean]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `columns`: [string]
- `path`: string
- `rowCount`: integer
- `rows`: [string]
- `warnings`: [string]

## target

### `target.click`

**Click Target**

While playing: clicks pixel (`x`, `y`) of a view (as view.pick; default the game camera) for `entity`: the unit the click hits first (a hit on its body parts or gear counts; a wall in front hides it) becomes its target. Returns what it hit, what it selected and target.get's result.

Arguments:

- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `eye?`: number[3] — [x, y, z]
- `fov?`: number
- `height?`: integer
- `maxSize?`: integer
- `source?`: "viewport" \| "game" \| "camera" \| "window" \| "panel" \| "thumbnail"
- `target?`: number[3] — [x, y, z]
- `width?`: integer
- `x`: number
- `y`: number

Result:

- `hit?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `selected?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `target`: {distance?: number, entity: entity id, faction: string, focus?: entity id, focusName?: string, inCombat: boolean, lineOfSight?: boolean, reaction?: "hostile" \| "neutral" \| "friendly", target?: entity id, targetName?: string, targetOfTarget?: entity id, targetOfTargetName?: string}

### `target.get`

**Get Target** · _read-only_, _idempotent_

An entity's selected target and focus target (Target component), target of target, the target's reaction to it (hostile/neutral/friendly, from the faction table or teams), distance, line of sight, its faction (Health.team) and whether it is in combat.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `distance?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `faction`: string
- `focus?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `focusName?`: string
- `inCombat`: boolean
- `lineOfSight?`: boolean
- `reaction?`: "hostile" \| "neutral" \| "friendly"
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `targetName?`: string
- `targetOfTarget?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `targetOfTargetName?`: string

### `target.set`

**Set Target**

While playing: selects `target` (null clears) as the entity's target, or its focus target with `focus: true`, with the checks a server makes (a unit with Health, within 100 m). A hit on a child selects the unit it belongs to. Returns what target.get does (the server's). With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `client?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `focus?`: boolean
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `distance?`: number
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `faction`: string
- `focus?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `focusName?`: string
- `inCombat`: boolean
- `lineOfSight?`: boolean
- `reaction?`: "hostile" \| "neutral" \| "friendly"
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `targetName?`: string
- `targetOfTarget?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `targetOfTargetName?`: string

### `target.tab`

**Tab Target**

While playing: presses tab for `entity`: selects the next attackable (hostile or neutral), living unit in line of sight within `range` (40 m) and a cone of `angle` degrees (120) in front of the camera, best score first (distance × (1 + angle off center / half the cone)). Presses within 5 s of each other walk the candidates without repeats until each had its turn. Returns the selection, every candidate with its score, and target.get's result.

Arguments:

- `angle?`: number
- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `eye?`: number[3] — [x, y, z]
- `forward?`: number[3] — [x, y, z]
- `range?`: number

Result:

- `candidates`: [{angle: number, distance: number, entity: entity id, name: string, score: number}]
- `selected?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `selectedName?`: string
- `target`: {distance?: number, entity: entity id, faction: string, focus?: entity id, focusName?: string, inCombat: boolean, lineOfSight?: boolean, reaction?: "hostile" \| "neutral" \| "friendly", target?: entity id, targetName?: string, targetOfTarget?: entity id, targetOfTargetName?: string}

## terrain

### `terrain.edit`

**Edit Terrain** · _undoable_

Changes a .terrain file's settings, layers or scatter rules in one undoable step, in this order: size, resolution (resamples), heightRange, the scalar settings, removeLayers, addLayers, updateLayers (name → fields; "name" renames), removeScatter, addScatter, updateScatter. Placed copies update. Heights and paint are changed with terrain.sculpt and terrain.paint. Undoable (one step; edit.undo reverts it).

Arguments:

- `addLayers?`: [{color?: number[3], material?: string, name?: string, normalMap?: string, physicsMaterial?: string, texture?: string, tileSize?: number}]
- `addScatter?`: [{alignToNormal?: boolean, asset?: string, density?: number, groom?: string, layer?: string, material?: string, maxCount?: integer, maxHeight?: number, maxScale?: number, maxSlope?: number, minHeight?: number, minScale?: number, minSlope?: number, name?: string, seed?: integer}]
- `albedoSize?`: integer
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `chunkCells?`: integer
- `collider?`: boolean
- `colliderLod?`: integer
- `heightRange?`: number
- `lodDistance?`: number
- `lods?`: integer
- `path?`: string
- `removeLayers?`: [string]
- `removeScatter?`: [string]
- `resolution?`: integer
- `seed?`: integer
- `size?`: number[2] — [x, y]
- `updateLayers?`: object
- `updateScatter?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `chunks`: integer
- `entities?`: [entity id]
- `heightRange`: number
- `layers`: [string]
- `maxHeight`: number
- `minHeight`: number
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `resolution`: integer
- `scatter`: [string]
- `scatterCounts`: [integer]
- `size`: number[2] — [x, y]
- `warnings`: [string]

### `terrain.get`

**Get Terrain** · _read-only_, _idempotent_

Reads a .terrain file: settings, layers and scatter rules (every field, defaults included), a summary (chunks, height range, props per rule, problems), and with `sampleHeights` a coarse grid of heights. The raw height and weight data stay in the file.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `sampleHeights?`: integer

Result:

- `albedoSize`: integer
- `chunkCells`: integer
- `collider`: boolean
- `colliderLod`: integer
- `heightRange`: number
- `heights?`: [[number]]
- `layers`: [{color?: number[3], material?: string, name?: string, normalMap?: string, physicsMaterial?: string, texture?: string, tileSize?: number}]
- `lodDistance`: number
- `lods`: integer
- `resolution`: integer
- `scatter`: [{alignToNormal?: boolean, asset?: string, density?: number, groom?: string, layer?: string, material?: string, maxCount?: integer, maxHeight?: number, maxScale?: number, maxSlope?: number, minHeight?: number, minScale?: number, minSlope?: number, name?: string, seed?: integer}]
- `seed`: integer
- `size`: number[2] — [x, y]
- `summary`: {asset: asset id, chunks: integer, entities?: [entity id], heightRange: number, layers: [string], maxHeight: number, minHeight: number, path: string, prefab: asset id, resolution: integer, scatter: [string], scatterCounts: [integer], size: number[2], warnings: [string]}

### `terrain.new`

**New Terrain**

Writes a .terrain file in `folder` (default: the Assets root): rolling hills generated from `seed` with grass, rock and dirt layers (grass everywhere), imported as chunk meshes with colliders and per-pixel blended layers (a baked albedo on low quality), optionally placed in the scene. Then shape it with terrain.sculpt, texture it with terrain.paint, and add props with terrain.scatter. A terrain is a heightmap centered on its origin: `size` [x,z] meters, `resolution` height samples per side (3-1025), `heightRange` (meters at full height; heights span 0 to heightRange), `chunkCells` (cells per chunk mesh), `lods` (detail levels per chunk, swapped by camera distance), `lodDistance` (meters where level 1 starts, doubling per level; 0: 1.5 chunk widths), `collider` (a triangle-mesh collider per chunk), `colliderLod`, `albedoSize`, `seed`, `layers` (each: name, color [r,g,b] 0-1 sRGB, texture (path under Assets/: an image or .proctex), tileSize meters per repeat, normalMap (an optional tangent-space normal map path, tiled like texture), material (an optional graph .material path drawn where the layer is painted, its UVs repeating every tileSize, instead of texture)); up to 8 layers blend per pixel on the GPU (more are baked into one albedo, which low quality always draws), `scatter` rules (each: name, asset (a .meshbuild path, or "asset:<id>#mesh/<name>"), material, density (candidate spots per 100 m²), minSlope/maxSlope degrees, minHeight/maxHeight meters, minScale/maxScale, layer (only where this layer is painted), alignToNormal, seed, maxCount), and the data `heights` (base64 UInt16) and `splat` (base64 UInt8 weights per layer). Positions in tools are terrain-space [x,z] meters from the center (x and z each run -size/2 to size/2). Every key is optional; use terrain.sculpt / terrain.paint to change the data rather than writing it.

Arguments:

- `folder?`: string
- `heightRange?`: number
- `hilliness?`: number
- `name?`: string
- `place?`: boolean
- `position?`: number[3] — [x, y, z]
- `resolution?`: integer
- `seed?`: integer
- `size?`: number[2] — [x, y]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `chunks`: integer
- `entities?`: [entity id]
- `heightRange`: number
- `layers`: [string]
- `maxHeight`: number
- `minHeight`: number
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `resolution`: integer
- `scatter`: [string]
- `scatterCounts`: [integer]
- `size`: number[2] — [x, y]
- `warnings`: [string]

### `terrain.open`

**Open in Terrain Builder** · _idempotent_

Opens a .terrain file in the editor's Terrain Builder tab (a viewport showing just the terrain, brush tools you drag over it, and the layers and scatter forms) and brings the tab to the front. view.screenshot {source: "panel", panel: "terrainBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `terrain.paint`

**Paint Terrain** · _undoable_

Paints a texture layer (by name) at `points` ([x,z] meters from the terrain's center) onto a .terrain file's splat map in one undoable step; other layers give way so weights sum to 1. `radius` meters, `strength` 0-1, `falloff` 0-1, `erase` removes the layer's paint. Add layers with terrain.edit addLayers (an image or .proctex texture, or a flat color). Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `erase?`: boolean
- `falloff?`: number
- `layer`: string
- `path?`: string
- `points`: [number[2]]
- `radius?`: number
- `strength?`: number

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `chunks`: integer
- `entities?`: [entity id]
- `heightRange`: number
- `layers`: [string]
- `maxHeight`: number
- `minHeight`: number
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `resolution`: integer
- `scatter`: [string]
- `scatterCounts`: [integer]
- `size`: number[2] — [x, y]
- `warnings`: [string]

### `terrain.scatter`

**Scatter on Terrain** · _undoable_

Adds (or replaces, by `name`) a scatter rule on a .terrain file: `terrain` (or `path`) names the terrain; `asset` is the prop to scatter (a .meshbuild path such as "Models/pine.meshbuild", or "asset:<id>#mesh/<name>" with `material`); `density` is candidate spots per 100 m²; `rules` limit where props stand (minSlope/maxSlope degrees, minHeight/maxHeight meters, layer, minScale/maxScale, alignToNormal, seed, maxCount). `remove` deletes rules by name first. Props are drawn instanced. Returns how many props each rule places. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: string
- `density?`: number
- `material?`: string
- `name?`: string
- `path?`: string
- `remove?`: [string]
- `rules?`: {alignToNormal?: boolean, layer?: string, maxCount?: integer, maxHeight?: number, maxScale?: number, maxSlope?: number, minHeight?: number, minScale?: number, minSlope?: number, seed?: integer}
- `terrain?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `chunks`: integer
- `entities?`: [entity id]
- `heightRange`: number
- `layers`: [string]
- `maxHeight`: number
- `minHeight`: number
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `resolution`: integer
- `scatter`: [string]
- `scatterCounts`: [integer]
- `size`: number[2] — [x, y]
- `warnings`: [string]

### `terrain.sculpt`

**Sculpt Terrain** · _undoable_

Applies a brush (raise, lower, smooth, flatten, noise) at `points` ([x,z] meters from the terrain's center) to a .terrain file's heights, in one undoable step, and reimports it (chunks, colliders and scatter follow). `radius` meters, `strength` (raise/lower/noise: meters per point; smooth/flatten: 0-1), `falloff` 0-1, `height` for flatten. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `brush`: "raise" \| "lower" \| "smooth" \| "flatten" \| "noise"
- `falloff?`: number
- `height?`: number
- `path?`: string
- `points`: [number[2]]
- `radius?`: number
- `strength?`: number

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `chunks`: integer
- `entities?`: [entity id]
- `heightRange`: number
- `layers`: [string]
- `maxHeight`: number
- `minHeight`: number
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `resolution`: integer
- `scatter`: [string]
- `scatterCounts`: [integer]
- `size`: number[2] — [x, y]
- `warnings`: [string]

### `terrain.set`

**Set Terrain** · _undoable_, _idempotent_

Replaces a .terrain file's whole contents (heights included) and reimports it; placed copies update. Undoable. For settings, layers or scatter changes terrain.edit is shorter; sculpt and paint with terrain.sculpt / terrain.paint. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `terrain`: {albedoSize?: integer, chunkCells?: integer, collider?: boolean, colliderLod?: integer, heightRange?: number, heights?: string, layers?: [object], lodDistance?: number, lods?: integer, resolution?: integer, scatter?: [object], seed?: integer, size?: number[2], splat?: [string]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `chunks`: integer
- `entities?`: [entity id]
- `heightRange`: number
- `layers`: [string]
- `maxHeight`: number
- `minHeight`: number
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `resolution`: integer
- `scatter`: [string]
- `scatterCounts`: [integer]
- `size`: number[2] — [x, y]
- `warnings`: [string]

## threat

### `threat.get`

**Get Threat** · _read-only_, _idempotent_

An NPC's threat table (highest first, with each unit's percentage of the victim's threat, whether it is in melee range and the threat it needs to pull), its victim (who it attacks) and fixate; and the tables `entity` is on, with its threat multiplier. Threat: damage 1 per point × the attacker's threat multiplier (its `threat` stat, or the modifiers on it: a tank stance aura `multiply 1.5`) × the ability's `threat`; healing 0.5 per effective point split across the NPCs fighting the healer or the healed; a taunt raises the taunter to the top and fixates the NPC for its duration. The NPC keeps its victim until another unit has more than 110% of the victim's threat in melee range (Threat.meleeRange, 5 m) or 130% farther away.

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `keepsThreat`: boolean
- `onTables`: [{entries: [object], fixate?: entity id, fixateRemaining?: number, name: string, npc: entity id, victim?: entity id, victimName?: string}]
- `table?`: {entries: [object], fixate?: entity id, fixateRemaining?: number, name: string, npc: entity id, victim?: entity id, victimName?: string}
- `threatMultiplier`: number

## tilemap

### `tilemap.edit`

**Edit Tilemap** · _undoable_

Changes a .tilemap file in one undoable step, in this order: size (anchorBottom keeps the bottom rows), tileSize, layout, cellHeight, pixelsPerUnit, chunkSize, background, tilesetSource, filter, setTiles / removeTiles (per-tile collision, oneWay, tags, properties, animation), removeLayers, addLayers, updateLayers (name → fields; "name" renames), layerOrder, removeTerrains, addTerrains, updateTerrains, removeObjects, addObjects, updateObjects. Placed copies update. Cells are painted with tilemap.paint / fill / erase. Undoable (one step; edit.undo reverts it).

Arguments:

- `addLayers?`: [{cells?: [[integer]], collision?: boolean, data?: [integer], name?: string, opacity?: number, order?: number, parallax?: number[2], visible?: boolean, ySort?: boolean}]
- `addObjects?`: [{name?: string, position?: number[2], properties?: object, size?: number[2], trigger?: boolean, type?: string}]
- `addTerrains?`: [{edgesConnect?: boolean, fill?: integer, first?: integer, mode?: "edges" \| "blob", name?: string, tiles?: object}]
- `anchorBottom?`: boolean
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `background?`: number[4] — [x, y, z, w] (colors: linear [r, g, b, a])
- `cellHeight?`: integer
- `chunkSize?`: integer
- `filter?`: string
- `layerOrder?`: [string]
- `layout?`: "square" \| "isometric"
- `path?`: string
- `pixelsPerUnit?`: number
- `removeLayers?`: [string]
- `removeObjects?`: [string]
- `removeTerrains?`: [string]
- `removeTiles?`: [integer]
- `setTiles?`: [{animation?: object, collision?: string (7 cases), index?: integer, name?: string, oneWay?: boolean, points?: [number[2]], properties?: object, tags?: [string]}]
- `size?`: [integer]
- `tileSize?`: [integer]
- `tilesetSource?`: string \| {image?: string, images?: [string], kind?: "image" \| "images" \| "sprite", margin?: integer, spacing?: integer, sprite?: string} — Where the tile pictures come from: an image path (a sprite sheet sliced by tileSize), a .sprite path (tile i = frame i), or an object with a kind.
- `updateLayers?`: object
- `updateObjects?`: object
- `updateTerrains?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[2] — [x, y]
- `changed?`: integer
- `colliders`: integer
- `entities?`: [entity id]
- `layers`: [string]
- `layout`: "square" \| "isometric"
- `objects`: [string]
- `painted`: [integer]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `size`: [integer]
- `terrains`: [string]
- `tileCount`: integer
- `tileSize`: [integer]
- `warnings`: [string]

### `tilemap.erase`

**Erase Tilemap** · _undoable_

Clears `cells` [[x, y], …], a `rect` [x0, y0, x1, y1] or `all` of a layer in one undoable step. With `terrain`, the terrain cells around them are re-tiled so the new edges get border tiles. Undoable (one step; edit.undo reverts it).

Arguments:

- `all?`: boolean
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cells?`: [[integer]]
- `layer?`: string
- `path?`: string
- `rect?`: [integer]
- `terrain?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[2] — [x, y]
- `changed?`: integer
- `colliders`: integer
- `entities?`: [entity id]
- `layers`: [string]
- `layout`: "square" \| "isometric"
- `objects`: [string]
- `painted`: [integer]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `size`: [integer]
- `terrains`: [string]
- `tileCount`: integer
- `tileSize`: [integer]
- `warnings`: [string]

### `tilemap.fill`

**Fill Tilemap** · _undoable_

Fills a `rect` [x0, y0, x1, y1] of a layer, or flood-fills from `at` [x, y] (the 4-connected cells holding the same tile), with one brush: `tile`, `tiles` (random) or `terrain` (auto-tiled). One undoable step. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `at?`: [integer]
- `flipX?`: boolean
- `flipY?`: boolean
- `layer?`: string
- `path?`: string
- `rect?`: [integer]
- `rotation?`: integer
- `seed?`: integer
- `terrain?`: string
- `tile?`: integer
- `tiles?`: [integer]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[2] — [x, y]
- `changed?`: integer
- `colliders`: integer
- `entities?`: [entity id]
- `layers`: [string]
- `layout`: "square" \| "isometric"
- `objects`: [string]
- `painted`: [integer]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `size`: [integer]
- `terrains`: [string]
- `tileCount`: integer
- `tileSize`: [integer]
- `warnings`: [string]

### `tilemap.get`

**Get Tilemap** · _read-only_, _idempotent_

Reads a .tilemap file: size, tile set (source and per-tile entries), layer settings, terrains, objects and a summary (painted cells per layer, merged colliders, problems). With `layer` it also returns that layer's cells (or the `rect` [x0, y0, x1, y1] of them) as rows of cell values, top row first.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `layer?`: string
- `path?`: string
- `rect?`: [integer]

Result:

- `background?`: number[4] — [x, y, z, w] (colors: linear [r, g, b, a])
- `cells?`: [[integer]]
- `chunkSize`: integer
- `layers`: [{collision: boolean, name: string, opacity: number, order: number, painted: integer, parallax: number[2], visible: boolean, ySort: boolean}]
- `objects`: [{name?: string, position?: number[2], properties?: object, size?: number[2], trigger?: boolean, type?: string}]
- `origin?`: [integer]
- `pixelsPerUnit`: number
- `summary`: {asset: asset id, cellSize: number[2], changed?: integer, colliders: integer, entities?: [entity id], layers: [string], layout: "square" \| "isometric", objects: [string], painted: [integer], path: string, prefab: asset id, size: [integer], terrains: [string], tileCount: integer, tileSize: [integer], warnings: [string]}
- `terrains`: [{edgesConnect?: boolean, fill?: integer, first?: integer, mode?: "edges" \| "blob", name?: string, tiles?: object}]
- `tileset`: {filter?: string, source?: string \| {image?: string, images?: [string], kind?: "image" \| "images" \| "sprite", margin?: integer, spacing?: integer, sprite?: string}, tiles?: [object]}

### `tilemap.new`

**New Tilemap**

Writes a .tilemap file in `folder` (default: the Assets root) with empty layers, imported as a prefab of layer chunk meshes, merged Collider2D shapes and object points, optionally placed in the scene. Without `tileset` a 16 px starter tile set image is written next to it (tiles 0-15 the "Dirt" terrain by edge mask, 16 stone, 17 brick, 18 one-way platform, 19/20 ramps, 21 spikes, 22-25 animated water, 26-27 torch, 28 coin, 29 grass tuft, 30 back wall, 31 ladder); an isometric map gets a 32 px one on 32 x 16 diamonds (0 grass, 1 flowers, 2 dirt, 3 sand, 4 stone, 5 planks, 6 cobble, 7 dark stone, 8 animated water, 12 grass block, 13 stone block, 14 brick wall, 15 crate, 16 tree, 17 bush, 18 rock, 19 pillar, 20 stone slab, 21 wood slab, 22 lamp; 8 and up collide). Then paint with tilemap.paint / tilemap.fill. A tilemap is a grid of `size` [columns, rows] cells of `tileSize` [w, h] pixels; `pixelsPerUnit` (0: the tile width, so a tile is 1 world unit) sets the world size. Cells are addressed [x, y] with x right and y DOWN from the top-left cell. `tileset`: `source` ({"kind": "image", "image": "Tiles/sheet.png", "margin", "spacing"} slices a sprite sheet into tiles in reading order, tile 0 first; {"kind": "images", "images": [...]} packs one image per tile; {"kind": "sprite", "sprite": "Tiles/tiles.sprite"} (or a path ending .sprite) uses a Pixel Sprite's frames, tile i = frame i, and plays each of its tags on the tag's first tile unless that tile has its own animation), `filter` (nearest/linear), `tiles` (per-tile entries: index, name, collision none/full/top/bottom/slopeUp/slopeDown/polygon (+points 0-1, y up), oneWay, tags, properties, animation {frames, fps, mode loop/pingPong/once}). `layers` (name, cells (rows of cell values, top row first), order, parallax [x,y], opacity, visible, collision) draw in list order, first at the back. A cell value is -1 (empty) or a tile index + 65536 (flip x) + 131072 (flip y) + 262144 * quarter turns clockwise. `terrains` are auto-tiling sets (name, mode edges (mask N1 E2 S4 W8) or blob (8 neighbors), first (edges: tile first+mask), tiles {"mask": tile}, fill, edgesConnect). `objects` (name, type, position [x,y] world units from the bottom-left, size, trigger, properties) are points for game code. With `layout` "isometric" the cells are diamonds `cellHeight` px tall (0: half the tile width): x goes down-right, y down-left, world positions are from the center of cell [0, 0] (the top one), tiles stand on their diamond and may be taller, and turns are ignored. A layer with `ySort` is drawn tile by tile among the scene's sprites, lower ones in front (walls, trees); layers before it lie under the sprites, layers after it over them. Every key is optional; paint with tilemap.paint / fill / erase rather than writing cells.

Arguments:

- `cellHeight?`: integer
- `folder?`: string
- `layers?`: [string]
- `layout?`: "square" \| "isometric"
- `name?`: string
- `pixelsPerUnit?`: number
- `place?`: boolean
- `position?`: number[3] — [x, y, z]
- `size?`: [integer]
- `tileSize?`: [integer]
- `tileset?`: any — Any JSON value.

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[2] — [x, y]
- `changed?`: integer
- `colliders`: integer
- `entities?`: [entity id]
- `layers`: [string]
- `layout`: "square" \| "isometric"
- `objects`: [string]
- `painted`: [integer]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `size`: [integer]
- `terrains`: [string]
- `tileCount`: integer
- `tileSize`: [integer]
- `warnings`: [string]

### `tilemap.open`

**Open in Tilemap Builder** · _idempotent_

Opens a .tilemap file in the editor's Tilemap Builder tab (the map drawn with its tile set, a tile palette, brushes and the layer, tile, terrain and object forms) and brings the tab to the front. view.screenshot {source: "panel", panel: "tilemapBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `tilemap.paint`

**Paint Tilemap** · _undoable_

Paints cells of a layer in one undoable step with exactly one brush: `tile` (one tile, with flipX / flipY / rotation), `tiles` (random from a set) or `terrain` (auto-tiling: the cells become that terrain and every terrain cell around them picks the tile matching its neighbors). Cells are [x, y] with y down from the top-left; cells outside the map are skipped. Returns the summary with `changed`. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cells`: [[integer]]
- `flipX?`: boolean
- `flipY?`: boolean
- `layer?`: string
- `path?`: string
- `rotation?`: integer
- `seed?`: integer
- `terrain?`: string
- `tile?`: integer
- `tiles?`: [integer]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[2] — [x, y]
- `changed?`: integer
- `colliders`: integer
- `entities?`: [entity id]
- `layers`: [string]
- `layout`: "square" \| "isometric"
- `objects`: [string]
- `painted`: [integer]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `size`: [integer]
- `terrains`: [string]
- `tileCount`: integer
- `tileSize`: [integer]
- `warnings`: [string]

### `tilemap.set`

**Set Tilemap** · _undoable_, _idempotent_

Replaces a .tilemap file's whole contents and reimports it; placed copies update. Undoable. For settings, layers, tiles, terrains or objects tilemap.edit is shorter; paint cells with tilemap.paint / fill / erase. A tilemap is a grid of `size` [columns, rows] cells of `tileSize` [w, h] pixels; `pixelsPerUnit` (0: the tile width, so a tile is 1 world unit) sets the world size. Cells are addressed [x, y] with x right and y DOWN from the top-left cell. `tileset`: `source` ({"kind": "image", "image": "Tiles/sheet.png", "margin", "spacing"} slices a sprite sheet into tiles in reading order, tile 0 first; {"kind": "images", "images": [...]} packs one image per tile; {"kind": "sprite", "sprite": "Tiles/tiles.sprite"} (or a path ending .sprite) uses a Pixel Sprite's frames, tile i = frame i, and plays each of its tags on the tag's first tile unless that tile has its own animation), `filter` (nearest/linear), `tiles` (per-tile entries: index, name, collision none/full/top/bottom/slopeUp/slopeDown/polygon (+points 0-1, y up), oneWay, tags, properties, animation {frames, fps, mode loop/pingPong/once}). `layers` (name, cells (rows of cell values, top row first), order, parallax [x,y], opacity, visible, collision) draw in list order, first at the back. A cell value is -1 (empty) or a tile index + 65536 (flip x) + 131072 (flip y) + 262144 * quarter turns clockwise. `terrains` are auto-tiling sets (name, mode edges (mask N1 E2 S4 W8) or blob (8 neighbors), first (edges: tile first+mask), tiles {"mask": tile}, fill, edgesConnect). `objects` (name, type, position [x,y] world units from the bottom-left, size, trigger, properties) are points for game code. With `layout` "isometric" the cells are diamonds `cellHeight` px tall (0: half the tile width): x goes down-right, y down-left, world positions are from the center of cell [0, 0] (the top one), tiles stand on their diamond and may be taller, and turns are ignored. A layer with `ySort` is drawn tile by tile among the scene's sprites, lower ones in front (walls, trees); layers before it lie under the sprites, layers after it over them. Every key is optional; paint with tilemap.paint / fill / erase rather than writing cells. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `tilemap`: {background?: number[4], cellHeight?: integer, chunkSize?: integer, layers?: [object], layout?: "square" \| "isometric", objects?: [object], pixelsPerUnit?: number, size?: [integer], terrains?: [object], tileSize?: [integer], tileset?: {filter?: string, source?: string \| object, tiles?: [object]}}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellSize`: number[2] — [x, y]
- `changed?`: integer
- `colliders`: integer
- `entities?`: [entity id]
- `layers`: [string]
- `layout`: "square" \| "isometric"
- `objects`: [string]
- `painted`: [integer]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `size`: [integer]
- `terrains`: [string]
- `tileCount`: integer
- `tileSize`: [integer]
- `warnings`: [string]

## timeline

### `timeline.edit`

**Edit Timeline** · _undoable_

Changes part of a .timeline file in one undoable step, in this order: removeTracks, addTracks, updateTracks (id → fields; "id" renames), removeKeys ({track, time | index}), addKeys (key fields plus "track"; replaces a key at the same time), updateKeys ({track, time | index, set: {field: value, …}}), then duration / loop / skippable / holdFade. Keys are kept sorted by time. Returns the tracks and problems (e.g. a sound that doesn't exist). Undoable (one step; edit.undo reverts it).

Arguments:

- `addKeys?`: [{amount?: number, blend?: number, clip?: string, color?: number[3], cut?: boolean, dialogue?: string, duration?: number, easing?: string (25 cases), effect?: string, followPath?: boolean, fov?: number, key?: string, lookAt?: number[3], lookAtEntity?: string, loop?: boolean, name?: string, node?: string, path?: [number[3]], pitch?: number, position?: number[3], rotation?: number[3], scale?: number[3], speaker?: string, speed?: number, text?: string, time?: number, track: string, value?: string, volume?: number, wait?: boolean}]
- `addTracks?`: [{id?: string, keys?: [object], kind?: string, muted?: boolean, name?: string, target?: string}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `duration?`: number
- `holdFade?`: boolean
- `loop?`: boolean
- `path?`: string
- `removeKeys?`: [{index?: integer, time?: number, track: string}]
- `removeTracks?`: [string]
- `skippable?`: boolean
- `updateKeys?`: [{index?: integer, set: object, time?: number, track: string}]
- `updateTracks?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `duration`: number
- `key`: string
- `path`: string
- `player?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `tracks`: [string]
- `warnings`: [string]

### `timeline.get`

**Get Timeline** · _read-only_, _idempotent_

Reads a .timeline file: duration, loop, skippable and every track with its keys (only the fields set), its key for TimelinePlayer.timeline and problems found.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `key`: string
- `path`: string
- `timeline`: {duration?: number, holdFade?: boolean, loop?: boolean, skippable?: boolean, tracks?: [object]}
- `warnings`: [string]

### `timeline.new`

**New Timeline**

Writes a .timeline file (a cutscene) in `folder` (default: the Assets root) and imports it: the given `timeline`, else a starter of `duration` seconds with a camera track. `place` also adds an entity with a TimelinePlayer to the scene. Returns the asset, its key for TimelinePlayer.timeline, the tracks and problems. Change it with timeline.edit (tracks and keys) or timeline.set. A timeline is a cutscene: `duration` (seconds), `loop`, `skippable`, `holdFade` (keep the last fade on screen after the end; default it clears) and `tracks`. Each track: id (unique), kind (camera | transform | animation | audio | particles | fade | event | dialogue | subtitle), name, target (an entity Name or "Parent/Child" path; empty = the active camera for camera tracks, unpositioned for audio, the world origin for particles, else the entity holding the TimelinePlayer), muted, keys. Every key has `time` (s); continuous kinds blend from the previous key with this key's `easing` (linear, quadIn, quadOut, quadInOut, cubicIn, cubicOut, cubicInOut, … default linear) unless `cut` is true. camera keys: position [x,y,z], lookAt [x,y,z] | lookAtEntity "Name" | rotation [x,y,z] degrees, fov (degrees; positions and aims are world space, also for a parented camera), cut, path [[x,y,z]…] (spline through position, these points and the next key's position until the next key, constant speed), followPath (face the travel direction). transform keys: position, rotation (degrees), scale, cut. animation keys: clip (Animator state or SpriteAnimator clip), blend (crossfade s), speed. audio keys: clip (audio file or .sfx: path under Assets/ or asset:<id>), volume, pitch, loop, duration (s), position (offset). particles keys: effect (.vfx or prefab path), duration (s; default the .vfx's), position, rotation. fade keys: amount (0 clear … 1 solid), color [r,g,b] sRGB. event keys: name, value (game code reads TimelinePlayer.events / world.timelineEvents()). dialogue keys: start the target's DialoguePlayer (or its first descendant's) conversation, or `dialogue` (a .dialogue file path or asset:<id>) instead; node (start node), wait (hold the timeline until the conversation ends). subtitle keys: text, key (a .strings localization key shown in the player's language instead of text), speaker, duration (s; default until the next key, else 3); the game UI shows the line at the bottom of the screen (TimelinePlayer.subtitle). Every key is optional. A TimelinePlayer component (timeline: the file's asset:<id> or path, playOnStart, speed, loop) plays it.

Arguments:

- `duration?`: number
- `folder?`: string
- `name?`: string
- `place?`: boolean
- `timeline?`: {duration?: number, holdFade?: boolean, loop?: boolean, skippable?: boolean, tracks?: [object]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `duration`: number
- `key`: string
- `path`: string
- `player?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `tracks`: [string]
- `warnings`: [string]

### `timeline.open`

**Open in Timeline** · _idempotent_

Opens a .timeline file in the editor's Timeline tab (a preview of the open scene posed by the timeline, seen through its camera, with transport, scrubbing, the track strip and the key form) and brings the tab to the front. view.screenshot {source: "panel", panel: "timeline"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `timeline.sample`

**Sample Timeline** · _read-only_, _idempotent_

Evaluates a .timeline at `time` seconds without playing it: each camera / transform / fade track's position, rotation (degrees), scale, fov and fade there (look-at entities resolve in the open scene), and the animation / audio / particles / event keys fired by then. Use it to check a camera move or timing.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `time`: number

Result:

- `fired`: [string]
- `time`: number
- `tracks`: [{fadeAmount?: number, fadeColor?: number[3], fov?: number, kind: string, position?: number[3], rotation?: number[3], scale?: number[3], target: string, targetFound: boolean, track: string}]

### `timeline.set`

**Set Timeline** · _undoable_, _idempotent_

Replaces a .timeline file's whole contents (keys are sorted by time) and reimports it; playing TimelinePlayers pick it up. Undoable. For a few changes, timeline.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `timeline`: {duration?: number, holdFade?: boolean, loop?: boolean, skippable?: boolean, tracks?: [object]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `duration`: number
- `key`: string
- `path`: string
- `player?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `tracks`: [string]
- `warnings`: [string]

## tool

### `tool.set`

**Select Tool** · _idempotent_

Picks the viewport gizmo: `tool` is "move", "rotate" or "scale".

Arguments:

- `tool`: "move" \| "rotate" \| "scale"

### `tool.snapping`

**Snapping**

Turns gizmo snapping on or off (`enabled`; omitted toggles it): drags move, rotate and scale in the steps of settings.setEditor (default 0.5 units, 15° and 0.1). Holding Cmd (Ctrl elsewhere) during a drag inverts it.

Arguments:

- `enabled?`: boolean

Result:

- `enabled`: boolean

## transform

### `transform.lookAt`

**Look At** · _undoable_, _idempotent_

Turns the entity so its local -Z (a camera's or light's forward) points at `target` (another entity or a world point [x, y, z]), keeping +Y toward `up` (default [0, 1, 0]). Only the rotation changes. Aiming straight along `up` picks another up vector. Undoable (one step; edit.undo reverts it).

Arguments:

- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `target`: entity id \| number[3] — What to aim at: an entity id or a world point [x, y, z].
- `up?`: number[3] — [x, y, z]

### `transform.set`

**Set Transform** · _undoable_, _idempotent_

Sets the local Transform (position, rotation as a quaternion [x, y, z, w], scale) of each entity in `changes`, as one undo step. The gizmo records its drags with it. Undoable (one step; edit.undo reverts it).

Arguments:

- `changes`: [{entity: entity id, previous?: object, transform: object}]
- `label?`: string

## ui

### `ui.click`

**Click**

Clicks a UI element (by `path`, `label` with optional `role` / `index`, or a `point`) as the user would: `button` right opens context menus, `count` 2 double-clicks (frame a Hierarchy row's entity, open a folder), `modifiers` ["shift"] / ["mod"] extend selections. Returns the element, the focused element and any popup it opened with its items. A point on the 3D viewport picks like a click there. `viewport` ("scene", "meshBuilder" or another builder tab with a 3D view) clicks in that view, its tab brought to the front, with `point` in points from the view's top-left (default its center): in the Mesh Builder a click selects a part or a handle point (view.screenshot {viewport: "meshBuilder"} shows where).

Arguments:

- `button?`: "left" \| "right" \| "middle" \| "back" \| "forward"
- `count?`: integer
- `index?`: integer
- `label?`: string
- `modifiers?`: [string]
- `path?`: string
- `point?`: number[2] — [x, y]
- `role?`: "group" \| "label" \| "button" \| "checkbox" \| "radioButton" \| "toggle" \| "slider" \| "textField" \| "numberField" \| "dropdown" \| "menu" \| "menuItem" \| "list" \| "listItem" \| "tree" \| "treeItem" \| "tabGroup" \| "tab" \| "scrollView" \| "splitView" \| "separator" \| "header" \| "colorWell" \| "dialog" \| "progressBar" \| "viewport" \| "image"
- `viewport?`: string

Result:

- `focused?`: string
- `held?`: boolean
- `opened?`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `point`: number[2] — [x, y]
- `target?`: {command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}
- `tooltip?`: string
- `viewport?`: boolean
- `viewportName?`: string

### `ui.drag`

**Drag**

Drags from one UI element or point to another: press at `from`, move in `steps`, release at `to`. Reorders and reparents hierarchy rows, moves assets onto folders, drops assets into the viewport, the hierarchy or inspector fields, moves dock tabs, scrubs number fields and drags gizmos in the viewport. With `viewport` on `from` ("scene", "meshBuilder"…) the points are in that 3D view (from its top-left; `to` uses the same view when it gives only a point): in the Mesh Builder, drag a selected part's gizmo or a path point / loft section handle as a person does. `release`: false keeps the button down (3D views), so ui.key {keys: ["escape"]} cancels the drag (the part goes back; the button is let go) or the next ui.drag continues it from where it is held; any other pointer action lets go first. Take view.screenshot {viewport} while it is held to see the drag.

Arguments:

- `button?`: "left" \| "right" \| "middle" \| "back" \| "forward"
- `from`: {index?: integer, label?: string, path?: string, point?: number[2], role?: string (27 cases), viewport?: string}
- `modifiers?`: [string]
- `release?`: boolean
- `steps?`: integer
- `to`: {index?: integer, label?: string, path?: string, point?: number[2], role?: string (27 cases), viewport?: string}

Result:

- `focused?`: string
- `held?`: boolean
- `opened?`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `point`: number[2] — [x, y]
- `target?`: {command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}
- `tooltip?`: string
- `viewport?`: boolean
- `viewportName?`: string

### `ui.find`

**Find UI Elements** · _read-only_, _idempotent_

UI elements whose label contains `label` (ignoring case), with `role`, running `command` and/or inside `root`, as ui.snapshot lists them (paths to act on).

Arguments:

- `command?`: string
- `label?`: string
- `role?`: "group" \| "label" \| "button" \| "checkbox" \| "radioButton" \| "toggle" \| "slider" \| "textField" \| "numberField" \| "dropdown" \| "menu" \| "menuItem" \| "list" \| "listItem" \| "tree" \| "treeItem" \| "tabGroup" \| "tab" \| "scrollView" \| "splitView" \| "separator" \| "header" \| "colorWell" \| "dialog" \| "progressBar" \| "viewport" \| "image"
- `root?`: string

Result:

- `elements`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]

### `ui.hover`

**Hover** · _read-only_

Moves the pointer over a UI element or point and returns the tooltip shown there (without waiting for the delay).

Arguments:

- `index?`: integer
- `label?`: string
- `path?`: string
- `point?`: number[2] — [x, y]
- `role?`: "group" \| "label" \| "button" \| "checkbox" \| "radioButton" \| "toggle" \| "slider" \| "textField" \| "numberField" \| "dropdown" \| "menu" \| "menuItem" \| "list" \| "listItem" \| "tree" \| "treeItem" \| "tabGroup" \| "tab" \| "scrollView" \| "splitView" \| "separator" \| "header" \| "colorWell" \| "dialog" \| "progressBar" \| "viewport" \| "image"

Result:

- `focused?`: string
- `held?`: boolean
- `opened?`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `point`: number[2] — [x, y]
- `target?`: {command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}
- `tooltip?`: string
- `viewport?`: boolean
- `viewportName?`: string

### `ui.key`

**Press Keys**

Presses keys as the user would: the focused widget or open popup gets each first, then the editor's shortcuts ("mod+z" undo, "mod+s" save, "mod+d" duplicate, "delete" (asks first), "f" frame, "escape"…; mod is Cmd on macOS, Ctrl elsewhere). Optionally clicks an element first to focus it.

Arguments:

- `keys`: [string]
- `label?`: string
- `path?`: string
- `role?`: "group" \| "label" \| "button" \| "checkbox" \| "radioButton" \| "toggle" \| "slider" \| "textField" \| "numberField" \| "dropdown" \| "menu" \| "menuItem" \| "list" \| "listItem" \| "tree" \| "treeItem" \| "tabGroup" \| "tab" \| "scrollView" \| "splitView" \| "separator" \| "header" \| "colorWell" \| "dialog" \| "progressBar" \| "viewport" \| "image"

Result:

- `focused?`: string
- `held?`: boolean
- `opened?`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `point`: number[2] — [x, y]
- `target?`: {command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}
- `tooltip?`: string
- `viewport?`: boolean
- `viewportName?`: string

### `ui.scroll`

**Scroll**

Scrolls with the pointer over a UI element or point by `dx` / `dy` wheel units (negative dy scrolls a list down; over the viewport it zooms). `viewport` ("scene", "meshBuilder"…) scrolls in that 3D view (zooming its camera), `point` relative to its top-left (default its center).

Arguments:

- `dx?`: number
- `dy?`: number
- `index?`: integer
- `label?`: string
- `path?`: string
- `point?`: number[2] — [x, y]
- `role?`: "group" \| "label" \| "button" \| "checkbox" \| "radioButton" \| "toggle" \| "slider" \| "textField" \| "numberField" \| "dropdown" \| "menu" \| "menuItem" \| "list" \| "listItem" \| "tree" \| "treeItem" \| "tabGroup" \| "tab" \| "scrollView" \| "splitView" \| "separator" \| "header" \| "colorWell" \| "dialog" \| "progressBar" \| "viewport" \| "image"
- `viewport?`: string

Result:

- `focused?`: string
- `held?`: boolean
- `opened?`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `point`: number[2] — [x, y]
- `target?`: {command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}
- `tooltip?`: string
- `viewport?`: boolean
- `viewportName?`: string

### `ui.snapshot`

**UI Snapshot** · _read-only_, _idempotent_

The editor's widget tree as an accessibility snapshot: each element's path, role (button, textField, numberField, dropdown, treeItem, tab, menuItem…), label, value, rect [x, y, w, h] in window points, state (disabled, focused, selected, offscreen), tooltip and the command it runs. Tree rows, tabs, menu items and asset cells are elements too. Act on elements with ui.click, ui.type, ui.key, ui.drag, ui.scroll and ui.hover by path or label; prefer the command when an element names one. `root` limits it to a subtree (a panel: "editorRoot/dock/…"), `maxDepth` to levels; `all` keeps unlabeled groups.

Arguments:

- `all?`: boolean
- `maxDepth?`: integer
- `root?`: string

Result:

- `elements`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `focused?`: string
- `hovered?`: string
- `overlays`: [string]
- `window`: [number]

### `ui.type`

**Type**

Types `text` into a text or number field (clicked first when given by `path` / `label`; else the focused one). `replace` (default true with a field) selects its text first; `submit` presses Enter afterwards, which commits a number field, a rename or a path field.

Arguments:

- `index?`: integer
- `label?`: string
- `path?`: string
- `replace?`: boolean
- `role?`: "group" \| "label" \| "button" \| "checkbox" \| "radioButton" \| "toggle" \| "slider" \| "textField" \| "numberField" \| "dropdown" \| "menu" \| "menuItem" \| "list" \| "listItem" \| "tree" \| "treeItem" \| "tabGroup" \| "tab" \| "scrollView" \| "splitView" \| "separator" \| "header" \| "colorWell" \| "dialog" \| "progressBar" \| "viewport" \| "image"
- `submit?`: boolean
- `text`: string

Result:

- `focused?`: string
- `held?`: boolean
- `opened?`: [{command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}]
- `point`: number[2] — [x, y]
- `target?`: {command?: string, depth: integer, enabled?: boolean, focused?: boolean, hovered?: boolean, label?: string, offscreen?: boolean, path: string, rect: [number], role: string (27 cases), selected?: boolean, tooltip?: string, value?: string}
- `tooltip?`: string
- `viewport?`: boolean
- `viewportName?`: string

## uiLayout

### `uiLayout.edit`

**Edit UI Layout** · _undoable_

Changes part of a .ui file in one undoable step, in this order: removeWidgets, addWidgets, updateWidgets (id → fields; null resets; "id" renames), moveWidgets, bindings (widget id → value key), values (sample values), then theme / colors / fontSize / safeArea / size / scaleMode / show / hide / navigation / focus. Running games show the change. Returns widget ids, value keys, events and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addWidgets?`: [{align?: "auto" \| "start" \| "center" \| "end" \| "stretch", anchor?: string (10 cases), background?: string, bind?: string, borderColor?: string, cellSize?: number, color?: string, columns?: integer, cornerRadius?: number, deadzone?: number, emulates?: string, event?: string, filter?: string, fit?: "fit" \| "fill" \| "stretch", follow?: boolean, fontSize?: number, grow?: number, height?: number, hidden?: boolean, hide?: object, id?: string, image?: string, justify?: "start" \| "center" \| "end" \| "spaceBetween", keybinds?: string, kind?: "progress" \| "health", mapRadius?: number, max?: number, maxBind?: string, maxLength?: integer, min?: number, navDown?: string, navLeft?: string, navRight?: string, navUp?: string, offset?: number[2], on?: boolean, opacity?: number, padding?: number, parent?: string, placeholder?: string, primary?: boolean, segments?: integer, shadow?: boolean, show?: object, slots?: integer, spacing?: number, step?: number, tableColumns?: [object], text?: string, textAlign?: "left" \| "center" \| "right", textKey?: string, toggleStyle?: "checkbox" \| "switch", trail?: boolean, tween?: number, type?: string (29 cases), value?: number, variant?: string, visibleWhen?: string, width?: number, wrap?: boolean}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `bindings?`: object
- `colors?`: object
- `focus?`: string
- `fontSize?`: number
- `hide?`: {delay?: number, distance?: number, duration?: number, easing?: string (25 cases), from?: "left" \| "right" \| "top" \| "bottom", kind?: "none" \| "fade" \| "slide" \| "scale", scale?: number}
- `moveWidgets?`: [{id: string, index?: integer, parent?: string}]
- `navigation?`: [string]
- `path?`: string
- `removeWidgets?`: [string]
- `safeArea?`: number
- `scaleMode?`: "none" \| "fit" \| "fill" \| "width" \| "height"
- `show?`: {delay?: number, distance?: number, duration?: number, easing?: string (25 cases), from?: "left" \| "right" \| "top" \| "bottom", kind?: "none" \| "fade" \| "slide" \| "scale", scale?: number}
- `size?`: number[2] — [x, y]
- `theme?`: string
- `updateWidgets?`: object
- `values?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `events`: [string]
- `path`: string
- `valueKeys`: [string]
- `warnings`: [string]
- `widgets`: [string]

### `uiLayout.get`

**Get UI Layout** · _read-only_, _idempotent_

Reads a .ui file: its theme, sample values and widgets as stored, the value keys and events game code uses, and the problems with it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `events`: [string]
- `layout`: {colors?: object, focus?: string, fontSize?: number, hide?: {delay?: number, distance?: number, duration?: number, easing?: string (25 cases), from?: "left" \| "right" \| "top" \| "bottom", kind?: "none" \| "fade" \| "slide" \| "scale", scale?: number}, navigation?: [string], safeArea?: number, scaleMode?: "none" \| "fit" \| "fill" \| "width" \| "height", show?: {delay?: number, distance?: number, duration?: number, easing?: string (25 cases), from?: "left" \| "right" \| "top" \| "bottom", kind?: "none" \| "fade" \| "slide" \| "scale", scale?: number}, size?: number[2], theme?: string, values?: object, widgets?: [object]}
- `path`: string
- `valueKeys`: [string]
- `warnings`: [string]

### `uiLayout.new`

**New UI Layout**

Writes a .ui file (a game menu or HUD) in `folder` (default: the Assets root) from a `preset` (hud, menu, dialogue, empty; the MMO HUD: mmoHud, mmoBags, mmoCharacter, mmoQuestLog, mmoVendor, mmoLoot, mmoCombatLog, mmoSpellbook; the settings screens: settings, keybinds; the menu kit: mainMenu, pauseMenu, saveSlots, graphicsSettings, audioSettings, accessibility) plus optional `widgets`, and imports it. The project's UI style (Project.json runtime.ui: theme, colors, fontSize; settings.setProject) is applied to the preset first; `theme` overrides it. Returns the widget ids, value keys, events and warnings. Change it with uiLayout.edit (add/update/move/remove widgets, bindings, sample values) or uiLayout.set. A .ui file is a game menu or HUD: `theme` (game|dark|light|highContrast), `colors` (theme color name → "#RRGGBB[AA]"; names: text, secondaryText, accent, accentText, panel, panelBorder, control, controlHover, barBackground, health, warning, danger, hudText, hudShadow), `fontSize`, `safeArea` (points kept clear of the screen edges), `size` (design screen size [w, h]), `scaleMode` (none|fit|fill|width|height: how the whole layout scales with the screen from `size`; default none), `values` (sample values by key for the preview) and `widgets`, a flat list. Each widget: `id` (unique), `type` (panel|vstack|hstack|label|image|button|bar|spacer|slider|toggle|textField, or an MMO HUD widget: actionBar|castBar|unitFrame|unitGrid|auraRow|itemGrid|list|combatText|nameplates|dialog|rollFrame|chatBox, the keybind screen's keybindList, or a touch control: virtualStick|virtualButton|touchArea), `parent` (a container id; "" is the screen). The screen and panels place children by `anchor` (topLeft|top|topRight|left|center|right|bottomLeft|bottom|bottomRight|fill) and `offset` [x, y] points in from the anchored edges; stacks line them up (`spacing`, `align` auto|start|center|end|stretch, `justify` start|center|end|spaceBetween, children's `grow`). Also: width/height (omit to fit content), padding, background/borderColor/color ("#hex" or a theme color name), cornerRadius, opacity, hidden; label/button `text` with `{key}` placeholders (`textKey`: a localization key from a .strings file shown in the player's language instead, `text` when missing; see strings.*), fontSize, textAlign, wrap, shadow; image `image` (path under Assets/), fit fit|fill|stretch; bar value, max, kind progress|health, segments, trail; button primary, event (default: the id); slider value, min, max, step; toggle text, on, toggleStyle checkbox|switch; textField text, placeholder, maxLength. Touch controls (phones, tablets; the editor's Touch toggle simulates them with the mouse) report to the input action system by their `event` name (default the id): a virtualStick (VectorBinding.virtualStick; `variant` fixed|floating, `emulates` left|right also drives that gamepad stick's bindings, `cellSize` its travel in points, `deadzone`), a virtualButton (InputSource.virtualButton, held while touched, `text` label, `emulates` a gamepad button such as south; sends its event when pressed) and a touchArea, an invisible look area (DeltaBinding.virtualLook). Animation: the layout's and any widget's `show` / `hide` transitions ({kind: none|fade|slide|scale, duration, delay, easing, from: left|right|top|bottom, distance, scale}; a widget's play when visibleWhen / hidden change, the layout's when the game shows or hides it) and a bar's, label's or button's `tween` (seconds its numbers take to move to a new value). Gamepad / arrow-key focus: the layout's `navigation` (widget ids that Down / Right step through, Up / Left back, wrapping) and `focus` (focused first); a button's or input's navUp / navDown / navLeft / navRight override it. Sliders and toggles send their event when the player changes them, text fields on Enter, with the new value. `bind` ties a widget to a value key (bar fill = value / max; label/button text; image path; slider / toggle / text field value, written back as the player changes it) and `visibleWhen` shows it only while a key is truthy ("!key": falsy). In a game, a UILayoutPlayer component (uiLayout.place) shows a layout with no code; game code uses world.gameUI: set("health", 64), on("pause") { event, entity in ... }. MMO HUD widgets show structured gameplay values their `bind` names (dotted paths reach inside: target.cast, loot.items), which the gameplay HUD fills every frame from the world (offline or as a network client): units player, target, targetTarget, focus, pet; party, raid (lists of units); actionBar1…actionBar5; spellbook, bags, equipment, stats, quests, questTracker, combatLog, combatText, nameplates, rolls (lists); loot, vendor, dialog, questSelected (objects); money, moneyText, uiScale, errorText. Their fields: slots, columns, cellSize (icon / cell / row size), variant (unit looks: player|target|small|party|raid), filter (aura rows: buffs|debuffs|mine|all; lists: "field:a,b" tokens and words, {key} placeholders), keybinds (preview labels of an action bar, space separated; in a game the labels and key presses come from the keymap: input.bindings.*), tableColumns ([{key, title, width, align}], key "icon" draws the row's icon), follow (a list keeps its newest row in view), and a bar's maxBind (a key for its max). They send their event with an object value {action: use|alternate|drop|dropOutside|confirm|cancel|need|greed|pass, bind, index, …the cell's fields}. A chatBox binds chat (lines: {id, channel, channelName, sender, target, text, time, echo, links: [{kind: item|quest|ability|player, id, text, tooltip}]}) and also reads chatNames, chatChannels and combatLog; its tableColumns are its tabs (title; key: comma-separated channels, combat or all), variant its options (timestamps, log: read-only, noFade), maxLength its edit box limit (255), placeholder its hint; it sends {action: send|request|roll|link, …}. Presets mmoHud (the whole HUD), mmoBags, mmoCharacter, mmoQuestLog, mmoVendor, mmoLoot, mmoCombatLog, mmoSpellbook are the default layout and its windows; settings (UI scale, volumes, quality, mouse, invert Y, click-to-move, subtitles) and keybinds (categories, search, conflicts, keyboard and gamepad tabs) are the settings screens (world.gameUI?.showSettings() / showKeybinds() in code). Warnings flag HUD widgets with no binding, bindings the gameplay HUD doesn't set and that have no sample value, and sample values of the wrong shape.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: string
- `theme?`: string
- `widgets?`: [{align?: "auto" \| "start" \| "center" \| "end" \| "stretch", anchor?: string (10 cases), background?: string, bind?: string, borderColor?: string, cellSize?: number, color?: string, columns?: integer, cornerRadius?: number, deadzone?: number, emulates?: string, event?: string, filter?: string, fit?: "fit" \| "fill" \| "stretch", follow?: boolean, fontSize?: number, grow?: number, height?: number, hidden?: boolean, hide?: object, id?: string, image?: string, justify?: "start" \| "center" \| "end" \| "spaceBetween", keybinds?: string, kind?: "progress" \| "health", mapRadius?: number, max?: number, maxBind?: string, maxLength?: integer, min?: number, navDown?: string, navLeft?: string, navRight?: string, navUp?: string, offset?: number[2], on?: boolean, opacity?: number, padding?: number, parent?: string, placeholder?: string, primary?: boolean, segments?: integer, shadow?: boolean, show?: object, slots?: integer, spacing?: number, step?: number, tableColumns?: [object], text?: string, textAlign?: "left" \| "center" \| "right", textKey?: string, toggleStyle?: "checkbox" \| "switch", trail?: boolean, tween?: number, type?: string (29 cases), value?: number, variant?: string, visibleWhen?: string, width?: number, wrap?: boolean}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `events`: [string]
- `path`: string
- `valueKeys`: [string]
- `warnings`: [string]
- `widgets`: [string]

### `uiLayout.open`

**Open in UI Builder** · _idempotent_

Opens a .ui file in the editor's UI Builder tab (live preview at a chosen screen size, widget tree with drag and drop, property form) and brings the tab to the front, optionally at `previewSize` with preview `values` and a widget selected. view.screenshot {source: "panel", panel: "uiBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `previewSize?`: number[2] — [x, y]
- `select?`: string
- `values?`: object

Result:

- `path`: string

### `uiLayout.place`

**Add UI Layout to Scene** · _undoable_

Adds an entity with a UILayoutPlayer to the open scene, so the .ui layout shows over the game while it plays (editor play mode, GameRunner, exported games) with no game code. Game code sets its values and handles its events through world.gameUI (set(key, value), on(event) { event, entity in }). Undoable; returns the new entity. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `focus?`: boolean
- `name?`: string
- `order?`: integer
- `path?`: string
- `visible?`: boolean

Result:

- `entities`: [entity id]

### `uiLayout.set`

**Set UI Layout** · _undoable_, _idempotent_

Replaces a .ui file's whole contents and reimports it (running games show the new layout). Undoable. For a few changes, uiLayout.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `layout`: {colors?: object, focus?: string, fontSize?: number, hide?: {delay?: number, distance?: number, duration?: number, easing?: string (25 cases), from?: "left" \| "right" \| "top" \| "bottom", kind?: "none" \| "fade" \| "slide" \| "scale", scale?: number}, navigation?: [string], safeArea?: number, scaleMode?: "none" \| "fit" \| "fill" \| "width" \| "height", show?: {delay?: number, distance?: number, duration?: number, easing?: string (25 cases), from?: "left" \| "right" \| "top" \| "bottom", kind?: "none" \| "fade" \| "slide" \| "scale", scale?: number}, size?: number[2], theme?: string, values?: object, widgets?: [object]}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `events`: [string]
- `path`: string
- `valueKeys`: [string]
- `warnings`: [string]
- `widgets`: [string]

## update

### `update.check`

**Check for Updates** · _read-only_, _deferred_

Looks up the latest published Acro release (GitHub Releases) and reports whether it is newer than this editor, its notes, and whether `update.install` can install it here (an editor built from source is told to update its checkout instead). Changes nothing. See docs/Updating.md.

Arguments: none.

Result:

- `asset?`: string
- `assetSize?`: integer
- `cannotInstallReason?`: string
- `checkedAt?`: string
- `current`: string
- `error?`: string
- `installable`: boolean
- `latest?`: string
- `message`: string
- `notes?`: string
- `progress?`: {bytesPerSecond?: number, expected?: integer, received: integer, step: "checking" \| "downloading" \| "verifying" \| "unpacking"}
- `publishedAt?`: string
- `releaseTitle?`: string
- `releaseURL?`: string
- `stagedVersion?`: string
- `state`: string
- `updateAvailable`: boolean

### `update.install`

**Install Update** · _destructive_, _deferred_

Downloads the latest Acro release's archive for this platform, checks it against the release's SHA256SUMS.txt, unpacks it next to this install and arranges for it to replace this editor when the editor quits (update.restart quits and starts the new one now). Only for editors installed from a release archive (update.check says whether this one can). Projects are untouched. Needs `confirm: true`. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.

Result:

- `asset?`: string
- `assetSize?`: integer
- `cannotInstallReason?`: string
- `checkedAt?`: string
- `current`: string
- `error?`: string
- `installable`: boolean
- `latest?`: string
- `message`: string
- `notes?`: string
- `progress?`: {bytesPerSecond?: number, expected?: integer, received: integer, step: "checking" \| "downloading" \| "verifying" \| "unpacking"}
- `publishedAt?`: string
- `releaseTitle?`: string
- `releaseURL?`: string
- `stagedVersion?`: string
- `state`: string
- `updateAvailable`: boolean

### `update.restart`

**Restart to Update** · _destructive_

Quits the editor and starts the version update.install downloaded once it is installed. Unsaved scene changes are kept for recovery, as on any quit. Available once update.install has finished. Needs `confirm: true`. Destructive: pass confirm: true.

Arguments:

- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.

## vendor

### `vendor.edit`

**Edit Vendor** · _undoable_

Changes part of a .vendor file in one undoable step: fields (top-level keys), updateItems (offer index → fields), removeItems (indices), addItems (appended). Undoable (one step; edit.undo reverts it).

Arguments:

- `addItems?`: [{cost?: [object], count?: integer, currencies?: object, item?: string, price?: integer, restock?: number, stock?: integer}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `fields?`: any — Any JSON value.
- `path?`: string
- `removeItems?`: [integer]
- `updateItems?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `offers`: [string]
- `path`: string
- `vendor`: {buyback?: integer, greeting?: string, itemTable?: string, items?: [object], name?: string, range?: number, repairCost?: number, repairs?: boolean, sellRate?: number}
- `warnings`: [string]

### `vendor.examples`

**Vendor Examples** · _read-only_, _idempotent_

Returns .vendor files to copy or adapt, for the starter item table: General Goods (stacks for money, a limited item that restocks) and Blacksmith (repairs, an offer that costs items as well as money). Pass `name` for one; vendor.new {example} writes one.

Arguments:

- `name?`: string

Result:

- `examples`: [{description: string, name: string, vendor: object}]

### `vendor.get`

**Get Vendor** · _read-only_, _idempotent_

Reads a .vendor file as stored, one line per offer and warnings (negative numbers, free offers, restock without stock, items missing from its itemTable).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `offers`: [string]
- `path`: string
- `vendor`: {buyback?: integer, greeting?: string, itemTable?: string, items?: [object], name?: string, range?: number, repairCost?: number, repairs?: boolean, sellRate?: number}
- `warnings`: [string]

### `vendor.new`

**New Vendor**

Writes a .vendor file in `folder` and imports it: `vendor` as given, else the example `example` (vendor.examples), else General Goods. Give an NPC a Vendor {file: path} to make it sell. Returns the file, one line per offer and warnings. A .vendor file (every key optional): name, greeting, itemTable (for warnings), items [{item, price (money per purchase), cost [{item, count}] (items taken per purchase), currencies ({"honor": 50}: other currencies taken per purchase, Inventory.currencies), count (items per purchase, 1), stock (purchases before it sells out; 0 unlimited), restock (seconds after the first purchase from full until it refills)}], buyback (12: sold items each player can buy back), repairs (false), repairCost (money per durability point, 1), sellRate (× an item's sellPrice, 1), range (6 m). A Vendor component {file, items} makes an entity sell it; servers run NetVendorServer.

Arguments:

- `example?`: string
- `folder?`: string
- `name?`: string
- `vendor?`: {buyback?: integer, greeting?: string, itemTable?: string, items?: [object], name?: string, range?: number, repairCost?: number, repairs?: boolean, sellRate?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `offers`: [string]
- `path`: string
- `vendor`: {buyback?: integer, greeting?: string, itemTable?: string, items?: [object], name?: string, range?: number, repairCost?: number, repairs?: boolean, sellRate?: number}
- `warnings`: [string]

### `vendor.set`

**Set Vendor** · _undoable_, _idempotent_

Replaces a .vendor file's whole contents and reimports it (vendors using it pick it up while playing). Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `vendor`: {buyback?: integer, greeting?: string, itemTable?: string, items?: [object], name?: string, range?: number, repairCost?: number, repairs?: boolean, sellRate?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `offers`: [string]
- `path`: string
- `vendor`: {buyback?: integer, greeting?: string, itemTable?: string, items?: [object], name?: string, range?: number, repairCost?: number, repairs?: boolean, sellRate?: number}
- `warnings`: [string]

### `vendor.trade`

**Trade with Vendor**

While playing: trades as `entity` with `vendor` through the same World API a server runs for clients (one atomic edit of money and items): op offers (report only), buy (offer `index`, `count` purchases), sell (the item `at` a bag slot, `count` of it), buyback (`index` of the player's buyback list) or repair. Returns the result, the player's money, the offers with stock left, the buyback list and the repair cost. With `client` (network play: net.start) it is sent as that client's typed request through its networked gameplay services (its player must be `entity`): the tool steps play frames until the server answers (at most 10 s) and returns the server's state; without it the tool acts on the server's world directly. 

Arguments:

- `at?`: string
- `client?`: integer
- `count?`: integer
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `index?`: integer
- `op?`: string
- `vendor`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).

Result:

- `balance`: integer
- `buyback`: [{item: object, price: integer}]
- `failure?`: string
- `message`: string
- `money`: integer
- `offers`: [{index: integer, item: object, left: integer, restockIn: number}]
- `ok`: boolean
- `repairCost?`: integer
- `warnings`: [string]

## vfx

### `vfx.edit`

**Edit VFX** · _undoable_

Changes part of a .vfx file in one undoable step, in this order: removeEmitters (links to them go too), addEmitters, updateEmitters (name → fields to change; "name" renames, and links follow; e.g. {"Sparks": {"subEmitters": [{"trigger": "death", "emitter": "Pops", "count": 6}]}} or {"Smoke": {"texture": "Textures/puff.png", "atlasColumns": 4, "atlasRows": 4}}), then duration / background / ground. Placed copies update. Returns the emitter names and import warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `addEmitters?`: [{armWidth?: number, atlasColumns?: integer, atlasRows?: integer, attraction?: number, blend?: "additive" \| "alpha", bounce?: number, brightnessVariation?: number, bursts?: [object], capacity?: integer, collidesWithGround?: boolean, color?: [object], delay?: number, direction?: number[3], drag?: number, frameBlending?: boolean, frameCount?: integer, frameRate?: number, friction?: number, gravity?: number[3], groundHeight?: number, intensity?: number, killOnCollision?: boolean, lifetime?: number[2], lit?: boolean, name?: string, orbit?: number, position?: number[3], prewarm?: number, randomStartFrame?: boolean, rate?: number, rotation?: number[3], seed?: integer, shape?: "point" \| "sphere" \| "box" \| "disc", shapeSize?: number[3], size?: number[2], sizeOverLife?: [object], softness?: number, speed?: number[2], spin?: number, spiralArms?: integer, spiralTwist?: number, spread?: number, spriteTag?: string, stretch?: number, stretchMode?: "scaled" \| "streak", subEmitters?: [object], texture?: string, turbulence?: number, turbulenceFrequency?: number}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `background?`: number[3] — [x, y, z]
- `duration?`: number
- `ground?`: boolean
- `path?`: string
- `removeEmitters?`: [string]
- `updateEmitters?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `duration`: number
- `emitters`: [string]
- `entities?`: [entity id]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `vfx.get`

**Get VFX** · _read-only_, _idempotent_

Reads a .vfx file: its emitters (every field, defaults included), duration, preview settings, the prefab to place, and problems found.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `effect`: {background?: number[3], duration?: number, emitters?: [object], ground?: boolean}
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `vfx.new`

**New VFX**

Writes a .vfx file in `folder` (default: the Assets root) and imports it as a prefab of particle emitters, from a `preset` (or `effect` contents), optionally placing it in the scene (`place`, at `position`; undoable). Returns the asset, its prefab, the emitter names and import warnings. Edit it later with vfx.edit (small changes) or vfx.set (whole contents); placed copies update. A VFX effect is a stack of GPU particle emitters: `emitters` (each: name, position [x,y,z] m and rotation [x,y,z] degrees relative to the effect, delay (seconds before it starts: timing offset), rate (particles/s), bursts [{time, count, interval, cycles}], capacity, prewarm (seconds pre-simulated so a continuous effect starts steady), lifetime [min,max] s, shape point|sphere|box|disc, shapeSize, direction [x,y,z], spread (cone half-angle, radians), speed [min,max], gravity [x,y,z], drag, turbulence, turbulenceFrequency, attraction, orbit, spiralArms, spiralTwist, armWidth, size [min,max] (half-width m), spin, sizeOverLife [{time, value}] (up to 4), color [{time, color [r,g,b,a] linear}] (up to 4, alpha fades), intensity (HDR glow), brightnessVariation, blend additive|alpha (alpha = smoke/dust, sorted, at most 262144 particles), stretch, stretchMode scaled|streak, collidesWithGround, groundHeight, bounce, friction, killOnCollision, softness, lit, seed, texture (an image, .proctex or .sprite by path relative to Assets/ or "asset:<id>"; its RGBA multiplies the color; "" = soft disc), atlasColumns / atlasRows (an image's flipbook grid; a .sprite sets its own from its frames), spriteTag (a .sprite's tag to play; "" = every frame), frameCount (0 = every cell), frameRate (fps looping; 0 = once over each particle's life), randomStartFrame, frameBlending, subEmitters [{trigger birth|death|collision, emitter (another emitter's name), count (particles per event, 1-1024), inheritVelocity}] (at most 2; the target emits only from those events: its rate, bursts, delay and position are ignored; targets can't have links of their own)), plus `duration` (seconds one run lasts; the editor preview loops after it), `background` [r,g,b] and `ground` (preview only). Every key is optional. Presets: fire, smoke, sparks, explosion, magicHit, rain, snow, dust, portal.

Arguments:

- `effect?`: {background?: number[3], duration?: number, emitters?: [object], ground?: boolean}
- `folder?`: string
- `name?`: string
- `place?`: boolean
- `position?`: number[3] — [x, y, z]
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `duration`: number
- `emitters`: [string]
- `entities?`: [entity id]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

### `vfx.open`

**Open in VFX Builder** · _idempotent_

Opens a .vfx file in the editor's VFX Builder tab (a looping live preview over a ground plane, with the emitters form) and brings the tab to the front. view.screenshot {source: "panel", panel: "vfxBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `vfx.set`

**Set VFX** · _undoable_, _idempotent_

Replaces a .vfx file's whole contents and reimports it; placed copies update. Undoable. For a few changes, vfx.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `effect`: {background?: number[3], duration?: number, emitters?: [object], ground?: boolean}
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `duration`: number
- `emitters`: [string]
- `entities?`: [entity id]
- `path`: string
- `prefab`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `warnings`: [string]

## view

### `view.animateInEditMode`

**Animate in Scene View**

Turns on (or off, or toggles without `on`) animation in the edit-mode Scene view: characters, glTF models with asset clips and animation graphs play their Animator (from its initial state, e.g. a character's idle) while you edit, without entering play mode. Editor-only and never saved: the pose is shown, not written into the scene, so saving, undo and the inspector see the authored transforms. Returns whether it is on and how many animators play.

Arguments:

- `on?`: boolean

Result:

- `animators`: integer
- `on`: boolean

### `view.appearance`

**Appearance** · _idempotent_

The editor's theme and UI zoom (the toolbar's View menu): sets `theme` (Dark, Light or High Contrast; the engine's Game preset is for game UI and is refused) and / or `uiScale` (0.85-2) when given and saves them in the prefs, then returns them. A zoom the window is too small for is lowered while it lasts (`effectiveUIScale`). Needs the editor window.

Arguments:

- `theme?`: string
- `uiScale?`: number

Result:

- `effectiveUIScale`: number
- `theme`: string
- `themes`: [string]
- `uiScale`: number

### `view.frameSelection`

**Frame Selection** · _idempotent_

Moves the viewport camera to frame the selected entities, or `entities` (without selecting them). Needs the editor window.

Arguments:

- `entities?`: [entity id]

### `view.gameCamera`

**Game View**

Whether play happens in the Game view: Play brings the Game tab (the scene's Camera entity) to the front and the game gets the keyboard and the mouse over it; off, Play stays in the Scene view (the editor camera). While playing it switches between the two tabs, and picking a tab sets it. On by default.

Arguments:

- `enabled?`: boolean

Result:

- `enabled`: boolean

### `view.goTo`

**Go to Object**

Selects an entity and frames it in the Scene view, as Frame Selection does (in the editor, Cmd/Ctrl+G opens a search that filters the scene's entities by name as you type). Give `entity`, or `name`: matched without regard to case against whole names and "Parent/Child" paths first, then as part of a name. A name that matches more than one entity fails and lists the candidates with their ids; pass one as `entity`. Needs the editor window.

Arguments:

- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name?`: string

Result:

- `camera?`: {distance: number, eye: number[3], height?: number, pitch: number, pivot: number[3], yaw: number}
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name`: string
- `path`: string

### `view.home`

**Return to Origin** · _idempotent_

Puts the Scene view's camera back on its default view of the origin (Home key, View menu): pivot [0, 0.5, 0], the default yaw and pitch, 15 m away (a 2D or isometric scene: its fixed angle at [0, 0, 0]). `pivot` and `distance` aim it elsewhere from the same angle. Returns the camera. Needs the editor window.

Arguments:

- `distance?`: number
- `pivot?`: number[3] — [x, y, z]

Result:

- `distance`: number
- `eye`: number[3] — [x, y, z]
- `height?`: number
- `pitch`: number
- `pivot`: number[3] — [x, y, z]
- `yaw`: number

### `view.pick`

**Pick** · _read-only_, _idempotent_

Returns the entity and surface point (world space, with the normal) at pixel (`x`, `y`) of a view: pass the same view arguments as view.screenshot (source "viewport" (default), "game" or "camera", camera, eye, target, fov, width, height, maxSize) to pick in its image. "game" and "camera" work headless.

Arguments:

- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `eye?`: number[3] — [x, y, z]
- `fov?`: number
- `height?`: integer
- `maxSize?`: integer
- `source?`: "viewport" \| "game" \| "camera" \| "window" \| "panel" \| "thumbnail"
- `target?`: number[3] — [x, y, z]
- `width?`: integer
- `x`: number
- `y`: number

Result:

- `direction`: number[3] — [x, y, z]
- `distance?`: number
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `hit`: boolean
- `name?`: string
- `normal?`: number[3] — [x, y, z]
- `origin`: number[3] — [x, y, z]
- `point?`: number[3] — [x, y, z]

### `view.scenePostFX`

**Scene View Post-FX** · _idempotent_

Shows post-processing in the Scene view (the View menu's Scene Post-FX items): `mode` off (the plain scene, the default), on (the look the game would use at the editor camera: the scene camera's post-fx profile or the scene's PostProcess component, with the PostFXVolumes the editor camera is in blended over it) or split (plain left of `split`, 0.05-0.95 of the width, the look right of it). `colorblind` (protanopia, deuteranopia, tritanopia; none turns it off) simulates that color vision deficiency over the view, with or without the look (the View menu's Simulate Colorblindness items), to check colors players with it can't tell apart; the game's correction filters are the post-fx `colorblind` keys and the player's settings. Without arguments it only returns the setting. view.screenshot {source: "window"} shows the result (the "viewport" source renders without it).

Arguments:

- `colorblind?`: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia"
- `mode?`: "off" \| "on" \| "split"
- `split?`: number

Result:

- `colorblind?`: "none" \| "protanopia" \| "deuteranopia" \| "tritanopia"
- `mode?`: "off" \| "on" \| "split"
- `split?`: number

### `view.screenshot`

**Screenshot** · _read-only_, _idempotent_, _deferred_

Returns a PNG of `source`: "viewport" (default; what the user sees, from the editor camera), "game" (the scene's Camera, or `camera`), "camera" (from `eye` looking at `target`, `fov` degrees, without moving the user's view), "window", "panel" (`panel`) or "thumbnail" (`asset`). `viewport` ("scene", "meshBuilder" or another builder tab with a 3D view) returns just that view as the window shows it (handles, gizmos, selection; its tab is brought to the front) with its `rect` and `scale` (pixels per point): pixel (px, py) is `point` [px / scale, py / scale] for ui.click / ui.drag / ui.scroll with the same `viewport`. `grid`, `gizmos` and `outline` toggle the viewport overlays; `maxSize` scales it down. Finishes after the next frame renders. Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `eye?`: number[3] — [x, y, z]
- `fov?`: number
- `gizmos?`: boolean
- `grid?`: boolean
- `height?`: integer
- `maxSize?`: integer
- `outline?`: boolean
- `panel?`: string
- `source?`: "viewport" \| "game" \| "camera" \| "window" \| "panel" \| "thumbnail"
- `target?`: number[3] — [x, y, z]
- `viewport?`: string
- `width?`: integer

Result:

- `camera?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `eye?`: number[3] — [x, y, z]
- `forward?`: number[3] — [x, y, z]
- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `rect?`: [number]
- `scale?`: number
- `source`: "viewport" \| "game" \| "camera" \| "window" \| "panel" \| "thumbnail"

## vscript

### `vscript.attach`

**Attach Visual Script** · _undoable_

Puts a VisualScript component running the .vscript graph on `entity` (replacing one it has), with the graph's exposed variables listed for per-entity values. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string

Result:

- `added?`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachedTo?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `functions`: [string]
- `nodes`: [string]
- `path`: string
- `variables`: [string]
- `warnings`: [string]

### `vscript.edit`

**Edit Visual Script** · _undoable_

Changes part of a .vscript graph in one undoable step, in this order: removeNodes, addNodes, updateNodes, disconnect, connect (in `function` when given), then variables, removeVariables, functions, signatures (a function's inputs and outputs, with renames: wires on its entry, return and call nodes follow, and those to removed pins go), removeFunctions, comments, removeComments, actions. New nodes without an id get one from their type (returned in `added`); nodes without x/y are placed right of the others. A link into a data input that has one replaces it. Returns node ids and problems (unconnected required inputs, type mismatches, unreachable nodes). A .vscript file is a node graph run by the VisualScript component in play mode and built games (no game module needed; edits apply while playing). `nodes`: {id, type, x, y, config {settings such as variable, component, field, key, name}, inputs {literal values for unconnected input pins}}. `links`: {"from": "node.pin", "to": "node.pin"}, always from an output pin to an input pin. Exec pins carry the flow (most nodes: input `in`, output `out`; branch: `true`/`false`; loops: `body`/`done`); event nodes (event.start, event.update, event.keyPressed, event.triggerEnter, event.custom…) start flows. Data pins are typed (bool, int, float, string, vec2, vec3, vec4, color, quat, entity, asset, array, map, any) and convert automatically where it makes sense; an unconnected entity input means the script's own entity. `variables`: {name, type, default, exposed}; `functions`: {name, inputs, outputs, nodes, links, macro?} called with function.call (config.function), starting at function.entry and ending at function.return (a `macro` is copied into each use instead, and its inputs and outputs may be exec pins). `reroute` nodes bend a wire. `actions`: input actions {"jump": ["key.space", "pad.south"]} for event.actionPressed. List node types and their pins with vscript.nodes {search}. Undoable (one step; edit.undo reverts it).

Arguments:

- `actions?`: object
- `addNodes?`: [{breakpoint?: boolean, collapsed?: boolean, comment?: string, config?: object, id?: string, inputs?: object, type?: string, x?: number, y?: number}]
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `comments?`: [{color?: string, height?: number, id?: string, text?: string, width?: number, x?: number, y?: number}]
- `connect?`: [string[2]]
- `disconnect?`: [string[2]]
- `function?`: string
- `functions?`: [{inputs?: [object], links?: [string[2]], macro?: boolean, name?: string, nodes?: [object], outputs?: [object], pure?: boolean}]
- `path?`: string
- `removeComments?`: [string]
- `removeFunctions?`: [string]
- `removeNodes?`: [string]
- `removeVariables?`: [string]
- `signatures?`: [{function: string, inputs?: [object], outputs?: [object], renamedInputs?: object, renamedOutputs?: object}]
- `updateNodes?`: [{breakpoint?: boolean, collapsed?: boolean, comment?: string, config?: object, id: string, inputs?: object, type?: string, x?: number, y?: number}]
- `variables?`: [{default?: any, exposed?: boolean, name?: string, tooltip?: string, type?: string (15 cases)}]

Result:

- `added?`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachedTo?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `functions`: [string]
- `nodes`: [string]
- `path`: string
- `variables`: [string]
- `warnings`: [string]

### `vscript.get`

**Get Visual Script** · _read-only_, _idempotent_

Reads a .vscript graph as stored (variables, nodes, links, functions, comments, actions) and its problems.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `graph`: {actions?: object, comments?: [object], functions?: [object], links?: [string[2]], nodes?: [object], variables?: [object]}
- `issues`: [{severity: string}]
- `path`: string

### `vscript.new`

**New Visual Script** · _undoable_

Writes a .vscript graph in `folder` (default: the Assets root) from `template` (empty, spinner, mover, pickup, timer) and imports it; with `target` (an entity id) also puts a VisualScript component running it on that entity (undoable). Build it with vscript.edit (addNodes, connect, variables…), find nodes with vscript.nodes. A .vscript file is a node graph run by the VisualScript component in play mode and built games (no game module needed; edits apply while playing). `nodes`: {id, type, x, y, config {settings such as variable, component, field, key, name}, inputs {literal values for unconnected input pins}}. `links`: {"from": "node.pin", "to": "node.pin"}, always from an output pin to an input pin. Exec pins carry the flow (most nodes: input `in`, output `out`; branch: `true`/`false`; loops: `body`/`done`); event nodes (event.start, event.update, event.keyPressed, event.triggerEnter, event.custom…) start flows. Data pins are typed (bool, int, float, string, vec2, vec3, vec4, color, quat, entity, asset, array, map, any) and convert automatically where it makes sense; an unconnected entity input means the script's own entity. `variables`: {name, type, default, exposed}; `functions`: {name, inputs, outputs, nodes, links, macro?} called with function.call (config.function), starting at function.entry and ending at function.return (a `macro` is copied into each use instead, and its inputs and outputs may be exec pins). `reroute` nodes bend a wire. `actions`: input actions {"jump": ["key.space", "pad.south"]} for event.actionPressed. List node types and their pins with vscript.nodes {search}. Undoable (one step; edit.undo reverts it).

Arguments:

- `folder?`: string
- `name?`: string
- `target?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `template?`: "empty" \| "spinner" \| "mover" \| "pickup" \| "timer"

Result:

- `added?`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachedTo?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `functions`: [string]
- `nodes`: [string]
- `path`: string
- `variables`: [string]
- `warnings`: [string]

### `vscript.nodes`

**Visual Script Nodes** · _read-only_, _idempotent_

Lists the node types a .vscript graph can use, with their pins (name, type, default) and config settings: events, flow, math, vectors, logic, text, arrays, maps, variables, functions, world, transform, components (a get and a set node per reflected field of every registered component, e.g. type component.get with config {component: Light, field: intensity}), audio, effects, physics, scenes, tweens, data tables, and game modules' own nodes. Add one with vscript.edit {addNodes: [{type, config}]} using the entry's `type` and `config`.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `componentFields?`: boolean
- `limit?`: integer
- `path?`: string
- `pinType?`: "exec" \| "any" \| "bool" \| "int" \| "float" \| "string" \| "vec2" \| "vec3" \| "vec4" \| "color" \| "quat" \| "entity" \| "asset" \| "array" \| "map"
- `search?`: string

Result:

- `matched`: integer
- `nodes`: [{category: string, kind: string, title: string, type: string}]

### `vscript.open`

**Open in Visual Script Editor**

Shows a .vscript graph in the Visual Script tab next to the Scene view: nodes and wires on a canvas (drag to move, drag from a pin to wire, right-click or Space to search-add), problems drawn on their nodes and, while playing, the flow highlighted live.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `added?`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachedTo?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `functions`: [string]
- `nodes`: [string]
- `path`: string
- `variables`: [string]
- `warnings`: [string]

### `vscript.set`

**Set Visual Script** · _undoable_, _idempotent_

Replaces a .vscript file's whole graph and reimports it (a running game picks it up next frame, keeping variables). Undoable. For a few changes, vscript.edit is shorter. A .vscript file is a node graph run by the VisualScript component in play mode and built games (no game module needed; edits apply while playing). `nodes`: {id, type, x, y, config {settings such as variable, component, field, key, name}, inputs {literal values for unconnected input pins}}. `links`: {"from": "node.pin", "to": "node.pin"}, always from an output pin to an input pin. Exec pins carry the flow (most nodes: input `in`, output `out`; branch: `true`/`false`; loops: `body`/`done`); event nodes (event.start, event.update, event.keyPressed, event.triggerEnter, event.custom…) start flows. Data pins are typed (bool, int, float, string, vec2, vec3, vec4, color, quat, entity, asset, array, map, any) and convert automatically where it makes sense; an unconnected entity input means the script's own entity. `variables`: {name, type, default, exposed}; `functions`: {name, inputs, outputs, nodes, links, macro?} called with function.call (config.function), starting at function.entry and ending at function.return (a `macro` is copied into each use instead, and its inputs and outputs may be exec pins). `reroute` nodes bend a wire. `actions`: input actions {"jump": ["key.space", "pad.south"]} for event.actionPressed. List node types and their pins with vscript.nodes {search}. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `graph`: {actions?: object, comments?: [object], functions?: [object], links?: [string[2]], nodes?: [object], variables?: [object]}
- `path?`: string

Result:

- `added?`: [string]
- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `attachedTo?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `functions`: [string]
- `nodes`: [string]
- `path`: string
- `variables`: [string]
- `warnings`: [string]

### `vscript.step`

**Step Visual Script**

While play is paused at a visual script breakpoint: `into` shows the next node of the flow (entering function calls), `over` the next one not inside a call made here, `out` the next one in the caller, `continue` resumes play. The flow from the breakpoint to the end of its event was recorded during the frame (scripts run inside the world's update and can't stop half way), so each step shows that node's inputs, outputs and the variables as it started; past the end, play resumes until the same entity's graph runs another node and pauses there. Without `mode`, reports the current step.

Arguments:

- `mode?`: "into" \| "over" \| "out" \| "continue"

Result:

- `atBreakpoint`: boolean
- `count`: integer
- `index?`: integer
- `paused`: boolean
- `playing`: boolean
- `step?`: {depth: integer, entity?: entity id, error?: string, function?: string, graph: string, inputs: object, node: string, outputs: object, variables: object}
- `truncated`: boolean

### `vscript.validate`

**Validate Visual Script** · _read-only_, _idempotent_

Checks a .vscript file (or a `graph` given inline): unknown node types, wires to missing pins or between incompatible types, several wires into one input, unconnected required inputs, literal values that don't fit their pin, unreachable nodes (info: unused pure nodes), unknown variables, functions and components, loops among data wires. `valid` means no errors.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `graph?`: {actions?: object, comments?: [object], functions?: [object], links?: [string[2]], nodes?: [object], variables?: [object]}
- `path?`: string

Result:

- `errors`: integer
- `issues`: [{severity: string}]
- `valid`: boolean
- `warnings`: integer

## water

### `water.edit`

**Edit Water** · _undoable_

Changes some keys of a .water profile in one undoable step: optionally restart from a `preset`, then merge `changes` (nested objects merge; `waves` replaces the whole list). Returns the full contents, the waves and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `path?`: string
- `preset?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `crestHeight`: number
- `path`: string
- `profile`: {absorption?: number[3], choppiness?: number, clarity?: number, color?: number[3], density?: number, drag?: number, flowSpeed?: number, foam?: {amount?: number, color?: number[3], crests?: number, scale?: number, shoreDepth?: number}, reflectivity?: number, refraction?: number, rippleScale?: number, ripples?: number, roughness?: number, screenSpaceReflections?: boolean, seed?: integer, shallowColor?: number[3], spread?: number, waveScale?: number, waves?: [object], wind?: number, windDirection?: number}
- `warnings`: [string]
- `waves`: [{amplitude?: number, direction?: number, phase?: number, speed?: number, steepness?: number, wavelength?: number}]

### `water.examples`

**Water Examples** · _read-only_, _idempotent_

Lists the water presets (ocean, lake, pond, river, tropical, storm, swamp) with what each looks like; with `preset`, returns that preset's whole profile to copy into water.new/water.set.

Arguments:

- `preset?`: string

### `water.get`

**Get Water** · _read-only_, _idempotent_

Reads a .water profile: every key (defaults included), the waves it makes and warnings about out-of-range values.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `crestHeight`: number
- `path`: string
- `profile`: {absorption?: number[3], choppiness?: number, clarity?: number, color?: number[3], density?: number, drag?: number, flowSpeed?: number, foam?: {amount?: number, color?: number[3], crests?: number, scale?: number, shoreDepth?: number}, reflectivity?: number, refraction?: number, rippleScale?: number, ripples?: number, roughness?: number, screenSpaceReflections?: boolean, seed?: integer, shallowColor?: number[3], spread?: number, waveScale?: number, waves?: [object], wind?: number, windDirection?: number}
- `warnings`: [string]
- `waves`: [{amplitude?: number, direction?: number, phase?: number, speed?: number, steepness?: number, wavelength?: number}]

### `water.lake`

**Fill Lake** · _undoable_

The Terrain Builder's water hook: fills a placed terrain's basin with a lake up to `level` (world Y). Floods the terrain from (`x`, `z`) (default: its lowest point) over the ground below the level and puts a WaterBody box (a .water file or `preset`, default lake) over what it reached, at that height; the shore is where the terrain rises out of it (with foam). Returns the entity, how many grid samples flooded and the deepest point. A flood that reaches the terrain's edge spills over the whole region: lower the level. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `level`: number
- `name?`: string
- `path?`: string
- `preset?`: string
- `terrain?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `x?`: number
- `z?`: number

Result:

- `body`: {flowSpeed?: number, points?: [number[3]], priority?: integer, profile?: string, shape?: "ocean" \| "box" \| "river", size?: number[2], width?: number}
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `height`: number
- `maxDepth?`: number
- `samples?`: integer

### `water.new`

**New Water**

Writes a .water profile in `folder` (default: the Assets root) from a `preset` (default lake) with optional `settings` overrides (nested objects merge), and imports it. Returns the asset, its contents, the waves it makes and warnings. Put it in the scene with water.place, water.lake or water.river; tweak it with water.edit. A .water profile is a water surface's look and waves (every key optional): waves [{direction degrees (0 +X, 90 +Z), wavelength m, amplitude m, steepness 0..1, speed (x dispersion), phase}] (at most 8; empty: generated from the wind), wind m/s (4; 0 flat, 3 a lake, 8 open sea, 15 a storm: Pierson-Moskowitz peak wavelength and height), windDirection degrees, spread degrees (50), choppiness 0..1 (0.5: crest sharpness), seed, waveScale (x heights); color [r,g,b] linear (the light deep water scatters), shallowColor [r,g,b] (tint of the bed seen through it), absorption [r,g,b] per meter (Beer-Lambert; larger is murkier), clarity m (0: use absorption as is; else how far you see), roughness 0.01..0.3, refraction 0..2, reflectivity 0..1, screenSpaceReflections (true; falls back to reflection probes and the sky), foam {shoreDepth m (foam where the water is shallower), crests 0..1, amount, color, scale m}, ripples (strength), rippleScale m, flowSpeed m/s (rivers), density kg/m³ (buoyancy; 1000 fresh, 1025 sea), drag (x Buoyancy drag). Presets: ocean (open sea in a fresh breeze (8 m/s): long swell, deep blue, crest foam); lake (a calm lake (3 m/s wind): small waves, green-blue, clear); pond (a small still pond: tiny ripples, murky green); river (a clear river: small choppy waves, flowing 1.5 m/s, foam on the banks); tropical (a shallow tropical lagoon: turquoise and very clear); storm (a stormy sea (15 m/s): big steep waves, dark water, lots of foam); swamp (a brown, opaque, still swamp). A WaterBody component uses it (profile: path, "asset:<id>" or "preset:<name>"; shape ocean (endless, follows the camera) | box (size [x, z], a lake; the ground cuts the shore) | river (points along the centerline, width); the entity's Y is the rest height). RigidBody entities with a Buoyancy component (points, volume, depthRange, linearDrag, angularDrag, buoyancyScale) float on it.

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: string
- `settings?`: any — Any JSON value.

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `crestHeight`: number
- `path`: string
- `profile`: {absorption?: number[3], choppiness?: number, clarity?: number, color?: number[3], density?: number, drag?: number, flowSpeed?: number, foam?: {amount?: number, color?: number[3], crests?: number, scale?: number, shoreDepth?: number}, reflectivity?: number, refraction?: number, rippleScale?: number, ripples?: number, roughness?: number, screenSpaceReflections?: boolean, seed?: integer, shallowColor?: number[3], spread?: number, waveScale?: number, waves?: [object], wind?: number, windDirection?: number}
- `warnings`: [string]
- `waves`: [{amplitude?: number, direction?: number, phase?: number, speed?: number, steepness?: number, wavelength?: number}]

### `water.open`

**Open in Water Builder** · _idempotent_

Opens a .water file in the editor's Water tab (a lake in a sandy basin with posts and floating things under the profile, presets and the profile's keys as a form) and brings the tab to the front. view.screenshot {source: "panel", panel: "waterBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `water.place`

**Place Water** · _undoable_

Puts a water surface in the scene: a new entity with a WaterBody (shape ocean, box with `size` [x, z] or river; at `position`, whose Y is the water's rest height) using a .water file or `preset`; or, with `entity`, changes that entity's WaterBody (profile, and shape / size when given). For lakes in a terrain use water.lake, for rivers along a path water.river. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `name?`: string
- `path?`: string
- `position?`: number[3] — [x, y, z]
- `preset?`: string
- `shape?`: "ocean" \| "box" \| "river"
- `size?`: number[2] — [x, y]

Result:

- `body`: {flowSpeed?: number, points?: [number[3]], priority?: integer, profile?: string, shape?: "ocean" \| "box" \| "river", size?: number[2], width?: number}
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `height`: number
- `maxDepth?`: number
- `samples?`: integer

### `water.preview`

**Preview Water** · _read-only_, _idempotent_, _deferred_

Returns one PNG of a .water profile (or `preset`) as a lake in a sandy basin with a floating crate and posts, one tile per hour (`hours`, default 10 and 18.5; `size` tile width, default 384). Drawn as the editor's views draw water (waves, reflections, the sun's glint and crest foam over the body color; refraction, screen-space reflections and shore foam are the game camera's). Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `hours?`: [number]
- `path?`: string
- `preset?`: string
- `size?`: integer

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `summary`: string
- `warnings`: [string]

### `water.river`

**River Along Path** · _undoable_

The Path Builder's water hook: puts a flowing river (a WaterBody of shape river, a .water file or `preset`, default river) along a placed .path, from its first point to its last, following its curve and heights (on its terrain when it follows one). The width and surface height default to the path's water strip (the river preset's "Water" profile), else its widest flat profile. Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `flowSpeed?`: number
- `name?`: string
- `path?`: string
- `pathEntity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `preset?`: string
- `surfaceOffset?`: number
- `width?`: number

Result:

- `body`: {flowSpeed?: number, points?: [number[3]], priority?: integer, profile?: string, shape?: "ocean" \| "box" \| "river", size?: number[2], width?: number}
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `height`: number
- `maxDepth?`: number
- `samples?`: integer

### `water.sample`

**Sample Water** · _read-only_

Asks the scene's water about world `points` at wave time `time` (default now): which WaterBody covers each, the surface's height there (the same Gerstner waves the renderer draws, as buoyancy uses), how deep the point is under it, the surface normal and a river's current. Read-only.

Arguments:

- `points`: [number[3]]
- `time?`: number

### `water.set`

**Set Water** · _undoable_, _idempotent_

Replaces a .water profile's whole contents (`profile`, or a `preset`) and reimports it; water bodies using it update. Undoable. For a few changes, water.edit is shorter. A .water profile is a water surface's look and waves (every key optional): waves [{direction degrees (0 +X, 90 +Z), wavelength m, amplitude m, steepness 0..1, speed (x dispersion), phase}] (at most 8; empty: generated from the wind), wind m/s (4; 0 flat, 3 a lake, 8 open sea, 15 a storm: Pierson-Moskowitz peak wavelength and height), windDirection degrees, spread degrees (50), choppiness 0..1 (0.5: crest sharpness), seed, waveScale (x heights); color [r,g,b] linear (the light deep water scatters), shallowColor [r,g,b] (tint of the bed seen through it), absorption [r,g,b] per meter (Beer-Lambert; larger is murkier), clarity m (0: use absorption as is; else how far you see), roughness 0.01..0.3, refraction 0..2, reflectivity 0..1, screenSpaceReflections (true; falls back to reflection probes and the sky), foam {shoreDepth m (foam where the water is shallower), crests 0..1, amount, color, scale m}, ripples (strength), rippleScale m, flowSpeed m/s (rivers), density kg/m³ (buoyancy; 1000 fresh, 1025 sea), drag (x Buoyancy drag). Presets: ocean (open sea in a fresh breeze (8 m/s): long swell, deep blue, crest foam); lake (a calm lake (3 m/s wind): small waves, green-blue, clear); pond (a small still pond: tiny ripples, murky green); river (a clear river: small choppy waves, flowing 1.5 m/s, foam on the banks); tropical (a shallow tropical lagoon: turquoise and very clear); storm (a stormy sea (15 m/s): big steep waves, dark water, lots of foam); swamp (a brown, opaque, still swamp). A WaterBody component uses it (profile: path, "asset:<id>" or "preset:<name>"; shape ocean (endless, follows the camera) | box (size [x, z], a lake; the ground cuts the shore) | river (points along the centerline, width); the entity's Y is the rest height). RigidBody entities with a Buoyancy component (points, volume, depthRange, linearDrag, angularDrag, buoyancyScale) float on it. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `preset?`: string
- `profile?`: {absorption?: number[3], choppiness?: number, clarity?: number, color?: number[3], density?: number, drag?: number, flowSpeed?: number, foam?: {amount?: number, color?: number[3], crests?: number, scale?: number, shoreDepth?: number}, reflectivity?: number, refraction?: number, rippleScale?: number, ripples?: number, roughness?: number, screenSpaceReflections?: boolean, seed?: integer, shallowColor?: number[3], spread?: number, waveScale?: number, waves?: [object], wind?: number, windDirection?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `crestHeight`: number
- `path`: string
- `profile`: {absorption?: number[3], choppiness?: number, clarity?: number, color?: number[3], density?: number, drag?: number, flowSpeed?: number, foam?: {amount?: number, color?: number[3], crests?: number, scale?: number, shoreDepth?: number}, reflectivity?: number, refraction?: number, rippleScale?: number, ripples?: number, roughness?: number, screenSpaceReflections?: boolean, seed?: integer, shallowColor?: number[3], spread?: number, waveScale?: number, waves?: [object], wind?: number, windDirection?: number}
- `warnings`: [string]
- `waves`: [{amplitude?: number, direction?: number, phase?: number, speed?: number, steepness?: number, wavelength?: number}]

## weapon

### `weapon.edit`

**Edit Weapon** · _undoable_

Changes part of a .weapon file in one undoable step: `fields` is merged into the file key by key, into sections too ({"damage": {"amount": 30}} keeps the other damage keys; arrays such as recoil.pattern are replaced whole; null resets a key to its default). Returns the summary and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `fields`: any — Any JSON value.
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `name`: string
- `path`: string
- `summary`: string
- `warnings`: [string]

### `weapon.examples`

**Weapon Examples** · _read-only_, _idempotent_

Returns warning-free .weapon files to copy or adapt, one per fire mode and delivery: pistol (semi), assaultRifle (auto, a climbing recoil pattern that loops), burstRifle (3-round bursts), shotgun (8 pellets in a fixed pattern, shells loaded one at a time), sniperRifle (pinpoint when aiming down sights), bow (charge, an arrow that drops), rocketLauncher (slow projectile that explodes) and railgun (charge-up hitscan beam). Pass `name` for one; weapon.new {example} writes one.

Arguments:

- `name?`: string

Result:

- `examples`: [{key: string, name: string, summary: string, weapon: object}]

### `weapon.fire`

**Fire Weapon**

While playing: fires one shot from `entity`'s weapon now (World.fireWeapon), through the same cooldown, ammo and spread as game code, along `direction` from `origin` (default its aim). `weapon` arms it with a .weapon first. Hitscan hits come back at once (victim, damage, region such as head, killed); projectiles fly in later frames (play.step, then weapon.state). Returns why it didn't fire (cooldown, reloading, empty, noWeapon).

Arguments:

- `charge?`: number
- `direction?`: number[3] — [x, y, z]
- `entity`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `origin?`: number[3] — [x, y, z]
- `weapon?`: string

Result:

- `directions`: [number[3]]
- `failure?`: string
- `hits`: [{damage: number, distance: number, killed: boolean, kind: string, pellet: integer, point: number[3], region: string, rounds: integer, sequence: integer, shooter?: entity id, shot: integer, time: number, victim?: entity id, weapon: string}]
- `shot?`: integer
- `status?`: {charge: number, charging: boolean, cooldown: number, fireMode: "semi" \| "burst" \| "auto" \| "charge", loaded: integer, magazine: integer, name: string, recoil: number[2], reloadProgress: number, reloading: boolean, reserve: integer, shots: integer, spread: number, weapon: string}
- `succeeded`: boolean

### `weapon.get`

**Get Weapon** · _read-only_, _idempotent_

Reads a .weapon file as stored (defaults left out; `full` lists every key), a one-line summary and its warnings.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `full?`: boolean
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `summary`: string
- `warnings`: [string]
- `weapon`: any — Any JSON value.

### `weapon.new`

**New Weapon**

Writes a .weapon file in `folder` (default: the Assets root) and imports it: `weapon` as given, else the example `example` (weapon.examples), else the pistol. Returns a summary and warnings. Change it with weapon.edit, see its recoil and spread with weapon.preview. A .weapon file (every key optional): name, description, icon, fireMode semi|burst|auto|charge, fireRate (rounds per minute; burst: between bursts), burst {count, interval s}, charge {time s to full, minimum 0…1 a release fires at, damage (× at full charge), minSpeed (× projectile speed at no charge)}, delivery hitscan|projectile, pellets (rays or projectiles per shot), range (hitscan m), damage {amount, type (a damage type: physical, fire, pierce…), knockback, falloffStart, falloffEnd, falloffMin (× at falloffEnd)}, recoil {pattern [[up, right] degrees per shot of a string], loop (entries at its end that repeat), vertical, horizontal (± random, seeded), recovery (degrees/s back), recoveryDelay, resetTime (s without firing that restarts the pattern), scale}, spread {base (cone half angle, degrees), perShot, max, recovery (degrees/s), aiming (× while aiming down sights), moving (× while moving), pattern [[up, right] fixed pellet offsets: a shotgun]}, projectile {speed m/s, gravity (× world), radius, mass, lifetime s, prefab, explosionRadius, continuous (swept collision: stops at thin walls)}, ammo {magazine (0: straight from the reserve), perShot, item (an inventory item that is the reserve; empty: the Weapon component's reserve, -1 endless), reloadTime, reloadStyle magazine|single, autoReload, startLoaded}, effects {muzzle, tracer, impact (.vfx or prefabs), fire, reload, empty, charge (sounds), muzzleBone, lifetime}, aim {ik (the Animator IK node), bones (its chain when missing), weight, distance}, seed. A wielder has a Weapon component (weapon path, or empty to use the item equipped in a hand or ranged slot whose item table row has a `weapon` column; reserve; playerInput: fire / aimDownSights / reload actions). Problems come back as `warnings`.

Arguments:

- `example?`: string
- `folder?`: string
- `name?`: string
- `weapon?`: {aim?: {bones?: [string], distance?: number, ik?: string, weight?: number}, ammo?: {autoReload?: boolean, item?: string, magazine?: integer, perShot?: integer, reloadStyle?: "magazine" \| "single", reloadTime?: number, startLoaded?: boolean}, burst?: {count?: integer, interval?: number}, charge?: {damage?: number, minSpeed?: number, minimum?: number, time?: number}, damage?: {amount?: number, falloffEnd?: number, falloffMin?: number, falloffStart?: number, knockback?: number, type?: string}, delivery?: "hitscan" \| "projectile", description?: string, effects?: {charge?: string, empty?: string, fire?: string, impact?: string, lifetime?: number, muzzle?: string, muzzleBone?: string, reload?: string, tracer?: string}, fireMode?: "semi" \| "burst" \| "auto" \| "charge", fireRate?: number, icon?: string, name?: string, pellets?: integer, projectile?: {continuous?: boolean, explosionRadius?: number, gravity?: number, lifetime?: number, mass?: number, prefab?: string, radius?: number, speed?: number}, range?: number, recoil?: {horizontal?: number, loop?: integer, pattern?: [number[2]], recovery?: number, recoveryDelay?: number, resetTime?: number, scale?: number, vertical?: number}, seed?: integer, spread?: {aiming?: number, base?: number, max?: number, moving?: number, pattern?: [number[2]], perShot?: number, recovery?: number}}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `name`: string
- `path`: string
- `summary`: string
- `warnings`: [string]

### `weapon.open`

**Open in Weapon Builder** · _idempotent_

Opens a .weapon file in the editor's Weapon tab (a form for its firing, damage, recoil, spread, projectile, ammo, effects and aim, its warnings, and a plot of a magazine's recoil path and spread) and brings the tab to the front. view.screenshot {source: "panel", panel: "weaponBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `path`: string

### `weapon.preview`

**Preview Weapon** · _read-only_, _idempotent_

Simulates a .weapon with its own deterministic runtime (no game needed): `shots` shots (default a full magazine) fired as fast as it allows (auto held, semi and burst pulled again at once, charge released at `charge`), and returns a PNG with two plots in degrees (up is up, right is right): the recoil path (the aim after each shot, light to dark, with each shot's pellets and the first and last spread cones) and the spread (the first shot's pellets in its cone and the widest cone reached), plus the path's numbers, the cones, damage and DPS, and warnings. `aiming` / `moving` apply those spread multipliers. Works without the editor window.

Arguments:

- `aiming?`: boolean
- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `charge?`: number
- `moving?`: boolean
- `path?`: string
- `seed?`: integer
- `shots?`: integer
- `size?`: integer

Result:

- `damage`: number
- `damagePerSecond`: number
- `duration`: number
- `firstCone`: number
- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `lastCone`: number
- `recoilPath`: [number[2]]
- `shots`: integer
- `summary`: string
- `warnings`: [string]

### `weapon.set`

**Set Weapon** · _undoable_, _idempotent_

Replaces a .weapon file's whole contents and reimports it (running games pick it up). Undoable. For a few changes, weapon.edit is shorter. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `weapon`: {aim?: {bones?: [string], distance?: number, ik?: string, weight?: number}, ammo?: {autoReload?: boolean, item?: string, magazine?: integer, perShot?: integer, reloadStyle?: "magazine" \| "single", reloadTime?: number, startLoaded?: boolean}, burst?: {count?: integer, interval?: number}, charge?: {damage?: number, minSpeed?: number, minimum?: number, time?: number}, damage?: {amount?: number, falloffEnd?: number, falloffMin?: number, falloffStart?: number, knockback?: number, type?: string}, delivery?: "hitscan" \| "projectile", description?: string, effects?: {charge?: string, empty?: string, fire?: string, impact?: string, lifetime?: number, muzzle?: string, muzzleBone?: string, reload?: string, tracer?: string}, fireMode?: "semi" \| "burst" \| "auto" \| "charge", fireRate?: number, icon?: string, name?: string, pellets?: integer, projectile?: {continuous?: boolean, explosionRadius?: number, gravity?: number, lifetime?: number, mass?: number, prefab?: string, radius?: number, speed?: number}, range?: number, recoil?: {horizontal?: number, loop?: integer, pattern?: [number[2]], recovery?: number, recoveryDelay?: number, resetTime?: number, scale?: number, vertical?: number}, seed?: integer, spread?: {aiming?: number, base?: number, max?: number, moving?: number, pattern?: [number[2]], perShot?: number, recovery?: number}}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `name`: string
- `path`: string
- `summary`: string
- `warnings`: [string]

### `weapon.state`

**Weapon State** · _read-only_, _idempotent_

A wielder's weapon now (weapon, rounds loaded and magazine, reserve, reloading and its progress, charge, spread cone, recoil, cooldown, shots fired) and the weapon events (fired, hit with damage and region, impact, projectileLaunched, empty, reloadStarted, reloaded, chargeStarted, equipped). `after` continues from a previous call.

Arguments:

- `after?`: integer
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `limit?`: integer

Result:

- `events`: [{damage: number, distance: number, killed: boolean, kind: string, pellet: integer, point: number[3], region: string, rounds: integer, sequence: integer, shooter?: entity id, shot: integer, time: number, victim?: entity id, weapon: string}]
- `last`: integer
- `projectilesInFlight`: integer
- `status?`: {charge: number, charging: boolean, cooldown: number, fireMode: "semi" \| "burst" \| "auto" \| "charge", loaded: integer, magazine: integer, name: string, recoil: number[2], reloadProgress: number, reloading: boolean, reserve: integer, shots: integer, spread: number, weapon: string}

## weather

### `weather.assign`

**Assign Weather** · _undoable_

Uses a .weather profile (or `preset`) in the scene: sets WeatherVolume.profile (and `zone`) on `entity`, or on the scene's global WeatherVolume (an entity named Weather is made when there is none). Undoable. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `entity?`: entity id — An entity id: 32 lowercase hex digits (see the editor://scene resource).
- `path?`: string
- `preset?`: string
- `zone?`: string

Result:

- `path`: string

### `weather.edit`

**Edit Weather** · _undoable_

Changes a .weather profile in one undoable step: optionally restart from a `preset`, merge top-level `changes`, change keys of `types` by name (adding new ones, from their built-in type when the name is one), and `removeTypes`. Returns the full contents and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `path?`: string
- `preset?`: string
- `removeTypes?`: [string]
- `types?`: object

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {dryingTime?: number, meltingTime?: number, seed?: integer, snowingTime?: number, transitionTime?: number, types?: [object], wettingTime?: number, windDirection?: number[2]}
- `warnings`: [string]

### `weather.examples`

**Weather Examples** · _read-only_, _idempotent_

Lists the weather presets (zone climates: temperate, greyhollow, frostquill, paleReaches, saltpanFlats, blackglassWaste; single types: clear, rain, storm, snow, sandstorm, ashfall, fog); with `preset`, returns that preset's whole profile to copy into weather.new/weather.set.

Arguments:

- `preset?`: string

### `weather.force`

**Force Weather**

Forces a weather `type` on a zone for `duration` seconds (a GM override, blended in over `transition`); no `type` returns the zone to its schedule. With `play`, acts on the running game (a server replicates it to every client). Returns the zone's state.

Arguments:

- `duration?`: number
- `play?`: boolean
- `transition?`: number
- `type?`: string
- `zone?`: string

Result:

- `ash`: number
- `cloudCoverage`: number
- `dust`: number
- `fogDensity`: number
- `lightning`: number
- `modifiers`: object
- `outdoors`: number
- `presence`: number
- `rain`: number
- `sand`: number
- `snow`: number
- `snowCover`: number
- `type`: string
- `wetness`: number
- `windStrength`: number
- `zones`: [{blend: number, elapsed: number, forced: boolean, previous: string, profile: string, remaining: number, type: string, zone: string}]

### `weather.get`

**Get Weather** · _read-only_, _idempotent_

Reads a .weather profile: every key (defaults included) and warnings (out-of-range values, `next` naming unknown types, types that never happen).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {dryingTime?: number, meltingTime?: number, seed?: integer, snowingTime?: number, transitionTime?: number, types?: [object], wettingTime?: number, windDirection?: number[2]}
- `warnings`: [string]

### `weather.new`

**New Weather**

Writes a .weather profile in `folder` (default: the Assets root) from a `preset` (default temperate) with optional `settings` overrides, and imports it. Returns the asset, its contents and warnings. Use it with weather.assign, tweak it with weather.edit. A .weather profile (every key optional): types [{name, base (a built-in type to start from: clear, cloudy, overcast, lightRain, heavyRain, storm, snow, blizzard, sandstorm, ashfall, fog), precipitation none|rain|snow|sand|ash, intensity 0..1, cloudCoverage 0..1, cloudType 0 stratus..1 cumulus, cloudDensity (x), cloudDarkness 0..1 (storm bases), rainShafts 0..1, sunlight (x direct light), ambient (x), fogDensity per m (0.002 haze, 0.02 fog), fogColor [r,g,b], windStrength (0 calm, 1 windy, 2+ storm), gustiness 0..1, wetness 0..1, puddles 0..1, snowCover 0..1, lightning (flashes/min), lightningBrightness, dust 0..1 (screen-space blowing dust/sand/ash), dustColor, sound ("builtin:rain|heavyRain|wind|sand|ash" or an audio asset), soundVolume, duration [min, max] seconds, next {"type": weight} (the Markov schedule), weight (start / fallback likelihood), modifiers {"visibility": 0.5, "aggroRadius": 0.7}}], transitionTime s (60), windDirection [x, z], seed, wettingTime / dryingTime / snowingTime / meltingTime s. Presets: temperate (fair, cloudy, showers, an occasional storm or fog); greyhollow (Greyhollow: rain most of the time, drizzle to storms with lightning); frostquill (Frostquill: snow and blizzards with clear frosty spells); paleReaches (the Pale Reaches: pale fog and light snow); saltpanFlats (Saltpan Flats: hot and clear with sandstorms); blackglassWaste (the Blackglass Waste: ash falling from a dark sky); clear (always clear); rain (always heavy rain); storm (always a thunderstorm); snow (always snowing); sandstorm (always a sandstorm); ashfall (always ash fall); fog (always fog). A scene uses it with a WeatherVolume (profile: path, "asset:<id>" or "preset:<name>"; zone: the name that seeds the schedule, so every server agrees; indoor: true masks weather inside; shape box|sphere, size, radius, blendDistance (borders blend), priority, weight, isGlobal).

Arguments:

- `folder?`: string
- `name?`: string
- `preset?`: string
- `settings?`: any — Any JSON value.

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {dryingTime?: number, meltingTime?: number, seed?: integer, snowingTime?: number, transitionTime?: number, types?: [object], wettingTime?: number, windDirection?: number[2]}
- `warnings`: [string]

### `weather.open`

**Open in Weather Builder** · _idempotent_

Opens a .weather file in the editor's Weather tab (a sample yard with a roofed shelter under the profile's weather, a button per type to show it, presets and the profile's keys as a form) and brings the tab to the front; `type` picks the type shown. view.screenshot {source: "panel", panel: "weatherBuilder"} shows it.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `type?`: string

Result:

- `path`: string

### `weather.preview`

**Preview Weather** · _read-only_, _idempotent_, _deferred_

Returns one PNG of a .weather profile (or `preset`) over a sample yard with a roofed shelter, one tile per type (`types`, default all, up to 6; `size` tile width, default 384): precipitation, wet / puddled / snowy surfaces, clouds and fog. Screen-space dust, sky fog and rain shafts are the game camera's and don't show. Needs the editor window.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `preset?`: string
- `size?`: integer
- `types?`: [string]

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `summary`: string
- `warnings`: [string]

### `weather.schedule`

**Weather Schedule** · _read-only_, _idempotent_

Lists the weather a profile (or `preset`) gives a `zone` over the next `hours` (default 24) from `from` (weather clock seconds since 1970; default now): each type with its start and length, and each type's share of the time. Every server computes the same list for the same zone.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `from?`: number
- `hours?`: number
- `path?`: string
- `preset?`: string
- `zone?`: string

Result:

- `segments`: [{minutes: number, start: number, type: string}]
- `shares`: object

### `weather.set`

**Set Weather** · _undoable_, _idempotent_

Replaces a .weather profile's whole contents (`profile`, or a `preset`) and reimports it; volumes using it update. Undoable. A .weather profile (every key optional): types [{name, base (a built-in type to start from: clear, cloudy, overcast, lightRain, heavyRain, storm, snow, blizzard, sandstorm, ashfall, fog), precipitation none|rain|snow|sand|ash, intensity 0..1, cloudCoverage 0..1, cloudType 0 stratus..1 cumulus, cloudDensity (x), cloudDarkness 0..1 (storm bases), rainShafts 0..1, sunlight (x direct light), ambient (x), fogDensity per m (0.002 haze, 0.02 fog), fogColor [r,g,b], windStrength (0 calm, 1 windy, 2+ storm), gustiness 0..1, wetness 0..1, puddles 0..1, snowCover 0..1, lightning (flashes/min), lightningBrightness, dust 0..1 (screen-space blowing dust/sand/ash), dustColor, sound ("builtin:rain|heavyRain|wind|sand|ash" or an audio asset), soundVolume, duration [min, max] seconds, next {"type": weight} (the Markov schedule), weight (start / fallback likelihood), modifiers {"visibility": 0.5, "aggroRadius": 0.7}}], transitionTime s (60), windDirection [x, z], seed, wettingTime / dryingTime / snowingTime / meltingTime s. Presets: temperate (fair, cloudy, showers, an occasional storm or fog); greyhollow (Greyhollow: rain most of the time, drizzle to storms with lightning); frostquill (Frostquill: snow and blizzards with clear frosty spells); paleReaches (the Pale Reaches: pale fog and light snow); saltpanFlats (Saltpan Flats: hot and clear with sandstorms); blackglassWaste (the Blackglass Waste: ash falling from a dark sky); clear (always clear); rain (always heavy rain); storm (always a thunderstorm); snow (always snowing); sandstorm (always a sandstorm); ashfall (always ash fall); fog (always fog). A scene uses it with a WeatherVolume (profile: path, "asset:<id>" or "preset:<name>"; zone: the name that seeds the schedule, so every server agrees; indoor: true masks weather inside; shape box|sphere, size, radius, blendDistance (borders blend), priority, weight, isGlobal). Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `preset?`: string
- `profile?`: {dryingTime?: number, meltingTime?: number, seed?: integer, snowingTime?: number, transitionTime?: number, types?: [object], wettingTime?: number, windDirection?: number[2]}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `path`: string
- `profile`: {dryingTime?: number, meltingTime?: number, seed?: integer, snowingTime?: number, transitionTime?: number, types?: [object], wettingTime?: number, windDirection?: number[2]}
- `warnings`: [string]

### `weather.state`

**Weather State** · _read-only_

Reads the scene's weather: each zone (WeatherVolume) with its type now, the type it is blending from, how long it has run and has left, and the blended conditions at `position` (precipitation by kind, clouds, fog, wind, surfaces, lightning, dust, gameplay modifiers).

Arguments:

- `play?`: boolean
- `position?`: number[3] — [x, y, z]

Result:

- `ash`: number
- `cloudCoverage`: number
- `dust`: number
- `fogDensity`: number
- `lightning`: number
- `modifiers`: object
- `outdoors`: number
- `presence`: number
- `rain`: number
- `sand`: number
- `snow`: number
- `snowCover`: number
- `type`: string
- `wetness`: number
- `windStrength`: number
- `zones`: [{blend: number, elapsed: number, forced: boolean, previous: string, profile: string, remaining: number, type: string, zone: string}]

## window

### `window.new`

**New Window**

Opens another editor window: a separate editor process with its own project, undo history, Play and MCP server (on the next free port; its Library/mcp.json says where). With `project` it opens that project, else the launcher. A project open in another editor window is refused: switch to that window. Returns the new editor's process id.

Arguments:

- `project?`: string

Result:

- `command`: [string]
- `pid`: integer

## world

### `world.edit`

**Edit World** · _undoable_

Changes a .world in one undoable step: merge top-level `changes` (cellSize, origin, regionSize, folder, bounds, streaming {levels, proxyRadius, hysteresis, entitiesPerFrame, removalsPerFrame, timeBudget, concurrentLoads}), add or replace cell entries (`setCells` [{cell [x, z], levels {"main": [scene paths]}, terrain, proxy}]) and `removeCells`. Returns the world (without its cell list) and warnings. Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `changes?`: any — Any JSON value.
- `path?`: string
- `removeCells?`: [integer[2]]
- `setCells?`: [{cell?: integer[2], levels?: object, proxy?: object, terrain?: string}]

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellCount`: integer
- `path`: string
- `regions`: [integer[2]]
- `warnings`: [string]
- `world`: {bounds?: {max: integer[2], min: integer[2]}, cellSize?: number, cells?: [object], folder?: string, generator?: {cells?: [integer], density?: number, kind?: string, seed?: integer}, origin?: number[2], regionSize?: integer, streaming?: {concurrentLoads?: integer, entitiesPerFrame?: integer, hysteresis?: number, levels?: [object], proxyRadius?: number, removalsPerFrame?: integer, timeBudget?: number}}

### `world.examples`

**World Examples** · _read-only_, _idempotent_

Lists starting points for world.new: generated test worlds (the Demo's 4 x 4 km ride world, a small 1 km one, a dense one) and an empty grid, with their arguments.

Arguments: none.

### `world.generate`

**Generate World** · _destructive_

Fills a .world with a generated test world: cell scenes (main: ground, roads, trees, houses; detail: bushes, rocks, fence posts) written over the cells' scene files, and proxies; `regions` limits it to some regions. Overwrites those cell scenes (not undoable); the .world change is undoable. Destructive: pass confirm: true.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `confirm`: true — Must be true: this tool can lose work that undo can't bring back.
- `path?`: string
- `regions?`: [integer[2]]
- `settings?`: {cells?: [integer], density?: number, kind?: string, seed?: integer}

Result:

- `files`: integer
- `world`: {asset: asset id, cellCount: integer, path: string, regions: [integer[2]], warnings: [string], world: {bounds?: object, cellSize?: number, cells?: [object], folder?: string, generator?: object, origin?: number[2], regionSize?: integer, streaming?: object}}

### `world.get`

**Get World** · _read-only_, _idempotent_

Reads a .world: its layout, streaming settings, bounds and generator, the cell count and regions, and warnings (unknown levels, missing cell scenes, cells outside the bounds); the cell list with `cells: true`, or only the cells in `only` ([[x, z], ...]).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cells?`: boolean
- `only?`: [integer[2]]
- `path?`: string

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellCount`: integer
- `path`: string
- `regions`: [integer[2]]
- `warnings`: [string]
- `world`: {bounds?: {max: integer[2], min: integer[2]}, cellSize?: number, cells?: [object], folder?: string, generator?: {cells?: [integer], density?: number, kind?: string, seed?: integer}, origin?: number[2], regionSize?: integer, streaming?: {concurrentLoads?: integer, entitiesPerFrame?: integer, hysteresis?: number, levels?: [object], proxyRadius?: number, removalsPerFrame?: integer, timeBudget?: number}}

### `world.new`

**New World**

Writes a .world in `folder` (default: the Assets root): an empty grid of cells, or with `generate` {seed, cells [x, z], density} a generated test world (cell scenes for the main and detail levels in "<name> Cells/", inline proxies). Returns the world (without its cell list) and warnings. Open a region with world.open; stream it in a scene with a WorldStreaming entity. A .world file: cellSize (m, default 256), origin [x, z] (the corner of cell 0,0), regionSize (cells per region side, default 4: a region is what the editor opens and what an export packs together), streaming {levels [{name, loadRadius, unloadRadius}] (default main 640 m, detail 320 m: a cell's scenes at a level load within that distance of the player), proxyRadius (default 2048: proxies show where the main level isn't loaded), hysteresis (m, default 64: cells unload that much farther out), entitiesPerFrame (256), removalsPerFrame (1024), timeBudget (s per frame, 0.003), concurrentLoads (2)}, folder (where new cell scenes go; default "<world name> Cells" next to it), bounds {min [x,z], max [x,z]} (cells that stream), cells [{cell [x, z], levels {"main": ["<scene path>"], "detail": [...]}, terrain ("<.terrain or prefab path>", instantiated as the cell's ground), proxy {scene ("<a low-detail scene>"), boxes [[minx,miny,minz, maxx,maxy,maxz, r,g,b]]}}], generator {kind "test", seed, cells [x, z], density} (what world.generate made). Scenes are in world coordinates. A scene streams it with a WorldStreaming entity (world: path or asset:<id>) and optionally a WorldStreamingSource on the player (else the active camera).

Arguments:

- `cellSize?`: number
- `folder?`: string
- `generate?`: {cells?: [integer], density?: number, kind?: string, seed?: integer}
- `name?`: string
- `regionSize?`: integer
- `streaming?`: {concurrentLoads?: integer, entitiesPerFrame?: integer, hysteresis?: number, levels?: [object], proxyRadius?: number, removalsPerFrame?: integer, timeBudget?: number}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellCount`: integer
- `path`: string
- `regions`: [integer[2]]
- `warnings`: [string]
- `world`: {bounds?: {max: integer[2], min: integer[2]}, cellSize?: number, cells?: [object], folder?: string, generator?: {cells?: [integer], density?: number, kind?: string, seed?: integer}, origin?: number[2], regionSize?: integer, streaming?: {concurrentLoads?: integer, entitiesPerFrame?: integer, hysteresis?: number, levels?: [object], proxyRadius?: number, removalsPerFrame?: integer, timeBudget?: number}}

### `world.open`

**Open World Region** · _destructive_

Opens one region of a .world in the Scene view in place of the open scene (clears the undo history; not while playing): each cell's scenes at `level` (default main) load under a "Cell x_z" entity, and the Scene view draws the region's cell borders. Edit as usual; scene.save (or world.save) writes each cell's scene, putting every top-level entity in the cell it stands in. Pick the region with `region` [x, z], `cell` or `position`. Destructive only when the open scene has unsaved changes: then pass confirm: true.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cell?`: integer[2]
- `confirm?`: true — Required only when the open scene has unsaved changes: that can lose work that undo can't bring back.
- `level?`: string
- `path?`: string
- `position?`: number[3] — [x, y, z]
- `region?`: integer[2]

Result:

- `cells`: [integer[2]]
- `entities`: integer
- `level`: string
- `region`: integer[2]

### `world.preview`

**Preview World** · _read-only_, _idempotent_

Returns a top-down map of a .world as a PNG: each cell filled with its proxy boxes' colors (grey: scenes without a proxy, dark: empty), region borders in white, the region open in the Scene view outlined in yellow, the streamed area while playing in green. Works headless.

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `cellPixels?`: integer
- `path?`: string

Result:

- `image`: {data?: string, height: integer, mimeType: string, width: integer}
- `summary`: string
- `warnings`: [string]

### `world.save`

**Save World Region** · _destructive_

Saves the region open in the Scene view (world.open): writes each cell's scene at the open level, each top-level entity going to the cell it stands in (entities outside the region stay in their cell), and lists new cell scenes in the .world. scene.save does the same while a region is open. Destructive only never (it writes the region's own cell scenes): then pass confirm: true.

Arguments:

- `confirm?`: true — Required only never (it writes the region's own cell scenes): that can lose work that undo can't bring back.

Result:

- `files`: [string]
- `moved`: integer

### `world.set`

**Set World** · _undoable_, _idempotent_

Replaces a .world's whole contents and reimports it. Undoable (the cell scenes aren't touched). A .world file: cellSize (m, default 256), origin [x, z] (the corner of cell 0,0), regionSize (cells per region side, default 4: a region is what the editor opens and what an export packs together), streaming {levels [{name, loadRadius, unloadRadius}] (default main 640 m, detail 320 m: a cell's scenes at a level load within that distance of the player), proxyRadius (default 2048: proxies show where the main level isn't loaded), hysteresis (m, default 64: cells unload that much farther out), entitiesPerFrame (256), removalsPerFrame (1024), timeBudget (s per frame, 0.003), concurrentLoads (2)}, folder (where new cell scenes go; default "<world name> Cells" next to it), bounds {min [x,z], max [x,z]} (cells that stream), cells [{cell [x, z], levels {"main": ["<scene path>"], "detail": [...]}, terrain ("<.terrain or prefab path>", instantiated as the cell's ground), proxy {scene ("<a low-detail scene>"), boxes [[minx,miny,minz, maxx,maxy,maxz, r,g,b]]}}], generator {kind "test", seed, cells [x, z], density} (what world.generate made). Scenes are in world coordinates. A scene streams it with a WorldStreaming entity (world: path or asset:<id>) and optionally a WorldStreamingSource on the player (else the active camera). Undoable (one step; edit.undo reverts it).

Arguments:

- `asset?`: asset id — An asset: "asset:<id>" (a bare id works too) for a file, "asset:<id>#<object>" for one object in it (see editor://assets).
- `path?`: string
- `world`: {bounds?: {max: integer[2], min: integer[2]}, cellSize?: number, cells?: [object], folder?: string, generator?: {cells?: [integer], density?: number, kind?: string, seed?: integer}, origin?: number[2], regionSize?: integer, streaming?: {concurrentLoads?: integer, entitiesPerFrame?: integer, hysteresis?: number, levels?: [object], proxyRadius?: number, removalsPerFrame?: integer, timeBudget?: number}}

Result:

- `asset`: asset id — An asset id: 32 hex digits, with or without the "asset:" prefix (see the editor://assets resource).
- `cellCount`: integer
- `path`: string
- `regions`: [integer[2]]
- `warnings`: [string]
- `world`: {bounds?: {max: integer[2], min: integer[2]}, cellSize?: number, cells?: [object], folder?: string, generator?: {cells?: [integer], density?: number, kind?: string, seed?: integer}, origin?: number[2], regionSize?: integer, streaming?: {concurrentLoads?: integer, entitiesPerFrame?: integer, hysteresis?: number, levels?: [object], proxyRadius?: number, removalsPerFrame?: integer, timeBudget?: number}}

### `world.state`

**World Streaming State** · _read-only_

Reads world streaming while playing: the streamed .world, the streamer's numbers (cells per state, entities, loads in flight, the main-thread ms of the last and the slowest update, totals), where it streams around and the loaded cells per level; and the region open in the Scene view.

Arguments: none.

Result:

- `loaded`: object
- `openRegion?`: integer[2]
- `sources`: [number[3]]
- `stats?`: {addedLastFrame: integer, entities: integer, entitiesAdded: integer, entitiesRemoved: integer, lastMilliseconds: number, loadsFinished: integer, loadsInFlight: integer, maxMilliseconds: number, removedLastFrame: integer, states: object}
- `world?`: string
