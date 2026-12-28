extends Node
## Swims a journey through the Living Reef (#1143) with real button presses and real
## collision, from a script of steps, taking pictures and writing down every tick.
##
##   C:/Godot/godot.exe --path . --fixed-fps 60 -s res://tools/reef/journey.gd -- STEPS OUT_FOLDER
##
## Add --write-movie FILE.avi before the -s to film it. A step a line:
##   hour sunset | start jetty | wait 1.5 | hold move_up | let move_up | tap jump
##   look YAW PITCH SECONDS   turn the view to a heading (0 is out to sea), in degrees
##   aim X Y Z SECONDS        turn the view to a place, and keep on it
##   until under|surface|land SECONDS | near X Y Z METRES SECONDS
##   pic NAME | sheetless note WORDS | set feel PROPERTY VALUE | view X Y Z  X Y Z FOV | free
## "until" and "near" say in the log if they ran out of time, and the run ends with 1.

const SCENE: String = "res://scenes/prototype/intro/home_waters_reef.tscn"
const WARM: int = 150

var _reef: ReefWaters
var _out: String = ""
var _rows: PackedStringArray = []
var _missed: int = 0
var _aim: Vector3 = Vector3.INF
var _swing: float = 6.0
var _lens: Camera3D
var _started: int = 0
var _frames: PackedFloat32Array = []
# What the script is holding down: a window that loses focus lets go of everything.
var _holding: Dictionary[StringName, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_go()


func _keep_holding() -> void:
	for action: StringName in _holding:
		if not Input.is_action_pressed(action):
			_button(action, true)


func _go() -> void:
	await get_tree().process_frame
	GameSettings.path = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[1]
	DirAccess.make_dir_recursive_absolute(_out)
	var scene: PackedScene = load(SCENE) as PackedScene
	_reef = scene.instantiate() as ReefWaters
	_reef.start_at = ReefWaters.Start.JETTY
	get_tree().root.add_child(_reef)
	get_tree().current_scene = _reef
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1440, 810)
	for i: int in WARM:
		await get_tree().process_frame
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_reef.swimmer.entered.connect(_say.bind("ENTERED").unbind(2))
	_reef.swimmer.dived.connect(_say.bind("DIVED"))
	_reef.swimmer.surfaced.connect(_say.bind("SURFACED").unbind(1))
	_reef.swimmer.leapt.connect(_say.bind("LEAPT").unbind(1))
	_reef.swimmer.pushed_off.connect(_say.bind("PUSHED OFF"))
	_reef.swimmer.came_ashore.connect(_say.bind("CAME ASHORE"))
	get_tree().physics_frame.connect(_write_down)
	get_tree().physics_frame.connect(_keep_holding)
	_started = Engine.get_physics_frames()
	for line: String in FileAccess.get_file_as_string(args[0]).split("\n"):
		var words: PackedStringArray = line.strip_edges().split(" ", false)
		if not words.is_empty() and not words[0].begins_with("#"):
			await _step(words)
	var file: FileAccess = FileAccess.open(_out + "/track.csv", FileAccess.WRITE)
	file.store_string("t,state,x,y,z,speed,vy,tilt,clip,phase,breath,camera_depth,ms\n"
			+ "\n".join(_rows))
	file.close()
	var roof: ReefRoof = _reef.get_node(^"Roof") as ReefRoof
	print("ROOF jetty %s, open sea %s, sea stack %s" % [roof.is_open(Vector3(37.8, -0.5, 5.0)),
			roof.is_open(Vector3(20.0, -0.5, -24.0)), roof.is_open(Vector3(-6.0, -0.5, -16.0))])
	print("JOURNEY done, missed %d" % _missed)
	get_tree().quit(1 if _missed > 0 else 0)


