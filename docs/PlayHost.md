# Out-of-process play (the play host)

Play mode runs the game in a child process, so a crash in game code (a trap, `fatalError`, a
force-unwrapped nil, a bad pointer) or an endless loop ends play instead of the editor. The editor
shows the game as before: its world mirrors the child's every frame, and edits, input, the tools
and the panels work on it as they do with the game in the editor's own process.

It is the editor setting **Settings > Game code > "Run play mode in a separate process"**
(`settings.setEditor {playInSeparateProcess}`, default on) for the editor window and for headless
MCP editors (`--headless`). Turn it off to play inside the editor. Editor sessions that have no
play host launcher, such as the test suite's and other embedders' `EditorSession`s, always play
in process.

Sources: `Sources/EditorCore/EditorPlayHost.swift` (the editor's side),
`EditorPlayHostChild.swift` (the child), `EditorPlayHostProtocol.swift` (the messages). In the
engine: `Sources/EngineNet/Net/NetMirror.swift` (world mirroring) and `CrashReporter`.

## Architecture

```
 Editor (window, MCP)                                Editor --play-host (no window, no GPU)
 ┌───────────────────────────────┐   stdin pipe     ┌─────────────────────────────────────┐
 │ EditorSession                 │ ───────────────▶ │ EditorSession (isPlayHostChild)      │
 │  world = mirror (WorldMirror- │  start, tick,    │  the scene, the game module, the     │
 │  Target), renders, inspector, │  commands, edits,│  project's assets (read-only Library)│
 │  panels, MCP tools            │  control, reload │  play(), tick(dt), play commands,    │
 │ EditorPlayHost                │ ◀─────────────── │  network play, playtests             │
 │                               │   stdout pipe    │ WorldMirrorSource                    │
 └───────────────────────────────┘  frames, replies,└─────────────────────────────────────┘
                                    logs, imports
```

On Play the editor saves the scene as it is (with its entity ids) and starts its own executable
as `Editor --play-host`: the same engine build, so the game module it has loaded links against
the child as it does against the editor. The child opens the project (its Library read-only:
assets it lacks are imported by the editor on request), maps the editor's copy of the module
(the same file, so backtraces name it), loads the scene and runs the same play-mode code as
in-process play: systems, scripts, physics, visual scripts, the fixed step, time scale.

Every editor frame sends one `tick` (the frame's real time, the input the Game view
forwarded and the gamepads' state when it changed); the child runs a frame and answers with the world's change. The editor waits a few
milliseconds for it (`EditorPlayHost.sameFrameBudget`), so a fast game shows in the same editor
frame; a slow one shows when it arrives, with at most one tick in flight. SampleGame: about 450
bytes and 1 ms a frame.

## IPC

Two pipes; the child points its own file descriptor 1 at stderr, so `print` from game code goes
to the editor's Console and can't corrupt the message stream. Messages are framed as
`u32 length, u8 kind, payload` (JSON, or JSON plus binary mirror bytes). The stream is ordered and
reliable, so there are no acks: every request gets its reply or frame in order.

| Editor → child | Child → editor |
|---|---|
| `start` (settings, then the scene's bytes) | `ready` (pid, the module's path and load address) |
| `tick` (dt, input events, screen size) | `frame` (header JSON, then mirror bytes) |
| `command` (a forwarded tool, by id and JSON) | `reply` (its JSON result or error) |
| `control` (pause, time scale, volume, watched visual script) | `log` (the child's Console lines) |
| `edits` (`WorldMirrorEdits`) | `heartbeat` (during long steps) |
| `uiEvent`, `dialogue` (widgets used in the editor) | `failed` (starting failed, and why) |
| `importReply`, `assetsChanged` | `importRequest` (an asset the Library lacks) |
| `reloadModule` (game code reloaded while playing) | `waitingForDebugger` (Debug Play) |
| `debugContinue`, `stop` | |

A frame's header carries the play state, mouse capture, the game UI layer's values and layouts,
the dialogue, the watched visual script's live state, the edit and control sequence numbers the
child had applied, the process's timings every half second and, during network play, its state.

## What is mirrored

- **Entities and components**: every entity and every registered component type (except
  `GlobalTransform`, recomputed), matched by `EntityID`, with parents and sibling order. The
  first frame is full, but only components whose bytes differ are written.
- **World-level state** as channels: the weather's overrides and surfaces.
- **The game UI layer**: values, the layouts shown by code or `UILayoutPlayer`, their values;
  widgets used in the editor are delivered to the child's copy of the layout.
- **Dialogue**: the conversation shows in the editor's box; answers go back.
- **Visual script debugging**: breakpoints pause in the child and in the editor; the trace and
  live node values come with the frames.
- **Network play**: its state, the overlay's lines and the client world the Game view shows
  (`net.view`), mirrored into a world of its own.
- **Profiling**: frame and system times, mirror cost and resident memory of the game process
  (Profiler, Stats, `memory.get`, `play.state` `host.game`).

Edits made in the editor while playing (Inspector, gizmos, add/remove/reparent/rename, entity
tools) go to the child before the next tick. Frames that predate an edit leave the edited parts
alone until the child acknowledges it, so edits and the stream never fight.

## Tools

The tools behave as with in-process play. Those that read or change state the mirror doesn't
have run in the child (`EditorPlayHost.forwardedCommands` and `forwards(_:arguments:)`):

- play control and input: `play.step`, `play.continue`, `input.inject`, `input.clear`,
  `input.state`, `input.action`, `input.gamepad`, `input.actions`;
- live physics and characters: `physics.materialAt`, `character.state`, `character.action`;
- the visual script debugger: `vscript.step`;
- gameplay runtimes that live beside the world: `ability.cast/state/log`, `target.get/set/tab`,
  `threat.get`, `inventory.*`, `quest.state`, `vendor.trade`, `loot.state/group`,
  `combat.state/inspect/simulateHit`, `interaction.*`, `chat.*`, `group.state`, `guild.*`,
  `mail.*`, `gameSettings.*`, `gameMenu.show`, `world.state`, `profiler.systems`;
- network play: every `net.*` tool and `server.profile` (`net.replicate` edits the scene here);
- any tool given a network play `client`, `weather.force {play: true}` and
  `input.bindings.* {player}`;
- playtests: `playtest.start` and `playtest.run` start play out of process and run the playtest
  driver in the child; `playtest.assert`, `playtest.stop` and `playtest.result` ask it;
  `playtest.save` writes the recording from the editor (its file sandbox applies), also after Stop.

Everything else (scene, entity and component tools, `scene.raycast`, `view.screenshot`,
`ui.*`, `stats.get`, `memory.*`, `audio.*`) works on the mirror in the editor.
`PlayHostTests/playToolsAnswerAlikeInAndOutOfProcess` runs a representative set in both modes
and compares the results.

## Network play

`net.start` (and the toolbar's Network menu) runs the server world and every client world in
the one game process, on the loopback network with its simulated conditions, as in-process
network play does. One process was chosen over a process per client: the loopback network, link
conditions, desync recorders and the gameplay services stay exactly as they are, the game code
of both sides is isolated from the editor, and a crash on either side would end the session
anyway (a client can't go on without its server). The editor's world mirrors the server's; the
client world the Game view shows is mirrored on its own (`EditorPlayHost.viewedWorld`,
`session.gameWorld`). The Network panel, the overlay and the menu read the state the frames carry
and the forwarded tools. A crash in any of it ends network play and play, with the crash dialog.

## Playtests

Recording and replaying run in the game's process: input actions, the virtual gamepad, scheduled
input and deterministic stepping are the child's session's, so a replay gives the same frames and
values as in process. Tool steps (network play, tools acting as a client) are recorded in the
child. A crash during a playtest fails it: `playtest.run` returns `passed: false` with the crash
report in `errors`, and `playtest.result` says the same afterwards.

## Reloading game code while playing

`game.reload` (or saving a source with reload-on-save) builds as before; a compile error leaves
the old code running in both processes. On success the editor swaps the module in (its own
world's components are re-decoded) and sends `reloadModule` with the new copy's path. The child
swaps it in as in-process reload does: the old module's `willUnload` state goes to the new one's
`didLoad`, its systems are replaced, components are serialized and decoded back, play goes on.
The mirror is rebuilt on both sides: the child encodes everything again in a full frame
(`WorldMirrorSource.invalidate()`) and the editor takes its re-decoded values as what the mirror
wrote (`WorldMirrorTarget.rememberWorld()`), so they aren't sent back as edits. If the new code
crashes as it loads or runs, play ends with the crash dialog; the editor keeps the new code.

## Crashes and hangs

The child's stdout closing (or the process exiting) while playing is a crash. No message for
`playWatchdogSeconds` (default 10, 1-600) while the editor waits for one is a hang: the child gets
SIGUSR1, which it turns into an abort on its main thread so the crash report shows where it was
stuck, then SIGKILL. No watchdog while a debugger is attached (macOS `P_TRACED`, Linux
`TracerPid`) or during Debug Play.

Either way play stops, the scene comes back as it was at Play, and the session reports a
`PlayCrashReport`: the signal or exit status, the runtime's message from stderr, the crash
report's backtrace with the game module's frames symbolicated (`atos` on macOS;
`llvm-symbolizer` / `addr2line` on Linux, else module offsets), the last output lines and the
report file. The window shows a "Game crashed" dialog (Copy Report); the Console has it;
`play.state` gives `lastCrash` and `crashes`; a tool waiting on the child fails with it.

Starting failures (the module missing, a scene that doesn't decode, a project that doesn't open)
come back as a `start` report at once rather than a hang. If the executable can't be started at
all, play falls back to the editor's process, with a warning.

No game process outlives the editor: Stop sends `stop`, closes the pipe and kills it after 2 s;
quitting kills it after half a second; closing or switching the project stops play; and the
child ends itself 2 s after the editor's end of the pipe closes, even when game code keeps its
main thread busy (so an editor that crashed leaves no orphan).

## Debug Play

View > "Debug Play (wait for debugger)" (`play.start {debug: true}`) starts the child waiting
before it loads anything. The Console gives its pid and `lldb -p <pid>`; the toolbar's Pause
button becomes Continue (`play.continue`). Breakpoints in game code then stop the child only.

## Settings

| Setting | Default | |
|---|---|---|
| `playInSeparateProcess` | on | Play in the child; off: in the editor's process (from the next Play) |
| `playWatchdogSeconds` | 10 | Seconds without an answer before the child counts as hung (1-600) |

## Limits

- One game process per play session; network play's clients share it (see above).
- The child keeps the scene's entity ids; tools that change the play scene in other ways (a game's
  `context.loadScene`) are mirrored like any other change.
- Game code that talks to the editor's process directly (statics read by editor-side code,
  `EditorSession` hooks) sees the child's copy.
- Each Play pays for the child's start (the project and module load); `play.state`
  `host.startSeconds` says how long it took.
- Audio plays in the child (the editor's volume and mute follow).

## Platform status

- **macOS**: complete and tested (the play host tests, SampleGame manually), crashes symbolicated
  with `atos`.
- **Linux**: the same code (glibc backtraces, `TracerPid`, `/proc` memory); symbolication with
  `llvm-symbolizer` or `addr2line` when installed (unit-tested on macOS with captured output).
  Not yet run end to end on a Linux machine.
- **Windows**: builds; the child is started and stopped with `Process.terminate()` (no SIGUSR1:
  a hang is killed without a backtrace of where it was stuck, and debugger detection is off).
  Not yet run on the Windows machine.
- **Web, iOS, Android editors**: no child processes; they play in process.
