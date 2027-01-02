extends Node
## Walks the player round the home island and times every frame (#669): the
## before and after for a performance change.
##
## It starts home_waters at a beat (free on the island, by default), then
## carries the player past every lamp, nearest first, at walking pace, so the
## grass, the village and the hill all come into view. It draws, so run it
## with the windowed Godot, not --headless. Started like this, it waits for the
## graphics card, so another job doesn't spoil the times:
##
##   py tools/quiet/godot.py --show --path . res://tools/perf/tour.tscn -- \
##       --out C:/path/to/run.csv
##
## Options:
##   --out <path>        a CSV of every frame, outside the repo (optional)
##   --beat <res://>     the BeatPreset to start at (home_ashore by default)
##   --seconds <n>       how long to walk, in game seconds (60 by default)
##   --scale <x>         the 3D render scale (the project's by default, whatever
##                       the player's saved settings say; there's no frame cap)
##   --size <WxH>        the window size
##   --vsync <0|1>       vsync off or on (the project's by default)
##   --scripts           also time each script's own _process and
##                       _physics_process, and print them, costliest first
##
## It prints the frame times (median, 1 in 10, 1 in 100, worst), the GPU's,
## and the slowest frames with where the player was. Like the game's cover
## ([FrameSettle], #675), it first waits for the island to run smoothly and
## says how long that took; every frame after counts, and the first seconds
## ashore get their own line.
##
## --scripts takes over the scripts' processing to time it (it calls each
## script's own _process from here), so a script that turns its own
## processing on and off is left alone and isn't listed. Its numbers are for
## finding the costly script, not for the before and after.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const BEAT: String = "res://data/beats/home_ashore.tres"
const VALUED: PackedStringArray = ["--out", "--beat", "--seconds", "--scale", "--size",
		"--vsync"]
const FLAGS: PackedStringArray = ["--scripts"]
## Walking pace, in metres a second.
const PACE: float = 4.5
## The first seconds ashore, reported on their own.
const FIRST_SECONDS: float = 3.0
## Scripts that turn their own processing on and off, which --scripts can't
## take over without changing what they do.
const SELF_SWITCHING: PackedStringArray = ["character_model.gd", "hanging_chain.gd",
		"home_walk.gd", "music_box_face.gd", "barley_mill.gd", "mill_bridge.gd",
		"bed_loop.gd", "bed_shot.gd", "hurt_overlay.gd", "speech_spot.gd", "zone_loop.gd",
		"interaction_point.gd", "sit.gd", "grounded_feet.gd", "helping_hands.gd",
		"lookout.gd", "music_box.gd", "returning_fleet.gd", "music_player.gd"]

var _player: Node3D = null
var _terrain: Terrain3D = null
var _route: PackedVector2Array = PackedVector2Array()
var _walked: float = 0.0
var _ticks: int = 0
var _timed_process: Array[Node] = []
var _timed_physics: Array[Node] = []
var _script_cost: Dictionary[String, int] = {}
var _script_worst: Dictionary[String, int] = {}
var _frame_cost: Dictionary[String, int] = {}


func _ready() -> void:
	process_priority = -1000
	_run()


func _process(delta: float) -> void:
	for node: Node in _timed_process:
		if is_instance_valid(node) and node.is_inside_tree() and node.can_process():
			var start: int = Time.get_ticks_usec()
			node.call(&"_process", delta)
			_charge(_name_of(node) + " (process)", Time.get_ticks_usec() - start)


func _physics_process(delta: float) -> void:
	_ticks += 1
	for node: Node in _timed_physics:
		if is_instance_valid(node) and node.is_inside_tree() and node.can_process():
			var start: int = Time.get_ticks_usec()
			node.call(&"_physics_process", delta)
			_charge(_name_of(node) + " (physics)", Time.get_ticks_usec() - start)
	if _player == null or _route.size() < 2:
		return
	_walked += PACE * delta
	var left: float = _walked
	for i: int in _route.size() - 1:
		var length: float = _route[i].distance_to(_route[i + 1])
		if left <= length:
			var at: Vector2 = _route[i].lerp(_route[i + 1], left / length)
			var ground: float = GroundSnap.height_at(_terrain, at.x, at.y) \
					if _terrain != null else NAN
			if is_nan(ground):
				ground = _player.global_position.y
			_player.global_position = Vector3(at.x, ground + 0.05, at.y)
			return
		left -= length
	# The end of the route: start again from the first lamp.
	_walked = 0.0


