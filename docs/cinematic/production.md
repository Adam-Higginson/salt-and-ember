# The opening cinematic: production backlog

The source of truth for the opening. Conversation context is not: read this file
and [brief.md](brief.md) before continuing the work.

- **Objective:** a complete, beautiful, editable opening cinematic for Salt &
  Ember, from the beacon at sunset to the moment the player takes control.
- **Started:** 11 December 2026, 23:20 GMT. **Deadline:** 07:30 GMT, 12 December.
- **Branch:** `cinematic-production`, cut from `main` at `4f020997`.
- **Scene:** `scenes/prototype/intro/home_waters.tscn`.
- **Script:** `data/dialogue/opening_cinematic.dlg`.
- **Plays from:** the moment *Home: opening cinematic (draft)* in the Story tab
  (`data/beats/opening_cinematic.tres`).

## Where the work stood at the start

Shot 1 is built and merged (#432). Everything after it was a one-second
placeholder. The scene has one camera in the `shots` group
(`Shots/SunsetLowAndWide`) and one camera move (`Clips`, `sunset_push_in`).

The island, the chain, the buoy, the cottages, the islanders, the player and the
twin all exist in the scene already. This is a staging and composition job, not a
world-building one.

## The soundtrack

`assets/third_party/audio/music/piano_intro.wav` — 139.69 s, 44.1 kHz stereo.
Measured with a 50 ms RMS envelope and spectral-flux onset detection
(`tools/cinematic/analyse_music.py`).

| Landmark | Time | What it is |
|---|---|---|
| Silence | 0 → 2.75 s | Nothing. The picture is black. |
| First note | **2.75 s** | The opening statement begins. |
| Phrase ends | 6.5, 13.5, 21.25 s | Quiet points in the opening statement. |
| Breath | 24 → 25 s | The quietest moment after the start (−51 dB). |
| The build | 25.4 → 44.2 s | A continuous rise. |
| **First climax** | **44.2 s** | −18.9 dB. The first true arrival in the piece. |
| Phrase ends | 47.4, 54.45, 61.5, 67.2, 71.75, 77.75 s | The flowing middle. |
| The lift | 82 → 91 s | Rises again. |
| **Global peak** | **90.1 s** | −18.5 dB, the loudest moment in the piece. |
| Phrase ends | 95.7, 100.35, 105.25, 110.25, 114.8 s | |
| Second peak | 113.6 s | −18.6 dB. |
| **Strongest onset** | **118.6 s** | The single hardest attack in the piece. |
| Last loud moment | 124.7 s | |
| Resolution | 128.55 → 134 s | Falls away to nothing. |
| Silence | 134 → 139.69 s | |

### Why the title lands at 44.2 s

The brief's preferred placement is the island reveal, after the beacon and the
chain. That coincides with real music: 25.4 → 44.2 s is one unbroken build, and
44.2 s is where it arrives. The reveal camera move begins at 34.7 s, the
lettering starts coming up at about 41 s, and it is fully visible on the peak.

The two bigger peaks (90.1 s, 113.6 s) are deep in the character half, where the
brief wants the twins, not a logo. Rejected for that reason.

## The cue sheet

Times are seconds from the start of the `piano_intro` track, not from its first
note: the recording opens with 2.75 s of silence, so shot 1 begins at 2.75. The
cinematic's clock starts at the `@music` line, which is why every `@wait` in
`opening_cinematic.dlg` is a gap between these times rather than one of them.

| # | Shot | In | Out | Length | On the music |
|---|---|---|---|---|---|
| 1 | The beacon at sunset | 2.75 | 21.25 | 18.5 | Opening statement; fade up on the first note |
| 2 | The colossal chain | 21.25 | 34.70 | 13.45 | Over the breath at 24 s and into the build |
| 3 | Island reveal and **title** | 34.70 | 54.45 | 19.75 | Move starts 34.7; title full on the 44.2 climax |
| 4 | The little details of home | 54.45 | 64.00 | 9.55 | |
| 5 | Island life | 64.00 | 77.75 | 13.75 | |
| 6 | Our protagonist | 77.75 | 89.00 | 11.25 | Into the lift |
| 7 | A moment of stillness | 89.00 | 100.35 | 11.35 | Global peak 90.1 on his face |
| 8 | The twin arrives | 100.35 | 110.25 | 9.90 | |
| 9 | Together | 110.25 | 123.60 | 13.35 | Second peak 113.6; hardest onset 118.6 |
| 10 | The evening bell | 123.60 | 128.55 | 4.95 | The last loud moment |
| 11 | The beacon awaits | 128.55 | 133.00 | 4.45 | Resolution |
| 12 | Time to go | 133.00 | 137.50 | 4.50 | The music has gone |
| 13 | Gameplay begins | 137.50 | — | — | Silence; control passes |

Every cut falls on a measured phrase end or a strong onset. Nothing is arbitrary.

## The references

In `docs/concept/opening/`. The six supplied on 11 December are named for the
shots they belong to.

| File | Shot |
|---|---|
| `shot01-beacon-at-sunset.webp` | 1 |
| `shot02-the-chain.webp` | 2 |
| `home-from-the-water.webp` | 3 |
| `shot04-cottage-details.webp` | 4 |
| `shot05-village-evening.webp` | 5 |
| `shot06-sitting-by-the-sea.webp` | 6 |
| `shot07-stillness-close.webp` | 7 |
| `shot08-twin-arrives.webp` | 8 |
| `buoy-and-chain.webp`, `jetty-start.webp`, `rowing-out.webp`, `lantern-faces.webp` | Earlier references, other moments |

Shots 9 to 13 have no reference. They extrapolate from 6, 7 and 8, which share
the cottage, the bench and the sightline out to sea.

## Decisions and adaptations

| Decision | Why |
|---|---|
| The whole cinematic plays under the scene's own **dusk** light. | Shot 1 is composed under it (#432). The `0_sunset` look brightens the horizon until the sun disc washes into it. One light for all thirteen shots also keeps continuity, which the brief asks for. The references are golden-hour and warmer than what plays; closing that gap is a lighting task, not a per-shot retune. |
| The beacon lamp stays **unlit**. | The twins light it later in the story. |
| No credits are spent. | Section 29 of the brief forbids it, and it overrides the earlier approval for Meshy balloons. Balloons, if built, come from primitives. |
| The draft moment stays separate from `home_wake.dlg`. | Making this the real opening is a decision for the morning, not a thing to do unattended. |

## Status

| # | Task | Owner | Status | Evidence |
|---|---|---|---|---|
| P0 | Musical analysis and cue sheet | coordinator | **Complete** | This file |
| P0 | Production backlog and brief preserved | coordinator | **Complete** | This file, `brief.md` |
| A1 | Shot cameras and marks for shots 2-13 | coordinator | **Complete** | 11 cameras + 4 marks in `home_waters.tscn`, 701fd8ab |
| A2 | The script: all thirteen shots, timed to the cue sheet | coordinator | **Complete** | `opening_cinematic.dlg`, story checker 0 errors |
| A3 | Title reveal on the 44.2 s climax | coordinator | **Complete** | `Screen/OpeningTitle` + clip `opening_title` |
| A4 | Hand-off into gameplay | coordinator | **Complete** | Filmed: the HUD returns, you stand, you can talk to your twin |
| A5 | Re-aim the shots that missed | coordinator | **Complete** | Every shot picked from rendered candidates; shot 8 took seven, and was re-staged onto the open grass rather than the steps |
| A6 | Cuts land on the music, not on a sum of waits | coordinator | **Complete** | `@sync`; measured with `film.gd --log-cuts` |
| B1 | Village dressing: bunting, flowers, pots | worker `village-dressing` | **Complete**, merged to main | PR #434, Codex clean |
| C1 | The chain: moss, rim light, where it ends | worker `chain-look` | **Complete**, merged to main | PR #435, Codex clean |
| D1 | Character performances: gaze, mood, blink, body | coordinator | **Complete** as far as the cues go | Filmed; the sitting pose is a known limit |
| F1 | Integration, tests, Codex, merge | coordinator | **Complete** | Whole suite 4031/0, story checker 0 errors, headless clean, CI green, Codex clean, four findings triaged |
| F2 | Skipping leaves the right state | coordinator | **Complete** | `film.gd --skip-at`; skipping is a one-second hold |

## What was learned the hard way

- **`.tscn` `Transform3D` is row-major.** `Transform3D(a,b,c, d,e,f, g,h,i, ox,oy,oz)`
  writes the basis *rows*, so `basis.z` is the 3rd, 6th and 9th numbers. A camera
  written as if it were column-major points somewhere else entirely.
- **A camera cannot be placed by reasoning about the scene; it has to be seen.**
  Three of eleven first attempts were inside terrain, inside the cottage, or
  under the island. `tools/cinematic/ground.gd` answers "what is at (x, z) and
  how high is it" and turned guessing into measuring.
- **Nor can a prop in the frame be identified by reasoning.** A lantern sat on
  the protagonist's head in shot 7 through three re-framings, each aimed at a
  different guess about which lantern it was. It was the lantern spirit, who
  follows you and is in no scene file. `tools/cinematic/in_shot.gd` prints
  everything inside a camera's frustum with its angle from the middle of the
  frame, by name; it reads the saved scene, so anything a cue moves at run time
  is listed where the scene puts it.
- **A cue can be undone by game logic without a word of warning.** `@hide
  lantern` ran at the top of the script and `home_walk`'s `_swap_to_spirit()`
  set him visible again in the first frames. Nothing warned, because the cue
  did find him and did hide him. If a cue looks ignored, grep for who else
  writes that property before re-framing anything.
- **`-s script` mode starts none of the project's autoloads.** A cutscene filmed
  that way does not run at all: the cues fail silently and the gameplay camera is
  what gets saved. `tools/cinematic/film.gd` is therefore a scene
  (`film.tscn`) that Godot boots as the main scene.
- **`@say` does not block and `@fade` does.** Every line is said with `@say` and
  paced with `@wait`, because a plain dialogue card waits for a button press and
  would drift every later cut off the music.
- **`@title_drop` is the wrong tool for the opening title.** It is a fixed
  5-second flash, it happens only once per game, and it is already spent when the
  ship finds you (#231). The opening has its own lettering and its own clip.

## Blockers and risks

- **The user's workspace is behind `main` and has unpublished changes.** At
  23:30 on 11 December, `C:\Godot\Projects\salt-and-ember-studio` on branch
  `studio` had no uncommitted files but was behind `origin/main` and carried its
  own edits to `data/art/evening/0_sunset.tres` (a mauve
  `sky:horizon_color`, `Color(1, 0.734, 0.969, 1)`, where `main` has gold) and to
  `data/terrain/home_island/assets.tres` (a new backlit `StandardMaterial3D` for
  vegetation). **Neither file is touched by this work**, to keep the clash small.
  `home_waters.tscn` is touched and cannot be avoided; all edits to it are
  additive. The user must run `.\studio get-updates` and will have to resolve
  `home_waters.tscn`.
- `docs/workspace/guide/tutorial-island-intro.md` was sitting untracked in the
  task worktree, written by an earlier session and never committed. It is
  committed here so it is not lost.

## What was learned the hard way, continued

**A cut cannot be timed by adding up waits.** The engine loses a moment
whenever a shot jumps somewhere new; the waits that follow know nothing about
it, and the music does not wait. Measured, the picture fell two seconds behind
by shot 5, three by shot 7 and six by the last shot. The `@sync` cue fixed it:
each shot ends by waiting for the music's own position, so a lost moment costs
that shot and nothing after it. Every cut now lands within two tenths of a
second of its mark.

**Trust the instrument only after you have checked it.** The first measurement
said every cut was a constant 2.4 seconds late, and a whole commit was written
explaining that as the cost of moving between sections. It was not: `film.gd`
looked for "the longest stream playing" to find the music and found the sea,
which is a longer loop and starts earlier. The cuts had been landing on the
beat the whole time. A constant error across eleven measurements should have
been the clue.

**An AnimationPlayer plays one clip at a time.** The title and the island
reveal both lived on `Moves`, so starting the title stopped the camera rising
at exactly the moment the game's name appeared. Codex found this by reading
`ClipCues`; no amount of looking at stills would have shown it, because each
still looked right.

**The music lives in the art repository, which is gitignored.** Anything that
waits on a track has to treat a silent one as nothing to wait for, or a clone
without the art will simply stop.
