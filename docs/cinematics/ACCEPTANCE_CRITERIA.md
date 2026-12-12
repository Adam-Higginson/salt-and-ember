# Acceptance criteria — the opening cinematic

## The one that overrides the rest

Adam's own test, in his words:

> whether the finished shot would make someone watching the opening want to
> explore this world

Everything below exists to serve that. A change that satisfies every numbered
criterion and leaves the film colder has failed.

**Judge rendered output, not code.** A passing test suite says the cinematic
runs. It says nothing about whether it is worth watching. Nothing here is
accepted on a green build.

## How to evaluate

1. **Render it.** `tools/cinematic/film.tscn` with `--log-cuts`, at the twelve
   shot midpoints, writing outside the repo.
2. **Compare against the paintings** in `docs/concept/opening/`, shot for shot,
   not against the previous render. The previous render is not the target.
3. **For anything about motion, render densely** — 10 frames a second across
   the moment — and assemble a GIF. Stills cannot show a snap, and a snap is
   what made the two-shot read as mechanical.
4. **Measure rather than squint** whenever a number exists: bone positions, an
   AABB, a light's Z column, clipped-pixel percentage, mean luminance. Every
   time I judged by eye I was wrong and confident.
5. **Compare like with like.** Two renders of the same code are pixel-identical
   *within* a shot but their cut timing drifts, so cross-run frame-by-frame
   timing comparison is invalid.

## Technical criteria

| # | Criterion | How it is checked | Status |
|---|---|---|---|
| T1 | The project loads with no script errors | `C:\Godot\godot_console.exe --headless --path . --quit-after 300` | **Passing** |
| T2 | Every cue, mark, shot, clip and flag name resolves | `tools/story/check.sh` → 0 errors | **Passing** (4 warnings, all pre-existing shop content on `main`) |
| T3 | The whole test suite is green | `./run_tests.sh` | **Passing** — 4112 cases, 0 failures |
| T4 | Every cut lands within 0.1 s of its intended beat | `--log-cuts` against the table in `STORYBOARD.md` | **11 of 12.** Shot 11 is +0.54 s |
| T5 | Every camera-driving clip ends on its shot camera's resting position | the clip-end audit | **Passing** — 14 cameras, 0 clips off |
| T6 | No duplicate `unique_id` in the scene | audit | **Passing** |
| T7 | Nothing from `assets/third_party/` is committed | `git status` | **Passing** |
| T8 | Typed GDScript, project style | `tests/code_standards_test.gd` | **Passing** |
| T9 | Works at a resolution other than 1280×720 | `--size WxH` | **Never checked** |

## Artistic criteria

### Composition
- Every shot uses a film lens, 18–38° vertical. Anything wider reads as a game.
- The subject of a shot can actually be seen from its camera. (Two cameras in
  this project's history could not see their own subject.)
- Foreground elements frame rather than obstruct. **Open:** the lamp post in
  shot 6 stands between the boy and the sun.
- No single-frame defects. **Open:** an untextured bell in shot 10, a pink blob
  in the grass at t≈135, hair through the girl's face.

### Lighting and atmosphere
- One evening, continuous, no per-shot relighting. Dusk, which is Adam's call.
- Key-to-fill is a real ratio, not 1:1. Dusk currently 2.2 / 0.27 / 0.36.
- The sea reads blue-violet against a warm sun. **Open for shots 1, 2, 3 and
  11**, which are measurably less clipped than before but also measurably too
  bright: shot 11 went from 10.1% clipped highlights to 2.4%, and from mean
  luminance 118 to 158.
- Aerial perspective reads at distance. **Open under 100 m**, and a test caps
  `fog_density` below 0.001317, so this needs a second fog profile or height
  fog rather than a bigger number.
- Lamps stay unlit in the evening looks — two tests assert it. Raise window
  glow instead.

### Animation and performance
- **Nobody floats.** Measure hips against the thing they sit on. The bar met
  today is hips 5 cm above the plank, within 2 cm of its centre line.
- **Heads aim at heads**, never at feet. Use `FacePerformer.look_point()`.
- **No head reaches its angle in one frame.** `@watch` must be given a settle
  time; it defaults to 0.45 s.
- **Two people in a shot do not play the same clip**, and do not move in sync.
  Shot 9 currently gives her 0.4 s to turn and him 0.8 s to answer.
- **Bodies read as human.** This is Adam's phrasing and it is the criterion the
  film currently fails. A real seated person shifts their weight, moves their
  hands, does not sit symmetrically with the person beside them, and does not
  hold one pose for thirteen seconds. **Shot 9 is two looping clips with a neck
  turn on top and should not be considered accepted.**

### Pacing and music
- Every cut falls on a measured phrase end or a strong onset, never an
  arbitrary number. The analysis is in `production.md`.
- The title is fully up on the 44.2 s climax.
- The global peak at 90.1 s lands on the boy's face.
- No dialogue plays over the music — faces only. Adam's instruction.
- **Unverified:** nobody has watched this run with its soundtrack. There is no
  video or audio capture in the toolchain. Every pacing judgement here rests on
  stills against a measured waveform.

## Shot-level criteria

| Shot | Must achieve | Accepted? |
|---|---|---|
| 1 beacon at sunset | Scale, silence, evening; matches the painting's warmth | **No** — grade too bright |
| 2 the chain | Awe at something enormous and old | Yes, with the grade caveat |
| 3 island reveal + title | The whole island at once; title full on the 44.2 s climax | Move and sync yes; **title placement unresolved** |
| 4 village evening | Somewhere lived in; at least one person doing something | Partly — the villagers stand rather than act |
| 5 home and the boy | The cottage with him small on the cliff; the only shot not looking out to sea | Yes |
| 6 our protagonist | A boy alone watching the sun go down, on his own sightline | Yes, but the lamp post splits the frame |
| 7 stillness, close | His face on the global peak | Composition and timing yes; **the face does very little** |
| 8 the twin arrives | Someone comes; sun in frame | Best of a dozen tries; **not the over-the-shoulder the brief asks for** |
| 9 together | Two faces finding each other and looking away; nothing said | Eyeline and pacing yes; **performance no — the weakest shot in the film** |
| 10 the evening bell | A gentle summons | **No** — the bell is an untextured cone |
| 11 the beacon awaits | Rhymes with the opening image; resolution | **No** — enters +0.54 s late, grade too bright |
| 12 time to go | Both stand; control passes cleanly | Yes — but a pink blob is in frame |

## Definition of done for this pass

The pass is not about functionality. Adam set the objective:

> It is beauty, atmosphere, emotional connection and genuine cinematic artistry.

Concretely, I would call it done when: shot 9 holds two children who read as
alive rather than posed; shots 1, 2, 3 and 11 sit beside their paintings without
looking washed; no single frame contains a visible defect; every cut including
the bell lands within 0.1 s; and somebody has actually watched the thing play
with its music from beginning to end.

None of those five is true today.
