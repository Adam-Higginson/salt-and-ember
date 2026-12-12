# The opening cinematic: where it got to overnight

Written through the night of 11–12 December 2026 and finished before 07:30.
This is the honest account. Anything below marked **not verified** was built but
not seen working; treat it as a draft, not a finished thing.

The production backlog and the reasoning behind every timing are in
`production.md` beside this file. The brief you wrote is kept verbatim in
`brief.md`, because this session was compacted twice and needed to reread it.

## 1. How to watch it

TO BE FILLED IN

## 2. What is in it

TO BE FILLED IN

## 3. Where each shot lives, and how to change it

Everything is in `scenes/prototype/intro/home_waters.tscn` and
`data/dialogue/opening_cinematic.dlg`. Nothing about the opening is hard-coded
in a script: the Director workspace you already have is the whole of it.

- **The shots** are `Camera3D` nodes under `Shots`, each in the group `shots`,
  each with a line in its Inspector saying which shot it is. Move one in the
  viewport and the cinematic uses the new framing next time it plays. To add
  one, put a camera in the group and name it; `@shot <its_name_in_snake_case>`
  picks it up.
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

TO BE FILLED IN

## 5. What is placeholder, and what is wrong with it

TO BE FILLED IN

## 6. Pull requests and what was merged

TO BE FILLED IN

## 7. Updating your own workspace safely

TO BE FILLED IN

## 8. What I would do next

TO BE FILLED IN