func _run() -> void:
	await get_tree().process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wrong: String = _option_problem(args)
	if not wrong.is_empty():
		_give_up(wrong)
		return
	var tree: SceneTree = get_tree()
	var viewport: Viewport = tree.root
	if args.has("--size"):
		var size: PackedStringArray = _value(args, "--size").split("x")
		DisplayServer.window_set_size(Vector2i(size[0].to_int(), size[1].to_int()))
	# The player's saved settings (#669) are put back at start: time the
	# island uncapped and at the project's scale unless asked otherwise, and
	# without saving over theirs.
	Engine.max_fps = 0
	viewport.scaling_3d_scale = GameSettings.default_render_scale()
	if args.has("--scale"):
		viewport.scaling_3d_scale = _value(args, "--scale").to_float()
	if args.has("--vsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED
				if _value(args, "--vsync") == "1" else DisplayServer.VSYNC_DISABLED)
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
	_route = _lamp_tour(tree, Vector2(_player.global_position.x, _player.global_position.z))
	if args.has("--scripts"):
		_take_over(scene)
	RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	var out: FileAccess = null
	if args.has("--out"):
		out = FileAccess.open(_value(args, "--out"), FileAccess.WRITE)
		if out == null:
			_give_up("can't write %s" % _value(args, "--out"))
			return
		out.store_line("frame,ms,cpu_render_ms,gpu_render_ms,draw_calls,x,z")
	var covered: int = Time.get_ticks_usec()
	await FrameSettle.wait(tree)
	print("TOUR under the cover for %.0f ms" % ((Time.get_ticks_usec() - covered) / 1000.0))
	_script_cost.clear()
	_script_worst.clear()
	_frame_cost.clear()
	var ticks_wanted: int = roundi(_value(args, "--seconds", "60").to_float()
			* Engine.physics_ticks_per_second)
	var first_ticks: int = roundi(FIRST_SECONDS * Engine.physics_ticks_per_second)
	var first: PackedFloat32Array = PackedFloat32Array()
	var frames: PackedFloat32Array = PackedFloat32Array()
	var gpu: PackedFloat32Array = PackedFloat32Array()
	var slowest: Array[Vector3] = []
	var counted: int = 0
	var last: int = Time.get_ticks_usec()
	_ticks = 0
	var frame: int = 0
	while _ticks < ticks_wanted:
		await tree.process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		last = now
		frame += 1
		_end_frame()
		var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(
				viewport.get_viewport_rid())
		var at: Vector3 = _player.global_position
		if out != null:
			out.store_line("%d,%.3f,%.3f,%.3f,%d,%.1f,%.1f" % [frame, ms,
					RenderingServer.viewport_get_measured_render_time_cpu(
					viewport.get_viewport_rid()), gpu_ms,
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					at.x, at.z])
		if _ticks < first_ticks:
			first.append(ms)
		counted += 1
		frames.append(ms)
		gpu.append(gpu_ms)
		slowest.append(Vector3(ms, at.x, at.z))
	if out != null:
		out.close()
	_report(frames, gpu, slowest, counted)
	print("TOUR first %d s: %s" % [roundi(FIRST_SECONDS), _spread(first)])
	tree.quit(0)


func _report(frames: PackedFloat32Array, gpu: PackedFloat32Array, slowest: Array[Vector3],
		counted: int) -> void:
	var window: Vector2i = DisplayServer.window_get_size()
	print("TOUR %d frames at %dx%d, render scale %.2f, vsync %s" % [counted, window.x,
			window.y, get_tree().root.scaling_3d_scale,
			"on" if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
			else "off"])
	print("TOUR frame ms: %s" % _spread(frames))
	print("TOUR GPU ms:   %s" % _spread(gpu))
	slowest.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x > b.x)
	for i: int in mini(5, slowest.size()):
		print("TOUR slow: %.1f ms with the player at (%.1f, %.1f)" % [slowest[i].x,
				slowest[i].y, slowest[i].z])
	if _script_cost.is_empty():
		return
	var names: Array[String] = []
	names.assign(_script_cost.keys())
	names.sort_custom(func(a: String, b: String) -> bool:
		return _script_cost[a] > _script_cost[b])
	for name: String in names.slice(0, 15):
		print("TOUR script %7.3f ms a frame, worst %7.2f ms  %s" % [
				_script_cost[name] / 1000.0 / maxi(counted, 1),
				_script_worst[name] / 1000.0, name])


## "median m, 1 in 10 a, 1 in 100 b, worst w" of [param values].
static func _spread(values: PackedFloat32Array) -> String:
	if values.is_empty():
		return "no frames"
	var sorted: PackedFloat32Array = values.duplicate()
	sorted.sort()
	var last: int = sorted.size() - 1
	return "median %.2f, 1 in 10 over %.2f, 1 in 100 over %.2f, worst %.2f" % [
			sorted[int(last * 0.5)], sorted[int(last * 0.9)], sorted[int(last * 0.99)], sorted[last]]


## Every lamp's place, nearest first from [param start], each a step to the
## side so the player stands beside it, not in it.
static func _lamp_tour(tree: SceneTree, start: Vector2) -> PackedVector2Array:
	var lamps: Array[Vector2] = []
	for node: Node in tree.get_nodes_in_group(&"lamp"):
		var lamp: Node3D = node as Node3D
		if lamp != null:
			lamps.append(Vector2(lamp.global_position.x, lamp.global_position.z))
	var route: PackedVector2Array = PackedVector2Array([start])
	var here: Vector2 = start
	while not lamps.is_empty():
		var best: int = 0
		for i: int in lamps.size():
			if lamps[i].distance_to(here) < lamps[best].distance_to(here):
				best = i
		here = lamps[best]
		lamps.remove_at(best)
		route.append(here + Vector2(1.2, 1.2))
	return route


func _take_over(scene: Node) -> void:
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if node.get_script() == null or SELF_SWITCHING.has(_name_of(node)):
			continue
		if node.is_processing() and node.has_method(&"_process"):
			node.set_process(false)
			_timed_process.append(node)
		if node.is_physics_processing() and node.has_method(&"_physics_process"):
			node.set_physics_process(false)
			_timed_physics.append(node)


func _charge(name: String, usec: int) -> void:
	_script_cost[name] = (_script_cost[name] if _script_cost.has(name) else 0) + usec
	_frame_cost[name] = (_frame_cost[name] if _frame_cost.has(name) else 0) + usec


func _end_frame() -> void:
	for name: String in _frame_cost:
		if not _script_worst.has(name) or _frame_cost[name] > _script_worst[name]:
			_script_worst[name] = _frame_cost[name]
	_frame_cost.clear()


static func _name_of(node: Node) -> String:
	var attached: Object = node.get_script()
	var script: Script = attached as Script
	return script.resource_path.get_file() if script != null else node.get_class()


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
	push_error("tour.gd: %s" % why)
	get_tree().quit(2)
