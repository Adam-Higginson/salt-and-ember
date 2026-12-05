# The Salt & Ember editor workspace: shared design

How every part of the workspace is built, so the six areas feel like one product. Read this before any workspace task, along with [plan.md](plan.md) (order, progress and the standing approval). The agreed look is the mockup at `C:\Godot\Projects\salt-and-ember-notes\workspace\mockup.html`.

## What it is

Our own editor plugin. It is the user's main creative environment inside Godot, organised by creative activity, not by file or node. It exposes the game's existing systems and Godot's own tools; it doesn't copy them. The user directs; nothing routine needs a remembered command, path, identifier or key.

**Principles (every PR keeps them):**
1. **One source of truth.** Scenes, `.dlg`, `.tres` and `data/story/registry.txt` stay the content. The workspace edits those files. Caches are throwaway, rebuildable and kept under `res://.godot/salt_ember/`.
2. **Godot stays Godot.** The 3D view, Inspector, Animation panel and FileSystem remain the tools for what they do well. The workspace takes you there with the right thing selected.
3. **Undo and save as normal.** Every edit can be undone. Unsaved work in our panels counts exactly like an unsaved scene.
4. **Safe everywhere.**
   - The plugin does nothing in headless runs (tests, CI, `studio get-updates`).
   - Studio actions appear only in the user's workspace, and always go through `studio`.
   - No edit is ever lost to an outside change.
5. **Fast.**
   - No per-frame work while idle.
   - Lists build lazily, and slow work runs in the background.
   - Pictures render on demand and are cached.
6. **Plain words.**
   - Every empty, missing or broken state says what's wrong in one sentence and offers the fix as a button.
   - File paths and ids only ever appear as small secondary text or tooltips.
7. **Discoverable.** Every routine action is a visible button. Keys are shortcuts to the same command, shown in tooltips.

## Where it sits

- **The dock** ("Salt & Ember") goes in the right-hand column, as a tab beside the Godot AI panel, so the 3D view keeps its width. It has:
  - a header: the brand, the current location, and a status dot for unsaved work;
  - the area tabs: **Home, Story, Direct, Audio, World, Play, Studio**;
  - the selected area;
  - a footer status line: saved state, last checkpoint, backup.
