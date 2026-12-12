# Storyboard — the opening cinematic

Twelve shots, then control passes to the player. About 2 minutes 20.

Every shot is named in `data/dialogue/opening_cinematic.dlg` with `@shot
<name>`, and every camera is a `Camera3D` under `Shots/` in
`scenes/prototype/intro/home_waters.tscn`, in the group `shots`. The `@shot`
name is the camera's node name in snake_case — that is how they are matched.

The reference frames below are in [baseline/shots.webp](baseline/shots.webp),
captured from a real playthrough on 12 December at the handover commit.

## Timing, intended against measured

Times are **seconds from the start of the `piano_intro` recording**, which
opens with 2.75 s of silence. Measured with `--log-cuts` on 12 December.

| # | Shot | Intended | Measured | Off by | The music it lands on |
|---|---|---|---|---|---|
| 1 | `sunset_low_and_wide` | 2.75 | 2.21 / 3.70 ※ | — | Fade up on the first note |
| 2 | `chain_low` | 21.25 | 21.27 | +0.02 | A phrase end, then the breath at 24 s |
| 3 | `island_reveal` + **title** | 34.70 | 34.74 | +0.04 | Into the build; title full on the 44.2 s climax |
| 4 | `village_evening` | 54.45 | 54.45 | 0.00 | Phrase end |
| 5 | `home_and_boy` | 64.00 | 64.02 | +0.02 | Phrase end |
| 6 | `twin_seat_wide` | 77.75 | 77.77 | +0.02 | Phrase end, into the lift |
| 7 | `face_close` | 89.00 | 89.03 | +0.03 | **Global peak 90.1 s lands on his face** |
| 8 | `twin_arrives` | 100.35 | 100.36 | +0.01 | Phrase end |
| 9 | `together_two_shot` | 110.25 | 110.27 | +0.02 | Second peak 113.6; hardest onset 118.6 |
| 10 | `bell_close` | 123.60 | 123.62 | +0.02 | The last loud moment |
| 11 | `beacon_far` | 128.55 | **129.09** | **+0.54** | Resolution — **this one is wrong, see below** |
| 12 | `time_to_go` | 133.00 | 133.02 | +0.02 | The music has gone |
| — | `free` (gameplay) | 137.50 | — | — | Silence; control passes |

※ Shot 1 logs two camera positions in its first four seconds, as the shot is
entered and its push-in clip takes over. Not a defect, but worth knowing when
reading a cut log.

**The one that is wrong.** Shot 11 enters +0.54 s late, and the lateness has
grown across successive renders (+0.19, then +0.37, then +0.55). Shot 10 is the
only shot containing a `@sound` cue, and `SoundClip.load_stream()` does a
synchronous `load()` on the frame the cue fires. Fix the load, not the number.

The full music analysis — every phrase end, peak and onset, measured with a
50 ms RMS envelope and spectral-flux onset detection — is in
[production.md](production.md), and the tool that produced it is
`tools/cinematic/analyse_music.py`.

## The title

`island_reveal` carries it. The camera move begins at 34.7 s, the lettering
starts rising at about 41 s, and it is fully up on the **44.2 s climax**, which
is the first true arrival in the piece. The two larger peaks (90.1 s, 113.6 s)
are deep in the character half, where Adam's brief wants the twins and not a
logo, so they were rejected.

The lettering is `Screen/Lettering/Name` in the scene. Its vertical anchor is
**0.5** — it lies across the village. Moving it to 0.2 was tried and rendered
clearly worse (big and low across the island), so it was put back. This is an
open question for Adam, not a settled decision.

## The shots

### 1 — The beacon at sunset · `sunset_low_and_wide`
**Reference:** `../concept/opening/shot01-beacon-at-sunset.webp`
**Purpose:** The first image of the game. Establish scale, silence and evening.
**Camera:** Low and wide over the water, pushing in (`sunset_push_in`).
**Characters:** None.
**Current vs intended:** Composed and timed as intended. **The grade is too
bright and too desaturated against the painting** — this is one of the four
sea-and-sky shots that still need re-grading.

### 2 — The colossal chain · `chain_low` · fov 38
**Reference:** `../concept/opening/shot02-the-chain.webp`
**Purpose:** The island is held up by something enormous and old. Awe.
**Camera:** Low, looking up the chain's run out to sea, drifting (`chain_drift`).
**Characters:** None.
**Current vs intended:** Holds up well. Same grade caveat.

### 3 — Island reveal and the title · `island_reveal` · fov 33
**Reference:** `../concept/opening/home-from-the-water.webp`
**Purpose:** The whole island, seen at once, named. The arrival.
**Camera:** Rising wide from out over the water (`island_reveal_rise`), timed so
the move and the music's build finish together.
**Characters:** None.
**Current vs intended:** The move and the sync are right. The title's placement
across the village is unresolved (above).

### 4 — Village evening · `village_evening` · fov 38
**Reference:** `../concept/opening/shot05-village-evening.webp`
**Purpose:** Somewhere lived in. Warmth after the scale.
**Camera:** Drifting across the village (`village_drift`).
**Characters:** The gardener, placed deliberately on `cine_gardener` so the shot
has a person in it. Two more villagers stand on `cine_villager_near` and
`cine_villager_far`.
**Current vs intended:** Works. The villagers are static — they stand rather
than do anything.

