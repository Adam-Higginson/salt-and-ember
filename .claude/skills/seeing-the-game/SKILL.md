---
name: seeing-the-game
description: "How to take screenshots and before/after comparison sheets (tools/capture/), how to play-check the running game through the godot-ai editor connection, and how to read the F1 performance page. Use when you need to look at a scene, compare a look against a painting, test a visual or gameplay change in the editor, or measure how fast a scene runs (frame times, draw calls, memory). To change something a player sees and look at the result, use live-authoring instead: these two relaunch Godot, which it doesn't."
---

## Seeing the game (screenshots with `tools/capture/`, play-checks with godot-ai, the F1 performance page)
Two tools, for two jobs. Use the capture tool for pictures and comparison sheets, and godot-ai when you need to play. The F1 performance page, below, measures how fast a scene runs.

**First ask whether you need either.** If you are changing something a player sees and want to look at the change, the `live-authoring` skill (`.claude/skills/live-authoring/SKILL.md`) is the default: one running game, pictures in milliseconds, no relaunch. Come here when you need what it cannot give you — a scene nobody is playing, a labelled before/after sheet, a reference comparison, or real play with input and feel.

### Screenshots and comparison sheets: `tools/capture/` (#280)
A script that loads any scene with rendering on, parks a camera at each named view, waits for things to settle and saves one PNG per view. It needs no editor and no godot-ai, so any number of workers can run it at once. Don't use `--headless`: it draws nothing.
- **Run it** (Git Bash, from your worktree; the art cloned and imported first):
  `py tools/quiet/godot.py --path . -s res://tools/capture/capture.gd -- --scene res://scenes/prototype/intro/home_waters.tscn --views HeroView,Doorway --out <folder outside the repo> --size 1600x900 --freeze --hide-ui [--toggle Island/Fog:visible] [--sheet --title "..." --reference <image or folder>]`
  Everything after the lone `--` is the tool's. The header of `tools/capture/capture.gd` lists every option.
