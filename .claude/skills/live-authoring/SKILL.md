---
name: live-authoring
description: "The default way to do player-facing work: keep one game running and change the film, the dressing, the staging, the dialogue or the feel inside it, instead of relaunching Godot. Use whenever you are about to look at, change or judge anything a player sees — a cinematic shot, a camera, a prop, a line, a pose — and before reaching for capture.gd or godot-ai."
---

## Work inside one running game

Relaunching Godot to see a change costs 20 to 40 seconds. A change inside a
running game costs milliseconds. Keep one game up for the whole task.

```
py tools/art/art.py check                                 # can this session judge the look?
C:/Godot/godot_console.exe --headless --path . --import   # first run after a pull; see below
py tools/live/live.py run --moment new_game_film   # leave running, in the background
py tools/live/live.py ready
py tools/live/live.py send 'jump_shot {"section": "together"}' 'transport {"paused": true}' \
                           'picture {"path": "<scratchpad>/before.png"}'
py tools/live/live.py send 'camera {"shot": "together_two_shot"}'   # asks: current values
py tools/live/live.py send 'camera {"shot": "together_two_shot", "fov": 40}' \
                           'picture {"path": "<scratchpad>/after.png"}'
py tools/live/live.py send 'save {"shot": "together_two_shot"}'     # writes the scene file
py tools/live/live.py send quit
```

Forward slashes in that path on purpose: in Git Bash
`C:\Godot\godot_console.exe` loses its backslashes and becomes
`C:Godotgodot_console.exe`.

