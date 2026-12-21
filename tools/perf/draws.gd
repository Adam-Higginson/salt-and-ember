extends Node
## Counts what the home island draws (#714): objects, triangles and draw calls
## in the camera's pass and in the suns' shadow pass, the before and after for
## a change to how much is drawn. Where [code]tour.gd[/code] times frames, this
## counts, and counts don't change with how busy the machine is.
##
## It starts home_waters at a beat (free on the island, by default), stands at
## lamps spread across the island, looks north, south, east and west from
## each, and picks the views that draw the most. It draws, so run it with the
## windowed Godot, not --headless:
##
##   C:/Godot/godot_console.exe --path . res://tools/perf/draws.tscn
##
## Options:
##   --beat <res://>     the BeatPreset to start at (home_ashore by default)
##   --size <WxH>        the window size (1440x810 by default)
##   --scale <x>         the 3D render scale (1.5 by default)
##   --views <n>         how many of the heaviest views to count (6 by default)
##   --each              also count with each picture setting changed on its
##                       own ([GameSettings]: shadows, small stones, draw
##                       distance), one line each
##   --times             also give the frame, CPU and GPU render times. They
##                       move with whatever else the machine is doing, so
##                       read them as a rough guide and say if it was busy.
##
## The player's own settings are left alone: it counts at the whole picture
## (High, On, Far) unless --each changes one, and saves nothing.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const BEAT: String = "res://data/beats/home_ashore.tres"
const VALUED: PackedStringArray = ["--beat", "--size", "--scale", "--views"]
const FLAGS: PackedStringArray = ["--each", "--times"]
## How many lamps to stand at, spread across the island west to east.
const SPOTS: int = 8
## Eye height over the ground, and how far the view tips down.
const EYE: float = 2.2
const TIP: float = 0.12
## Frames to let a view settle (the grass grows in), and frames counted.
const SETTLE: int = 30
const SAMPLE: int = 20

var _player: Node3D = null
var _terrain: Terrain3D = null
var _cam: Camera3D = null


func _ready() -> void:
	_run()


func _run() -> void:
	await get_tree().process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wrong: String = _option_problem(args)
	if not wrong.is_empty():
		_give_up(wrong)
		return
	var tree: SceneTree = get_tree()
	var viewport: Viewport = tree.root
	var size: PackedStringArray = _value(args, "--size", "1440x810").split("x")
	DisplayServer.window_set_size(Vector2i(size[0].to_int(), size[1].to_int()))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	GameSettings.path = ""
	GameSettings.restore_defaults()
	viewport.scaling_3d_scale = _value(args, "--scale", "1.5").to_float()
	var scene: Node = (load(SCENE) as PackedScene).instantiate()
	var problem: String = ToolRequest.put_beat(scene, SCENE, _value(args, "--beat", BEAT))
	if not problem.is_empty():
		scene.free()
		_give_up(problem)
		return
	await tree.physics_frame
	tree.root.add_child(scene)
	tree.current_scene = scene
	_player = scene.find_child("Player", true, false) as Node3D
	_terrain = GroundSnap.terrain_in(tree)
	if _player == null:
		_give_up("there's no Player in %s" % SCENE)
		return
	await FrameSettle.wait(tree)
	RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	var game_cam: Camera3D = viewport.get_camera_3d()
	_cam = Camera3D.new()
	if game_cam != null:
		_cam.fov = game_cam.fov
		_cam.far = game_cam.far
		_cam.near = game_cam.near
		_cam.attributes = game_cam.attributes
		_cam.environment = game_cam.environment
	scene.add_child(_cam)
	var views: Array[Transform3D] = await _heaviest(_spots(tree),
			_value(args, "--views", "6").to_int())
	var window: Vector2i = DisplayServer.window_get_size()
	print("DRAWS %d views at %dx%d, render scale %.2f" % [views.size(), window.x, window.y,
			viewport.scaling_3d_scale])
	var times: bool = args.has("--times")
	_line("whole picture", await _count(views), times)
	if args.has("--each"):
		for level: int in range(1, GameSettings.SHADOW_LEVELS.size()):
			GameSettings.set_shadow_level(level)
			_line(GameSettings.shadows_text(), await _count(views), times)
		# One at a time, back to the whole picture after each (restore_defaults
		# would put the render scale back too).
		GameSettings.set_shadow_level(0)
		GameSettings.set_stone_shadows(false)
		_line(GameSettings.stone_shadows_text(), await _count(views), times)
		GameSettings.set_stone_shadows(true)
		for level: int in range(1, GameSettings.DRAW_DISTANCES.size()):
			GameSettings.set_draw_distance(level)
			_line(GameSettings.draw_distance_text(), await _count(views), times)
		GameSettings.set_draw_distance(0)
		_line("whole picture again", await _count(views), times)
	tree.quit(0)


