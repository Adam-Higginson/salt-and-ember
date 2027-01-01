# The watch house: its art

The house and its furniture are ours: `tools/props/watch_house.py` models and paints them into
`assets/placeholder/watch_house/`, and `tools/props/watch_flag.py` paints the flag. Rebuild one
part with

    blender -b --factory-startup -P tools/props/watch_house.py -- assets/placeholder/watch_house roof

## Private art it uses

Kept in the private library under `assets/third_party/`, never committed here.

| File | New? | Without it |
|---|---|---|
| `tripo/watch_signal_lamp/watch_signal_lamp.glb` and its `.model.json` | New, needs backing up | A plain column and drum; the lens, beam and flashes still work |
| `elevenlabs/watch/shutter_1.ogg` to `shutter_3.ogg` | New, needs backing up | The lamp flashes in silence |
| `elevenlabs/watch/flag.ogg` | New, needs backing up | The flag is silent |
| `tripo/watch_cap/model.glb` | New, needs backing up | A plain blue crown on the peg |
| `tripo/summit_spyglass/model.glb` | Already there | Plain tubes on three legs |
| `meshy/bench/model/model.glb` | Already there | A plain box |

The signal lamp came from Tripo Studio (text to model, HD v3.5) and was cut from 110,000 to
14,000 triangles. The cap on the peg by the door is the node `Marks/CapPeg/Cap`; `OfficersCap`
hides it while Sarr has it with them.

## The three people

Everything here is private and new, and needs backing up: `tripo/watch_commander/`, `tripo/watch_veteran/`,
`tripo/watch_recruit/`, `tripo/watch_satchel/`, `characters/watch*/` (the rigged bodies, and every clip in
`characters/watch/clips/`).

## What they work with

Ours and committed, in `assets/placeholder/watch_props/`, modelled by `tools/props/watch_props.py`.
Which clip has which thing, where and when, is measured from the clips:

1. `tools/anim/watch_*.py` make the clips, and note the seats in `tools/anim/watch_things.json`.
2. `py tools/quiet/godot.py --path . --quit-after 900 res://tools/anim/watch_things.tscn` writes
   `data/characters/props/watch_<who>.tres`, and the shape of each sleeper to `tools/props/watch_sleepers.json`.
3. `watch_house.py` drapes each `blanket_<who>` over that shape. Run it after changing how they sleep.
