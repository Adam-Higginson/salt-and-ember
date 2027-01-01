# Woodland soundscape (#630)

Built on the home island's sound bed (`scripts/sound_bed/`, #256). Everything is placed and tuned from a scene file. No project setting or bus layout is changed: the extra buses (a layer's muffle, a place's reverb) are made at run time on first use.

## AmbienceZone: a place with its own sound

`res://scripts/sound_bed/ambience_zone.gd`, node type `Node3D` (script `AmbienceZone`). The node's position and yaw place a box (or ellipse); don't scale it. As the listener (the 3D camera) walks in, the zone blends in over `blend` metres, with no hard edge.

| property | meaning | default |
|---|---|---|
| `shape` | `0` box, `1` ellipse (round in x, z) | `0` |
| `extents` | half size (x, y, z), metres | `Vector3(10, 6, 10)` |
| `blend` | metres inside the edge to be fully in | `4.0` |
| `ducks` | layer or group name -> gain left at full weight, `{"sea": 0.35, "wind": 0.5}` | `{}` |
| `muffles` | layer or group name -> cutoff Hz at full weight, `{"sea": 900.0}` | `{}` |
| `silence` | 0..1, how close to silence everything else goes (1 leaves 4%) | `0.0` |
| `reverb` | `""`, `"meadow"`, `"wood"` or `"clearing"` | `""` |
| `priority` | higher priority's reverb wins where zones overlap | `0` |
| `enter_at` / `leave_at` | weight to count as entered / the lower weight to count as left (hysteresis, so the edge never flickers) | `0.5` / `0.3` |
| `response` | seconds the weight takes to follow the listener | `0.6` |

Layer names a zone can duck or muffle: a bed layer's node name (`JettyWaves`, `HullWaves`, `OpenSwell`, `Wind`, `Gulls`, `DistantGulls`, `ChainCreak`, `BuoyBell`, `CottageLife`, and First Voyage's `GentleWaves` and `PebbleWash`), the home stream's `Waterfalls` and `Stream` (duck only), a layer's own `layer` tag, or a group: `"sea"`, `"wind"`, `"gulls"`, `"village"`, `"island"` (all of them).

Children of a zone:
- **`ZoneLoop`** (`AudioStreamPlayer`, script `scripts/sound_bed/zone_loop.gd`): a looping layer heard only in the zone, fading with its weight. `recording`, `max_db`, `follows_wind`, `wind_floor`, `survives_silence` (for the zone's own room tone), `pitch`. No recording: silent.
- **`BedShot`** (`Node`, script `scripts/sound_bed/bed_shot.gd`) with `zone` set to this zone: an occasional sound that plays only while the zone is active, `around_listener = true` places it 3D at a random bearing and distance `ring` (metres) round the listener. `recordings`, `min_gap`, `max_gap`, `volume_db`, `pitch_spread`, `lift`.

- **`Hush`** (`scenes/wildlife/hush.tscn`): the living sounds of this place stop for a loud noise and come back slowly (#1238). Tick `living` on a `ZoneLoop`, `BedLoop` or `BedShot` that something alive makes, and say in `data/life/no_body.txt` why it has no body. A call you could walk up to is a `WildVoice` on an animal instead. The wood, the twins' bay and the meadow have one; the harbour and the heights don't, because their birds are far overhead and used to people.

A zone with `reverb` makes an `Area3D` (`ReverbArea`) that sends 3D sounds *located inside it* through its reverb bus (Godot picks a 3D sound's reverb by where the sound is, not where the listener is), and the reverb then goes on to the Ambience bus. A zone's own `BedShot` with `around_listener` is therefore kept inside the zone (`inside_point`); other spot sounds take the reverb of where they come from. The 2D loops get no reverb.

Near-silence: a zone with `silence` pulls every `BedLoop`, other zones' `ZoneLoop`s and un-zoned `BedShot`s down. The clearing's own `ZoneLoop` marked `survives_silence = true` stays, so a hummed motif later stands alone.

```
[node name="Wood" type="Node3D" parent="." groups=["ambience_zones"]]
script = ExtResource("zone")
extents = Vector3(22, 10, 26)
blend = 8.0
ducks = {"sea": 0.35, "wind": 0.45, "village": 0.2}
muffles = {"sea": 1400.0}
reverb = "wood"

[node name="WindInLeaves" type="AudioStreamPlayer" parent="Wood"]
script = ExtResource("zone_loop")
recording = "res://assets/third_party/elevenlabs/shrine_wood/wood_wind.mp3"
max_db = -14.0
follows_wind = true

[node name="Clearing" type="Node3D" parent="." groups=["ambience_zones"]]
script = ExtResource("zone")
shape = 1
extents = Vector3(6, 6, 6)
blend = 3.0
silence = 0.9
reverb = "clearing"
priority = 1
```

(The ready-made scene `scenes/audio/shrine_wood_sound.tscn` has all of this, with the recordings wired; instance it and set each zone's position and `extents`.)

## The warm shore: what each part of the island sounds like

`scenes/audio/warm_shore_sound.tscn` is added to the home island in First Voyage by `island.gd`. Open it in the editor to tune it. Its positions are the island's own.

| node | what it is |
|---|---|
| `Coast` | a `Path3D` along the water's edge. Drag its points if the land moves |
| `GentleWaves` | a `BedLoop` with `along` set to the coast: as loud as the nearest shore is close |
| `PebbleWash` | a `ShoreWash`: the same, but a 3D sound that keeps abreast of you, so the sea is on the side it should be |
| `TwinsBay`, `Harbour`, `GullsRest`, `Meadow`, `Heights` | an `AmbienceZone` each, with its own loops and calls |

- **Louder or softer:** `Max Db` on a loop, `Volume Db` on a call. How often a call comes: `Min Gap` and `Max Gap`.
- **Where a call comes from:** the markers beside it.
- **Time of day:** the `Hours` node under a sound (`SoundHours`) is when it is heard. Click it and its curve, **Through The Day**: along is the hour (0 to 24), up is how much. For a loop that is how loud, up to 1. For a call it is how often: 2 is twice as often, 0 is never. Start and end the curve at the same height, or it jumps at midnight.
- **The day as it is now:** a dawn chorus and busy gulls; cicadas once it warms up; blackbirds, swifts and gulls going home in the evening; crickets and quieter waves at night. The owls are real birds now (`docs/gdd/architecture.md`, "Animals"). Boats creak at every hour.
- **A new bird or insect** needs an `Hours` of its own, or it sings all night. Two sounds can share a curve: right-click it and *Make Unique* to change only one.
- `DayLife` passes on the time, so `SoundHours` works anywhere on the home island (the shrine wood's birds have it too). In a scene with no clock nothing changes.
- The recordings are in the private art repo (`elevenlabs/warm_shore/`, with a README of where each came from). Without them it is silent.
