# Technical guide — the opening cinematic

Godot 4.7, GDScript only, typed everywhere. Missing types and unsafe casts are
**errors**, not warnings, and `tests/code_standards_test.gd` loads every script
under `scripts/`, `ui/` and `tests/`, so CI fails on a violation. Tabs, `##` doc
comments, two blank lines between functions, lines under about 100 characters.

## How a cinematic is built here

A cinematic is a **dialogue script** (`.dlg`) made of plain lines and `@` cues.
A `Conversation` walks it; each `@` line is answered by a `CueHandler` node that
has registered the cue's name. Nothing about the cinematic lives in a timeline
editor — it is a text file, and that is deliberate: one line changes one thing,
and the story checker can validate every name in it.

| Piece | Where |
|---|---|
| The script | `data/dialogue/opening_cinematic.dlg` |
| The entry point (a `BeatPreset`) | `data/beats/opening_cinematic.tres` |
| The set, cameras, marks | `scenes/prototype/intro/home_waters.tscn` |
| Cue handlers | `scripts/cutscene/*_cues.gd` |
| The cue registry and validator | `scripts/cutscene/cue_list.gd` |
| The base class | `scripts/cutscene/cue_handler.gd` |

### The cues

Every cue in the project: `anim blink break clear evening face fade gaze give
go grave hide home hush lightning look mood muffle music open pay place play
quest queue rain read say send shot show sound stage start sync title travel
wait walk watch`.

The ones this cinematic leans on:

| Cue | What it does |
|---|---|
| `@shot <name> [cut]` | Switches to the `Camera3D` of that name in group `shots`. `free` hands the camera back to gameplay. |
| `@sync <clip>` | Runs an animation clip that drives a camera. |
| `@place <who> <mark>` | Puts someone on a mark instantly. |
| `@anim <who> <clip> [hold\|loop]` | Plays a body clip. Never waits — pace it with `@wait`. |
| `@gaze <who> <target> <seconds>` | **Eyes only.** The third number is *seconds to settle*, not a strength. |
| `@watch <who> <target> [0..1] [seconds]` | **The whole head.** How far, then how long to settle (default 0.45 s). |
| `@mood`, `@blink` | Face. |
| `@evening <label> [seconds]` | Blends the evening light. Labels: `sunset`, `low_sun`, `sinking`, `last_light`, `dusk`, plus `errand` to hand over. |
| `@wait <seconds>` | The only pacing mechanism. |
| `@music`, `@sound`, `@fade`, `@hide`, `@show`, `@home`, `@start` | As they sound. |

**Two traps that cost me real time:**

1. **`@gaze`'s third argument is seconds, not strength.** I spent a pass
   "raising the gaze weights" and changed nothing. It drives `FaceRig` and
   moves eyes in a face; it cannot lift a bowed head.
2. **Marks are matched by `name.to_snake_case()`.** `find_marker` in
   `scripts/cutscene/cue_handler.gd` compares the node's name converted to
   snake_case against what the cue wrote. A node called `Doorway` is reached as
   `doorway`. Getting it wrong warns and carries on, so it fails quietly. Four
   of my tests were red for exactly this reason.

### Adding a cue

Three places, or the checker will reject your script:

1. The handler's `cues()` array and its `_perform` match.
2. `cue_list.gd`'s help dictionary (the text authors see) and `_fits`
   (argument validation).
3. `docs/working-in-the-editor.md`'s cue table — the editor guide is updated in
   the same PR as the tool, by project rule.

`@look` is **taken** by the lantern spirit's face (`LookCues`). That collision
is why the head-turning cue is called `@watch`.

## Characters and rigs

`CharacterModel` (`scripts/art/character_model.gd`) is the body. It owns the
skeleton and a set of `SkeletonModifier3D`s that act *after* the animation clip
has posed the bones:

| Modifier | Script | What it does |
|---|---|---|
| `ArmReach` | `scripts/art/arm_reach.gd` | An arm reaches for `reach_for` |
| `HandGrip` | | Hands close on a prop |
| `HeadLook` | `scripts/art/head_look.gd` | Turns the **Head bone** toward `watch`, capped at `most` (1.2 rad ≈ 69°) |
| `FloatingLegs` | `scripts/art/floating_legs.gd` | Legs hang as in water |

**There is no spine modifier.** The spine is whatever the clip says. This
matters: the sitting clip's 40° head bow could only be answered at the head,
which is what `HeadLook` and therefore `@watch` do.

### How a head is aimed, and why it was wrong

`CharacterModel._process` sets `_head.target` each frame. It used to set it to
`watch.global_position` — and **a person's node origin is at their feet**, so
one child watching another aimed their head at the ground in front of them. It
now goes through `FacePerformer.look_point()` (`scripts/art/face_performer.gd`),
which resolves a body to its **animated `Head` bone, read fresh each frame**,
and returns a `Marker3D`'s position untouched. Use that function for anything
that aims at a person.

### How a head turns, and why it was stiff

`HeadLook.amount` is a plain float with no easing. `@watch` used to write
straight to it, so a head reached a 40° turn **in a single frame**. That snap,
not the angle, is what made the two-shot read as mechanical.
`CharacterModel.turn_head(to, seconds)` now eases it with a `smoothstep`, and a
head re-aimed part way carries on from where it is. It runs **above** the
`_animator == null` guard in `_process`, because easing one number toward
another has no reason to wait for a body that can animate — that also makes it
unit-testable without building a whole character.

### Body clips

