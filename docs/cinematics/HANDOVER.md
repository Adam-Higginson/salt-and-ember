# Opening cinematic — handover to Codex

Written 12 December 2026, handing the worktree over mid-flight. Everything
here was observed, not assumed; where something was not checked, it says so.

**Read this first, then [CREATIVE_VISION.md](CREATIVE_VISION.md).** The vision
document is the one that matters most, because the implementation is further
along than the look is, and the look is what the work is for.

## Where things are

| | |
|---|---|
| Branch | `436-cinematic-art-pass` |
| Worktree | `C:\Godot\Projects\salt-and-ember\.claude\worktrees\opening-scene-studio-4530a9` |
| HEAD at handover | `17f5ad0f` ("Let a head take a moment to turn (#436)") |
| Pull request | #475, into **`cinematic-clip-snap`**, not `main` |
| Base branch's PR | #447, open and unmerged, frozen at `ec79c677` — the recoverable first cut |
| Issue | #436 |
| Working tree | clean at the handover commit |

Nothing is merged to `main`, and nothing should be without Adam saying so in
conversation. That is a project rule, not a preference: see `CLAUDE.md`.

**You will need the art.** The island, the children and the soundtrack all live
in `assets/third_party/`, which is gitignored and cloned from the private repo
`Adam-Higginson/restaurant-assets`. Without it the scene loads but is empty of
almost everything. The clone command and its long-path trap are in the
`art-assets` skill (`.claude/skills/art-assets/SKILL.md`).

## The three files that are the cinematic

| What | Where |
|---|---|
| The script (shots, cues, timing) | `data/dialogue/opening_cinematic.dlg` |
| The set, cameras and marks | `scenes/prototype/intro/home_waters.tscn` |
| The entry point for playing it | `data/beats/opening_cinematic.tres` |
| The soundtrack | `assets/third_party/audio/music/piano_intro.wav` (gitignored) |

Almost every creative change is one line in the `.dlg`. Reach for the scene
only to move a camera, a mark or a prop.

## How to run, preview and capture it

**Play it in the game.** Launch, press <kbd>F3</kbd>, choose
*"The opening cinematic"*. There is also *"Check: sitting on the bench"*, a
six-second beat that renders in about 25 seconds and exists so the seated pose
can be judged without sitting through two minutes of film
(`data/dialogue/check_bench.dlg`, `data/beats/check_bench.tres`).

**Film stills from a real playthrough** — this is the main tool, and it must
run with rendering, never `--headless`:

```
C:/Godot/godot.exe --path . res://tools/cinematic/film.tscn -- \
  --scene res://scenes/prototype/intro/home_waters.tscn \
  --beat res://data/beats/opening_cinematic.tres \
  --at "8,26,40,58,70,84,95,105,116,126,131,136" \
  --log-cuts --out <a folder outside the repo>
```

`--at` is seconds from the start of the music, comma separated; `--log-cuts`
prints every cut with its music time, which is how cut accuracy is measured;
`--skip-at <n>` jumps to a time; `--size WxH` changes the render size (nothing
has been checked at any size but 1280×720).

**Everything it writes goes outside the repo.** Renders of the game contain
third-party art.

**There is no video recorder.** The tools write PNGs. Judging motion means
rendering a dense series (e.g. 10 a second) and assembling a GIF yourself.
That is how the head-turn work in this branch was judged.

**Other tools:** `tools/cinematic/analyse_music.py` (where the music's phrase
ends and peaks are), `tools/cinematic/make_shots.py` (regenerates every shot
camera and mark into the scene from one table — edit the table, run
`py -I tools/cinematic/make_shots.py` from the worktree), `tools/story/check.sh`
(validates every cue, mark, shot and flag name), `./run_tests.sh`.

## Status: what is done, part done and not done

**Done and holding up.**

- Twelve shots, cut to a measured analysis of the piano track. Every cut lands
  within **0.04 s** of its intended beat except one (below). Measured this
  morning with `--log-cuts`; the table is in [STORYBOARD.md](STORYBOARD.md).
- Film lenses throughout: 18–38° vertical, where the first cut used 38–55°.
  This was the single biggest improvement to how cinematic it reads.
- Depth of field on the two shots that want it.
- The two children sit on a real bench at the cliff edge, square to the visible
  sunset, feet down, facing the sun. See [EXPERIMENTS.md](EXPERIMENTS.md) for
  the three wrong versions this went through first.
- A new cue, `@watch`, which turns a character's whole head — `@gaze` moves
  only the eyes and could never answer a clip that bows the neck 40°.
- Dusk given a real key-to-fill ratio (2.2 / 0.27 / 0.36 against the old
  1.6 / 0.65 / 0.85), so the sea reads blue-violet against the warm sun.
- The lantern spirit is out of the whole film and returns at the hand-over.
- No dialogue over the music — faces only. Adam's instruction.

**Part done.**

