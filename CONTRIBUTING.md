# Contributing to Acro

Thanks for your interest in improving Acro. This repository is the editor ([acro-game-engine/editor](https://github.com/acro-game-engine/editor)); the engine and the samples have their own repositories, [acro-game-engine/engine](https://github.com/acro-game-engine/engine) and [acro-game-engine/samples](https://github.com/acro-game-engine/samples), with their own issues and pull requests. This guide covers how to set up a working copy, the checks a change needs to pass, and how to send it.

## Before you start

- **Bugs:** open an issue using the bug report template. Include your platform, graphics backend (Metal or Vulkan), and steps to reproduce.
- **Features and larger changes:** open an issue first to discuss the design. That avoids work on something that doesn't fit the engine's direction.
- **Security problems:** don't open a public issue; follow [SECURITY.md](SECURITY.md).

## Set up

You need Swift 6.4 (Xcode 27 on macOS). See [Building](README.md#building) for each platform's dependencies, then:

```sh
git clone https://github.com/acro-game-engine/engine   # beside the editor: used by path (../engine)
git clone <your fork> editor
cd editor
swift build
```

Use release builds (`-c release`) when you run the editor or measure performance. Debug builds are much slower per frame. A change that needs the engine changed too is two pull requests, the engine's first.

## Making a change

### Code

- Follow the style of the surrounding code: the same naming, comment style, and file organization.
- Keep game-facing rendering code backend-neutral: use `RenderDevice`, `RenderPass`, and `ComputePass` rather than Metal or Vulkan directly.
- Guard platform-specific code with `#if os(...)` or `#if canImport(...)`. The engine ships on macOS, Linux, and Windows, so a POSIX-only call such as `getuid()` breaks the Windows build (the one platform CI checks).
- Avoid local variables that shadow a method of the same name (for example `let close = Button(...) { close() }`). Some compiler versions resolve the call to the variable. Call `self.close()` and name the variable `closeButton`.

### Tests

Tests use Swift Testing and live in `Tests/EditorTests`. Game module fixtures are the `Tests/GameModuleTest*` targets and `Tests/Fixtures/Samples` (a copy of the samples repository's SampleGame code and project).

- Add or update tests for the behavior you change.
- Run the suites your change touches with `swift test --filter <SuiteName>`, and the full `swift test` before you open a pull request.
- Tests that wait on background work (asset loading, job systems) should wait for a condition with a timeout, not a fixed number of frames. CI runners are slower than development machines.
- There is no CI for this repository yet: run the tests on macOS and Linux yourself before opening a pull request.

### Generated files

Some committed files are generated. Regenerate them when you change their source; their tests (and the Windows CI build) fail if they're out of date.

| When you change | Run |
|---|---|
| Editor commands (names, parameters, docs) | `swift run Editor --mcp-tool-docs > docs/MCPTools.md`, or `UPDATE_TOOL_DOCS=1 swift test --filter ToolReferenceTests` |

### Versions and the changelog

The editor's version is the engine's (`EngineVersion.current`, in the engine's package). Add a line describing user-visible changes under **Unreleased** in [CHANGELOG.md](CHANGELOG.md).

### Releases

`Scripts/package-release.sh` builds the macOS or Linux archive and `Scripts/package-release.ps1` the Windows zip and MSI, named after the engine's version. Releases are published by the Release workflow (`.github/workflows/release.yml`): release the engine's `vX.Y.Z` first (its `Scripts/release-local.sh`), then move this CHANGELOG's Unreleased entries under `## [X.Y.Z] - date`, commit, and push the tag (`git tag vX.Y.Z && git push origin main vX.Y.Z`). The workflow builds every platform's archives against the engine's tag and publishes them with `SHA256SUMS.txt`, which the editor's updater installs from. Run it by hand (Actions > Release > Run workflow) to build the archives without publishing.

## Pull requests

1. Fork the repository and create a branch from `main`.
2. Make your change, with tests and regenerated files.
3. Run `swift test` and fix any failures.
4. Open a pull request and fill in the template. Keep each pull request to one change; separate refactors from behavior changes.

Run the tests locally (see [Tests](#tests)) and say so in the pull request.

## License

Acro is licensed under the [Mozilla Public License 2.0](LICENSE). By contributing, you agree that your contributions are licensed under the same terms.