## Lamps spread across the island, west to east, with a step to one side so
## the view isn't from inside the lamp.
func _spots(tree: SceneTree) -> Array[Vector3]:
	var lamps: Array[Vector3] = []
	for node: Node in tree.get_nodes_in_group(&"lamp"):
		var lamp: Node3D = node as Node3D
		if lamp != null:
			lamps.append(lamp.global_position)
	lamps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var picked: Array[Vector3] = []
	if lamps.is_empty():
		return picked
	for i: int in mini(SPOTS, lamps.size()):
		picked.append(lamps[int(float(i) / mini(SPOTS, lamps.size()) * lamps.size())]
				+ Vector3(1.5, 0.0, 1.5))
	return picked


## The [param wanted] views drawing the most triangles, both passes together.
func _heaviest(spots: Array[Vector3], wanted: int) -> Array[Transform3D]:
	var scores: Array[float] = []
	var places: Array[Transform3D] = []
	for spot: Vector3 in spots:
		var ground: float = GroundSnap.height_at(_terrain, spot.x, spot.z) \
				if _terrain != null else NAN
		if is_nan(ground):
			ground = spot.y
		for turn: int in 4:
			var view: Transform3D = Transform3D(Basis(Vector3.UP, turn * PI / 2.0)
					* Basis(Vector3.RIGHT, -TIP), Vector3(spot.x, ground + EYE, spot.z))
			var got: PackedFloat64Array = await _look(view, 1)
			scores.append(got[1] + got[4])
			places.append(view)
	var order: Array[int] = []
	for i: int in scores.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b])
	var out: Array[Transform3D] = []
	for i: int in order.slice(0, maxi(wanted, 1)):
		out.append(places[i])
	return out


## The average over [param views] of: camera objects, triangles, draw calls,
## shadow objects, triangles, draw calls, and the medians of frame, CPU render
## and GPU render milliseconds.
func _count(views: Array[Transform3D]) -> PackedFloat64Array:
	var sum: PackedFloat64Array = PackedFloat64Array()
	sum.resize(6)
	var frame: PackedFloat32Array = PackedFloat32Array()
	var cpu: PackedFloat32Array = PackedFloat32Array()
	var gpu: PackedFloat32Array = PackedFloat32Array()
	for view: Transform3D in views:
		var got: PackedFloat64Array = await _look(view, SAMPLE, frame, cpu, gpu)
		for k: int in 6:
			sum[k] += got[k] / views.size()
	sum.append(_median(frame))
	sum.append(_median(cpu))
	sum.append(_median(gpu))
	return sum


## Stands the player under [param view], lets it settle and averages the
## counts over [param frames] frames, adding each frame's times to the lists.
func _look(view: Transform3D, frames: int, frame: PackedFloat32Array = PackedFloat32Array(),
		cpu: PackedFloat32Array = PackedFloat32Array(),
		gpu: PackedFloat32Array = PackedFloat32Array()) -> PackedFloat64Array:
	var viewport: Viewport = get_tree().root
	var rid: RID = viewport.get_viewport_rid()
	_player.global_position = view.origin - Vector3(0.0, EYE - 0.05, 0.0)
	_cam.global_transform = view
	for i: int in SETTLE:
		_cam.make_current()
		await get_tree().process_frame
	var got: PackedFloat64Array = PackedFloat64Array()
	got.resize(6)
	var last: int = Time.get_ticks_usec()
	for i: int in frames:
		_cam.make_current()
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		frame.append((now - last) / 1000.0)
		last = now
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		var k: int = 0
		for pass_type: Viewport.RenderInfoType in [Viewport.RENDER_INFO_TYPE_VISIBLE,
				Viewport.RENDER_INFO_TYPE_SHADOW]:
			for info: Viewport.RenderInfo in [Viewport.RENDER_INFO_OBJECTS_IN_FRAME,
					Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME,
					Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME]:
				got[k] += float(viewport.get_render_info(pass_type, info)) / frames
				k += 1
	return got


func _line(label: String, got: PackedFloat64Array, times: bool) -> void:
	var counts: String = ("DRAWS %-26s camera %5.0f objects %6.0fk triangles %5.0f calls"
			+ " | shadows %5.0f objects %6.0fk triangles %5.0f calls") % [label, got[0],
			got[1] / 1000.0, got[2], got[3], got[4] / 1000.0, got[5]]
	if times:
		counts += " | frame %.2f, CPU render %.2f, GPU %.2f ms" % [got[6], got[7], got[8]]
	print(counts)


static func _median(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


static func _option_problem(args: PackedStringArray) -> String:
	for i: int in args.size():
		var arg: String = args[i]
		if not arg.begins_with("--") or arg in FLAGS:
			continue
		if arg not in VALUED:
			return "there is no option %s (values go after a space)" % arg
		if i + 1 >= args.size() or args[i + 1].begins_with("--"):
			return "%s needs a value" % arg
	return ""


static func _value(args: PackedStringArray, option: String, fallback: String = "") -> String:
	var at: int = args.find(option)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback


func _give_up(why: String) -> void:
	push_error("draws.gd: %s" % why)
	get_tree().quit(2)
