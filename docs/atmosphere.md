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
| `near_fade` | `Vector2` (start, end) metres from the camera: from `start` they shrink and dim, at `end` they are gone; nothing changes beyond `start` (`(0, 0)` turns it off) | `(2.5, 0.8)` |
| `near_shrink` | how small a fading firefly gets, as a share of its size (1: only dims) | `0.25` |

Near-camera fade (#657): a firefly that passes within a metre or two of the camera used to swell into a big white blob; now it shrinks and dims smoothly to nothing, using the running camera (the editor's own view isn't faded). It works with every rhythm property above.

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

## Canopy shade: the wood's floor (#655)

A `TreePlanter` shades the ground under its crowns, so a wood stops looking
like planted trees standing in a meadow. Nothing to place: it is on by default.

- **A shade map.** Each crown paints a soft disc on a small picture over the
  wood (`CanopyShade`, one pixel per `shade_cell` metres, 0.5 by default); big old
  trees shade deeper than saplings, and overlapping crowns take the deeper one.
  `planter.shade_at(Vector2(x, z))` (world x and z) answers 0 to 1 for anything
  that wants it (the understory will), and the planter joins the group
  `canopy_shade` while it has shade to give.
- **The near grass** (`IslandGrass`, "Under trees") reads every map it finds:
  at full shade it grows `shade_thins` (0.6) fewer tufts, `shade_shortens` (0.5)
  shorter, tinted `shade_darkens` (0.6) of the way to a deep cool green. A grass
  path or clearing under trees still works: a path is still the shorter ribbon,
  a clearing still has none. Set a knob to 0 for no effect.
- **The soil** gets a moss and leaf-litter tint: one `Decal` over the wood
  (`moss_color`, `litter_color` mixed in patches by a noise, `soil_tint` 0.6 is how
  strongly it shows, 0 draws no decal). A decal rather than the terrain shader,
  so Terrain3D's own shader is untouched and the tint follows the planter's
  settings. It lands on any upward-facing surface in the wood's box (so a trunk's
  flat ledges can pick up a little).

| Property (TreePlanter, "Canopy shade") | What it does | Default |
|---|---|---|
| `shade` | crowns shade the ground (off: nothing published) | `true` |
| `shade_strength` | depth under a big old tree, 0 to 1 | `0.9` |
| `shade_reach` | how wide, as a multiple of the crown | `1.0` |
| `shade_cell` | metres a map pixel covers | `0.5` |
| `soil_tint`, `moss_color`, `litter_color` | the soil tint | `0.6`, mossy green, leaf brown |

With no trees (or `shade` off) nothing is published and the meadow is exactly as
it was. Without the art, the stand-in trees cast the same shade.

## UnderstoryPlanter: ferns, fungi, stumps and logs by rules (#656)

`res://scenes/atmosphere/understory_planter.tscn`, node type `Node3D` (script
`UnderstoryPlanter`). A builder writes a few **rules** and a handful of hand-placed
**heroes** instead of hundreds of props. It covers a rectangle (`area`, centred on
the node and turned with it), is seeded (`seed_value`: same seed, same wood), and
builds on the scene's first idle frame so it can see the trees' shade. After moving
a path or clearing, call `rebuild()`.

A rule is a dictionary:

| Key | Meaning | Default |
|---|---|---|
| `model` | the model's path, written out in full (so the build finds it) | required |
| `stand_in` | plain shape drawn when the art is missing (`standin_shrub`, `standin_rock`, ...) | `standin_shrub` |
| `density` | pieces per 100 square metres where allowed | `1.0` |
| `cluster` | `Vector2i` fewest and most pieces in a clump | `(1, 1)` |
| `radius` | how far a clump spreads from its middle, metres | `1.0` |
| `height` | `Vector2` shortest and tallest, metres (the model is scaled to it) | `(0.4, 0.8)` |
| `likes` | `"any"`; `"shade"` (where the canopy map is deep, #655); `"open"` (where it isn't); `"trunks"` (rings 0.8 to 2.6 m round the foot of planted trees) | `"any"` |
| `solid` | a box collider the player can't walk through (a log, a stump) | `false` |

Heroes: `{"model": ..., "stand_in": ..., "pos": Vector3, "yaw": degrees, "height": metres, "solid": bool}`,
placed as asked, ignoring the rules' exclusions.

Nothing is put on a `GrassPath`, in a `GrassClearing` or in `exclusions` (an
`Array[Rect2]`, x and z in the node's space). Pieces are drawn as a few
`MultiMeshInstance3D`s per model and square (`cell_size`, `draw_distance`) and are
never saved into the scene. The kit models are recoloured by `IslandModelStore`
as for the rest of the island, so the red common bush comes out olive; a model
with no kit treatment is drawn in its own colours. Missing art: the stand-in is
drawn, never an error (`problems()` lists bad rules, e.g. one with no model).

```
[node name="Understory" parent="." instance=ExtResource("under")]
area = Vector2(60, 60)
rules = [{"model": "res://assets/third_party/quaternius_stylized_nature/glTF/Fern_1.gltf", "density": 18.0, "cluster": Vector2i(3, 6), "radius": 1.4, "height": Vector2(0.5, 0.9), "likes": "shade"}]
heroes = [{"model": "res://assets/third_party/quaternius_stylized_nature/glTF/RockPath_Round_Wide.gltf", "pos": Vector3(1.5, 0, 6), "height": 0.5, "solid": true}]
```

`demo_wood.tscn` has a working example (ferns and bushes in the shade, mushrooms at
trunk feet, one solid rock).

## A pressed-grass path and a cleared footprint (#643)

Two nodes shape the near grass (`IslandGrass`) from the island scene. Add them
anywhere under the island; the grass finds them by group (`grass_modifiers`) and grows
again whenever one changes or moves.

**`GrassPath`** (`scripts/terrain/grass_path.gd`): grass that remembers being walked.
Not a built path or a ground texture.

| Property | What it does | Default |
|---|---|---|
| `points` | the polyline, in the node's space (only x and z count) | none |
| `width` | width of the pressed ribbon, metres (0.8 to 1.2 reads right) | `1.0` |
| `edge_fade` | how far beyond the ribbon the grass takes to grow back to full, metres | `0.35` |
| `ragged` | how far the edge wanders, metres, so it is never a clean line | `0.25` |
| `height_factor` | height in the middle, share of usual | `0.48` |
| `density_factor` | grass left in the middle, share of usual | `0.72` |
| `tuft_chance` | chance a tuft is left tall | `0.04` |
| `flowers` | flower multiplier (middle, edges) | `(0.3, 2.5)` |
| `pale` | how pale and cool the blades go, 0 to 1 | `0.5` |

Blades do not lean along the path: the grass shader has no lean to give.

**`GrassClearing`** (`scripts/terrain/grass_clearing.gd`): a footprint with no grass,
like the hideout deck. `half_extents` (a box, placed and turned like the node) or an
`outline` polygon (x, z in the node's space), and `margin`, how far outside it the grass
fades back.

```
[node name="ShrinePath" type="Node3D" parent="Island"]
script = ExtResource("grass_path")
points = PackedVector3Array(-20, 0, 40, -14, 0, 36, -9, 0, 38)
width = 1.0

[node name="DeckClearing" type="Node3D" parent="Island"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -30, 0, 52)
script = ExtResource("grass_clearing")
half_extents = Vector2(3.0, 2.2)
```

(`ExtResource` ids point at `res://scripts/terrain/grass_path.gd` and
`grass_clearing.gd`.) Only the grass is changed: trees, flowers growing from the
terrain's own map and the painted ground are not.

## Leaves fade near the follow camera (#635)

Foliage has no collision, so in a dense wood the follow camera (6.5 m behind the
player, 2.6 m up) can sit inside a crown. While a `FollowCamera` is the camera on
screen, leaves thin out where they would hide the player:

- inside a tube from the camera to the player (`fade_tube`, 1.8 m wide at its widest),
- and everything within `fade_near` (3 m) of the camera.

The fade is dithered and driven by distance, so it is smooth as the camera or the
player moves, it fades back when clear, and it costs nothing per tree (the shader does
it per pixel). It stops 2.5 m short of the player so the canopy over their head stays,
and leaves lower than about a metre above the player's feet are left alone (grass, low
bushes). **Trunks, branches, rocks and the ground never fade**: only leaf textures
do, so they still hide things. Stand-in trees (no art, as in CI) are not faded.

**You set up nothing.** Every tree from the island kit and every tree the tree planter
plants uses the shared leaf materials, so they fade. `FollowCamera` has three
settings: `fade_foliage` (on), `fade_tube` and `fade_near`. For a camera that is not a
`FollowCamera`, call `FoliageFade.set_view(camera_pos, focus_pos, feet_y)` each frame
and `FoliageFade.clear_view()` when done. A builder marking its own foliage uses the
island leaf shader (`shaders/island_leaf.gdshader`, set `fades`) or includes
`shaders/foliage_fade.gdshaderinc` in its own and calls `foliage_fade_drops(world_pos,
FRAGCOORD.xy)` in `fragment()`, then registers the material with
`FoliageFade.track(material)`.

To see it: `scenes/atmosphere/demo_wood.tscn` has a `FollowCam` and a `Walker`. Run
the capture tool on `FollowCam` with `--toggle FollowCam:fade_foliage` for a
before/after sheet.

Limits: the dither also thins leaves' shadows; the player's own `CameraRig` (the
spring-arm camera) is not wired to it yet, only `FollowCamera`.

## The follow camera keeps out of terrain and cliffs (#636)

`FollowCamera` casts a small sphere from the player's focus to where it wants to be.
If terrain, a cliff, a rock, a wall or a tree trunk is in the way it pulls in towards
the player (quickly, so the inside of a wall is never on screen, never closer than
`min_distance`, 1 m) and eases back out gently when clear. Leaves have no collision
and don't count (that is the fade above). The player's own body, people and anything
not on the solid layers (physics layer 1, the world, and layer 4, the island's solid
pieces) are looked through.

Settings on `FollowCamera`: `avoid_geometry` (on), `collision_mask`, `clearance`
(0.2 m), `min_distance`, `pull_in_response`, `ease_out_response`. The player's own
`CameraRig` has its own `SpringArm3D` and is unchanged: the two never run together.
To make something block the camera, put it on layer 1 or 4; to let the camera see
through it, put it on neither.