**The game runs out of sight** (#1178), so it never takes the user's screen, keys
or mouse. When the user wants to watch, start it with `run --show`.

**`picture` must be told where to write.** Bare `picture` is refused with
`The editor asked for a picture without saying where`, and nothing supplies a
default. Always `picture {"path": "..."}`, under your scratchpad, never in the
repo.

**Where the names come from.** In the film's `.dlg`
(`data/dialogue/opening_cinematic.dlg`) a section is declared with `~`, and
`#` lines are comments — `dialogue_script.gd` skips `#` and reads `~`. The
`@shot` under a section names that section's camera:

```
~ island_life
# Shot 4, 54.63 to 63.46. Drift over the quiet gardens.
@shot village_evening cut
```

So the village shot is `jump_shot {"section": "island_life"}` and then
`camera {"shot": "village_evening"}`. `grep -n "^~" data/dialogue/opening_cinematic.dlg`
lists every section; `grep -n "^~\|^@shot" ...` pairs each with its camera.

**A shot's name in a command is its node name in `snake_case`**, so the
`TogetherTwoShot` camera is `together_two_shot` (`ShotCues.shot_in` compares
`node.name.to_snake_case()`). A section name comes from the `.dlg`, and is
already lower case. Get it wrong and you get `There's no shot called '...'`.

**Look before you change: `camera {"shot": "x"}` with nothing else asks.** It
answers that shot's current fov, position and rotation instead of changing
anything, which is how you take a baseline you can return to and how you
decide what to set. `reset` puts the authored camera back.

`send` prints the game's answer and waits for it. Exit 0 is fine, 1 means the
game refused or failed, 2 means no answer came. **After a 2 a late answer can
still arrive and be taken for the next command: `restart` if the next reply
looks wrong.** The game closes itself after 30 idle minutes (`--idle`).

Read `tools/live/live.py`'s docstring for the commands, and `live.gd`'s header
for what each one takes.

## Four things that will catch you out

**A picture needs a game that draws.** The usual hidden one does; `--headless-game` draws nothing, so `picture`
gives you an empty frame. Leave it off when you intend to look.

**A camera `position` is absolute, at that moment.** On a shot whose camera
moves, read the current value first and add your offset to that — do not send
an offset and expect it to be applied.

**A question stops the search unless you answer it.** To find a section the
tool plays the film from its start, and `film_timeline.gd` stops at a choice of
two or more: it cannot answer for the player. Pass `"choices": [0]` (one number
per question on the way, `0` being the first reply) to `jump_shot`, or
`--choices 0` to `cut.py`. Without it the refusal names the section the question
is in, which is a different fault from a section the film never reaches at all.

**Check a script parses before you spend a render on it.** One file that
doesn't compile takes the whole dialogue system with it, and a recording of a
game that can't talk draws frames until something stops it:
`C:/Godot/godot_console.exe --headless --path . --check-only --script <file>`
names the fault and the line in about fifteen seconds. `cut.py` now bounds
Godot itself (`--patience` sets it), and prints the first script error when no
cut comes, but the check is quicker than finding out that way.

**A recording reads the lines for itself, so its pace is not the film's.**
`cut.py` records the cut *out of* a section, and a spoken line waits to be
read by someone. Nobody is reading in a recording, so it leaves each line up
for `--read` seconds (2.5 by default) and turns it, saying in its summary how
many it turned. A lone reply is turned the same way, because that one is made
for you rather than chosen. A real question is not: a section that asks one
before it cuts away is refused, and you record the section after it instead.

**A jumped frame is not a played frame.** Faces and eyes land differently
after a jump. Judge framing and composition from one; judge a performance
only from a played-through run.

**Reaching "N seconds into a shot" is arithmetic you do yourself.** Section
time is music time plus the shot's offset — shot 1 has 1 s before the piano
starts, and the legend before it is a section of its own — and `transport {"step": n}` steps at 60 a second. `cut.py`'s AVI is
30 fps, so a cut 4.0 s in is frame 120.

## The loop

1. Start or reuse a session. 2. Load the situation. 3. Take a baseline picture
*before* touching anything. 4. Inspect what you are about to change. 5. Change
it with the cheapest mechanism below. 6. Capture and judge. 7. Iterate in the
same game. 8. Compare alternatives. 9. `save` the one you keep. 10. Verify
against a clean launch. 11. Then, and only then, run the integration checks.

A baseline you did not take is a comparison you cannot make. Take it first.

## Cheapest mechanism first

Costs below are what **you** wait, round trip, not what the engine spends. One
`send` costs about 0.4 s before it has done anything, so batch several
commands into one `send` rather than paying that each time. A measured pass
over four framings ran 1–2 s an iteration all in.

| Want | Use | Cost |
|---|---|---|
| Camera, prop, pause | `camera`, `prop`, `transport` | ~0.4 s round trip (12–17 ms in the engine) |
| Step a long way through a shot | `transport {"step": N}` | real time at 60 steps a second — 360 steps took 7.2 s |
| A line, a shot, a conversation | `replay_shot`, `jump_shot`, `talk` — these reread the `.dlg` | ~1 s |
| A changed script | `reload_scripts` | seconds; **new variables and `_ready` need a restart — and for an autoload, a relaunch** |
| A changed scene, resource, music track | `restart` | 6–11 s |
| A changed **texture, model, sound or font** | import it first, *then* `restart` | import + 6–11 s |
| Project settings, or a changed autoload's `_ready` and initialisers | `relaunch` | ~20 s |

Go down this table only when the step above cannot do it. Never relaunch
because it is the habit.

Two of these rows are traps rather than preferences. **A `restart` does not
import art**: edit a texture or a sound and `restart` leaves the old one
showing, because `debug_hub.gd` treats an imported resource as stale when its
import record no longer matches the source, and a `relaunch` only starts
another game without importing either. Run
`C:/Godot/godot_console.exe --headless --path . --import` first. And
**a `restart` remakes the scene's nodes, not the autoloads** — `Game`, `Wind`,
`Audio` and the rest survive it with their old initialised state, so a changed
initialiser or `_ready` in one of those needs `relaunch` (`live.gd` says as
much: "restart remakes the scene's; relaunch for an autoload's").

## Believe the reply, but read it

`restart` answers `refreshed: true` only when what you see is what the files
say. `refreshed: false` names what is stale. **Art, sounds, and files the game
finds by name (a music track, a moment) are not checked** — a `true` does not
cover them.

Four warnings mean an answer is not what it looks like, and all four matter:
`THE REAL STORY CHANGED`, `THE SCRIPT HAS MISTAKES`, `RESTART NOT CLEAN`,
`NOT in objects`.

Godot fails a reload by returning something plausible — the old copy, the
cached scene, an unchanged include. Any check that asks "did I get something
back?" agrees with the failure. This cost four real bugs to learn.

**`connected` is only Godot's debugger socket being accepted** (`live.gd`
takes the connection and says so). It is not evidence that the game's own link
is listening or that anything compiled.