A character's clips are listed in its cast resource,
`data/characters/cast/<name>.tres`: a `clips` dictionary of name → source file,
plus a `whole_from_packs` list. **A clip that already exists in a Meshy pack is
added there, not through `tools/character/clip.py`** — `clip.py` is for bringing
in a new motion and it will refuse a pack clip (I wasted two attempts learning
this).

`assets/third_party/meshy/kid_anims/ual1.glb` holds **43 clips already
retargeted onto these children**, of which this cinematic uses three
(`Sitting_Enter`, `Sitting_Idle`, `Sitting_Exit`) plus `Sitting_Talking`. That
is a large amount of free material for the performance work that is outstanding.
`ual2.glb` holds another 43 but **no sitting clips**.

Building or replacing a character is `tools/character/character.py` and the
`character-artist` skill. **Never run `approve --replace`, or point a scene at a
new model, without Adam saying so.**

## Cameras

Every shot camera is a `Camera3D` under `Shots/` in the group `shots`, with a
`unique_id` in the `17000000x` range and an `editor_description` saying what the
shot is for. Lenses run 18–38° vertical. Two carry depth of field through a
`CameraAttributesPractical` sub-resource (`home_and_boy`, `face_close`).

**`tools/cinematic/make_shots.py` is the generator.** One table of (name, uid,
position, look-at, fov) produces every camera and mark; run
`py -I tools/cinematic/make_shots.py` from the worktree and it rewrites them in
place, removing old copies. Re-aiming a shot is one edit and one run. Use it
rather than hand-editing transforms.

**A `.tscn` `Transform3D` is written ROW by row**, so the flat list is
`X.x, Y.x, Z.x, X.y, Y.y, Z.y, X.z, Y.z, Z.z, origin`, and a camera's backwards
axis `Z` is numbers 3, 6 and 9. Getting this transposed produces a camera that
points somewhere plausible but wrong, which is a slow thing to notice.

Camera moves are `Animation` clips in the scene that drive a camera's transform.
**A cut lands on a clip's first key, not its last** — a clip must therefore end
on its shot camera's resting position, or the shot jumps when the clip hands
over. There is an audit for this; it currently reports "14 shot cameras, 0 clips
off their camera".

## Light

`EveningLight` (`scripts/intro/evening_light.gd`) blends `EveningLook` resources
in `data/art/evening/`: `0_sunset` → `1_low_sun` → `2_sinking` →
`3_last_light`, and then **dusk, which is the scene as built** and uses no
resource file at all. That last fact caused a real bug: dusk kept a near 1:1
key-to-fill ratio (Sun 1.6, Fill 0.65, ambient 0.85) long after the four look
files had been given a proper one, so "fixing the lighting" left the shot the
film actually plays in untouched. Dusk now sits at the end of the same ladder
(2.2 / 0.27 / 0.36).

**The lamps in the four look files must stay at 0.** Two tests assert the
lanterns are unlit at sunset and at last light
(`tests/scripts/intro/evening_light_test.gd`). Raise the window glow instead.

The environment is `data/art/environments/home_dusk.tres`.
`tests/scripts/art/painted_dusk_test.gd` caps `fog_density` below 0.001317,
which is why aerial perspective under 100 m is still an open problem — it needs
a second fog profile or height fog, not a bigger number.

## Tools

| Tool | What it is for |
|---|---|
| `tools/cinematic/film.gd` (+ `film.tscn`) | Render stills from a real playthrough at given times. Must run **with rendering**, not `--headless`. `--at`, `--log-cuts`, `--skip-at`, `--size`, `--out`. |
| `tools/cinematic/make_shots.py` | Regenerate every shot camera and mark |
| `tools/cinematic/analyse_music.py` | Phrase ends, peaks and onsets in the track |
| `tools/cinematic/contact_sheet.py` | Assemble renders into a sheet |
| `tools/capture/capture.gd` | General screenshots and comparison sheets. `--vary <node>:<prop>=a,b,c` works; **`--set` on a node read in `_ready` does not**, because it runs too early. |
| `tools/story/check.sh` | Validates every flag, cue, mark, shot, clip and track name |
| `./run_tests.sh` | gdUnit4, sharded, ~4 minutes for everything. `-a res://tests/scripts/cutscene` for a folder. **Never `-a res://tests`.** |
| godot-ai (`addons/godot_ai/`) | Play the game to judge feel. Look and play only; changes go through files. |

**There is no video or audio capture anywhere in this toolchain.** Everything
is stills. Judging motion means rendering densely (10 a second) and assembling
a GIF yourself.

## Technical decisions and why

| Decision | Rationale |
|---|---|
| The cinematic is a text script, not a timeline asset | One line changes one thing; the story checker can validate every name; it diffs properly in review |
| `@watch` separate from `@gaze` | They drive different systems — eyes in a face versus the Head bone — and conflating them would have hidden the fact that `@gaze` cannot answer a bowed clip |
| `@watch` defaults to a 0.45 s settle rather than 0 | Every cue already written improves without being touched, and a snapping head is never what anyone wants |
| The head ease runs above the animator guard | A number easing toward a number does not need an animator, and it makes the behaviour unit-testable |
| Cameras generated from a table, not hand-placed | Re-aiming is one edit; transposed-matrix mistakes stop happening |
| Dusk put on the same ladder as the four look files | Otherwise the only state the film plays in is the one state the lighting pass cannot reach |
| Renders are written outside the repo | They contain third-party art; the repo is public |
