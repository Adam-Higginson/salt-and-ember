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
| `tripo/summit_spyglass/model.glb` | Already there | Plain tubes on three legs |
| `meshy/bench/model/model.glb` | Already there | A plain box |

The signal lamp came from Tripo Studio (text to model, HD v3.5) and was cut from 110,000 to
14,000 triangles. `Marks/CapPeg` is ready for `tripo/watch_cap/model.glb`, set down as it is.