**Import after pulling new scripts, before your first live run.** If
`.godot`'s class cache is older than a `class_name` the project has gained,
every one of that project's own classes resolves to `Variant` and the scripts
using them fail to compile — `tools/live/live.gd` among them, so the driver
never answers. This stopped a fresh agent at step one on 17 December. What it
looks like: `ready` waits out its whole timeout and then exits 2 with
`the game didn't come up: see ...reports/live/log.txt`, and the log's first
lines read `Identifier "PropEdits" not declared in the current scope` with the
`debug_hub.gd` autoload refused. Confirm it in one line —
`grep -c LivePreview .godot/global_script_class_cache.cfg` returns 0 while
`scripts/debug/live_preview.gd` plainly defines it. The cure is one
`C:/Godot/godot_console.exe --headless --path . --import` (about 16 s). It
can leave import churn behind — an `.import` record under
`assets/placeholder` and a stray `tests/ui/game_theme_test.gd.uid`. Read the
diff before reverting: that art is committed and a task may have meant to
change it.

**A picture can save perfectly and still be no use.** Put a camera inside
geometry and the frame fills with one flat colour; a cold test lost time to a
frame that was 38% flat navy while the reply said `"error": ""`. A picture now
answers with a `warning` when much of the frame is one flat colour, or it is
black, or nothing was drawn — and says nothing when there is nothing to say,
so a `warning` in the reply is always worth reading. A wide sky can trip it,
hence "may be": it tells you to look, it does not decide. `reset` puts the
authored camera back so you can compare.

**Getting out of a wedged session.** `send quit` does not always work — on a
game that failed to start it answered `the game is still up` and exited 2. Do
not go hunting for Godot processes to kill: you will find other agents'.

```
py tools/live/live.py status     # what is running from THIS folder
py tools/live/live.py release    # stop it, when quit cannot
```

`run` records its own process ids in `reports/live/run.json`, and live.gd
says the id of the game it starts in the log, so `status` shows all three:
the **runner** (python), the **driver** (live.gd, `godot_console.exe`) and
the **game** itself (`godot.exe`). `release` stops the game first, because
killing the driver skips its own cleanup and would leave the game running;
the driver and runner then end with it. It touches a process only when the
name still matches and it began after this session did, so a reused id is
left alone. Another agent's game is in another worktree with its own
record, so it cannot be touched. `status` also tells you the case worth
knowing: the game is gone but the lock is still held.

## By what you are doing

**Can she actually be seen?** A shot whose subject is behind a wall is no
shot, and a still is a poor judge: a figure half hidden reads as "there" to
whoever placed her and as nothing to a player. `sightline {"from": [x, y, z],
"at": [x, y, z]}` answers how much of someone standing there a viewer sees --
four heights, ankle to head -- and names what stopped the lowest that didn't.
`from` can be `{"shot": "hill_call"}` instead, or left out for the camera now
looking. Feet are put on the ground, so the height you give is only a hint.
`{"around": [x, y, z], "span": 4, "step": 0.5}` sweeps a square of ground and
answers worst spot first, so the ones worth standing on are at the end.

**Name whoever is already standing there**, as `"ignore": "Nell"`. Her own
body is a collider: without this the ground ray lands on her head, so the
heights are measured a body too high, and the sight rays stop at her and call
her her own blocker. Both go quiet about it and answer confidently.

**A clear answer can still be wrong, and says so.** Rays only feel physics
bodies, and most dressing carries no collider -- `bunting_post.tscn` draws an
opaque pole two and a half metres tall and has none. So an answer also names
the visible meshes lying across the line, as `dressing`. They are candidates,
not a verdict (a box is not a shape): when one is named, look at the shot
before trusting four of four.

**Ask it about a body, never about a point.** One ray to a head passes in
exactly the case that looks wrong: a retaining wall can hide everything but
her hair and let that ray through. Scene 1 lost an hour to a hand-rolled probe
that did this and reported CLEAR about a spot where Nell was a sliver of red;
the same spot scores 1 of 4 here. Three of four is a figure. One is nothing.