func _step(words: PackedStringArray) -> void:
	var hero: Player3D = _reef.walk.player
	var rig: CameraRig = hero.camera_rig
	match words[0]:
		"hour":
			_reef.hour = ReefWaters.Hour.keys().find(words[1].to_upper()) as ReefWaters.Hour
			await _ticks(20)
		"start":
			_reef.go_to(ReefWaters.Start.keys().find(words[1].to_upper()) as ReefWaters.Start)
			await _ticks(30)
		"wave":
			# Until the next wave to come in is this many metres short of the swimmer.
			await _until_wave(-words[1].to_float())
		"wait":
			await _ticks(int(words[1].to_float() * 60.0))
		"hold":
			_holding[StringName(words[1])] = true
			_button(words[1], true)
		"let":
			if words[1] == "all":
				_holding.clear()
				for action: StringName in InputMap.get_actions():
					Input.action_release(action)
			else:
				_holding.erase(StringName(words[1]))
				_button(words[1], false)
		"tap":
			_button(words[1], true)
			await _ticks(5)
			_button(words[1], false)
		"look":
			_aim = Vector3.INF
			await _look(deg_to_rad(words[1].to_float()), deg_to_rad(words[2].to_float()),
					words[3].to_float())
		"aim":
			_aim = Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float())
			await _ticks(int(words[4].to_float() * 60.0))
		"follow":
			# Keep looking at a shoal and swim after it as a player would, stopping when close.
			await _follow(StringName(words[1]), words[2].to_float())
		"until":
			var wanted: int = ReefSwimmer.State.keys().find(words[1].to_upper())
			var there: Callable = func() -> bool: return int(_reef.swimmer.state) == wanted
			await _until(there, words[2].to_float(), " ".join(words))
		"near":
			var goal: Vector3 = Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float())
			_aim = goal
			var within: float = words[4].to_float()
			var close: Callable = func() -> bool:
				return _reef.swimmer.middle().distance_to(goal) < within
			await _until(close, words[5].to_float(), " ".join(words))
		"pic":
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [_out, words[1]])
			print("PIC %s" % words[1])
		"set":
			_reef.swimmer.feel.set(words[2], str_to_var(words[3]))
		"look_set":
			_reef.optics.look.set(words[1], str_to_var(" ".join(words.slice(2))))
			_reef.optics.refresh()
		"view":
			if _lens == null:
				_lens = Camera3D.new()
				_reef.add_child(_lens)
			_lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_lens.position = Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float())
			_lens.look_at(Vector3(words[4].to_float(), words[5].to_float(), words[6].to_float()))
			_lens.fov = words[7].to_float()
			_lens.current = true
			await _ticks(40)
		"free":
			rig.camera.current = true
		"hud":
			for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
				(layer as CanvasLayer).visible = words[1] == "on"
		"far":
			# What is drawn far off, for finding what shows through the water.
			for node: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
				var drawn: GeometryInstance3D = node as GeometryInstance3D
				var box: AABB = drawn.global_transform * drawn.get_aabb()
				if drawn.is_visible_in_tree() and (box.size.length() > 150.0
						or box.get_center().distance_to(_reef.swimmer.middle()) > 130.0):
					print("FAR %s %s %s" % [_reef.get_path_to(drawn), box.get_center().snapped(
							Vector3.ONE), box.size.snapped(Vector3.ONE)])
		"glass":
			# What draws see-through near by, over the water's own colour.
			var here: Vector3 = get_viewport().get_camera_3d().global_position
			for node: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
				var drawn: GeometryInstance3D = node as GeometryInstance3D
				var box: AABB = drawn.global_transform * drawn.get_aabb()
				if drawn.is_visible_in_tree() and box.grow(25.0).has_point(here) \
						and (node is GPUParticles3D or node is CPUParticles3D
						or node is MultiMeshInstance3D or node is Sprite3D):
					print("GLASS %s %s" % [node.get_class(), _reef.get_path_to(node)])
		"blame":
			# Which node paints a part of the picture: each is hidden in turn. X Y W H in the window.
			await _blame(Rect2i(int(words[1]), int(words[2]), int(words[3]), int(words[4])))
		"evening":
			# The land's light alone, a step of EveningLight.
			(_reef.get_node(^"EveningLight") as EveningLight).snap_to(int(words[1]))
		"launch":
			# Lets them go at a speed, as the clawshot does when its chain runs out.
			hero.launch(Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float()))
			await _ticks(1)
		"put":
			_reef.swimmer.let_go()
			hero.global_position = Vector3(words[1].to_float(), words[2].to_float(),
					words[3].to_float())
			await _ticks(2)
		"food":
			# Something to throw, in their hand.
			hero.toolbar.add(ItemInstance.new(load("res://data/items/%s.tres" % words[1]) as Item))
			for slot: int in 10:
				var held: ItemInstance = hero.toolbar.top()
				if held != null and held.item.throwable:
					break
				hero.toolbar.select_next()
				await _ticks(3)
		"tally":
			# How many of the shy ones are out, and what the shoals are doing.
			var out: int = 0
			var shy: Array[Node] = get_tree().get_nodes_in_group(ReefShy.GROUP)
			for node: Node in shy:
				out += 0 if (node as ReefShy).is_hiding() else 1
			print("NOTE %s: shy out %d of %d, food on the water %d" % [" ".join(words.slice(1)),
					out, shy.size(), _reef.life.schools[0].food.size()])
			for school: ReefSchool in _reef.life.schools:
				if not school.food.is_empty():
					print("NOTE   a shoal is %.1f m from it" % school.centre.distance_to(school.food[0]))
		"note":
			print("NOTE " + " ".join(words.slice(1)))
		_:
			push_error("No such step: " + words[0])
			_missed += 1


