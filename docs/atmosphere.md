# Atmosphere building blocks (shrine wood, #631)

Three scenes a builder places and tunes from a `.tscn`, all under
`scenes/atmosphere/`. Each is a single node with a script; set its exported
properties in the scene file. `scenes/atmosphere/demo_wood.tscn` uses all three:
copy its node lines.

All three draw their things at run time and never save them into the scene, so a
builder only writes the one node and its properties. They also work in the editor
(`@tool`). Don't scale these nodes: use their size properties.

## WarmHaze: a local warm, glowing haze

`res://scenes/atmosphere/warm_haze.tscn`, node type `MeshInstance3D` (script
`WarmHaze`). The node's position is the **middle of the haze box**; it can be
turned (yaw) but not scaled. It needs nothing from the environment (no
volumetric fog); trees and ground in front of it hide it correctly; it thins to
nothing at its sides, top and ends, so it has no visible edge. Default colour is
pearl-grey with a faint green-gold and it glows slightly, so it reads warm next to
the chapter's cold flat grey fog.

| property | meaning | default |
|---|---|---|
| `extents` | half the box size (x, y, z), metres | `Vector3(12, 4, 12)` |
| `color` | haze colour | `Color(0.93, 0.9, 0.76, 1)` |
| `density` | haze per metre of view ray, in the middle (0.02 thin veil, 0.08 heavy) | `0.045` |
| `edge_falloff` | metres in from a face to reach full thickness | `5.0` |
| `height_falloff` | 0 even at all heights, 1 thick low and none at the top | `0.5` |
| `luminosity` | above 1 it glows brighter than white | `1.2` |
| `max_opacity` | most it can hide what is behind, 0 to 1 | `0.8` |

```
[ext_resource type="PackedScene" path="res://scenes/atmosphere/warm_haze.tscn" id="haze"]

[node name="Haze" parent="." instance=ExtResource("haze")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3.5, -10)
extents = Vector3(24, 3.5, 22)
density = 0.05
color = Color(0.93, 0.9, 0.76, 1)
edge_falloff = 6.0
```

Tip: use several boxes (one wide and low, one over the clearing) rather than one
huge one; keep each box's thickest part where you want light to pool.

## Fireflies: a placeable swarm

`res://scenes/atmosphere/fireflies.tscn`, node type `MultiMeshInstance3D`
(script `Fireflies`). They are spread over a rectangle centred on the node (turned
with it), hang in a height band above the ground, wander in slow loops and blink.
Where the island has terrain (a `Terrain3D` in group `ground`) the band is metres
**above the ground**; without terrain it is above the node.

| property | meaning | default |
|---|---|---|
| `count` | how many | `40` |
| `area` | `Vector2` size (x, z) of the rectangle, metres | `Vector2(20, 20)` |
| `height_band` | `Vector2` lowest and highest, metres above ground | `Vector2(0.4, 1.8)` |
| `color` | glow colour | `Color(1, 0.82, 0.4, 1)` |
| `glow_size` | size of each glow, metres | `0.25` |
| `wander` | how far each wanders from its spot, metres | `0.7` |
| `dusk` | 1 glowing, 0 gone (hidden below 0.02) | `1.0` |
| `seed_value` | same seed, same swarm | `631` |
| `follow_ground` | hang over terrain where there is some | `true` |

**Rhythm (#644)** - all off by default, so an existing swarm is unchanged. Still one
MultiMesh and no lights.

| Property | What it does | Default |
|---|---|---|
| `group_size` | `Vector2i` fewest and most in a loose group (3 to 7 reads right); `(1, 1)` leaves each alone | `(1, 1)` |
| `group_radius` | how far from its group's middle a member rests, metres | `1.2` |
| `blink_cycle` | `Vector2` shortest and longest blink in seconds (2 to 5); each firefly gets its own, so they never beat together. `(0, 0)` keeps the old slow pulse | `(0, 0)` |
| `rising` | share (0 to 1) that now and then drift up into the canopy, fading in and out as they climb | `0.0` |
| `rise_height`, `rise_time` | how high a riser climbs (metres) and how long it takes (seconds) | `6.0`, `16.0` |
| `halo_sharpness` | 0 is the soft round glow; towards 1, a small bright core with a tight halo | `0.0` |
| `thicken` | 0 spreads evenly; towards 1 they gather on the swarm's +X side (turn the node so +X faces the clearing, or place several swarms) | `0.0` |

For small yellow-green cores in loose groups: `color = Color(0.75, 0.95, 0.3, 1)`,
`glow_size = 0.12`, `halo_sharpness = 0.8`, `group_size = Vector2i(3, 7)`,
`blink_cycle = Vector2(2, 5)`, `rising = 0.15`, `height_band = Vector2(0.25, 1.2)`.

```
[node name="Fireflies" parent="." instance=ExtResource("flies")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2, 0, -14)
count = 60
area = Vector2(16, 10)
height_band = Vector2(0.3, 1.6)
color = Color(0.85, 1, 0.5, 1)
```

## TreePlanter: a wood from a list

`res://scenes/atmosphere/tree_planter.tscn`, node type `Node3D` (script
`TreePlanter`). Give it a list of placements; it plants them as a few
`MultiMeshInstance3D`s (one per kind per square of ground) and gives every trunk a
solid column on the same layer as `IslandPiece`'s (the player collides, the camera
does not). 150 trees cost a few dozen draws.

A placement is a dictionary:

```
{"tree": "common_tree_1", "pos": Vector3(4, 0, -7), "yaw": 130.0, "scale": 1.2}
```

- `tree`: a scene name in `res://scenes/props/home/nature/` (`common_tree_1`,
  `common_tree_3`, `common_tree_5`, `twisted_tree_1` to `twisted_tree_5`), or a full `res://` path. Rocks and cliffs aren't planted here.
- `pos`: in the planter's space. With `snap_to_ground` and island terrain present,
  y is replaced by the ground height.
- `yaw`: degrees (optional, 0). `scale`: uniform (optional, 1).

| property | meaning | default |
|---|---|---|
| `placements` | the list above (`Array[Dictionary]`) | empty |
| `snap_to_ground` | stand each on the island ground | `true` |
| `draw_distance` | squares further than this from the camera are not drawn (0 = always) | `0.0` |
| `cell_size` | side of a drawn square of ground, metres | `24.0` |
| `solid_trunks` | trunks are solid | `true` |
| `casts_shadow` | trees cast shadows | `true` |

```
[node name="Wood" parent="." instance=ExtResource("planter")]
draw_distance = 70.0
placements = [{"tree": "common_tree_1", "pos": Vector3(4, 0, -7), "yaw": 130.0, "scale": 1.2}, {"tree": "twisted_tree_2", "pos": Vector3(9, 0, -3), "yaw": 20.0, "scale": 1.0}]
```

From code: `planter.problems()` lists unknown tree names (one line each), and
`planter.planted_count()` says how many went in. Unknown names are skipped, not
fatal. Without the art (CI) plain stand-in trees are drawn, the same size and
with the same trunks.

The planter is also in group `sight_occluders` and answers
`occluders_across(from, to)` (world points): the trees whose crowns a line passes
through, so the sightline check (`docs/sightline.md`) can name a tree as what hides
the shrine. Crowns are estimated as ellipsoids, not exact.
