extends SceneTree
## Asks whether the [SightTarget]s in a scene can be seen from its
## [SightViewpoint]s (#632). Runs with no window:
##
##   C:\Godot\godot_console.exe --headless --path . -s res://tools/sightline/sightline.gd -- \
##       --scene res://scenes/prototype/intro/home_waters.tscn [--json C:/out/sightline.json]
##       [--settle 30] [--only-failures]
##
## Prints one line per viewpoint and target, then "SIGHTLINE_JSON: <path>" if
## --json was given. Exits 0 when every expectation is met, 1 when one is not,
## 2 for a wrong command line or a file it can't write, 3 for a scene with no
## targets or viewpoints.

const EXIT_FAILED: int = 1
const EXIT_USAGE: int = 2
const EXIT_NO_MARKERS: int = 3


func _initialize() -> void:
	_run()


func _run() -> void:
	var scene_path: String = ""
	var json_path: String = ""
	var settle: int = 30
	var only_failures: bool = false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		match args[i]:
			"--scene":
				i += 1
				scene_path = args[i] if i < args.size() else ""
			"--json":
				i += 1
				json_path = args[i] if i < args.size() else ""
			"--settle":
				i += 1
				settle = int(args[i]) if i < args.size() else 30
			"--only-failures":
				only_failures = true
		i += 1
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path, "PackedScene"):
		print("Usage: --scene <res:// scene> [--json <file>] [--settle <ticks>]")
		quit(EXIT_USAGE)
		return
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for _tick: int in settle:
		await physics_frame
	# The world is the window's, so a scene with a plain Node at its root works too.
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var results: Array[Dictionary] = SightlineCheck.run(scene, space)
	if results.is_empty():
		print("No SightViewpoint and SightTarget pair in %s." % scene_path)
		quit(EXIT_NO_MARKERS)
		return
	var failed: int = 0
	for one: Dictionary in results:
		var fine: bool = one["ok"]
		if not fine:
			failed += 1
	var lines: PackedStringArray = SightlineCheck.report(results)
	for n: int in lines.size():
		var shown_ok: bool = results[n]["ok"]
		if not only_failures or not shown_ok:
			print(lines[n])
	if not json_path.is_empty():
		var file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
		if file == null:
			print("Could not write %s." % json_path)
			quit(EXIT_USAGE)
			return
		file.store_string(JSON.stringify({"scene": scene_path, "results": results}, "\t"))
		file.close()
		print("SIGHTLINE_JSON: %s" % json_path)
	quit(EXIT_FAILED if failed > 0 else 0)
