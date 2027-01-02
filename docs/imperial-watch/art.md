# The watch house: its art

The house and its furniture are ours: `tools/props/watch_house.py` models and paints them into
`assets/placeholder/watch_house/`, and `tools/props/watch_flag.py` paints the flag. Rebuild one
part with

    blender -b --factory-startup -P tools/props/watch_house.py -- assets/placeholder/watch_house roof

## Approved and pending

| Art | Where it stands |
|---|---|
| The house, with a cabin for Sarr and a bunk room | Adam approved the drawing, 1 January 2027 |
| The three uniforms, faces and builds | Made from the pictures in Adam's brief; Adam approved the finished models from in-game pictures, 2 January 2027 |
| The clips | Accepted as they are by Adam for the merge, 2 January 2027. Bram's `Sleep_Up`, the one the reviewer held out on, was made again from a Kimodo take; the reviewer passed it and Adam approved it the same day |
| The house, its furniture and the work props | The art reviewer would ship them; Adam hasn't said |

## Private art it uses

Kept in the private library under `assets/third_party/`, never committed here.

| File | New? | Without it |
|---|---|---|
| `tripo/watch_signal_lamp/watch_signal_lamp.glb` and its `.model.json` | New, backed up | A plain column and drum; the lens, beam and flashes still work |
| `elevenlabs/watch/shutter_1.ogg` to `shutter_3.ogg` | New, backed up | The lamp flashes in silence |
| `elevenlabs/watch/flag.ogg` | New, backed up | The flag is silent |
| `tripo/watch_cap/model.glb` | New, backed up | A plain blue crown on the peg |
| `kimodo/watch/bram_sleep_up_take.bvh` | New, backed up | Only needed to rebuild Bram's `Sleep_Up` clip; the game never reads it |
| `tripo/summit_spyglass/model.glb` | Already there | Plain tubes on three legs |
| `meshy/bench/model/model.glb` | Already there | A plain box |

The signal lamp came from Tripo Studio (text to model, HD v3.5) and was cut from 110,000 to
14,000 triangles. The cap on the peg by the door is the node `Marks/CapPeg/Cap`; `OfficersCap`
hides it while Sarr has it with them.

## The three people

Everything here is private and new, and is backed up in the private art library: `tripo/watch_commander/`, `tripo/watch_veteran/`,
`tripo/watch_recruit/`, `tripo/watch_satchel/`, `characters/watch*/` (the rigged bodies, and every clip in
`characters/watch/clips/`).

The clips, one `.glb` each with its `.import` beside it. All are made by `tools/anim/watch_*.py`, so they can be
made again from the bodies.

| Folder | Clips (`_Down` and `_Up` are the ways in and out) |
|---|---|
| `clips/bram/`, `clips/sarr/`, `clips/wilf/` | `Report`, `Receive`, `Salute`; `Sitting_Enter`, `_Idle`, `_Talking`, `_Exit`; and with `_Down` and `_Up`: `Sitting_Eat`, `Sitting_Drink`, `Write`, `Sleep`, `Warm_Hands`, `Stir_Pot`, `Spyglass`, `Telescope`, `Rail_Lean`, `Lamp_Signal`, `Lamp_Oil`, `Carry_Crate` |
| `clips/bram/` as well | `Flag_Signal`, `Mend_Net_Seated` and `Bench_Drink` (a mug where there is no table: in his hand throughout), each with `_Down` and `_Up` |
| `clips/sarr/` as well | `Walk`, `Check_Compass`, `Idle_Cap`, `Walk_Cap`, `Cap_Take`, `Cap_Hang`, and `Read_Letter` with `_Down` and `_Up` |
| `clips/wilf/` as well | `Tug_Jacket`, and `Flag_Signal` with `_Down` and `_Up` |

What the clips need of the house and the day:

- **The handover:** the two stand 0.96 m apart, facing, and `Report` (the giver) and `Receive` (the taker) start
  on the same frame. The log changes hands at 3.12 s, in the prop sets; nothing else has to happen.
  The giver's log stays in sight until 3.16 s, so the two overlap and it never blinks out between hands.
- **Bunks:** the mattress is .46 m up and its middle 0.7 m behind where they stand. Bram gets in with the pillow on
  his right, Sarr and Wilf with it on their left (`way()` in `watch_bunk.py`).
- **Sarr's coat** has four bones of its own (`LeftSkirt`, `LeftSkirtLow` and the right ones), which lie still until they
  go to bed: then `Sleep` lays the skirt down on their legs. The body and the clips go together, so back up both.
- **The mug** is the hand's only once the fingers have closed on it, so it lies where the first moment of
  `Sitting_Drink` has it.
- **Sarr's cap** is drawn 1.12 times its modelled size, in the hand and on the peg alike (`OfficersCap.SIZE`).

## What they work with

Ours and committed, in `assets/placeholder/watch_props/`, modelled by `tools/props/watch_props.py`.
Which clip has which thing, where and when, is measured from the clips:

1. `tools/anim/watch_*.py` make the clips, and note the seats in `tools/anim/watch_things.json`.
2. `py tools/quiet/godot.py --path . --quit-after 900 res://tools/anim/watch_things.tscn` writes
   `data/characters/props/watch_<who>.tres`, and the shape of each sleeper to `tools/props/watch_sleepers.json`.
3. `watch_house.py` drapes each `blanket_<who>` over that shape. Run it after changing how they sleep.
