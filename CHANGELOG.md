# Changelog

All notable changes to the Acro editor are documented in this file.

## Unreleased

- Strings tab and `strings.*` tools for localization (engine Roadmap 4C; docs/Builders.md "Strings Builder"). `.strings` tables are edited as a table with a column per language: untranslated cells marked, plural forms, a filter and an Untranslated toggle, languages and their fallback fonts, the preview language, CSV import and export, and problems. Tools: `strings.new`, `get`, `set`, `edit`, `open`, `preview`, `export`, `import` (CSV with RFC 4180 quoting), `language`, `check` (missing, untranslated and unused keys across dialogues, UI layouts and timelines) and `examples`. The UI Builder's labels, buttons, bars and toggles have a Text key field; the Timeline Builder has Subtitles tracks, shown in its preview. Play mode loads the tables and shows the chosen language.

## [1.0.0] - 2026-12-11

- Releases are published from this repository: a tag push builds the macOS, Linux and Windows archives in GitHub Actions (.github/workflows/release.yml) and publishes them with `SHA256SUMS.txt`. The updater reads this repository's releases (`EngineUpdate.defaultRepository` is acro-game-engine/editor; `ACRO_UPDATE_REPO` still overrides it). Editors from 0.79.5 and earlier can't update themselves: install this release by hand once.
- The gameplay systems' commands (physics, camera rigs, attributes, targeting, inventory, mobs, loot, quests, social, maps, instances, races) are a module of their own, EditorGameplay, which EditorBuilders registers like the builder tabs (`EditorBuilderRegistry.register(commands:clientTools:inspectors:)`). Editing them rebuilds that module instead of EditorCore and every builder module (about 4 s instead of 13 s for a debug build).
- Windows: the editor links again. With the engine's per-module DLLs (Windows, or `ACRO_ENGINE_DLLS=1` elsewhere) EditorCore also depends on each engine module's own package, so `Editor.exe` links their import libraries and not only `Engine.lib`. The release archive ships the engine's new module DLLs (EngineGameplay, EngineViewport, EngineKit, EngineGameUI).
- The editor is a repository and Swift package of its own (acro-game-engine/editor), split out of the Acro monorepo along with the engine (acro-game-engine/engine) and the samples (acro-game-engine/samples). It depends on the engine by path (`../engine`, or `ACRO_ENGINE`) or by URL. Changelog entries before the split are in the engine's CHANGELOG.
- New projects' packages depend on the engine package the editor was built against (found from the editor's SwiftPM build), and their `.mcp.json` runs `swift run Editor` in the editor's package when the editor executable isn't known.
- The Game Module template copies SampleGame from the samples repository, found beside the editor's checkout (`../samples`) or at `EDITOR_SAMPLE_PROJECT`.
- `--game <target>` looks for the target's package from the `--project` folder, and the new `--game-package <folder>` names it.
- Windows: the editor links the engine as `Engine.dll`, so game modules link `Engine.lib` (the editor points `ACRO_HOST_IMPORT_LIBRARY` at the one beside `Editor.exe`); the release archive ships `Engine.dll` and `Engine.lib`. Untested.
