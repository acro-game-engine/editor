# Changelog

All notable changes to the Acro editor are documented in this file.

## Unreleased

## [1.37.1] - 2026-12-29

### Fixed

- **Real gamepads did nothing in the Game view**: only the keyboard, mouse and touch simulation reached a game played
  in the editor, so a controller worked in exported games but not in play mode. The Game view now passes the window's
  gamepads (names, buttons, sticks, triggers, motion sensors) on to the game, in its own process or not. Playtest
  sessions keep to their virtual pad.

## [1.37.0] - 2026-12-28

### Added

- **Progress and time left for slow work**: while game code is built, a game is exported, engine modules are
  prepared, an update installs or assets are imported, the status bar shows what it is doing ("Compiling
  EngineRendering"), a bar that keeps moving, the time it has run and about how long is left. The estimate comes from
  how long the same kind of build took before (`job-durations.json`, beside the prefs); the first time, from the
  build's own output, so it is rougher. A build that takes longer than usual, or has printed nothing for minutes,
  says so, and so does one that waits for another build of the same package.
- `game.info` reports the running build's `progress`, and AI clients waiting for a build get progress notifications.

### Fixed

- **The editor froze when an export started while another build ran**: it looked up the engine's package with
  `swift package` on the main thread, which waits for that build. The export now does it in the background.
- **Exports of a project you just created went into the folder beside it** (until it was opened again).
- `game.build`, `game.reload` and the other build tools failed for AI clients after 20 seconds ("timed out (no frame
  was rendered…)") while the build went on. They now wait for the build.

## [1.36.0] - 2026-12-25

### Added

- **2D scenes**: a scene is now 2D, 2D isometric, 3D isometric or 3D, saved in its file. In a 2D scene the Scene view looks
  straight at the XY plane without perspective, over an XY grid whose spacing follows the zoom. Any
  camera drag (right, middle, Alt + left) pans, the wheel zooms at the pointer, and WASD moves the view.
  The rotate gizmo only turns in the plane, new entities and dropped assets land on it, and new
  cameras are orthographic. The toolbar's mode button (also View › Scene Mode) switches the open
  scene and its main camera, as one undo step; New Scene in the Files panel asks for the mode. MCP:
  `scene.setMode`, `scene.new {template: "2d"}`, and `mode` in `scene.hierarchy`.
- **2D isometric scenes** for flat isometric art: a 2D scene on a grid of diamonds that matches its tilemap (1 x 0.5 units without one). Snapping
  moves things to the center of a cell, new objects land on one, and the camera draws sprites lower down
  in front (`Camera.sortsSpritesByY`; set a sprite's pivot at its feet).
- **Isometric tilemaps**: the Tilemap Builder paints diamond cells, with tiles that stand taller than their
  cell. New Tilemap makes one in a 2D isometric scene (or `tilemap.new {layout: "isometric"}`), with a starter
  tile set of floors, water, blocks, trees and props. A layer's `ySort` draws its tiles among the sprites, so
  characters walk behind and in front of walls.
- **3D isometric scenes** for 3D objects: the same panning and zooming without perspective, but looking down at the
  ground from the isometric angle, with the floor grid following the zoom and the full move, rotate
  and scale gizmos. The game camera is orthographic at the same angle.

### Changed

- **The 2D Platformer template opens as a 2D scene**, with an orthographic camera looking straight at the level.

## [1.35.0] - 2026-12-21

### Removed

- **The Stylized Human and Realistic Human Mesh Builder examples**, the scripts that generated them
  (`Scripts/make-realistic-human.py`, `Scripts/make-human-reference.py`) and their reference
  silhouettes in the samples. The Sports Car and Fox Head cage examples remain.
- **The realistic humanoid character body** (engine): every humanoid in the Character Builder is
  the generic body of shapes per bone. Docs updated.

### Added

- `ai-usage.md`, linked from the README: says that AI tools were used to help with parts of Acro's development.

## [1.34.1] - 2026-12-21

### Fixed

- **Updating from 1.33 or older to 1.34.0 failed on macOS** ("the update has no Contents/MacOS/Editor
  where this install has it"): their updater looks for the new bundle under the installed one's name,
  Editor.app, and 1.34.0's zip held Acro Editor.app. The macOS zip holds Editor.app again; the app
  renames itself Acro Editor.app when it first quits (as 1.34.0 already did), and the release check
  makes sure the zip keeps Editor.app. Nothing was changed on a failed update: the old install stays.

## [1.34.0] - 2026-12-21

### Changed

- **A new Settings window**: a larger window with its pages in a sidebar (Editor: General, Appearance,
  Viewport, Play & Code, AI Clients, Updates; Project: Project, Game Window, Video, Physics, Build,
  Style, Game Code), a search field that finds settings on every page (⌘F / Ctrl+F), each setting a
  row in a card with a line saying what it does, switches for on/off settings, and theme tiles that
  preview each theme. Project pages say to open a project when none is open. `showSettings(page:)`
  opens a page; `showSettings(tab:)` still works.

### Added

- **Settings ▸ Updates**: the version with a status mark, Check Now / Install / Restart Now, when the
  last check ran, the release notes of the version found, the daily check, and the engine modules'
  state (with progress while they are rebuilt for this toolchain). While an update installs it shows
  the steps (Download, Verify, Unpack, Ready) with the current one pulsing, a striped progress bar,
  the bytes received, the speed and the time left. The startup offer gets a **What's New…** button,
  Install opens the page to show the download, and the "ready" dialog isn't shown over it.
- `update.check` and `update.install` report `progress` (step, bytes received, expected size, bytes per
  second) while an install runs, and `checkedAt`.

- **The app is called Acro Editor**: the macOS bundle is `Acro Editor.app` (it was `Editor.app`), and
  the Linux menu entry is "Acro Editor" (Windows shortcuts already were). Updating an `Editor.app`
  installs `Acro Editor.app` in its place, and quitting a release's `Editor.app` renames it (not a
  bundle renamed by hand, and not over another copy). The executable is still `Editor`.

### Fixed

- **The macOS app had no icon while it wasn't running** (Finder, Spotlight, the Dock): the bundle
  named `AppIcon.icns` but the packaging never made one. `Editor --export-app-iconset <folder>` now
  writes the drawn icon at every size and `make-editor-app.sh` builds `AppIcon.icns` from it with
  `iconutil` (failing instead of skipping it); the release check looks for it.
- **Installing an update on Linux and Windows failed** for archives over 4 MB (every release): the
  engine's socket transport refused them. Updates now download with the engine's new
  `AcroHTTPDownloadTransport`.

## [1.33.3] - 2026-12-21

### Fixed

- **The editor crashed when a selected mesh-built model was re-imported or placed** (bug report 2026-12-20: `meshBuild.edit` then `meshBuild.preview`, or `asset.instantiate` of a mesh-built prefab, after earlier re-imports): the selection outline indexed meshes wrongly; fixed in engine 1.33.3.
- **`Editor --mcp` tells the client when the editor it relays to restarted**: the next call fails once with "The editor restarted …" (the new editor has the project as last saved) and later calls reach the new editor; a client that reconnects after a crash finds the same notice in `initialize`'s instructions (engine `MCPStdioRelay`).
- **Real editor crashes keep their macOS crash reports**: the play-host tests crash their child on purpose, and macOS keeps at most 25 reports a day per process name, so they used up `Editor`'s quota. They now run it through a hard link named `EditorPlayHostTests`.

## [1.33.2] - 2026-12-21

### Fixed

- **Installed editors build game code on Macs whose Xcode SDK differs from the release machine's** (1.32 to 1.33.1 couldn't: the shipped engine modules only load with the SDK that built them, and play silently ran without the game code). The release archives now carry the engine's source for those modules (`EngineSource`, beside `EngineModules`; about 4 MB compressed) and `modules.json` records the SDK and each module's exact compile settings, captured from the release build (`Editor --export-engine-modules`, run by `make-editor-app.sh` and `package-release.sh`/`.ps1`; the release workflow checks both are in the macOS and Linux archives). At launch the editor compares them with the local `swiftc` and SDK in the background; when they differ it rebuilds the modules once into `~/Library/Caches/Acro/engine-modules/<key>` (Linux `~/.cache/acro/engine-modules`; a few minutes, never again for the same toolchain; again after an Xcode update). Meanwhile the status bar says "Preparing engine modules for your Swift toolchain… (one time)" with progress, `game.reload`/`game.load` and a project's first build wait for it, and Play waits for the game code ("Waiting for game code…"; press Play again to cancel). When the modules can't be used (no toolchain, a failed rebuild) the Console says why, naming the compilers and SDKs, and what to do (install or select Xcode / the Command Line Tools, or set `ACRO_ENGINE`), game builds fail with that message, and Play never runs without game code silently: it says so on the Console, in the toolbar ("Playing · no game code") and in `play.state` (`withoutGameCode`; `waitingForGameCode` while it waits). New `game.modules` tool: the modules in use (shipped, rebuilt, development build), the shipped and local toolchains, the cache folder and key, and the rebuild's progress and time. `Editor --prepare-engine-modules [--modules <folder>] [--force]` does the same in a terminal. Windows doesn't rebuild (game code is built with `swift build` there).

## [1.33.1] - 2026-12-20

### Fixed

- Builds on Linux again (1.33.0 didn't: its Linux archive failed to compile, so 1.33.0 has no editor release). The play host imports Glibc with `@preconcurrency`, before Foundation, so it can use `stdout`; engine 1.33.1 fixes the crash reporter's Linux build.

## [1.33.0] - 2026-12-20

- **Out-of-process play is the real default** (the editor window and, now, headless MCP editors; the test suite's sessions and the setting off still play in process): **network play** (`net.start`, Play with Clients) runs the server and client worlds in the game's process, with `net.view` showing a client's world mirrored into the editor, and `net.setConditions`, `net.stats`, `net.bandwidth`, `net.overlay`, `net.relevance`, `net.desync.*`, `server.profile`, the Network panel and menu working as before; **playtests** record and replay in the game's process (the same results as in process; a crash fails the playtest with the crash report; `playtest.result` / `playtest.save` work after Stop); **`game.reload` while playing** swaps the new code into the game's process (willUnload / didLoad, components re-decoded, play goes on; a compile error keeps the old code, a crash in the new code shows the crash dialog). The gameplay tools that use state outside components (abilities, targeting, threat, inventory, quests, vendors, loot, combat, interactions, social, game settings and menu, world streaming, `profiler.systems`, `input.actions`, tools given a network `client`) run in the game's process. `play.state` reports `lastCrash` and `crashes`. Closing or switching the project stops play; quitting kills the game process; the game process ends itself when the editor goes away, even stuck in a loop. Startup failures (module missing, scene that doesn't decode) are reported at once. docs/PlayHost.md describes it all.
- **Play mode runs the game in its own process** (Settings > Game code > "Run play mode in a separate process", on by default in the editor window): a crash, a failed precondition or an infinite loop in game code no longer takes the editor down. The game runs in `Editor --play-host`, the scene is mirrored into the editor every frame (EngineNet snapshot deltas; SampleGame: ~450 bytes a frame, ~1 ms round trip), input, Pause, Step, time scale and the input/step tools are forwarded. When the game crashes or stops answering for `playWatchdogSeconds` (default 10), play stops with the scene restored, a "Game crashed" dialog shows the reason and the game-code frames (Copy Report), the Console has them and a waiting `play.step` fails with the crash. `play.state` reports `separateProcess`, `hostPID` and `host` (IPC bytes, round trips). Everything plays in-process when the setting is off.
- **Out-of-process play is complete for editing and debugging**: edits made while playing (Inspector fields, add/remove component, create/delete/duplicate/reparent/rename and reorder, gizmos) go to the game's process and stay put while frames from before them arrive; changed assets are reimported there. Raycasts and Game view picking answer from the mirrored scene, `physics.materialAt` and `character.*` from the game's physics. Visual-script breakpoints, `vscript.step`, live node highlighting and variable values work as before (a breakpoint pauses the editor too). Game UI shown by the game (UI layouts, `ui.show`, menus, settings, toasts) shows in the editor and is fully interactive: clicks, typing and slider drags reach the game's widgets. Dialogue shows in the editor's box and answers go back. Weather and hierarchy order are mirrored. Assets the Library lacks are imported by the editor when the game asks. Audio plays in the game's process (its listener; the editor's master volume and mute follow, and it stops at once on Stop or a crash).
- **Debug Play** (View menu, `play.start {debug: true}`): the game's process waits for a debugger before loading the scene; the Console gives its pid and `lldb -p <pid>`, the toolbar's Pause button becomes Continue (`play.continue`), and the watchdog is off while it waits or a debugger is attached.
- The Profiler, Stats panel and `memory.get` show the game process (frame and mirror time, top systems, resident memory; `play.state` `host.game`). Crashes on Linux are symbolized with `llvm-symbolizer` or `addr2line`, else listed as module offsets.

## [1.32.0] - 2026-12-20

- **Installed editors build game code without the engine's source**: the release archives (macOS Editor.app, the Linux tarball, the Windows zip and MSI) carry the engine's compiled modules in `EngineModules` (`Editor.app/Contents/Resources/EngineModules` on macOS, beside `Editor` elsewhere; `Editor --export-engine-modules <folder>` writes it, from `make-editor-app.sh`, `package-release.sh` and `package-release.ps1`), and a new project's game code is compiled against them with one `swiftc` call: no `ACRO_ENGINE`, no engine checkout, no SwiftPM build of the engine in the project's `.build`. Needs the Swift toolchain the editor was built with. The release workflow checks the folder is in the macOS and Linux archives.
- **New projects get a package without an engine checkout**: when the editor has compiled engine modules but no engine package (an installed editor), `Package.swift` depends on the engine's release of the editor's version on GitHub (`ACRO_ENGINE` still overrides it), which only `swift build` or an IDE fetches; before, such projects got no package and no game code.
- **Games with library targets build without SwiftPM on the first build** too (and after a library target changes): each library target is compiled directly against the editor's modules, then the game target. Target `swiftSettings` and linker settings are passed on; games using other packages, resources or C targets still use `swift build`, and the build report says why.
- **Exporting compiles the engine once per machine, not once per project** (engine `EngineBuildCache`, docs/EngineCache.md): Build Game, the Export dialog, Play in Browser and `Editor --build-game` build in a cache shared by every project (`~/Library/Caches/Acro/engine` on macOS, `$XDG_CACHE_HOME/acro/engine` on Linux, `%LOCALAPPDATA%\Acro\engine` on Windows; `ACRO_ENGINE_CACHE` moves it or, `=off`, turns it off), keyed by the engine's sources, the toolchain, platform, architecture and configuration. The first export for a platform builds the engine; later ones, of any project, compile only the game (macOS release: minutes → seconds). The progress says "Engine: cached (…)" or "Building engine (first time for …)" and which modules were compiled; `game.build`'s result has `engineCache` (cached, building, updating, off). `Editor --build-game --no-engine-cache` and `game.build {engineCache: false}` build in the project's own `.build` instead.

## [1.31.0] - 2026-12-19

- **Builder headers lay out like toolbars** (every builder, one shared `BuilderToolbar`): the builder's icon and title on the left, Close pinned right, the controls between them; when they don't fit, the title ellipsizes (keeping a few letters) and the controls wrap onto rows under it, so Close and every control stay visible in a narrow column. The header icon is the builder's tab icon everywhere (GridMap, Path, Terrain, VFX, Data Table and Character showed a file icon; Groom and Post-FX another icon than the Inspector), titles no longer vanish or shrink to "…", and the Sky "Time", Cloth "Wind" and Music "Play" controls no longer sit on the icon.
- **Builders always open in a tab beside the Scene view**: `panel.open`, the View menu's Builders list and the other ways of opening an empty builder put it where opening a file does, instead of a narrow column at the right (`EditorLayout.defaultPosition`).
- **Table headers sit over their columns** (Strings, Data Table): the header row and the rows share one column layout (`BuilderGridColumns`); before, a growing spacer pushed the headers right. The rows' "…" buttons are now icons (Delete, and Strings' Edit in the sidebar) with tooltips, and the blank header cells above them say what they do. The Data Table sidebar explains that a row's id is its key, not one of the Columns.
- **Builders with a file open** (UI audit, `06-game-builder-*` shots):
  - **One scene action, worded by what it does and blue everywhere** (`BuilderSceneAction`): **Place in Scene** where the asset becomes an entity (Water, VFX, Mesh, Character, Terrain, GridMap, Path, Tilemap, Groom, Timeline's player, a `.ui` layout's player), **Apply to Selection** where it goes onto the selected entity (Animation Graph, Visual Script, Brain, Groom), **Use in Scene** for scene-wide settings (Sky, Weather, Post-FX). They were "Add to Scene", "Assign to Camera", "Add Player to Scene", "Place Preview", "Put on Selection", "Attach to Selection", "Assign to Selection", some grey. MCP command names are unchanged.
  - **Previews you can judge**: the Water preview looks at the lake from above the shore (the camera sat under the sand); the Sky, Weather and Post-FX sample grounds are grey instead of blown-out white; the VFX preview frames the whole plume.
  - **Colors are color swatches**: Sky (Mie, Sun, Moon, Night Sky, Ground Albedo, cloud color), Water (color, shallow color, foam) and Weather (fog, dust) colors were X / Y / Z numbers. Random ranges read Min / Max (VFX Lifetime, Speed, Size; Weather Duration) and Groom Thickness Root / Tip (engine `FieldHints.componentLabels`).
  - **Default contents agree with themselves**: the VFX preset picker starts at the preset the file is (a new effect is Smoke, not "Fire" over a smoke emitter); a new Animation Graph's clip-less Idle is a **Next steps** item ("Pick a Preview Model, then select state 'Idle' and pick its clip"), not a Problem; Weather's rows are **Preview type** (the profile's types) and **Replace with preset** ("Pale Reaches", "Always rain"… instead of a second "clear", "storm", "fog"), and the shown type is edited in a **Weather Type** grid of its own (the form showed type [0] read-only, whichever type was on screen).
  - **Graphs open framed**: Animation Graph, Material, Behavior Tree, Visual Script and Dialogue graphs and the Tilemap grid are centered (and fitted) when a file opens, and stay so while the tab settles to its size, until you pan or zoom; Dialogue's last node is no longer cut off.
  - **Less dead space**: the Timeline preview shrinks to a one-line note when Camera View has no camera to look through, the Animation Graph preview when there is no preview model, and the Pixel Sprite preview when the sprite has one frame; the Material preview is at least 260 points tall; Dialogue's play pane is shorter and its values column reads "Preview values" (the file's Variables are in the Inspector), and its Speakers and Variables rows fit the Inspector; the UI Builder has zoom controls (−, percentage, +, Fit; the wheel scrolls a zoomed screen).
  - **Same type sizes in builder Inspectors**: Behavior Tree, Dialogue, Data Table and UI Builder field labels and Visual Script section titles use the standard label style instead of caption-size or heading-size text.
- **Empty states say what to do, with the button to do it** (one shared `EmptyStateView`: icon, one sentence, a primary button):
  - **Hierarchy** of an empty scene: "This scene is empty" with **Add Camera**, **Add Cube** and **More…** (the Create menu). The **Scene view** shows a small bar at its bottom edge with the same actions (× hides it until the scene has had entities again), and the **Game view** without a camera keeps its message and gains **Add Camera**. `entity.create` has a `camera` template (a camera looking at `position`), also in the Create menu.
  - **Files** and **Assets** without a project: **New Project…** and **Open…**; a project without scenes or scripts gets **New Scene** / **New Script**, one without scenes a New Scene row, and an empty Assets folder **Import…** and **New…** (the context menu's New entries) instead of the word "Empty".
  - **Scripts** with no script open lists the project's scripts (click to open) with a name field and **New Script**, instead of an empty editor with a grey line-1 bar.
  - **Builders** (all 28) with no file open show "No terrain open" (and so on) with a blue **New Terrain** button and "or double-click a .terrain file in the Assets panel", in place of their view; no placeholder content (Material's Output node, Timeline's ruler, Sound's waveforms, UI Builder's canvas, Behavior Tree's and Dialogue's "empty" messages). Without a project: "Open or create a project to make a terrain" with New disabled. Hints no longer name command ids or right-click-only menus. Their side panel says "Open a terrain to see its settings here."
- **Controls with nothing to act on are disabled**: a builder's toolbar controls and Close while no file is open (one switch, `BuilderToolbar.hasDocument`); Assets Rename / Delete with nothing selected; Files' New Scene / New Script / Refresh without a project; Scripts' Save and Reload Game with no script open.
- **Launcher**: New Project and Open appear once (the empty state's with no recent projects, the sidebar's beside the list); Reopen Last Project is hidden until there is one; the empty state's text no longer leaves "already have." alone on a line.
- **Generated sources stay out of the way**: the Files panel and the Scripts list leave out `ScriptRegistry.generated.swift`, and it opens read-only ("generated, read-only") in Scripts. The empty template keeps its `Spinner.swift` sample (the game target needs a source, and it shows how a Script looks); the Scripts tab lists it. Creating a project from the empty template no longer logs "New scene" twice.
- **Toolbar: "Project › Scene" together on the left**, with an orange dot while the scene has unsaved changes, instead of the scene name at the far right.
- **Inspector value fields stay usable at larger UI scales**: the label column follows the panel's width (engine `PropertyGrid.labelFraction` / `minValueWidth`), so at UI scale 1.5 and 2 Scale, Mesh and Material show their values and the labels ellipsize instead. Builder forms using the same grid get it too.
- **Dock panel polish** (UI audit):
  - **Profiler**: the draws, triangles and GPU memory lines run under a legend (a swatch in each line's color and its latest value) instead of through their labels; the pass table's header stays put and the timeline gives way so whole rows show.
  - **Console**: warnings and errors are tinted rows with their icon; times read "5:09.8" instead of raw seconds; "1 warning · 1 error"; the horizontal scrollbar no longer covers the last line. Copy keeps the level tags. A project created from the launcher no longer logs "New scene" twice.
  - **Stats**: label / value rows; the redraw rate ("Redraws 10 per second (on demand while editing)") is told apart from the last frame's time ("16.40 ms (≈61 FPS while redrawing)").
  - **Memory**: child entries are indented under their parent (and follow it), CPU and GPU sit right-aligned next to the names, empty cells show "—", and platforms read "macOS".
  - **Network** and the panels' hints name the toolbar's buttons instead of tool ids such as "(net.start)"; the panels no longer show a tooltip over their whole area.
- **Inspector**: the Material section names the material once (header, preview and buttons; no repeated title, path or second "Material" header); "UV Scale"; rotation shows three decimals like position; the hex code on a white Base Color is readable; the last field clears the Add Component button.
- **Play mode is obvious**: a green frame around the dock (amber while paused) and a "Playing" / "Paused" pill beside Play; the Game view's caption no longer repeats the camera's name ("Main Camera · Main Camera").
- **Themes**: tooltips follow the theme and sit under the control they describe; Light and High Contrast selections are clearly visible; the launcher's Game badge reads on a selected row, and the launcher recolors when the theme changes.

## [1.30.0] - 2026-12-19

- **New scenes start empty**: New Scene, `scene.new`, `files.newScene`, the editor's start and Close Project give a scene with no entities. The starter scene (camera, sun, floor, primitives) is `scene.new` with `template: "starter"` or the Starter project template; screenshot runs (`ENGINE_SCREENSHOT`) still start with it.
- **Fixed: a project's main scene not opening after the game code changed** (four problems that came together):
  - Opening a project builds the game first when its sources changed since the last build, instead of loading the old code.
  - Switching projects unloads the previous project's game whole: its components aren't reported as removed from the new game, and its saved state isn't handed to it.
  - A scene saved before a component gained a field opens, with the field's default (engine 1.30: `World.load`); the Console says which fields were filled in.
  - A scene that fails to open never shows the starter scene in its place: the editor keeps an empty scene behind a dialog, naming the entity and field, with **Reload Game Code and Retry**; the empty scene can't be saved over it, and it opens by itself after a successful reload. Over MCP, `scene.open` returns the same error.
- **Export Windows games from a Mac**: the Export dialog's **Windows (cross-compiled: .exe and DLLs)** builds an x86_64 `.exe` with the engine and runtime DLLs beside it, and so does `--build-game --platform windows` (x86_64 by default on a Mac). Run the engine's `Scripts/windows-cross-setup.sh` once first (engine docs/WindowsCross.md; engine 1.29.0).
- **Start a new window from the app icon**:
  - **macOS:** right-click or hold Acro's Dock icon ▸ New Window; it's also in the Acro menu, with ⇧⌘N.
  - **Linux:** the editor adds itself to the desktop's app launcher (`~/.local/share/applications/acro-editor.desktop`, with its icon) on a windowed start, and keeps it pointing at the editor that last started. Right-click its icon ▸ New Window. `ACRO_NO_DESKTOP_ENTRY=1` turns this off.
  - **Windows:** starting Acro again from the Start menu or taskbar already opens another window.
- **New Window** (View menu, ⇧⌘N / Ctrl+Shift+N, MCP `window.new`): opens another editor window on the launcher, or on a project with `project`. Each window is its own editor process, with its own project, undo, Play and MCP server (the next free port). A project open in one window can't be opened in another: `project.open` and `window.new` say which window has it.

- MCP clients connect quickly: `tools/list` is 1.6 MB instead of 12.9 MB, and the `--project` relay passes it on in under a second instead of up to 90 s (engine 1.27.2).

## [1.27.1] - 2026-12-17

Web runs from the editor like iOS and Android (engine 1.27.0 and 1.27.1: touch input, phone defaults
and the on-screen keyboard in phone browsers, the local web server; see the engine's changelog and
docs/Web.md). Editor 1.27.0 was not released separately.

### Added
- Settings ▸ Editor ▸ Startup has manual update controls. **Check Now** looks for a newer Acro release whenever you want, even with the daily check off or in an editor built from source. **Install** downloads one this editor can install, and **Restart Now** finishes an update that has already downloaded. The status line under them says what was found.
- Web runs from the editor, like iOS and Android (engine docs/Web.md "Exporting" and "Running from the
  editor"). The Export Game dialog's Web rows add **Texture packs** (BC and ASTC, BC only, ASTC only),
  **Run after export** and **Open in**: this computer's browser, an Android device (listed like the
  Android rows) or other devices on the network. With the renderer they are saved to Project.json's
  `build.web` on Export.
- `game.build {platform: web, run: true}` exports, serves the folder from the editor and opens it,
  with `open` (browser, android, network), `device`, `port` and `lan` (defaults from `build.web`);
  the result has `urls`. `game.build` takes the renderer and texture families from `build.web` when
  not given.
- **Play in Browser**: the toolbar's globe button opens a menu with Play in Browser (a debug web
  export run with the saved `build.web` settings; `game.playInBrowser`), and while a server runs,
  Open (its URL) and Stop Web Server (`game.stopWebServer`). One server runs at a time; the next run
  replaces it. The Console shows its address.
- `Editor --build-game <project> --platform web --run [--open browser|android|network] [--device <serial>]
  [--port <n>] [--lan] [--seconds <n>]` serves the export until Ctrl-C and prints the URLs.

## [1.26.2] - 2026-12-16

Exports and runs games on iOS and Android (engine 1.26.0 to 1.26.2: the iOS and Android runtimes, touch
and gyro input, and phone performance; see the engine's changelog). Editor 1.26.0 and 1.26.1 were not
released separately.

- Touch input (Roadmap 14C, engine 1.26.0). **Touch simulation**: a Touch toggle in the toolbar
  and `play.touchSimulation {enabled?}` make the left mouse button a finger in the Game view while
  playing; Option / Alt held while dragging adds a second finger mirrored around the view's center
  (pinch, twist). The game sees `Input.touches` and gestures instead of the button, and the game UI
  layer's virtual sticks and buttons take the touches. `input.inject` steps take `touch` / `touchTo`
  / `finger` (taps, drags, swipes, pinches), `input.state` lists `touches` and `gestures`, and
  `input.clear` lifts injected fingers. The UI tab has a **Touch** group: Virtual Stick, Virtual
  Button and Touch Look Area, with a form for the name, mode, emulated gamepad stick or button,
  travel and deadzone (docs/Builders.md "Touch controls"). Keymap bindings accept `touch.*` and
  `virtual.*` sources. Tests: `PlayControlTests.touchStepsAndTouchSimulationReachTheGame`.
- iOS export (engine 1.26.0; docs/iOS.md "Exporting"). The Export Game dialog has **iOS**: Run on
  (Simulator or Device), the Simulator device, Run after export, Bundle ID, Version and build, Orientation,
  and for devices Team ID, Signing identity, Profile and Sign; they are saved to Project.json's
  `build.mobile` / `build.ios`. Without Xcode's iOS SDK it says how to install it. `game.build` takes
  `platform: ios` with `iosTarget`, `run`, `simulator`, `device` and `sign`, and returns `bundleIdentifier`,
  `signing`, `ipaPath` and `runningOn`; with `run` the app is installed and launched in the Simulator
  (booted and shown) or on the connected device, its output in the console (`iOS:` lines).
  `Editor --build-game --platform ios [--target simulator|device] [--bundle-id] [--team] [--identity]
  [--profile] [--no-sign] [--run [--simulator] [--device] [--seconds] [--screenshot] [--shutdown]]`.
  Tests: `IOSExportDialogTests`.
- Android export (engine 1.26.0; docs/Android.md "Exporting"). The Export Game dialog has **Android**:
  Format (APK, App Bundle or both), Run on (Automatic, a connected device or an installed emulator), Keystore
  and Key alias, and the mobile rows it shares with iOS (Run after export, Bundle ID, Version and build,
  Orientation); they are saved to Project.json's `build.mobile` / `build.android` (passwords never: they come
  from `ACRO_ANDROID_KEYSTORE_PASSWORD` / `ACRO_ANDROID_KEY_PASSWORD` or the macOS keychain). Without the
  Android SDK, NDK, JDK or Swift SDK for Android it says what to install. `game.build` takes
  `platform: android` with `format`, `run`, `device` and `avd`, and returns `apkPath`, `aabPath`,
  `bundleIdentifier`, `signing` and `runningOn`; with `run` the APK is installed and launched on the device or
  an emulator (started with a window when none runs), its log in the console (`Android:` lines).
  `Editor --build-game --platform android [--format apk|aab|both] [--bundle-id] [--keystore] [--key-alias]
  [--run [--device <serial> | --avd <name>] [--log <spec>] [--seconds] [--screenshot] [--shutdown]]`.
  `--team`, `--identity`, `--profile`, `--no-sign` and `--simulator` now say they're for iOS only.
  Tests: `AndroidExportDialogTests`.

## [1.25.3] - 2026-12-15

- Windows: Reload Game Code links the newest build of the game (engine 1.25.3). It could pick up
  stale objects from an old `.build\release` folder and fail with unresolved `Engine` symbols.

## [1.25.2] - 2026-12-14

- Windows: Reload Game Code finds the game's objects when `.build/release` is missing or stale
  (engine 1.25.2), which failed with "Link failed: No objects for target …" after the build succeeded.
- The Scene view's camera uses reversed-Z depth and a 20 km far plane (was 1 km), so surfaces a few
  centimeters apart no longer z-fight far from the camera (they did past ~100 m). The Material
  Builder's preview uses the same far plane.

## [1.25.1] - 2026-12-14

- Windows build fix: built against engine 1.25.1, where EngineSteam is a DLL of its own; the
  Windows packages now include EngineSteam.dll and EngineSteam.lib. (1.25.0 was never released:
  its Windows build failed to link.)

## [1.25.0] - 2026-12-14

- Mesh build `include` parts work everywhere a build is made (docs/Builders.md "Relative placement and sub-builds"): every editor command now runs with the project's include loader (not only `meshBuild.*`), so `character.*` part checks, appearance tools and previews see included parts; the live Mesh Builder view picks included parts (a click selects the include part) and rebuilds when an included file is saved; the Character Builder's part colors list included parts. `EditorSession.meshBuildIncludeLoader` now comes from the engine's `AssetDatabase.meshBuildIncludeLoader()`; new `EditorSession.withMeshBuildIncludes(root:_:)`. Tests: `MeshBuildIncludeViewTests`.
- Mesh Builder relation rows and drags (docs/Builders.md "Relative placement and sub-builds"). A part's **Attach** rows edit `attach` (toggle, target or `Part.Anchor`, From, At u / v sliders, an anchor or `near`, Align and axis, Offset, Flush) and show the worked-out point and normal; **Detach** bakes the place in. Dragging an attached part with the Move gizmo now slides it over its target (writing `at` / `near` and `offset`, previewed live, one undo step, Esc cancels) instead of snapping back; Rotate writes `rotation` in the aligned frame. **Anchors** rows (add, add on surface by clicking the part, rename with references updated, remove) and anchor handles in the view. An **Include** button with a file picker that leaves out files that would loop, include rows (file, Open, overrides count), included parts listed under their include part, and **Along a path** / **On a surface** in Repeat's Arrange. Tests: `MeshBuildRelationEditTests`, `MeshBuilderRelationsUITests`.
- Mesh Builder agent docs by topic (docs/Builders.md "Agent feedback loop"). New `meshBuild.docs {topic?}` (read-only): with no topic, the topics with a line each (conventions, shapes, curves, symmetry, relations, sculpt, cage, looks, plants, hardSurface, animation, checks); with a topic, a list or "all", their full reference text. `meshBuild.new`'s description is cut from about 24,000 characters to about 2,700 (conventions, shape names, the most-used keys, the loop and the topic list), `meshBuild.set` / `.edit` point to it, and `meshBuild.cage`'s description keeps its summary and op names (the selection and op reference moved to the `cage` topic). `meshBuild.examples` tags each example with the techniques it shows (`techniques`, worked out from the build) and takes `technique`; with no arguments it lists names, a one-line summary and tags without the builds (`builds: true` returns them all). Fix: `meshBuild.query`'s `surfacePoint` `at` seen from a side is [z, y] as documented and as `attach` reads it (it was [y, z]).
- Mesh Builder relative placement (docs/Builders.md "Relative placement and sub-builds"): parts take `attach` (on another part's surface from a side, at fractions or near a point, aligned to the normal, offset or flush), `anchors`, `repeat.along` (a sweep or a path) and `repeat.on` (spread evenly over a surface), and shape `include` draws another `.meshbuild` file (with `overrides`). Results report `attached`, `patterns` and `includes`. `meshBuild.edit`'s `updateParts` keys may be glob patterns or lists, with relative `moveBy`, `rotateBy`, `scaleBy` and `about`; new `transformParts` batch; unknown names list close ones. `meshBuild.*` tools read included files from the open project (`EditorSession.meshBuildIncludeLoader`, set while those commands run). New example: Mug on a Riveted Tray. Tests: `MeshBuildRelationsToolsTests`.
- Mesh Builder hard-surface detail (engine; docs/Builders.md "Hard-surface detail: cuts, text and decals"): exact cuts (`blend` subtract / intersect children of mesh parts), `text` parts and `decal` parts are in the `meshBuild.*` format docs; the spatial checks treat decals as surface detail (never floating, buried, hidden or sunk, and outside the bounds) and skip cuts in the size checks; `meshBuild.examples` has a **Sci-Fi Crate** (recessed panels, vents, a seam, bolt holes, engraved serial, stencil, hazard stripes and a lid label).
- `meshBuild.cage`: edits a cage part by operations (extrude, inset, insertLoop, bevel, crease, corner, delete, bridge, move / scale / rotate with falloff, relax, flatten, projectTo, group, select) on selections (indices, groups, box, sphere, `where` ranges, plane, facing, nearest, edge loop or ring, boundary, last; union / intersect / subtract, grow / shrink), in one undo step, returning what each op made or changed, the counts, groups, the cage's box, bounds, triangles and warnings. Cage parts keep `pointGroups` / `faceGroups`, which the ops keep valid; points on a welded mirror plane stay on it. A selected cage point in the Mesh Builder gets **Extrude** and **Loop** toolbar buttons. docs/Builders.md "Subdivision cages" describes it. Tests: `MeshBuildCageOpsToolsTests`.
- Mesh Builder agent tools (docs/Builders.md "Agent feedback loop", "Comparing with reference images"). New `meshBuild.query` (read-only, CPU, works headless): `raycast` {origin, direction, parts} (every crossing, nearest first: point, normal, part-space `local`, distance, entering), `surfacePoint` / `surfacePoints` ({part, near}: the closest surface point; {part, from: a side or direction, at: [u, v] or near}: the part's first point seen from there), `section` {axis, at, parts} (each part's simplified outlines with areas and its size in the plane) and `measure` {a, b} (the gap and closest points, or the depth and shares where two parts cross), on the parts' placed meshes (engine `MeshBuildSurface`). The spatial warnings confirm contacts on the triangles (a rotated part whose box touches another while its surface doesn't floats, with the real gap) and add parts sunk 40% or more into another closed part (positions are centers: how far to move it and which way; not children of the other, sculpt children, cages or open parts), meshes passing through themselves, walls thinner than 0.2 mm, cage edges of three or more faces and a cage missing one face (the face to add). `meshBuild.preview` gets `mode` wireframe / normals (back faces magenta) / xray / density (triangles per m²) and `section` {axis, at, keep} (the cut hatched; the result has the section's outlines and sizes), drawn on the CPU; without a window the shaded picture is drawn on the CPU too (flat), so the tool now runs headless (`renderer` says which). `meshBuild.compare` scores `persp` references against the 3/4 view (IoU in the mean, proportions, extra and missing areas with their parts) and, with rendered tiles, compares each part's mean color with the reference's in OKLab (`colors`, with a color to try, and an issue per part off by ΔE 0.06 or more). The potted fern example's pot profile crossed itself (its inner wall came outside the outer one near the bottom); fixed. Tests: `MeshBuildQueryTests`.
- The Scene and Game views and screenshots draw sprites through the engine's `SceneRenderer` (which now draws them for games too) instead of the editor's own `SceneSpriteDrawer`, which is removed.
- Project style (engine Roadmap 9C; docs/Builders.md "Project style"). New tools `style.get`, `style.set` (a preset, a whole style, `changes` merged by key with palettes merged by name, `optOut` / `optIn` paths for the per-asset opt-out, `remove`), `style.check` (the assets that don't match `Assets/Project.style`, each value with its rule, severity, message and fix; `preset` compares against a preset, `severity` and `limit` filter), `style.apply` (writes the fixes for one asset, a list or all of them, optionally only some rules, as one undo step) and `style.presets` (realistic, stylized, lowPoly, pixelArt). Settings › Project has a **Style** section: a preset menu, the check's summary, and Check Style and Apply to All Assets buttons. `StyleFilesEditCommand` makes edits of several files one undo step. Tests: `Style9CToolsTests`.
- `rollback.report` and `rollback.syncTest` (engine Roadmap 10C): the open world's systems with their rollback safety (safe, unsafe, unknown game systems, presentation), which deterministic mode leaves out of ticks, the state rollback snapshots save (physics, visual scripts) and a running rollback session's numbers; and, in play mode, a sync test of the playing scene: deterministic mode with a rollback and resimulation after every tick, reporting the first tick and the entities and components that differ when something is nondeterministic, and the cost of a rollback.
- Project templates (engine Roadmap 9B): New Project (the launcher's form and `project.new {template}`) has **3D Action Game** (`action`) and **2D Platformer** (`platformer`). Each copies the samples repository's `Projects/ActionTemplate` or `Projects/PlatformerTemplate` (found beside the editor's checkout or at the new `EDITOR_SAMPLES`): its assets, scenes and playtests, with its game code moved into the new project's own package under the project's target name, and opens its first scene. `ProjectTemplate.samplesProject`, `samplesProjectURL()` and `projectURL(named:)` find them. Tests: `Template9BTests`.
- Weather 9A (engine Roadmap 9A): the post-fx tools' docs list `rainOnLens` (raindrops on the lens in a `WeatherVolume`'s rain), and docs/Builders.md's Weather Builder describes puddle reflections, wet characters and indoor volumes keeping their floors dry.
- `lobby.start`, `lobby.act`, `lobby.state` and `lobby.stop` (engine Roadmap 8B): simulate a session game's lobby with up to 8 local players on a loopback lobby service. Player 1 creates it and the others join by its code. Players can ready up, chat, change settings, session data and member data, start the match, kick and leave; when the host leaves, the host migrates. Host-only actions by a member fail as they would in the game. In play mode, player 1's lobby is the game's `world.lobby`, so the scene's lobby Visual Script nodes and the lobby screen see it.
- Faces (engine Roadmap 8C; docs/Builders.md "Character Builder"). The Character Builder has a **Face** section that previews expressions, held visemes and lip sync from a typed line on the tab's character. New tools `face.shapes` (a model's, character's or entity's blend shapes and the standard face shapes and visemes they match), `face.set` (a placed character's expression, viseme, speaker, custom expressions and shape map in one undo step) and `face.visemes` (a line's viseme track from its text or a sound file, as a PNG and keys). `BlendShapes` and `Face` can be added from Add Component.
- `profiler.systems` (engine Roadmap 7A): the staged system scheduler's plan for the open world, each stage's levels in run order (a level's systems run in parallel) and what each system declared it reads and writes (null: undeclared, runs alone).
- Screen-space AO, indirect light and reflections (engine Roadmap 8A): the post-fx tools' docs list the new keys (`ambientOcclusion`, `screenSpaceGI`, `screenSpaceReflections` and their intensities, radius, distances and max roughness), and the Post-FX tab and Inspector show them from the engine's field hints.
- Weapon Builder (engine Roadmap 6B; docs/Builders.md "Weapon Builder"). `.weapon` files open in a **Weapon** tab: a form per section (firing, burst or charge, damage, recoil, spread, projectile, ammo, effects, aim) with the file's warnings, and a plot of a magazine fired through the engine's deterministic weapon runtime (the recoil path with every pellet and the first and last spread cones, and the first shot's spread), with Aiming and Moving switches. New tools: `weapon.new` (optionally from an `example`), `weapon.get`, `weapon.set`, `weapon.edit` (keys merged section by section, null resets one), `weapon.open`, `weapon.preview` (a PNG of the recoil path and spread, plus the path, cones, damage and DPS; works headless), `weapon.examples`, and while playing `weapon.fire` (one shot through World.fireWeapon, hitscan hits returned) and `weapon.state` (the wielder's ammo, reload, charge, spread and recoil, and weapon events). The Weapon component is in Add Component with a crosshair icon; New Weapon is in the Assets panel's menu.
- Brain tab and `brain.*` tools for NPC utility AI and goal planning (engine Roadmap 7B; docs/Builders.md "Brain Builder"). `.brain` files are edited as a form (settings, actions, goals and considerations with their response curves drawn, preset buttons); the main area previews what the brain would pick, and while playing is a live debugger of the selected NPC: scores with each input on its curve, the running action, the goal and plan, recent switches and what it perceives. Tools: `brain.new`, `get`, `set`, `edit`, `open`, `examples`, `preview`, `assign` (adds a Perception too) and `state`. The Scene view draws NPC sight cones, near circles and hearing radii, tinted by awareness while playing, and recent sounds. BrainRunner, Perception and PerceptionTarget are in the component catalog (with a brain dropdown). The behavior tree tools document the new `perceive` and `search` nodes.
- Strings tab and `strings.*` tools for localization (engine Roadmap 4C; docs/Builders.md "Strings Builder"). `.strings` tables are edited as a table with a column per language: untranslated cells marked, plural forms, a filter and an Untranslated toggle, languages and their fallback fonts, the preview language, CSV import and export, and problems. Tools: `strings.new`, `get`, `set`, `edit`, `open`, `preview`, `export`, `import` (CSV with RFC 4180 quoting), `language`, `check` (missing, untranslated and unused keys across dialogues, UI layouts and timelines) and `examples`. The UI Builder's labels, buttons, bars and toggles have a Text key field; the Timeline Builder has Subtitles tracks, shown in its preview. Play mode loads the tables and shows the chosen language.
- Network debugger (Roadmap 4B). A **Network** panel (tabbed after Memory) shows, during network play, every client's RTT, loss, bandwidth, relevant entities, budget drops and last snapshot size, and for the client picked its snapshot bytes by component and by entity; Record Desync and Compare run desync replay. New tools: `net.bandwidth {client, limit}` (bytes per second and in total by component and by entity), `net.desync.start {client, frames}`, `net.desync.stop` and `net.desync.report {lagFrames}` (the first tick where the client's world differs from the server's: entity, component, both values, the fields that differ and the ticks around it). `net.stats` reports each client's busiest entities, `net.relevance` each entity's bytes per second.
- The Inspector has a **Replication** section: a Replicated toggle and, per component, whether it is sent and which of its fields (Fields), written to the entity's Replicated component (`components` and `fields`, as scene files store it). The tool is `net.replicate {entity, component, replicated, fields, priority}` (one undo step).
- Crafting tools (engine Roadmap 5B): `crafting.newTable` (a starter recipe table for the starter item table), `crafting.get` (a recipe table's recipes and warnings, or what a character can craft now with the reason it can't, its job in progress and recent crafting events) and `crafting.craft` (craft or cancel as a character; in edit mode every craft happens at once as one undo step; `client` sends it through a network client). `inventory.give` takes `money` and `currencies`; `inventory.get` reports money, currencies, the weight carried and its limit, the recipe table and the crafting job. `vendor.*` docs describe offers that cost currencies; `item.newTable` has a `weight` column and crafting materials. Recipe tables are data tables, so the Data Table tab edits them and shows their warnings.
- Game UI and accessibility kit (engine Roadmap 5C; docs/Builders.md "Menus, save slots and accessibility"). New tools `gameSettings.get`, `gameSettings.set` (the player's settings, clamped, applied to the running game) and `gameMenu.show` (main, pause, load / save, settings and its graphics, audio and accessibility pages, keybinds, or close, in play mode). `input.bindings.get` reports each action's `pressMode`, the player's `timing` and `layout`; `input.bindings.set` takes `pressModes`, `timing` and `layout` (player scope). `uiLayout.new` makes the `mainMenu`, `pauseMenu`, `saveSlots`, `graphicsSettings`, `audioSettings` and `accessibility` presets in the project's UI style (`runtime.ui`), which play mode uses too. View > Simulate Colorblindness shows the Scene view as protanopes, deuteranopes or tritanopes see it (`view.scenePostFX {colorblind}`). The UI tab's preview has a High Contrast switch.
- Achievements and Steam (engine Roadmap 7C; engine Tools.md "Achievements, stats and Steam"). New tools `achievements.new` (the project's achievements table, `Data/achievements.table`, with three examples), `achievements.get` (definitions, names in the current language, stats, problems; in play mode progress, stat values and the toast on screen), `achievements.unlock`, `achievements.setStat` and `achievements.reset` (play mode; unlocks show the achievement toast), and `steam.depots` (lays exported builds out as Steam depots for steamcmd under `Build/steam`: app and depot build scripts, content folders, a README; nothing is uploaded). Play mode loads the project's achievements into `world.achievements`, kept in memory. `game.build` takes `steam: true` (depots after the export) and writes `steam_appid.txt` for projects with Steam on; `settings.setProject` documents `runtime.achievements`, `runtime.steam` and `build.steam`, and AI clients can't change `build.steam.output`.

## [1.0.0] - 2026-12-11

- Releases are published from this repository: a tag push builds the macOS, Linux and Windows archives in GitHub Actions (.github/workflows/release.yml) and publishes them with `SHA256SUMS.txt`. The updater reads this repository's releases (`EngineUpdate.defaultRepository` is acro-game-engine/editor; `ACRO_UPDATE_REPO` still overrides it). Editors from 0.79.5 and earlier can't update themselves: install this release by hand once.
- The gameplay systems' commands (physics, camera rigs, attributes, targeting, inventory, mobs, loot, quests, social, maps, instances, races) are a module of their own, EditorGameplay, which EditorBuilders registers like the builder tabs (`EditorBuilderRegistry.register(commands:clientTools:inspectors:)`). Editing them rebuilds that module instead of EditorCore and every builder module (about 4 s instead of 13 s for a debug build).
- Windows: the editor links again. With the engine's per-module DLLs (Windows, or `ACRO_ENGINE_DLLS=1` elsewhere) EditorCore also depends on each engine module's own package, so `Editor.exe` links their import libraries and not only `Engine.lib`. The release archive ships the engine's new module DLLs (EngineGameplay, EngineViewport, EngineKit, EngineGameUI).
- The editor is a repository and Swift package of its own (acro-game-engine/editor), split out of the Acro monorepo along with the engine (acro-game-engine/engine) and the samples (acro-game-engine/samples). It depends on the engine by path (`../engine`, or `ACRO_ENGINE`) or by URL. Changelog entries before the split are in the engine's CHANGELOG.
- New projects' packages depend on the engine package the editor was built against (found from the editor's SwiftPM build), and their `.mcp.json` runs `swift run Editor` in the editor's package when the editor executable isn't known.
- The Game Module template copies SampleGame from the samples repository, found beside the editor's checkout (`../samples`) or at `EDITOR_SAMPLE_PROJECT`.
- `--game <target>` looks for the target's package from the `--project` folder, and the new `--game-package <folder>` names it.
- Windows: the editor links the engine as `Engine.dll`, so game modules link `Engine.lib` (the editor points `ACRO_HOST_IMPORT_LIBRARY` at the one beside `Editor.exe`); the release archive ships `Engine.dll` and `Engine.lib`. Untested.
