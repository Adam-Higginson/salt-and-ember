# The opening cinematic: where it got to overnight

Written through the night of 11–12 December 2026 and finished before 07:30.
This is the honest account. Anything below marked **not verified** was built but
not seen working; treat it as a draft, not a finished thing.

The production backlog and the reasoning behind every timing are in
`production.md` beside this file. The brief you wrote is kept verbatim in
`brief.md`, because this session was compacted twice and needed to reread it.

## 1. How to watch it

The quickest way, in the editor:

1. Open `scenes/prototype/intro/home_waters.tscn`.
2. Go to the **Story** tab, pick the moment **Home: opening cinematic (draft)**
   and play it. It runs about two and a half minutes and hands you the island
   at the end.

To jump to one shot, open `data/dialogue/opening_cinematic.dlg` in the Script
panel, put the cursor in a section and use **Play this section**. The music
cannot be started part-way through a track, so a single section plays silent
and holds each shot for the fallback time written on its `@sync` line. That is
expected, not a fault.

To get the pictures out of it without watching, there is a tool:

```
C:/Godot/godot.exe --path . res://tools/cinematic/film.tscn -- \
    --scene res://scenes/prototype/intro/home_waters.tscn \
    --beat res://data/beats/opening_cinematic.tres \
    --size 1280x720 --log-cuts \
    --at "6,16,24,30,36,42,46,50,54,58,62,67,72,79,84,90,94,99,103,108,112,117,121,126,130,134,139,143" \
    --out <a folder outside the repo>
```

then

```
python tools/cinematic/contact_sheet.py <that folder> <out.png> \
    --cue tools/cinematic/cues.txt
```

`--log-cuts` prints which second of the music each cut lands on, which is how
the timing in this document was checked.

## 2. What is in it

Thirteen shots, in order: the beacon at sunset; the colossal chain running away
over the water; the island revealed as the camera rises, with the game's name
over it; the small details of home; the village on the hill; you on the grass
with the whole sunset in front of you; a close moment of stillness; your twin
coming down the path; the two of you together, teasing; the evening bell; the
beacon far out, waiting; your twin standing and calling you on; and then the
camera glides back into yours and the island is yours to walk around.

The whole of it is built out of the Director workspace you already have:
cameras in a group, marks, a `.dlg` script, and timeline clips. No part of the
opening is written into a script of its own, and nothing new was built to hold
it except one cue, `@sync`, which is explained in section 5.

## 3. Where each shot lives, and how to change it

Everything is in `scenes/prototype/intro/home_waters.tscn` and
`data/dialogue/opening_cinematic.dlg`. Nothing about the opening is hard-coded
in a script: the Director workspace you already have is the whole of it.

- **The shots** are `Camera3D` nodes under `Shots`, each in the group `shots`,
  each with a line in its Inspector saying which shot it is. Move one in the
  viewport and the cinematic uses the new framing next time it plays. To add
  one, put a camera in the group and name it; `@shot <its_name_in_snake_case>`
  picks it up.
  **Four of them are driven by a clip and will ignore where you put them:**
  `SunsetLowAndWide`, `ChainLow`, `IslandReveal` and `TwinSeatWide`. Each has a
  timeline clip that moves it, and the clip's keys win. Change those in the
  Animation panel instead. Each clip ends on the camera's own authored
  position, so what you see in the Inspector is where that shot settles.
- **The marks** are `Marker3D` nodes under `CinematicMarks`, in group `marks`.
  `cine_seat` and `cine_seat_twin` are the two places on the grass, `cine_path`
  is where your twin starts walking from, `cine_stand` is where they arrive.
  A mark's blue arrow (−Z) is the way the person faces.
- **The timing** is `data/dialogue/opening_cinematic.dlg`. Every `@wait` is a
  musical cut and the comment above it says which second of the track it is.
- **The camera moves and the title** are timeline clips on the `Moves`
  AnimationPlayer: `sunset_push_in`, `island_reveal_rise`, `chain_drift`,
  `seat_drift` and `opening_title`. Open one in the Animation panel to change
  how far or how slowly it goes.
- **The title lettering** is `Screen/OpeningTitle`. It rests invisible; the
  `opening_title` clip fades it up, holds it and takes it away. Move or resize
  its `Name` child to move the words.

## 4. The cue sheet

Seconds into `piano_intro`. The recording opens with 2.75 s of silence, so the
first shot starts at 2.75, not at 0. Every one of these is a measured phrase
end or a strong onset in the recording, not a round number picked by eye.

| # | Shot | In | Out | Length |
|---|---|---|---|---|
| 1 | Beacon at sunset | 2.75 | 21.25 | 18.50 |
| 2 | The colossal chain | 21.25 | 34.70 | 13.45 |
| 3 | Island reveal, and the title | 34.70 | 54.45 | 19.75 |
| 4 | Details of home | 54.45 | 64.00 | 9.55 |
| 5 | Island life | 64.00 | 77.75 | 13.75 |
| 6 | Our protagonist | 77.75 | 89.00 | 11.25 |
| 7 | A moment of stillness | 89.00 | 100.35 | 11.35 |
| 8 | The twin arrives | 100.35 | 110.25 | 9.90 |
| 9 | Together | 110.25 | 123.60 | 13.35 |
| 10 | The evening bell | 123.60 | 128.55 | 4.95 |
| 11 | The beacon awaits | 128.55 | 133.00 | 4.45 |
| 12 | Time to go | 133.00 | 137.50 | 4.50 |
| 13 | Gameplay begins | 137.50 | - | - |

The title begins to appear at 41.0 and takes 3.2 seconds, so it is fully up on
the first climax at **44.2 s**. It holds until 50 and is gone by 54, just before
the cut. The two bigger peaks, at 90.1 and 113.6, were deliberately left to you
and your twin rather than given to a logo.

## 5. What is placeholder, and what is wrong with it

TO BE FILLED IN

## 6. Pull requests and what was merged

TO BE FILLED IN

## 7. Updating your own workspace safely

**Nothing was written to `C:\\Godot\\Projects\\salt-and-ember-studio`.** It was
read once, at 23:30 on 11 December, and not touched again.

What was found there, so that you know what to expect:

- Nothing uncommitted: you had saved and checkpointed.
- It is **behind `origin/main`**, so you will need `.\studio get-updates`
  before anything here reaches you.
- It carries two unpublished edits of your own, and **neither was touched**, on
  purpose, to keep the clash small:
  - `data/art/evening/0_sunset.tres` has a mauve `sky:horizon_color`
    (`Color(1, 0.734, 0.969, 1)`) where `main` still has gold.
  - `data/terrain/home_island/assets.tres` gains a backlit
    `StandardMaterial3D` for the vegetation.
  Both look deliberate and both are yours to publish when you want to. The
  cinematic was composed under `main`'s gold horizon; if you publish the mauve
  one, shot 1 and shot 3 will want another look.
- `scenes/prototype/intro/home_waters.tscn` **is** touched by this work and
  could not be avoided: the shot cameras, the marks and the title all live in
  it. Every edit to it is additive - new nodes, new sub-resources, nothing
  removed or re-pointed - so the update should merge, but it is the one file to
  watch when you run `get-updates`.

Leave the files this work published alone until after the update, or the update
may report a clash on them.

## 8. What I would do next

TO BE FILLED IN