**Where something sits.** Don't reason about coordinates from a scene file or
from a picture: ask. `measure {"node": "SideJobs/CrabPots/Pot1"}` gives its
world position, the box its *visible* parts fill (which is often nowhere near
its node -- a hanging prop's body can be a metre below its origin), what is
under it and how far, the nearest surface any way, where the water is, and
the reach areas a player has to get to. `measure {"node": "a", "to": "b"}`
gives the distance between two and whether their boxes overlap -- how a thing
meets the thing it hangs from. `measure {"from": [x, y, z]}` asks about a
place: how high the deck is under a spot, or what a rope's end has to be tied
to. It answers twice over, and the second answer is the one you usually want:
`around` and `loose` come from rays, which find **only physics bodies**, and
`visible` names the nearest geometry, closest first. A point sitting on a ring
on top of a post comes back `loose: true` -- the post has no collider -- with
the ring first in `visible`. Read `loose` as "no collider within twelve
metres", never as "nothing there". Add `"ignore": "<name>"` to leave out the
thing you are asking about, or its own mesh is the nearest thing to it.

A box is not a shape, and a merged mesh is not its parts: a cottage comes in
as one `geometry_0`, so `measure` can tell you a rope's end is inside the
cottage and cannot tell you it is on the bracket under the eave. When the
answer only names boxes metres wide, you have reached the end of what it
knows -- take a close picture instead.

It is geometry, not judgement. It will tell you a grip sits 0.159 m above the
arm it hangs from; whether that reads as wrong is still for your eyes. Use it
to pick what to try, and `--vary` (below) to look at the tries side by side.


**A cinematic shot.** `jump_shot` to a section, `transport` to hold and step,
`camera` to try a framing, `picture` to look. A jump lands at a section's
*start*. Judge composition from stills; judge a **cut** by recording it:
`py tools/live/cut.py <section> --out <scratchpad>/cut.avi` — about a minute,
its own launch, with sound. **It launches a separate game and reads the scene
files from disk, so it will record the old framing, not your live edits.**
Either `save` first, or hand it your experimental values with `--camera` (a
file of camera values, one JSON a line). A recording of the wrong framing is
worse than none: it looks like evidence. It now refuses and writes nothing when
it cannot reach the section -- it used to record whatever was on screen and name
the wrong cut in its one-line summary.

A recording is big: Godot stores every frame as a JPEG. Leave it as `.avi` while it
is being reviewed (the review tools read nothing else). `py tools/live/tidy.py`
lists recordings and test frames untouched for 3 days; with `--apply` it turns the
recordings into MP4s about a quarter of the size and deletes the frames for good.
**Adam runs `--apply`, or asks for it.** Anything worth keeping belongs in the notes
folder, not the scratchpad.

**Dressing and props.** `prop` finds a thing by where it is in the picture,
moves it and saves it. It refuses things a script or a clip places, which is
right: a scene file is the wrong place to record those. Moving a prop takes
nothing with it — move a bench and whoever sits on it stays put.

**Staging.** Needs no special command: move the mark under `CinematicMarks`
with `prop` and replay the shot. Both children have 28 clips; the film uses
about five. For a movement outside those, look before you spend: a clip
already in `assets/third_party/meshy/` costs nothing, and a bought library
clip is cheaper than generating one. The `animation-artist` skill
(`.claude/skills/animation-artist/SKILL.md`) has the sources and the steps.
**Only a step that actually spends credits needs Adam's explicit go-ahead —
say which step and what it costs before it.** Don't stop for approval you
don't need, and never spend without it.

**Dialogue.** `talk` plays any conversation in the current scene, steps
through it, chooses replies, or enters a branch with flags set. It runs on a
copy of the story, so nothing is given, paid or advanced. It does not put the
scene back afterwards: `restart` when that matters.

**Feel and gameplay.** Numbers you can set live, you set live. Do not extract
constants into configuration because they might one day want tuning.

## What you cannot judge this way

Rhythm, feel, and how the film sits against the music. A jump cannot
reproduce the time a player spends answering, so **the film's ending cannot be
judged against the score by jumping** — at the end a ship sits 3 m and the
balloons 9 m behind real play. Say which of your judgements are confident and
which need Adam's eye. A technically valid cinematic can still be boring.

**A character you cannot see is a character you cannot judge.** The real art
is gitignored, so in a worktree without it everyone is a coloured block, and
nothing in Godot says so. **`py tools/art/art.py check` is the preflight**: it
says `VISUAL WORK: ready` or `NOT READY` and exits 1 when this session cannot
honestly judge a look. `live.py run` prints the same verdict as it starts, so
you cannot miss it.

`py tools/art/art.py link` brings the art in from the main checkout in about
two seconds and costs almost no disk, because every file is a hardlink to the
same data. After importing, `py tools/art/art.py share-cache` does the same for
Godot's import cache. That is also why it is safe: deleting a worktree removes only that
worktree's names for the data, never the original. **A junction is not safe
this way** — a recursive delete follows it and empties the original, which is
how the art was lost once before. If `check` tells you the art here is a
junction, say so rather than working on.

It hardlinks, so **writing to a linked file writes to the original**, and through
it to the private art repo. Before changing any file under `assets/third_party/`,
run `py tools/art/art.py unshare <path>` on it or its folder; creating a new file
there is safe. Deleting a linked worktree never harms the original.

Composition and framing you can judge without the art. A face, a pose, a
silhouette or a material you cannot.

**Read the shot's own `editor_description` before you touch it.** Adam writes
the intent there — "keep clear sky between the head and the lamp" — and a
framing that reads well but breaks that note is a worse answer, not a better
one. The cold test found this only when it went looking for the save target.

## Running beside other agents

One game per worktree: `--dir` defaults to this worktree's `reports/live` and
is held by a lock, so a second `run` here is refused.

**The port is machine-wide and defaults to 6077.** If another agent is working
in another worktree, pass your own: `run --port 6078`. A clash is safe, not
silent — the second game refuses to start with `can't listen on port N` and
exits 2 — but it does waste a launch. Close your own game with `send quit`,
and if that cannot, `release`, which only ever stops the processes this
worktree recorded. Never go looking for Godot processes to kill: on this
machine they are usually somebody else's.

**Claude Code and Codex share the machine.** Local Codex works in its own
worktrees under `C:/Users/adamh/.codex/worktrees/`, so its `reports/live` and
its lock are its own and neither agent can reach into the other's game. The
one thing they do share is the port: whoever starts second must pass
`--port`. Nothing in the tools needs Claude Code — `py` and
`C:/Godot/godot_console.exe` are the whole of it — so Codex drives this the
same way, from `AGENTS.md` and this file.

## Checks, and when

Do **not** run the test suite between creative adjustments. Judge by looking.

When a coherent piece is done: `save`, then verify against a clean launch —
the saved file must reproduce what you saw live. Then `tools/verify.sh` for
the quick pass. Push once per coherent pass, not per commit, and let CI run the
full suite (CLAUDE.md "One gate per pass").

Shader correctness is permanently outside CI, because headless Godot does not
compile shaders. Anything in that class must be checked in a windowed run, and
the PR should say so.

## Token care

**Sheet live frames with `tools/capture/sheet.gd`**, which reuses the same
layout as the capture tool but takes pictures you already have, so it needs no
second game:

```
C:/Godot/godot_console.exe --headless --path . -s res://tools/capture/sheet.gd -- \
    --out <scratchpad>/framings.png --title "our_protagonist" \
    --shot "baseline fov 32=<scratchpad>/a.png" --shot "tilt up, fov 36=<scratchpad>/d.png"
```

One row, a column per `--shot`, in the order given. Look at the sheet rather
than four separate frames: a comparison you can see at once is the point.

Pulling frames out of a `cut.py` AVI is still yours to script; `sheet.gd`
takes PNGs. Keep anything you write under your scratchpad.

**`run` wipes the log.** Copy anything you want to keep out of
`reports/live/log.txt` before you start the next game.

Contact sheets before full frames. Filtered replies, not whole logs. Selected
frames, not sequences. Do the mechanical comparison locally and return the
conclusion. Keep the full evidence on disk and name where it is.

## More detail

- **`docs/working-in-the-editor.md`, "Working on a film while it runs"
  (lines ~680–790) — read this second, before the source.** Every command with
  its arguments, which change needs which mechanism, and the warnings about
  `save`. A cold test called it the most load-bearing document it found.
- `docs/replay.md` — reproducible runs and tracing.
- `tools/live/live.py`, `tools/live/live.gd` — the commands themselves.
