extends SceneTree
## Times a scene from fixed views (#1143): the original island and the reef the same way.
##
##   C:/Godot/godot.exe --path . -s res://tools/reef/measure.gd -- SCENE VIEWS.json OUT.csv
##
## VIEWS.json is the capture tool's list of cameras. Each is held for 3 seconds and then
## timed for 4, with vsync off, at 1440x810.

const SETTLE: float = 3.0
const TIMED: float = 4.0


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	var settings: GDScript = load("res://scripts/app/game_settings.gd") as GDScript
	settings.set("path", "")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var scene: PackedScene = load(args[0]) as PackedScene
	var world: Node = scene.instantiate()
	root.add_child(world)
	current_scene = world
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1440, 810)
	await create_timer(6.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var eye: Camera3D = Camera3D.new()
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	eye.far = 6000.0
	world.add_child(eye)
	var rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var rows: PackedStringArray = ["view,mean_ms,p99_ms,worst_ms,gpu_ms,cpu_render_ms,draws,triangles_k,vram_mb"]
	var views: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	for view: Dictionary in views:
		var at: Array = view["position"]
		var to: Array = view["look_at"]
		eye.look_at_from_position(Vector3(str(at[0]).to_float(), str(at[1]).to_float(), str(at[2]).to_float()),
				Vector3(str(to[0]).to_float(), str(to[1]).to_float(), str(to[2]).to_float()))
		eye.fov = str(view.get("fov", 60.0)).to_float()
		eye.make_current()
		await create_timer(SETTLE).timeout
		var frames: PackedFloat32Array = []
		var gpu: float = 0.0
		var cpu: float = 0.0
		var last: int = Time.get_ticks_usec()
		var until: int = last + int(TIMED * 1e6)
		while last < until:
			await process_frame
			var now: int = Time.get_ticks_usec()
			frames.append((now - last) / 1000.0)
			last = now
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var count: int = frames.size()
		var mean: float = 0.0
		for one: float in frames:
			mean += one / count
		frames.sort()
		rows.append("%s,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%d,%d" % [view["name"], mean,
				frames[int(count * 0.99)], frames[count - 1], gpu / count, cpu / count,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
				int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
		print("TIMED ", rows[-1])
	var file: FileAccess = FileAccess.open(args[2], FileAccess.WRITE)
	file.store_string("\n".join(rows))
	file.close()
	quit()