### 5 — Home, and the boy on it · `home_and_boy` · fov 34, **depth of field**
**Reference:** `../concept/opening/shot04-cottage-details.webp`
**Purpose:** Your cottage, and you small on the cliff in front of it.
**Camera:** From out over the water looking back at the whole cliff top, easing
in (`cottage_push`). The sun is behind this camera, so everything is lit rather
than silhouetted. **It is the only shot in the second half not looking out to
sea**, which is what stops shots 5–12 being one camera position.
**Characters:** The boy, seated on the bench, small in frame.
**Current vs intended:** Good. An earlier version placed this camera north-east
where the cottage stood between it and the boy; it was redesigned.

### 6 — Our protagonist · `twin_seat_wide` · fov 30
**Reference:** `../concept/opening/shot06-sitting-by-the-sea.webp`
**Purpose:** A boy alone, watching the sun go down. His own sightline.
**Camera:** Behind and above him, looking along his line out to the sunset,
easing in (`seat_drift`).
**Characters:** The boy on the bench, `Sitting_Idle`, head turned to
`cine_horizon` by `@watch`.
**Current vs intended:** The bench reads, he sits on it properly, and he is
looking at the sun. **The lamp post stands between him and the sun.** It
currently reads as a framing vertical with its hanging lantern, but it is
geometrically unavoidable from behind the bench; moving the bench ~1.2 m along
`(-0.928, 0, 0.373)` would clear it.

### 7 — Stillness, close · `face_close` · fov 26, **depth of field**
**Reference:** `../concept/opening/shot07-stillness-close.webp`
**Purpose:** The emotional centre. His face, the global peak of the music.
**Camera:** Close on his face from the front quarter, sea behind.
**Characters:** The boy. `@gaze`, `@blink`, `@mood`.
**Current vs intended:** The 90.1 s peak lands on his face as intended and the
head is up. **His face does very little.** Gaze, blink and a mood are all that
is choreographed.

### 8 — The twin arrives · `twin_arrives` · fov 36
**Reference:** `../concept/opening/shot08-twin-arrives.webp`
**Purpose:** Someone comes. You are not alone here.
**Camera:** Up the path behind her, the sun ahead over the water.
**Characters:** The twin walks in from `cine_path` and sits on
`cine_lookout_twin`.
**Current vs intended:** This is the best of about a dozen framings the two
branches tried. **It is still not the over-the-shoulder the brief asks for,**
which would want the near shoulder in the foreground.

### 9 — Together · `together_two_shot` · fov 32
**Reference:** none — extrapolated from 6, 7 and 8.
**Purpose:** Two faces finding each other and looking away again. Nobody speaks.
**Camera:** Three-quarter front from their right, clear of the lamp post.
**Characters:** Both on the bench. He plays `Sitting_Idle`, she plays
`Sitting_Talking`, so they are not one body twice. She turns to him over 0.4 s,
he takes 0.8 s to come back, both smile, both linger 1.1 s turning out to sea.
**Current vs intended:** The eyeline lands and the turns are human-paced. See
[baseline/glance.webp](baseline/glance.webp). **This is the weakest shot in the
film and the one to attack first:** two static looping bodies with a neck turn
on top. Neither child shifts their weight, moves their hands, or does anything
a child on a bench does.

### 10 — The evening bell · `bell_close` · fov 26
**Reference:** none.
**Purpose:** A gentle summons. The day is ending.
**Camera:** Close on the bell up the hill.
**Characters:** The bell ringer.
**Current vs intended:** **The bell is an untextured cone.** This shot also
carries the `@sound bell` cue that makes the next cut land late.

### 11 — The beacon awaits · `beacon_far` · fov 18
**Reference:** `../concept/opening/shot01-beacon-at-sunset.webp` (same subject).
**Purpose:** Rhyme with the opening image. Resolution.
**Camera:** The longest lens in the film, from the cliff out to the beacon.
**Characters:** None in frame.
**Current vs intended:** Composes well. Enters +0.54 s late. Same grade caveat
as shots 1–3 — an independent review measured it going from 10.1% clipped
highlights to 2.4%, but mean luminance 118 → 158, i.e. corrected the wrong way.

### 12 — Time to go · `time_to_go` · fov 36
**Reference:** none.
**Purpose:** Both stand, and the player takes over.
**Camera:** From up the path, looking back at the two of them.
**Characters:** Both stand (`Sitting_Exit`), the lantern spirit returns, the HUD
comes back.
**Current vs intended:** Works. **A pink blob is visible in the grass** around
this point (t≈135).

## Marks

Every mark is a `Marker3D` in the group the cues search. Cues name them in
**snake_case**, which is how `find_marker` matches — `cine_lookout`, not
`CineLookout`. Getting this wrong fails silently with a warning.

| Mark | What it is for |
|---|---|
| `cine_lookout` | The boy's seat on the bench |
| `cine_lookout_twin` | Her seat, turned a little toward him |
| `cine_path` | Where she walks in from |
| `cine_stand` | Where they end up standing |
| `cine_horizon` | A point far out to sea at a seated child's eye level, for `@watch` |
| `cine_gardener`, `cine_villager_near`, `cine_villager_far` | The village shot's people |
