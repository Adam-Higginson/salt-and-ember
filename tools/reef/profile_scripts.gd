extends SceneTree
## Which scripts a scene's frame goes on (#1143): calls every node's own _process and _physics_process
## a few times by hand, times them, and adds them up by script.
##
##   C:/Godot/godot.exe --path . -s res://tools/reef/profile_scripts.gd -- SCENE

const TIMES: int = 20
const STEP: float = 1.0 / 60.0


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	var settings: GDScript = load("res://scripts/app/game_settings.gd") as GDScript
	settings.set("path", "")
	var world: Node = (load(OS.get_cmdline_user_args()[0]) as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	await create_timer(10.0).timeout
	var spent: Dictionary[String, float] = {}
	var many: Dictionary[String, int] = {}
	var ids: Array[int] = []
	for node: Node in root.find_children("*", "", true, false):
		ids.append(node.get_instance_id())
	for id: int in ids:
		# Some come and go while the rest are timed.
		var node: Node = instance_from_id(id) as Node
		if node == null or node.get_script() == null or not node.can_process():
			continue
		var script: Script = node.get_script()
		if script == null:
			continue
		for part: StringName in [&"_process", &"_physics_process"]:
			var on: bool = node.is_processing() if part == &"_process" else node.is_physics_processing()
			if not on or not node.has_method(part):
				continue
			await physics_frame
			node = instance_from_id(id) as Node
			if node == null:
				break
			var from: int = Time.get_ticks_usec()
			for i: int in TIMES:
				node.call(part, STEP)
			var key: String = "%s %s" % [script.resource_path.get_file(), part]
			spent[key] = spent.get(key, 0.0) + float(Time.get_ticks_usec() - from) / TIMES
			many[key] = many.get(key, 0) + 1
	var names: Array[String] = spent.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return spent[a] > spent[b])
	var all: float = 0.0
	for key: String in names:
		all += spent[key]
	print("SPENT %.2f ms altogether" % (all / 1000.0))
	for key: String in names.slice(0, 28):
		print("SPENT %7.0f us  %3d x  %s" % [spent[key], many[key], key])
	quit()
