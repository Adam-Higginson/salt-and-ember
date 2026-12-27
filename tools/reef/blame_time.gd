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
	eye.look_at_from_position(Vector3(38.0, 4.2, 8.0), Vector3(37.0, -2.0, -4.0))
	eye.make_current()
	var garden: Node = world.get_node(^"Garden")
	var pieces: Array[GeometryInstance3D] = []
	var patches: Array[GeometryInstance3D] = []
	for node: Node in garden.find_children("*", "GeometryInstance3D", true, false):
		if node is MultiMeshInstance3D:
			patches.append(node as GeometryInstance3D)
		else:
			pieces.append(node as GeometryInstance3D)
	print("BLAME pieces %d patches %d" % [pieces.size(), patches.size()])
	var parts: PackedStringArray = ["nothing", "garden", "pieces", "patches", "piece shadows",
			"patch shadows", "all but the camera", "terrain"]
	var spent: Dictionary[String, float] = {}
	for turn: int in ROUNDS:
		for part: String in parts:
			var was: Dictionary[int, int] = {}
			var hidden: Array[Node3D] = []
			match part:
				"garden":
					hidden.append(garden as Node3D)
				"pieces":
					hidden.assign(pieces)
				"patches":
					hidden.assign(patches)
				"terrain":
					hidden.append(world.get_node(^"Island/Terrain") as Node3D)
				"piece shadows", "patch shadows":
					for one: GeometryInstance3D in pieces if part == "piece shadows" else patches:
						was[one.get_instance_id()] = one.cast_shadow
						one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"all but the camera":
					world.process_mode = Node.PROCESS_MODE_DISABLED
			for one: Node3D in hidden:
				one.visible = false
			for i: int in 8:
				await process_frame
			var times: PackedFloat32Array = []
			for i: int in FRAMES:
				var from: int = Time.get_ticks_usec()
				await process_frame
				times.append((Time.get_ticks_usec() - from) / 1000.0)
			times.sort()
			spent[part] = spent.get(part, 0.0) + times[FRAMES / 2] / ROUNDS
			if turn == 0:
				print("BLAME draws without %s: %d" % [part, int(Performance.get_monitor(
						Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
			for one: Node3D in hidden:
				one.visible = true
			for id: int in was:
				(instance_from_id(id) as GeometryInstance3D).cast_shadow = \
						was[id] as GeometryInstance3D.ShadowCastingSetting
			world.process_mode = Node.PROCESS_MODE_INHERIT
	for label: String in spent:
		print("BLAME without %-20s %.2f ms" % [label, spent[label]])
	print("BLAME process %.2f physics %.2f" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	quit()