- **The Script panel** goes in the bottom panel beside Animation. It holds dialogue editing (#352), with the monitor (#351) on its left.
- **Half width is the normal case.** The user works with Godot on half the screen: about 1280×1440 logical pixels, at 150% on 3840×2160.
  - Everything must work at that size.
  - The dock's minimum width is 280 px, and the area tabs are icons with short labels.
  - Test at that size first, then full screen.

## Words

Use these words in the UI, and only these. Code names can differ, as the table shows.

| UI word | Meaning | In code |
|---|---|---|
| Location | A place you can open: an island, a room (a scene) | scene path |
| Mark | A named spot to stand or look from | Marker3D in group `marks` |
| Chapter | A run of moments in the story | `BeatPreset.chapter` |
| Moment | A starting point you can play from: scene, story state, spawn, what runs | `BeatPreset` (a "beat") |
| Conversation | A dialogue file | `.dlg` under `data/dialogue/` |
| Section | A named part of a conversation | `~ name` |
| Line, Choice, Pause | Parts of a section | dialogue statements |
| Shot | A camera position used in cuts | Camera3D or Marker3D in group `shots` |
| Move | Motion over time, such as a push-in | an animation on an AnimationPlayer in group `clips` |
| Timeline | Godot's Animation panel on a clip | AnimationPlayer animation |
| Performance | A character's animation | a character clip, e.g. `Sitting_Idle` |
| Music, Sound | Audio | streams, cues |
| Quest, Stage | Story tasks | `Quest`, `QuestStage` |
| Interaction point | Something you press E at | the existing trigger and interact system |
| Checkpoint, Backup, Updates | Studio | `studio` commands |

People are named as the player knows them ("Your twin", "The lantern"), from one place: `WorkspaceNames.person` (a few set names such as "Your twin", else the person's `display_name` in `data/people`, which is where names live; `data/characters` holds looks).

## Code layout

```
addons/salt_ember/            the editor plugin (thin: UI and editor glue)
  plugin.cfg, plugin.gd       registers the dock, the Script panel, the debugger link, inspector plugins
  core/                       shared services (below)
  kit/                        shared controls and styling (below)
  areas/<area>/               one folder per area: home, story, direct, audio, world, play, studio
  script_panel/               the bottom panel (#352)
scripts/workspace/            pure logic with no editor dependency, unit-tested headless:
                              the dialogue model, the studio status parser, story index, launch requests
scripts/debug/workspace_link.gd   the game side of the live link (debug builds only)
tests/scripts/workspace/      tests for the above
docs/workspace/guide/<area>.md   the user's guide, one file per area
```

- **Areas are discovered, not listed.** The dock scans `areas/*/` for `*_area.gd` and sorts by each area's `ORDER` (Home 10, Story 20, Direct 30, Audio 40, World 50, Play 60, Studio 70). Adding an area touches no shared file.
- **Everything the plugin runs is `@tool`**, including `scripts/workspace/` and anything it calls elsewhere in `scripts/`. In the editor, a script without it never sets up its `static var`s, and a resource made from it loads as a placeholder: its properties can be read (`resource.get(&"title")`), but calling its methods fails. So the plugin reads the game's resources by property, and reads scenes and `.dlg` files with its own `@tool` readers.
- **`plugin.gd` is only Godot's way in.** It starts and stops `SeHost` (`core/host.gd`), which refuses to start headless; a test covers that.
- **Standards:** `tests/code_standards_test.gd` checks `res://addons/salt_ember` as well, from #349 on, and `project.godot` turns warnings-as-errors back on for that folder (Godot skips `addons/` by default). `addons/salt_ember/` is ours and may be edited; the rule against editing `addons/` covers third-party add-ons.
- **Exports:** the export presets exclude `addons/salt_ember/*` and `ExportList` leaves it out. #349 checks that an export still builds.

## Shared services (`core/`)

There is one instance of each, owned by `plugin.gd` and handed to every area.

- **`Workspace`:** the current context, with signals.
  - Holds the open location, the selection (mapped to a workspace thing: shot, mark, person, clip…), the current moment, conversation and section, and whether the game is running.
  - Areas react to it; they don't poll the editor.
- **`Memory`:** remembered context, stored with `EditorSettings.set_project_metadata("salt_ember", ...)`. That is per project folder, never in git.
  - Keeps the last area, location, selection path, moment, conversation and section, and timeline.
  - Home's "Where you left off" reads it.
- **`Catalog`:** the one way to list content. Everything else asks it; nobody walks folders themselves.
  - It is split into one file per domain (`core/catalog/<domain>.gd`: places, story, direct, audio, quests, world), so areas built in parallel add their own queries without colliding.
  - Lists locations, marks, shots, people, clips, performances, moments and chapters, conversations and sections, quests and stages, flags, music and sounds.
  - Built lazily and cached. It is cleared on `EditorFileSystem.filesystem_changed` and on scene changes.
  - It reads files and scene text without instancing heavy scenes; the open scene is read from its live tree.
- **`Documents`:** the save model for things that aren't scenes (conversations, quest edits).
  - Each open document has `path`, `is_dirty`, `save()`, `reload()` and a disk hash.
  - `plugin.gd` implements `_get_unsaved_status()`, which lists unsaved documents so Godot asks on close, and `_save_external_data()`, so Save All and Play save them too.
  - Checkpoint, Play, Update and every external-change check ask `Documents`.
- **`Commands`:** every action is a command with:
  - an id;
  - a label;
  - an editor icon name;
  - an optional key;
  - an `is_enabled()` check;
  - a `run()` call.

  Buttons are made from commands, so the label, icon, tooltip with its key, and enabled state always agree. Keys run the same command. Home lists the keys.
- **`Jobs`:** background work.
  - External programs (`studio`, the story check) run with `OS.execute_with_pipe` and are read without blocking.
  - CPU work goes to `WorkerThreadPool`.
  - Results come back through `call_deferred`.
  - At most one job of each kind runs at once; a newer request replaces a queued one.
- **`Link`:** the live link to the running game: an `EditorDebuggerPlugin` with the capture prefix `salt_ember`. The game side is `WorkspaceLink` in `DebugHub` (debug builds only), using `EngineDebugger.register_message_capture`. Messages:
  - game to editor:
    - `salt_ember:started` {moment};
    - `salt_ember:now` {conversation, section, line, text, speaker, shot, waiting, clips: [{name, pos, length}], music, sounds}, sent when it changes and at most 5 a second; when it all stops, one says nothing is playing;
    - `salt_ember:error` {text, kind, file, line};
    - `salt_ember:picture` {path, error}: the answer to a picture asked for.
  - editor to game: `salt_ember:replay`, `salt_ember:restart`, `salt_ember:start` {launch request}, `salt_ember:picture` {path}.
  - The game says nothing unless it was run with `--salt-ember-link` (`LinkMessages.RUN_ARG`), which the plugin appends to every run in `EditorPlugin._run_scene`: Godot warns about every message that nothing captures.
  - It must coexist with godot-ai's own capture.
- **`Driver`:** for testing the real editor (see "Testing").

## The kit (`kit/`): look and controls

**Look.** Start from the editor's own theme (`EditorInterface.get_editor_theme()`) so fonts, sizes and colours match Godot and follow the user's theme. Add the Salt & Ember accent only for our identity and primary actions:
- **Colours:**
  - ember `#E98A3C` for the active tab, the selection bar and the primary button;
  - a warm tint behind selected cards;
  - green for "saved" and "no problems", red for problems.
- **Spacing and shape:** spacing 4, 8, 12 or 16 px; corners 4 px on controls and 6 px on cards.
- **Text:**
  - card titles at the editor font +1 and bold;
  - secondary text at 60% opacity;
  - small text at −1 px.
- **Icons:** Godot's own editor icons (Camera3D, AnimationPlayer, AudioStreamPlayer, Play, Stop, Reload…), so things look like what they are.

**Controls.** Build all UI from these; add a new one to the kit rather than styling inside an area.
- `Area`: the base class.
  - Builds its UI on first show, not at editor start.
  - Reacts to `Workspace` signals.
  - Has `ORDER`, `TITLE` and `ICON`.
- `SectionHeader`: a title with an optional action on the right.
- `ListRow`:
  - icon, title and secondary text, with up to two inline actions (▶ and ⋯);
  - 28 px high;
  - a hover highlight and an ember bar when selected;
  - double-click runs the main action.
- `Card`: the selection card at the top of an area. It says what this is, where it's used, and what you can do (one primary button, at most three others).
- `Picker`: the searchable chooser for every name the user would otherwise type.
  - A popup with a search field, grouped results, arrow keys and Enter.
  - A ▶ preview button per item where something can be previewed.
  - Small secondary text holds the real id.
  - It is fed by a `Catalog` query.
- `Notice`: the plain-language state for empty, missing or broken things: an icon, one sentence and one fixing button. Example: "This location has no shots yet." [New shot from my view]
- `Banner`: a decision that can't wait, such as "This conversation changed on disk while you had unsaved edits" [Compare] [Take theirs] [Keep mine].
- `StatusLine`: the dock footer.
- `Thumb`: a cached picture with a refresh action.

Feedback goes in the dock (a notice, a banner, the status line), never as a modal popup, except to confirm something that can't be undone.

## Saving, undo and outside changes

- **Scene edits** (new shot, set to my view, place a person) go through `EditorPlugin.get_undo_redo()` (EditorUndoRedoManager) on the edited scene, so Ctrl+Z, the scene's unsaved mark and Godot's own save all work natively.
- **Resource edits** (quests, moments) use the same manager on the resource, and save with `ResourceSaver`.
- **Documents** (`.dlg`) keep their own undo history. Ctrl+Z and Ctrl+Y act on it while the Script panel has focus, and Ctrl+S saves the document.
- **Outside changes:** on editor focus-in and `filesystem_changed`, each open document compares its disk hash.
  - If the document is clean, it reloads silently, keeping the place, and the status line says so.
  - If it is dirty, a `Banner` offers Compare, Take theirs or Keep mine.
  - A save never overwrites a file that changed since it was read without that choice.
- **Before Checkpoint, Play or Update,** anything unsaved is listed with "Save all and continue" or Cancel. Nothing is silently left out.

## Starting the game at a moment

- The dock writes a one-shot launch request to `res://.godot/salt_ember/launch.cfg`. It is per project folder, so worktrees and the user's workspace never share it. The request holds a moment and, optionally, a section to run or a quest stage, plus the time it was written.
- The dock then calls `EditorInterface.play_custom_scene(moment.scene)`.
- `DebugHub` honours the request only when:
  - `EngineDebugger.is_active()`;
  - it is under 30 s old;
  - it deletes the file whatever the outcome.
- It then starts the moment through the existing beat path (`BeatStarter.prepare` / `settle`), in one load. A scene's own `StartAtBeat` already stands aside for a chosen beat.
- Test runs never honour it: they have no debugger. Tests must check this.
- **A game already running and linked changes moment where it is** (`salt_ember:start`). One frozen on an error is closed and started afresh.
- Every area starts the game through `services.player.play(...)`, which asks about unsaved work first (`services.save_first`, a banner at the top of the dock).

## Keys

- **F7 (restart) and F8 (replay) stay where practical.** Godot also uses them, editor-wide, for Pause and Stop (`editor/pause_running_project`, `editor/stop_running_project`), and in session 0 F8 closed the game.
- **#350 starts with a spike,** in a self-contained Godot copy (a `_sc_` file beside a copied exe, so the user's editor settings aren't touched): does moving Godot's two shortcuts free F7 and F8 in the running game, with a real key press?
  - **If yes:** add a button the user presses themselves, "Use F7 and F8 for Restart and Replay". It moves Godot's Pause and Stop to Shift+F7 and Shift+F8, explains why, and offers "Put Godot's keys back". It is an editor-wide setting, so only the user's own press may change it.
  - **If no:** pick other keys, shown on the buttons.
- `painted_look.gd` also uses F7 for its look toggle. That moves to a command in World (#355) with another key.
- In the editor, the dock's commands handle the same keys and send them over `Link`, so buttons and keys do the same thing.
- **Play's keys:** Alt+Shift+P (Play), X (Stop), R (Replay this part), T (Restart the moment), C (Picture). Replay and Restart are F8 and F7 instead only while Godot isn't using those two.
- **Game inside Godot** presses the Game tab's own "Embed Game on Next Play" item (and unticks floating). A plugin's change to the setting behind it isn't noticed until Godot restarts.
- **The dock's own keys:** Alt+Shift+E shows it, and Alt+Shift+1 to 7 show the areas (their `ORDER` / 10). Ctrl+Alt is avoided: Godot uses some of it, and on a UK keyboard AltGr is Ctrl+Alt.

## Studio

- The Studio area and checkpoint actions appear only when the project folder is the user's workspace: `.git/studio/` exists and the branch is `studio`. Elsewhere they say so plainly.
- **Only through `tools/studio/studio.sh`,** run through Git Bash in the background, never git directly.
  - New flags or subcommands it needs go into `studio.sh` with tests in `tools/studio/test_studio.sh`. For example: a plain key=value status, an "updates waiting" check, and "update, then reopen Godot".
- **Checkpoint:**
  1. Ask for a message (prefilled from what changed).
  2. Save everything, after listing it.
  3. Run the checkpoint in the background.
  4. Show the result in the status line.
- **Updates** need Godot closed. The button explains this, saves everything, starts the update in its own window, and closes the editor through the normal close flow.
- Every existing Studio protection stays.

## Performance

- **No `_process` or `_physics_process` in the editor plugin.** Timers run at 1 Hz or less, except while driving tests or showing Now playing.
- An area builds on first show, and does nothing while hidden.
- `Catalog` caches. Scene changes clear only what they affect.
- **Pictures:** rendered on demand, at most one per frame, only while Direct is visible, never while the game runs.
  - Cached in `res://.godot/salt_ember/thumbs/`, keyed by location, node path and a hash of the transform and FOV.
- **The story check** runs as a separate headless process, never inside the editor.
- **Budgets:**
  - editor start-up grows by under 0.5 s;
  - switching scenes costs the dock under 50 ms;
  - idle editor frame time is unchanged.
- **Measuring:** with `SALT_EMBER_PERF=1`, timings print to Output. Each PR states its numbers.

## Testing

- **Logic** (`scripts/workspace/`, `WorkspaceLink`, launch requests, runtime changes) gets gdUnit4 tests as usual (`./run_tests.sh -a res://tests/scripts/workspace`).
- **The real editor:**
  - Open your own editor with `tools/godot_ai/open_editor.sh`, never the user's.
  - Take screenshots with godot-ai.
  - godot-ai can't click our dock, so #349 builds the `Driver`. It runs only when the editor starts with `SALT_EMBER_DRIVE=1` (an `open_editor.sh --drive` option).
  - The Driver reads JSON requests from `res://.godot/salt_ember/drive/inbox/`: open an area, run a command, type into a picker, choose an item, report state.
  - It answers in `outbox/` with the dock's visible state: area, rows, notices, banners and unsaved documents.
  - `tools/workspace/drive.sh` sends one request and waits for the answer.
- **Every PR:**
  - drive its feature through the real dock at half width;
  - save screenshots to the shots folder;
  - compare them with the mockup;
  - fix what's awkward, rather than noting it.
- **The PR body** has the "Try it in the editor" steps (CLAUDE.md), the screenshots' names, the performance numbers and the decisions made.
- **Headless:** the full test suite and `C:\Godot\godot_console.exe --headless --path . --quit-after 300` both run with the plugin enabled, and print nothing from it.

## Proving ground

- **Leave the user's session-0 demo alone:** `scenes/prototype/intro/home_waters.tscn`, `data/dialogue/cutscene_demo.dlg` and `data/beats/demo_sit.tres` are edited in the user's workspace and not yet published. No programme PR changes them; ask the coordinator first.
- **The workshop:** #349 adds a small location, `scenes/workshop/workshop.tscn`, with:
  - the player, your twin and the lantern;
  - a few marks and shots;
  - a clips AnimationPlayer with its own animation library (never the shared `AnimationLibrary_clips`);
  - a conversation, `data/dialogue/workshop.dlg`;
  - a moment, `data/beats/workshop.tres`, in a "Workshop" chapter.

  Workshop flags start with `home_workshop_` and sit under their own heading in the registry, so they are easy to remove.
- **Demonstrations** may open and play the opening (read only, from `main`). Anything that changes content happens in the workshop.

## Shared files

Edit these with care, and expect the other worker to be touching nearby code.

| File | Changed by |
|---|---|
| `project.godot` | #349 (enables the plugin), #353 (a music autoload, if needed) |
| `scripts/debug/debug_hub.gd` | #350 (launch requests, `WorkspaceLink`) |
| `scripts/cutscene/*` | #351 (`@shot` takes Camera3D shots and their FOV), #353 (music cues) |
| `data/story/registry.txt` | anyone adding a flag or cue, each under its own heading |
| `docs/working-in-the-editor.md` | links only; each area writes its own `docs/workspace/guide/<area>.md` |

## The areas (what the agreed design asks of each)

Each item lists its riskiest part. Do that first, with the fallback named.

- **Home (#349 skeleton, #350):**
  - "Where you left off", with Continue (opens the location, selects the thing, sets the moment and conversation);
  - the chapters at a glance;
  - entry points by activity ("Compose a shot", "Write a conversation", "Play from a moment", "Add music", "Make a quest");
  - problems and Studio status in one line each;
  - the keys.
- **Story (#350):**
  - chapters, then moments (each with its kind: cutscene, conversation, play or quest), plus conversations, then sections, and quests, then stages;
  - each moment gives ▶ Play from here, Open location, Open conversation and Show timelines;
  - New moment from the current context, made with pickers (location, spawn mark, section to run, quest stage, story state copied from another moment);
  - `BeatPreset` gains `chapter`, `kind`, `quest` and `stage`;
  - the in-game F3 picker groups moments by chapter.
- **Play (#350):**
  - start from a moment (searchable);
  - Play, Stop, Replay this part and Restart the moment;
  - Picture;
  - game inside Godot or in its own window;
  - Now playing (line, shot, move and how far along it is, music, waiting for you);
  - this run's problems, with known noise fixed at its source where possible and filtered only where not.

  Riskiest: one-load launch and the link (fallback: the old beat start, still one button).
- **Problems (#350):**
  - the story check in the background, on save (after 2 s with no further saves) and on request;
  - every message in plain words, opening the place it's about.
- **Studio (#350):** see "Studio" above.
- **Direct (#351):** the three risky parts have been tried; see "Direct: what the spikes found" at the end.
  - **Shots** in the open location, with pictures, taken as the list needs them (rendering on click isn't needed). The selection card says what moves a shot and where a conversation uses it.
  - **Look through**, through Godot's own camera Preview, which draws the game's frame. Godot's Preview cuts the sides off a view narrower than 16:9 (the usual half-width window), so there the workspace draws the shot's own picture in the frame. A marker shot shows that picture until you move your view.
  - **The game's frame** is over the view whenever Direct is on screen, so you can see what a new shot will hold. Hiding it is remembered.
  - **Shot actions:** Set to my view, and New shot from my view. A new shot is a Camera3D in `shots`, named from a typed title; the title is kept as node metadata. Both take the lens that holds what was inside the frame. A marker shot has no lens of its own: Set to my view moves it and says the game's lens is kept.
  - **The monitor:** the selected line's shot, or Live, which follows the shot named by Now playing and is rendered in the editor, not streamed. A shot a move moves can be scrubbed.
  - **Marks:** new mark here (on the floor in the middle of the view, looking past people, facing you), and go there.
  - **People:** select, put at a mark, and ▶ performance preview in the editor, restored on stop. It plays in the open scene (see the spike results); no preview world is needed. The lantern and people inside another scene aren't offered a mark.
  - **Timelines:** open in the Animation panel with the clip selected. A new move goes in the location's own library; with a shot selected it starts as a push-in on it.
  - **The runtime change:** `@shot` accepts Camera3D shots, and the rig copies their FOV.
- **Script (#352):**
  - **(a) The model.** `.dlg` is a list of lines, each with its kind. Unknown text is kept raw.
    - Saving changes only the edited lines: endings, tabs, comments and the last newline are kept.
    - Tests: all 27 files round-trip byte for byte; one edit changes only its own lines; random edit sequences hold.
    - Remarks files may open in a simpler mode.
  - **(b) The panel:**
    - conversation and section pickers;
    - cards with chips for shot, performance, move, place, sound and pause, each chip opening a picker;
    - "+ Line, + Choice, + Pause, + Camera, + Move, + Sound, More…";
    - undo, redo and save with an unsaved dot, and the outside-change banner;
    - Play this section;
    - the line now playing highlighted.
- **Audio (#353):**
  - **Runtime:** one music player that carries on across scene changes and into play, with fade, crossfade and duck. There is none today, so this is not a duplicate.
  - **Cues:** a `@music` cue (play, crossfade, stop) beside the existing `@sound`.
  - **Data:** music tracks as small data files (title, stream, loop, volume).
  - **The area:** a library with search and ▶ audition, "Use in" the current line or timeline, and what's playing in Now playing.
- **Quests (#354):**
  - **Visual editing of `Quest` resources:**
    - stages with their journal text;
    - "complete when", built from pickers (finished a conversation, reached a mark or area, has an item, a flag), with a raw expression only under Advanced;
    - "then" actions from pickers;
    - hints and nudges.
  - **Interaction points:** made and edited through the existing trigger and interact system.
  - **Play this stage:** a launch request with the quest and stage. The moment it starts at is picked (one made for the stage, one about the quest, or one in the open location) and can be chosen in the panel. That moment's own cutscene and opening are left out, and a running game is restarted so it reads the quest afresh.
  - **New flags** are made by the workspace (into the registry, with the right prefix), never typed.
- **World (#355):**
  - locations by plain name;
  - marks;
  - characters, put in place by mark or view, with undo;
  - props and assets with pictures from `EditorResourcePreview`, dragged into the 3D view (drag data in Godot's own "files" form);
  - light, weather and the painted look as presets to preview and apply;
  - terrain tools one click away (selects the Terrain3D node).

## Direct: what the spikes found (#351)

These are the findings the area was built from. Where its advice differs from the **Direct** bullets above, the bullets say what was built.

Measured on 4 December 2026 in a real editor (Godot 4.7.2, Forward+, D3D12), on `home_waters` (10 cameras and shots) and the ship (31). Taken over runs before and after the workspace plugin landed, often with other editors and a game running, so read the times as high rather than low. To run them again: open `tools/workspace/spike_all.gd`, File > Run (about two minutes; nothing is saved).

The helpers the area builds on are in `scripts/workspace/direct/`:

| Class | What it does |
|---|---|
| `ShotPose` | Where a Camera3D or Marker3D shot looks from, and how wide, as the game shows it |
| `ShotPicture` | Takes a picture of a pose with an offscreen view of the open scene's own world |
| `ShotThumbs` | The picture cache: file names, old pictures removed, loading |
| `GameFrame` | The game's 16:9 frame inside any view, and the FOV to match it |
| `PerformancePreview` | Plays a performance on a person through a double, and puts everything back |

### (a) Shot pictures, 192×108: they work, no fallback needed

| | `home_waters` | ship |
|---|---|---|
| Idle editor, worst frame | 8 ms | 9–15 ms |
| One picture, from asking to having it | 8–40 ms (mostly under 20) | 19–46 ms |
| Of that, reading it back (stalls the editor) | 0.6–11 ms | 5–14 ms |
| Worst whole frame while taking them, saving included | 52 ms | 51 ms |
| Pixels changed by drawing 4 frames, not 1 | 5.7% | 0% |
| Pixels changed by also drawing the editor's layers | 21% (gizmos) | 12% |
| PNG: size, save, load | 30 KB, 6–11 ms, under 7 ms | 39 KB, 10–15 ms, under 1 ms |
| Lossless WebP: size, save, load | 26 KB, 6–11 ms, under 5 ms | 30 KB, 10–13 ms, under 1 ms |

- On `home_waters` the 4-frame difference is the water moving: two one-frame pictures taken moments apart differ by 4.4–4.6% too.
- **Do this:**
  - one frame, and only the game's 20 layers (`ShotPicture`'s defaults);
  - lossless WebP in `res://.godot/salt_ember/thumbs/`, named `<shot>-<look>.webp` (`ShotThumbs`);
  - at most one picture a frame, and only for a shot that is new or has moved. All 31 on the ship take about a second.
- **List shots from `SeCatalogDirect.shots()`** (the `shots` group), never every camera: Terrain3D and the HUD make cameras of their own.
- **The key doesn't see the scene change** (a moved wall, new light): give the list a "Refresh pictures" command.
- **A picture shows what the editor shows.** People whose `show_in_editor` is off (you, your twin in the boat) are greybox stand-ins, and what the game only builds as it runs is missing.
- Not measured: the monitor's larger, live view. Godot's own viewport timers read 0 here, so there is no CPU against GPU split.

### (b) Look through: use Godot's own Preview

- **Steering the editor camera half works.** Setting its `global_transform` holds (selecting a node leaves it alone) and moving carries on from there. Its FOV can't be set: within a second it is back to the editor's 70°, so it never shows the shot's framing.
- **Preview** (the tick box on a selected Camera3D) shows exactly the shot, with its FOV, draws the game's frame, and follows the node as it moves.
- **Pilot** (Preview and Pilot ticked, then Shift+F and WASD) moves the shot itself, as one undo step; Ctrl+Z puts it back exactly.
- **From code**, Preview can only be ticked by finding the viewport's check box labelled "Preview". That is the editor's insides and may break with a Godot update. Setting Pilot from code did nothing.
- **A frame drawn over the view** works as a plain `Control` on the viewport's panel. `_forward_3d_draw_over_viewport` wasn't tried (it needs the plugin). Camera3D shots don't need either.
- **Every shot in the game today is a Marker3D** (the `shots` group holds 31 on the ship and 2 on `home_waters`), so Preview covers none of them yet. It covers new shots, which are cameras. (`home_waters`' `DownTheJetty` and `OverYourShoulder` are cameras of a timeline, not in the group.)
- **Do this, for a Camera3D shot:**
  - **Look through** = select the shot and tick Preview. If the box can't be found, select the shot and say "Tick Preview at the top left of the view";
  - to adjust, the user ticks Pilot;
  - keep **Set to my view** (the editor camera's transform can be read), and show Preview after it, because the view it copied was 70° wide;
- **Do this, for a Marker3D shot:** the monitor shows it exactly. Look through steers the editor camera there and says the view is only close: the right place and direction, but 70° against the game's 75°, so a little less than the shot. Turning the old markers into cameras isn't proposed: scripts read some camera markers as `Marker3D`, so each would need checking first.

### (c) Performance preview: it works in the open scene

- **Everyone tried plays:** you and your twins (`Sitting_Idle`, `Walk`), the three islanders and the heron, borrowed clips included.
- **Cost:** the double is built in 50–90 ms for you and your twins and 9–32 ms for the others. The first build in an editor can take 150 ms, and the heron's first took 120 ms. Stopping takes under 2 ms.
- **The scene stays as it was:** nothing is marked unsaved, and pictures before and after match. The double is never owned by the scene, so it can't be saved; the real person is hidden on the renderer only.
- **Do this:** use `PerformancePreview`; no preview world is needed. Call `stop()` when the selection or the scene changes (changing scene tabs mid-preview wasn't tried).

### Also seen (not from the workspace)

- Changing scene tabs prints `character_model.gd` `_place_hands: !is_inside_tree()` errors.
- Once, an editor started after one had been force-stopped, with the `boot`, `home_waters` and ship tabs all open, ran out of D3D12 descriptors and printed errors without stop, before any spike had run. It didn't recur with one tab open at the start.
