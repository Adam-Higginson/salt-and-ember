extends SceneTree
## What the reef's frame time goes on (#1143): from one camera, each part is switched off and on again
## in turn, several times over, so whatever else the machine is doing falls on all of them alike.
##
##   C:/Godot/godot.exe --path . -s res://tools/reef/blame_time.gd

const SCENE: String = "res://scenes/prototype/intro/home_waters_reef.tscn"
const ROUNDS: int = 6
const FRAMES: int = 45


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	var settings: GDScript = load("res://scripts/app/game_settings.gd") as GDScript
	settings.set("path", "")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var world: Node = (load(SCENE) as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1440, 810)
	await create_timer(8.0).timeout
	var eye: Camera3D = Camera3D.new()
	eye.far = 6000.0
	world.add_child(eye)
	eye.look_at_from_position(Vector3(20.0, 7.0, -52.0), Vector3(4.0, 12.0, 40.0))
	eye.make_current()
	var parts: Array[Node] = [null]
	for node: Node in world.get_children():
		var path: Script = node.get_script()
		if path != null and path.resource_path.contains("/reef/"):
			parts.append(node)
	for named: NodePath in [^"ReefGarden", ^"Garden"]:
		var garden: Node = world.get_node_or_null(named)
		if garden != null and not parts.has(garden):
			parts.append(garden)
	var spent: Dictionary[String, float] = {}
	for turn: int in ROUNDS:
		for part: Node in parts:
			_switch(part, false)
			for i: int in 8:
				await process_frame
			var times: PackedFloat32Array = []
			for i: int in FRAMES:
				var from: int = Time.get_ticks_usec()
				await process_frame
				times.append((Time.get_ticks_usec() - from) / 1000.0)
			times.sort()
			var label: String = "nothing off" if part == null else "without " + part.name
			spent[label] = spent.get(label, 0.0) + times[FRAMES / 2] / ROUNDS
			_switch(part, true)
	for label: String in spent:
		print("BLAME %-26s %.2f ms" % [label, spent[label]])
	print("BLAME process %.2f physics %.2f" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	quit()


func _switch(part: Node, on: bool) -> void:
	if part == null:
		return
	part.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var drawn: Node3D = part as Node3D
	if drawn != null:
		drawn.visible = on
