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

Layer names a zone can duck or muffle: a bed layer's node name (`JettyWaves`, `HullWaves`, `OpenSwell`, `Wind`, `Gulls`, `DistantGulls`, `ChainCreak`, `BuoyBell`, `CottageLife`), the home stream's `Waterfalls` and `Stream` (duck only), a layer's own `layer` tag, or a group: `"sea"`, `"wind"`, `"gulls"`, `"village"`, `"island"` (all of them).

Children of a zone:
- **`ZoneLoop`** (`AudioStreamPlayer`, script `scripts/sound_bed/zone_loop.gd`): a looping layer heard only in the zone, fading with its weight. `recording`, `max_db`, `follows_wind`, `wind_floor`, `survives_silence` (for the zone's own room tone), `pitch`. No recording: silent.
- **`BedShot`** (`Node`, script `scripts/sound_bed/bed_shot.gd`) with `zone` set to this zone: an occasional sound that plays only while the zone is active, `around_listener = true` places it 3D at a random bearing and distance `ring` (metres) round the listener. `recordings`, `min_gap`, `max_gap`, `volume_db`, `pitch_spread`, `lift`.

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