- **The seated performance.** The bodies now sit on something and the heads
  aim and turn properly, but the two of them still do very little. Two static
  sitting loops with a neck turn on top. This is the weakest part of the film
  and the first thing worth attacking.
- **The grade.** Shots 1–3 and 11 (sea and sky) are still brighter and less
  saturated than the concept paintings. An independent review measured shot 11
  going from 10.1% clipped highlights to 2.4% — but also from mean luminance
  118 to 158, i.e. corrected in the wrong direction.
- **Aerial perspective under 100 m.** Still open. A test caps `fog_density`
  below 0.001317 (`tests/scripts/art/painted_dusk_test.gd`), so closing this
  wants a second fog profile or height fog, not a bigger number.

**Not done.**

- No video capture with sound, anywhere in the toolchain.
- No performance pass beyond gaze, blink, mood and the new head turn.
- Nothing checked at any resolution but 1280×720.
- Shots 9–12 have no concept reference; they extrapolate from 6, 7 and 8.

## Known defects

| # | Defect | Evidence | Notes |
|---|---|---|---|
| 1 | **The bell cut lands +0.54 s late**, and the lateness grows across runs (+0.19 → +0.37 → +0.55 observed) | `--log-cuts`: intended 128.55, actual 129.09; every other cut within 0.04 | Shot 10 is the only one with `@sound` in it. `SoundClip.load_stream()` does a synchronous `load()` on the frame the cue fires. Do not paper over it by writing 128.01 in the script. |
| 2 | **The evening bell is an untextured cone** | Visible in shot 10 of `baseline/shots.webp` | Art, not code. |
| 3 | **A pink blob sits in the grass** around 2:15 | Bottom-right of frame at t=135 | Not identified. Possibly a prop or a particle. |
| 4 | **The title lies across the village** rather than over sky or sea | Shot 3 | Moving its anchor to 0.2 was tried and rendered clearly worse. Left at 0.5, which is Adam's call to make. |
| 5 | **The lamp post stands between the bench and the sun** in shot 6 | `baseline/shots.webp` | Geometrically unavoidable from behind the bench; it currently reads as a framing vertical. Moving the bench ~1.2 m along `(-0.928, 0, 0.373)` would clear it. |
| 6 | **The film's timing drifts slightly between runs** | Same frame rendered twice differs; the cut into shot 9 moved by ~0.1 s | Means frame-by-frame numeric comparison **across two runs is unsound**. Cost me a wrong conclusion; see [EXPERIMENTS.md](EXPERIMENTS.md). |
| 7 | **Hair clips through the girl's face** in some frames | Noted by the independent reviewer | Not re-checked since the bench change. |

## The most important next steps

In the order I would do them.

1. **Make the seated performance live.** This is the gap between "technically
   correct" and "worth watching". The bodies are two looping clips. `ual1.glb`
   in the Meshy kid animation pack holds **43 clips already retargeted onto
   these children** and only three are used — that is free material. A weight
   shift, a look down at the hands, one of them leaning back.
2. **Re-grade the sea and sky shots** (1, 2, 3, 11) back toward the paintings
   in `docs/concept/opening/`. Judge against the reference image, not a number.
3. **Clear the visible defects** — the bell's texture, the pink blob, the hair.
   These are small and they cost the film its credibility in single frames.
4. **Chase the late bell cut** to the synchronous audio load.
5. Then, and only then, the title placement, with Adam.

## What I could not recover or verify

- Why the cut-timing drift grows across successive renders. Observed three
  times, never explained.
- What the pink blob at t=135 actually is. Never traced to a node.
- Whether the hair-through-face fault survives the bench change.
- Whether anything works at a resolution other than 1280×720.
- `docs/cinematics/legacy-handover.md` is the previous handover and **its
  section 5 is now stale** — it describes a version where the children stand
  and nobody sits. Treat this file as the current truth where they disagree.

## Reference material in this folder

| File | What |
|---|---|
| [CREATIVE_VISION.md](CREATIVE_VISION.md) | Adam's intentions, and which calls are his |
| [STORYBOARD.md](STORYBOARD.md) | Every shot, intended versus actual |
| [TECHNICAL_GUIDE.md](TECHNICAL_GUIDE.md) | Architecture, cues, rigs, tools |
| [EXPERIMENTS.md](EXPERIMENTS.md) | What was tried and what failed |
| [ACCEPTANCE_CRITERIA.md](ACCEPTANCE_CRITERIA.md) | What "done" means |
| [brief.md](brief.md) | Adam's original overnight brief, verbatim |
| [production.md](production.md) | The music analysis and the original cue sheet |
| [legacy-handover.md](legacy-handover.md) | The earlier handover; partly stale |
| [baseline/shots.webp](baseline/shots.webp) | One frame from each of the twelve shots, 12 December |
| [baseline/glance.webp](baseline/glance.webp) | The eased head turn, six frames across 1 second |
| `../concept/opening/` | Adam's concept paintings |
