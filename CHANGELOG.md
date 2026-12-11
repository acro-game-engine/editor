# Changelog

All notable changes to the Acro editor are documented in this file.

## Unreleased

- The editor is a repository and Swift package of its own (acro-game-engine/editor), split out of the Acro monorepo along with the engine (acro-game-engine/engine) and the samples (acro-game-engine/samples). It depends on the engine by path (`../engine`, or `ACRO_ENGINE`) or by URL. Changelog entries before the split are in the engine's CHANGELOG.
- New projects' packages depend on the engine package the editor was built against (found from the editor's SwiftPM build), and their `.mcp.json` runs `swift run Editor` in the editor's package when the editor executable isn't known.
- The Game Module template copies SampleGame from the samples repository, found beside the editor's checkout (`../samples`) or at `EDITOR_SAMPLE_PROJECT`.
- `--game <target>` looks for the target's package from the `--project` folder, and the new `--game-package <folder>` names it.
- Windows: the editor links the engine as `Engine.dll`, so game modules link `Engine.lib` (the editor points `ACRO_HOST_IMPORT_LIBRARY` at the one beside `Editor.exe`); the release archive ships `Engine.dll` and `Engine.lib`. Untested.