- **Never start a windowed Godot directly** (#1178): it jumps in front of what the user is doing. `py tools/quiet/godot.py <Godot's own arguments>` runs it out of sight, with the same pictures, output and exit code. `--show` before the other arguments, or `QUIET=0` for any tool, shows the window: use it when the user wants to watch, and always to measure speed (hidden, vsync is off and frames are held back).
- **A hidden game is silent, and still records its sound** (#1202): it plays into Godot's Dummy driver. `--write-movie x.avi`, `cut.py` and an `AudioEffectRecord` on a bus all come out with full sound. To hear one, use `--show`, or `live.py run --sound`.
- **Views** are named `Camera3D` or `Marker3D` nodes in the scene (`--views a,b`; a marker looks along its -Z, and a `fov` metadata value on it sets its field of view), or a JSON file of `name`, `position`, `look_at`, `fov` (`--views-file`, see `tools/capture/example_views.json`), or the scene's own camera (`scene`, the default). To get a shot the scene doesn't have, add a view in a file rather than editing the scene.
- **Settle and freeze:** `--settle <ticks>` waits physics ticks first (default 180). `--freeze` then stops game time, so shots in one run match each other, water included.
- **Before and after in one run:** `--toggle <node>:<property>` (a true/false property such as `visible`; repeatable) shoots every view with it off, then on. `--sheet` then builds one labelled sheet: a row per view, columns for an optional `--reference`, then BEFORE (off) and AFTER (on). The PNGs and sheet are written to `--out` with names unique to the run (scene, time, process id, view, state), so parallel runs never collide. Put `--out` under your scratchpad, never in the repo: the tool refuses a folder inside it.
- It prints one `CAPTURE: <path>` line per file, then exits 0. It exits 1 if a capture failed and 2 if the command line, scene or views were wrong, with a `CAPTURE ERROR:` line saying what. Look at the sheet or PNGs yourself with the Read tool.
- It only reads scenes. A scene that moves its own camera is still shot from the view you named. The HUD is drawn unless you pass `--hide-ui`.

### Measuring performance: the F1 performance page (#688)
In a debug build, F1 steps the overlay through the story page, the performance page and hidden. The performance page shows the frame rate, a graph of the last 120 frames, the worst frame and stutters (over 33 ms) in the last 5 s, Godot's process and physics time, the CPU and GPU time spent drawing, draw calls, objects and triangles drawn, video and game memory, node and orphan counts, and the machine it ran on. The code is `DebugHub.next_page()` and `_performance_bbcode()` in `scripts/debug/debug_hub.gd`, with the frame times in `FrameSampler`. Use it to find out whether a change made a scene slower, or where a stutter comes from.
- **To photograph it with no editor,** write a scratch `SceneTree` script in your scratchpad that changes to the scene, waits about 240 frames, calls `root.get_node("DebugTools").call("next_page")` twice, waits about 180 more and saves `root.get_texture().get_image()` as a PNG. Run it with `py tools/quiet/godot.py --show --path . -s <script> -- <scene> <out.png>` (not `--headless`). **Don't type it as `DebugHub`** in that script: a `-s` script compiles before the autoloads exist, so the class's own references to `Game` fail. Use `Node` and `call`.
- **Wait over 5 s after a scene loads** before trusting "worst": the loading frame is a real stall (once 15 s), and it stays in the window until then.
- **Compare like with like.** The numbers depend on the machine and whatever else is running: the same view read 140 fps on one run and 63 on the next with a test run beside it. Compare a before and an after on one machine, in one sitting, at the same view. A run from the editor is slower than a built game.
- With no screen (`--headless`), video memory reads n/a and the GPU time reads 0.
- **To find what the time goes on** (#1215), run `tools/perf/frames.tscn` with `--show`. It assigns every millisecond of a real frame on the opening beach to physics, scripts, skeletons or drawing, then to parts of the world and kinds of script. Its header has the command and options. Use it before choosing a performance fix: one-off trials of switching things off were out by about 3 ms either way.

### Playing the game: godot-ai (#237)
The [godot-ai](https://github.com/hi-godot/godot-ai) plugin (`addons/godot_ai/`, v4.4.2) connects Claude Code to a Godot editor: frame-timed input, pausing and stepping, screenshots of the running game or the editor's view, and the live scene tree. Use it for interactive play-checks (does the control feel right, does the interaction work), not for plain screenshots: the capture tool does those without queueing for an editor. It doesn't replace the user playing.
- **Look and play only.** Changes still go through files on a branch and a PR. `.mcp.json` starts the server with the editing tool groups excluded, and `.claude/settings.json` denies the editing tools left (creating, changing or deleting nodes, saving scenes). Don't use `project_manage` for anything but `stop`.
- **Open your own editor on your own worktree:** `tools/godot_ai/open_editor.sh` (the current checkout, or pass a folder). It starts Godot through Windows Explorer: an editor started directly from the Claude desktop app gets the app's private copy of `AppData\Local`, so its key file is somewhere the server can't read. The editor and the games you play from it run out of sight (#1181), so take screenshots to see them. The hidden editor draws with Direct3D and the game with Vulkan, so judge a look from the game (`source="game"`), not the editor's view. `--show` opens it on the user's screen, for when they want to watch. Wait for the editor to connect (`editor_state` answers).
- **Several editors can be connected at once, so name yours on every call.** Run `session_manage` with `action="list"` to find your editor's `session_id` (match it by your project path), then pass that `session_id` explicitly on every godot-ai call. Never rely on the active session and never call `session_activate`: other workers share it, and switching it would redirect their calls to your editor.
- **Close only your own editor when done:** `tools/godot_ai/close_editor.sh` closes only the editor on that folder, and politely, so the plugin stops its server. A hidden one that won't close in 30 seconds is stopped. Always close it: nobody can see that it is still open. Never force-close every Godot: other workers and the user have theirs open.
- **`project_run` lies about a slow boot, and replays stale errors.** It waits only
  3 seconds (`ready_wait_msec: 3000`) and this project needs about 10, so a healthy game is
  reported as `status: "not_live"` with *"Game launched but is not responding"*. Worse, it
  attaches `retained_errors` from **earlier editor sessions** — commonly a
  `Parse Error: The property "holds_the_boat" is not present on the inferred type "Quest"`
  naming `home_walk.gd` and `quest_panel.gd`. **Those errors are not real** and the property
  does exist. Tells: `current_run_errors` is empty, `recent_errors_may_predate_run` is true,
  and `editor_log_cursor` has not moved.
  **Always follow `project_run` with `editor_state` and read `game_status.status`:** `"live"`
  means the game is fine. Do not restart the editor, re-import, or delete
  `.godot/global_script_class_cache.cfg` — none of them help, and chasing this cost a session
  40 minutes on 12 December 2026.
- **Running a scene:** `project_run` with `mode="custom"`, the scene's path and `autosave=False` (otherwise open scenes are saved first). Keep `input_sequence` short (tens of frames): a game running behind the editor drops to a low frame rate, and a long sequence hits the 30-second limit.
- **After using it,** run `git status`: opening a project can make the editor rewrite `project.godot` or `.import` files. Revert anything you didn't mean to change.
- **Each PC needs, once:** `uv` installed, and in Godot's Editor Settings, `godot_ai/telemetry_enabled` off and `godot_ai/excluded_domains` set to the same list as `--exclude-domains` in `.mcp.json`. If they differ, the server refuses Claude Code's connection. MCP servers load when a Claude Code session starts, so approve `godot-ai` in a new session.
- **Updating it:** use the dock's Update button (it checks the release's signature), update the version and arguments in `.mcp.json` to match, and commit the new `addons/godot_ai/` as its own commit.

