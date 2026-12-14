# Acro Editor

The editor for [Acro](https://github.com/acro-game-engine/engine), a cross-platform 2D and 3D game engine written in Swift. Edit scenes and projects, author content with the builder tools (meshes, terrain, worlds, 2D, animation, logic, audio and music), write game code in Swift and reload it while the editor runs, and build games for every platform. An AI agent can drive the editor through its built-in MCP server.

Related repositories:

- [acro-game-engine/engine](https://github.com/acro-game-engine/engine): the engine this editor is built on (the `Engine` and `EngineMCP` libraries, `GameRunner`, and the engine documentation).
- [acro-game-engine/samples](https://github.com/acro-game-engine/samples): the Demo, SampleGame and its project, and other examples.

## Building

The editor is a Swift package that depends on the engine. Check the engine out beside it and the package uses that checkout (`../engine`); otherwise it uses the engine's GitHub repository (branch `main`). `ACRO_ENGINE=<folder>` points it at another checkout.

```sh
git clone https://github.com/acro-game-engine/engine
git clone https://github.com/acro-game-engine/editor
git clone https://github.com/acro-game-engine/samples   # optional: the Game Module, 3D Action Game and 2D Platformer templates
cd editor
swift run -c release Editor
```

Use release builds (`-c release`) unless you are debugging; debug builds are much slower per frame. Platform dependencies are the engine's: see [Building](https://github.com/acro-game-engine/engine#building) in its README (on Linux, `sudo apt install libvulkan-dev libglfw3-dev zlib1g-dev pkg-config glslc`). On Windows the engine has to be checked out beside the editor (or named by `ACRO_ENGINE`): its per-module DLL packages are path dependencies, so it can't come from its URL there.

## Using the editor

```sh
swift run -c release Editor [scene.json]
swift run -c release Editor --project path/to/project
swift run -c release Editor --project ../samples/Projects/SampleGame
swift run -c release Editor --help
```

**New projects** (the launcher's New Project, `project.new {template}`) start from a template: Empty, Starter Scene, Game Module (a copy of the samples' SampleGame), 3D Action Game or 2D Platformer. The last two are playable games from the samples repository (`Projects/ActionTemplate`, `Projects/PlatformerTemplate`): a third-person arena with a Character Builder hero (sword, blaster, ability, hair and a cape), behavior-tree enemies that die into ragdolls, a camera rig, a HUD, a title screen and the pause menu; and a side-scrolling level with pixel sprites, a tile map with one-way platforms, a tuned jump, coins, spikes, a checkpoint and a goal. Their game code is copied into the new project's own package, and their agent playtests come along (`Playtests/`, `playtest.run`). The samples checkout is found beside the editor's (`../samples`) or at `EDITOR_SAMPLES`.

A project's `"game"` setting (`Project.json`) names its game code, a SwiftPM target the editor builds and loads as a game module, and rebuilds and reloads when its sources are saved. New projects get a Swift package of their own that depends on the engine the editor was built against. `--game <target> [--game-package <folder>]` loads another target instead.

**AI control (MCP):** `swift run -c release Editor --mcp` serves the editor's commands to an MCP client over stdio, for example `claude mcp add acro -- swift run -c release Editor --mcp`. New projects come with a `.mcp.json` and a `CLAUDE.md` set up for this. [docs/MCPTools.md](docs/MCPTools.md) lists every tool; [docs/Builders.md](docs/Builders.md) describes the builders and their file formats.

## Tests

```sh
swift test --filter <suite>
```

The tests that load game modules use the fixtures in `Tests/` (`GameModuleTest*`, and `Tests/Fixtures/Samples`, a copy of the samples' SampleGame code and project). The slow end-to-end export tests (`BUILD_GAME_EXPORT_TEST=1`, `WEB_EXPORT_TEST=1`) export the samples repository's SampleGame from `../samples` (or `ACRO_SAMPLES`).

## Releases

Download the editor from [Releases](https://github.com/acro-game-engine/editor/releases); it updates itself from later ones. `Scripts/package-release.sh` (macOS, Linux) and `Scripts/package-release.ps1` (Windows, with `-Msi` for the installer in `Windows/Installer`) build and package the editor, and the Release workflow (`.github/workflows/release.yml`) publishes them for a tag (see CONTRIBUTING.md); `Scripts/make-editor-app.sh` makes a macOS app for this machine.

## License

[Mozilla Public License 2.0](LICENSE).

The Acro name, logo and app icon are trademarks of the Acro Team and are not covered by the MPL. Using them to refer to Acro, including "Made with Acro" credits, is welcome; see the [trademark policy](https://github.com/acro-game-engine/branding/blob/main/TRADEMARKS.md). The official logo files are in [acro-game-engine/branding](https://github.com/acro-game-engine/branding).
