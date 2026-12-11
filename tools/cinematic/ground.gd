extends SceneTree
## Where the ground is, and what is standing on it, at any spot in a scene.
##
## Composing a shot means knowing the height of the land under the camera and
## whether a wall is in the way. Guessing costs a whole render each time; this
## answers in one run, with no editor.
##
## Usage (Git Bash; everything after the lone "--" is this tool's):
##   C:\Godot\godot.exe --path . \
##       -s res://tools/cinematic/ground.gd -- \
##       --scene res://scenes/prototype/intro/home_waters.tscn \
##       --points "39,18; 37.5,15.5; 34,10"
##
## Options:
##   --scene <res:// path>   the scene to load (required)
##   --points "x,z; x,z"     the spots to ask about (required)
##   --settle <ticks>        physics ticks before asking (default 90)
##
## For each spot it prints the height of whatever is on top there and what that
## thing is, so a camera put at that height plus its own is standing on the land
## and not inside a cottage.

const EXIT_USAGE: int = 2
## How far up a ray starts, and how far below sea level it gives up.
const FROM_ABOVE: float = 400.0
const TO_BELOW: float = -60.0


func _initialize() -> void:
	var scene_path: String = ""
	var points_text: String = ""
	var settle: int = 90
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		match args[i]:
			"--scene":
				i += 1
				scene_path = args[i] if i < args.size() else ""
			"--points":
				i += 1
				points_text = args[i] if i < args.size() else ""
			"--settle":
				i += 1
				settle = int(args[i]) if i < args.size() else settle
		i += 1
	if scene_path == "" or points_text == "":
		push_error("ground.gd: --scene and --points are both needed.")
		quit(EXIT_USAGE)
		return
	_look(scene_path, _read_points(points_text), settle)


## The spots in [param text], written "x,z; x,z".
func _read_points(text: String) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for piece: String in text.split(";", false):
		var pair: PackedStringArray = piece.split(",", false)
		if pair.size() == 2:
			spots.append(Vector2(pair[0].to_float(), pair[1].to_float()))
	return spots


func _look(scene_path: String, spots: Array[Vector2], settle: int) -> void:
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("ground.gd: couldn't load %s" % scene_path)
		quit(EXIT_USAGE)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for tick: int in settle:
		await process_frame
	var space: PhysicsDirectSpaceState3D = (scene as Node3D).get_world_3d().direct_space_state
	for spot: Vector2 in spots:
		print(_line_for(space, spot))
	quit(0)


## One line saying what is on top at [param spot].
func _line_for(space: PhysicsDirectSpaceState3D, spot: Vector2) -> String:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(spot.x, FROM_ABOVE, spot.y), Vector3(spot.x, TO_BELOW, spot.y))
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return "%7.2f, %7.2f   open water (nothing to stand on)" % [spot.x, spot.y]
	var what: Node = hit["collider"]
	var named: String = what.name if what != null else "?"
	if what != null and what.owner != null:
		named = "%s (in %s)" % [named, what.owner.name]
	var where: Vector3 = hit["position"]
	return "%7.2f, %7.2f   ground at y=%6.2f   %s" % [spot.x, spot.y, where.y, named]
