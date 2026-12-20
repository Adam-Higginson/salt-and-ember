# Sightline check and render loop (#632)

For building a place like the shrine wood and seeing the result each round.

## 1. Mark the target and the viewpoints in the scene

Two kinds of marker node (each a `Node3D` with a script), written into the `.tscn`:

**SightTarget** (`res://scripts/sightline/sight_target.gd`): what must be seen or hidden.

| property | meaning | default |
|---|---|---|
| `centre` | middle of the box, relative to the node | `Vector3(0, 0.8, 0)` |
| `half_extents` | half the box size (x, y, z), turned with the node | `Vector3(0.6, 0.8, 0.6)` |
| `own_bodies` | `NodePath` to the node holding the target's own collider, so it never hides itself (empty: this node's children) | empty |
| `hidden_below` | under this share of the box in view it is "hidden" | `0.1` |
| `visible_from` | from this share up it is "visible" (between: "partly") | `0.5` |
| `samples` | points per side through the box (3 gives 27) | `3` |

**SightViewpoint** (`res://scripts/sightline/sight_viewpoint.gd`): a named place a player's eyes can be. The node's name is its name in reports.

| property | meaning | default |
|---|---|---|
| `eye_height` | metres from the feet to the eyes | `1.6` |
| `expect` | `"any"` (just report), `"visible"` or `"hidden"`: what the design needs | `"any"` |
| `target_name` | the one target the expectation is about (empty: all) | empty |
| `snap_to_ground` | stand on the first surface below the node | `true` |

Place the viewpoint at the player's **feet** (within 1.5 m above the ground, so a roof overhead is never taken for the floor); the eye is added.

```
[ext_resource type="Script" path="res://scripts/sightline/sight_target.gd" id="t"]
[ext_resource type="Script" path="res://scripts/sightline/sight_viewpoint.gd" id="v"]

[node name="ShrineTarget" type="Node3D" parent="Wood"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 31.0, 22.4, -18.0)
script = ExtResource("t")
centre = Vector3(0, 0.7, 0)
half_extents = Vector3(0.6, 0.7, 0.6)
own_bodies = NodePath("../ShrineStone")

[node name="HideoutDeck" type="Node3D" parent="Wood"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 40.0, 22.4, -6.0)
script = ExtResource("v")
expect = "hidden"
```

What counts as in the way: any collision body on the line (not the player or other characters), and any node in group `sight_occluders` that answers `occluders_across(from, to)`. `TreePlanter` is one: its trees' crowns (estimated as ellipsoids) hide the target even though leaves have no collider. This is an estimate by lines; the pictures from each viewpoint (below) are the proof.

## 2. The command

```
C:\Godot\godot_console.exe --headless --path . -s res://tools/sightline/sightline.gd -- --scene res://path/to/scene.tscn [--json out.json] [--only-failures]
```

Prints one line per viewpoint and target, for example
`HideoutDeck -> ShrineTarget: HIDDEN (0 of 27 points, 0%)  blocked by Wood/common_tree_1#17  [expected hidden: ok]`.
Exit code 0: every expectation met; 1: one failed; 2: wrong command line or a file it can't write; 3: the scene has no markers.

## 3. In a test

```gdscript
var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
for one: Dictionary in SightlineCheck.run(world, space):
	assert_bool(one["ok"]).is_true()
```

Wait a few physics ticks after adding the scene so its bodies are in the space.
Each result has `viewpoint`, `target`, `eye`, `seen`, `of`, `share`, `verdict`, `expect`, `ok`, `blocked_by`.

## 4. The render loop

One command: run the builder, import, check the sightlines, render views, write one labelled sheet.

```
py tools/render_loop/render_loop.py --scene res://scenes/prototype/intro/home_waters.tscn --out C:/somewhere/outside/the/repo --builder tools/wood/build_wood.py --views C:/somewhere/views.json
```

- `--builder` (optional): a Python script run unchanged from the repo root; `--builder-arg X` passes it arguments (repeat).
- `--views` (optional): JSON list of `{"name": "risky_gap", "position": [x, y, z], "look_at": [x, y, z], "fov": 60}`.
- `--camera-views A,B` (optional): names of cameras or markers already in the scene. With no views at all the scene's own camera is used.
- Every `SightViewpoint` also gets a picture from its eyes towards the target, named `from_<Viewpoint>`, captioned with its verdict and whether the expectation was met (red when failed).
- `--out` must be outside the repo. It gets `sheet.png` (the one picture to send), `sightline.json` and `generated_views.json`.
- Exit code 1 if a step failed or an expectation was not met; the sheet is still written. Needs a display (it is not headless).
