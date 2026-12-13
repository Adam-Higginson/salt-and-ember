extends SceneTree
## What is actually inside a camera's frame, and where in it.
##
## A render tells you a shot is wrong; it doesn't tell you what the thing in
## front of the face is called. This walks the scene and prints everything
## inside the camera's frustum with its angle from the middle of the frame, so
## a prop behind someone's head can be named and moved or hidden.
##
## It reads the scene as it is saved. Anything a cutscene moves at run time
## (people on a mark, the lantern spirit) is listed where the scene puts it,
## not where a cue will put it.
##
## Usage (Git Bash; everything after the lone "--" is this tool's):
##   C:\Godot\godot.exe --path . \
##       -s res://tools/cinematic/in_shot.gd -- \
##       --scene res://scenes/prototype/intro/home_waters.tscn \
##       --camera FaceClose
##
## Options:
##   --scene <res:// path>   the scene to read (required)
##   --camera <node name>    a Camera3D in it, by name (required)
##   --from "x,y,z"          stand the camera here instead, keeping its aim,
##                           to try the start of a clip that moves it
##   --aspect <w/h>          the frame's shape (default 1.7778, 16:9)
##   --far <metres>          ignore anything further than this (default 40)
##
## Each line is the angle across and up from the middle of the frame, the
## distance, the node's path and its position. Half the frame's width and
## height are printed first: a thing is in shot when both its angles are
## smaller than those.

const EXIT_USAGE: int = 2
## How deep a node path is printed, counting back from the node itself.
const PATH_DEPTH: int = 4


func _initialize() -> void:
	var scene_path: String = ""
	var camera_name: String = ""
	var from_text: String = ""
	var aspect: float = 1.7778
	var far: float = 40.0
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		match args[i]:
			"--scene":
				i += 1
				scene_path = args[i] if i < args.size() else ""
			"--camera":
				i += 1
				camera_name = args[i] if i < args.size() else ""
			"--from":
				i += 1
				from_text = args[i] if i < args.size() else ""
			"--aspect":
				i += 1
				aspect = args[i].to_float() if i < args.size() else aspect
			"--far":
				i += 1
				far = args[i].to_float() if i < args.size() else far
		i += 1
	if scene_path == "" or camera_name == "":
		push_error("in_shot.gd: --scene and --camera are both needed.")
		quit(EXIT_USAGE)
		return
	_look(scene_path, camera_name, from_text, aspect, far)


func _look(scene_path: String, camera_name: String, from_text: String,
		aspect: float, far: float) -> void:
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("in_shot.gd: couldn't load %s" % scene_path)
		quit(EXIT_USAGE)
		return
	var scene: Node = packed.instantiate()
	var places: Dictionary[Node, Transform3D] = {}
	_measure(scene, Transform3D.IDENTITY, places)
	var camera: Camera3D = _camera_called(places, camera_name)
	if camera == null:
		push_error("in_shot.gd: no Camera3D called '%s' in %s" % [camera_name, scene_path])
		quit(EXIT_USAGE)
		return
	var at: Transform3D = places[camera]
	if from_text != "":
		at.origin = _read_point(from_text, at.origin)
	var half_up: float = deg_to_rad(camera.fov) / 2.0
	var half_across: float = atan(aspect * tan(half_up))
	print("frame half-angles: across %.1f, up %.1f (fov %.1f, aspect %.4f)"
			% [rad_to_deg(half_across), rad_to_deg(half_up), camera.fov, aspect])
	print("camera at (%.2f, %.2f, %.2f)" % [at.origin.x, at.origin.y, at.origin.z])
	for line: String in _lines_for(places, at, half_across, half_up, far):
		print(line)
	quit(0)


## Every node's place in the world, worked out by hand: a scene that was only
## instantiated has no tree to ask.
func _measure(node: Node, parent_at: Transform3D, places: Dictionary[Node, Transform3D]) -> void:
	var here: Transform3D = parent_at
	var spatial: Node3D = node as Node3D
	if spatial != null:
		here = parent_at * spatial.transform
		places[node] = here
	for child: Node in node.get_children():
		_measure(child, here, places)


func _camera_called(places: Dictionary[Node, Transform3D], wanted: String) -> Camera3D:
	for node: Node in places:
		var camera: Camera3D = node as Camera3D
		if camera != null and String(camera.name) == wanted:
			return camera
	return null


## One line per thing in shot, nearest first.
func _lines_for(places: Dictionary[Node, Transform3D], at: Transform3D,
		half_across: float, half_up: float, far: float) -> Array[String]:
	var found: Array[Vector2] = []
	var text: Dictionary[int, String] = {}
	for node: Node in places:
		if node is Camera3D or node is Marker3D:
			continue
		var where: Vector3 = places[node].origin
		var seen: Vector3 = at.basis.inverse() * (where - at.origin)
		var ahead: float = -seen.z
		if ahead <= 0.05 or ahead > far:
			continue
		var across: float = atan2(seen.x, ahead)
		var up: float = atan2(seen.y, ahead)
		if absf(across) > half_across or absf(up) > half_up:
			continue
		found.append(Vector2(ahead, float(found.size())))
		text[found.size() - 1] = ("  across %6.1f  up %6.1f  %5.2f m  %-44s (%.2f, %.2f, %.2f)"
				% [rad_to_deg(across), rad_to_deg(up), ahead, _path_of(node),
				where.x, where.y, where.z])
	found.sort()
	var lines: Array[String] = []
	for pair: Vector2 in found:
		lines.append(text[int(pair.y)])
	return lines


func _path_of(node: Node) -> String:
	var bits: PackedStringArray = []
	var at: Node = node
	while at != null and bits.size() < PATH_DEPTH:
		bits.insert(0, String(at.name))
		at = at.get_parent()
	return "/".join(bits)


func _read_point(text: String, fallback: Vector3) -> Vector3:
	var bits: PackedStringArray = text.split(",", false)
	if bits.size() != 3:
		return fallback
	return Vector3(bits[0].to_float(), bits[1].to_float(), bits[2].to_float())