# As a button would: some things listen for the event, some ask for the state.
func _button(action: String, pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _blame(part: Rect2i) -> void:
	get_tree().paused = true
	var before: Image = await _seen(part)
	var tried: Array[Node] = _reef.get_children()
	for holder: String in ["Island", "Buoy", "SeaSurface", "SeaSpray", "IslandStorm", "Life", "Spray"]:
		if _reef.has_node(holder):
			tried.append_array(_reef.get_node(holder).get_children())
	for node: Node in tried:
		var drawn: Node3D = node as Node3D
		if drawn == null or not drawn.visible:
			continue
		drawn.visible = false
		var now: Image = await _seen(part)
		drawn.visible = true
		var changed: float = 0.0
		for y: int in now.get_height():
			for x: int in now.get_width():
				var a: Color = now.get_pixel(x, y)
				var b: Color = before.get_pixel(x, y)
				changed += absf(a.r - b.r) + absf(a.b - b.b)
		changed /= now.get_width() * now.get_height()
		if changed > 0.03:
			print("BLAME %s %.3f" % [_reef.get_path_to(node), changed])
	get_tree().paused = false


func _seen(part: Rect2i) -> Image:
	for i: int in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var small: Image = get_tree().root.get_texture().get_image().get_region(part)
	small.resize(24, 24, Image.INTERPOLATE_BILINEAR)
	return small


func _look(yaw: float, pitch: float, seconds: float) -> void:
	var rig: CameraRig = _reef.walk.player.camera_rig
	var from: Vector2 = Vector2(rig.yaw, rig.pitch)
	var ticks: int = maxi(int(seconds * 60.0), 1)
	for i: int in ticks:
		var t: float = smoothstep(0.0, 1.0, float(i + 1) / ticks)
		rig.yaw = lerp_angle(from.x, yaw, t)
		rig.pitch = lerpf(from.y, pitch, t)
		await get_tree().physics_frame


func _follow(shoal: StringName, seconds: float) -> void:
	for school: ReefSchool in _reef.life.schools:
		if school.plan.name != shoal:
			continue
		for i: int in int(seconds * 60.0):
			_aim = school.middle()
			var gap: float = _reef.swimmer.middle().distance_to(_aim)
			if gap > 3.2:
				Input.action_press("move_up")
			elif gap < 2.4:
				Input.action_release("move_up")
			if i % 60 == 0:
				print("NOTE %s: %s, %.1f m off, at %s" % [shoal,
						ReefSchool.Errand.keys()[school.errand], gap, _aim.snapped(Vector3.ONE)])
			await get_tree().physics_frame
	Input.action_release("move_up")


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _until(done: Callable, seconds: float, what: String) -> void:
	for i: int in int(seconds * 60.0):
		var yes: bool = done.call()
		if yes:
			return
		await get_tree().physics_frame
	_missed += 1
	print("MISSED %s: at %s, %s" % [what, _reef.swimmer.middle(),
			ReefSwimmer.State.keys()[_reef.swimmer.state]])


func _say(at: Vector3, what: String) -> void:
	print("%6.2f %s at %s, %.1f m/s" % [_now(), what, at.snapped(Vector3.ONE * 0.1),
			_reef.swimmer.flow.length()])


func _now() -> float:
	return (Engine.get_physics_frames() - _started) / 60.0


func _write_down() -> void:
	var swimmer: ReefSwimmer = _reef.swimmer
	if _aim != Vector3.INF:
		var rig: CameraRig = _reef.walk.player.camera_rig
		var way: Vector3 = _aim - swimmer.middle()
		var flat: float = Vector2(way.x, way.z).length()
		rig.yaw = lerp_angle(rig.yaw, atan2(-way.x, -way.z), 0.10)
		rig.pitch = lerpf(rig.pitch, atan2(way.y, flat), 0.10)
	var at: Vector3 = swimmer.middle()
	_rows.append("%.3f,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%s,%.3f,%.3f,%.3f,%.2f" % [_now(),
			ReefSwimmer.State.keys()[swimmer.state], at.x, at.y, at.z,
			swimmer.flow.length() if swimmer.is_swimming() else swimmer.player.velocity.length(),
			swimmer.flow.y, swimmer._tilt, swimmer._clip, swimmer._phase, swimmer.breath,
			_reef.optics.camera_depth, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])


func _until_wave(behind: float) -> void:
	var sea: ReefSea = _reef.sea as ReefSea
	var was: float = 99.0
	for tick: int in 1200:
		var at: Vector3 = _reef.walk.player.global_position
		var now: float = sea.surf_at(Vector2(at.x, at.z)).behind
		if was < behind and now >= behind:
			return
		was = now
		await _ticks(1)
	_missed += 1
	print("MISSED a wave")
