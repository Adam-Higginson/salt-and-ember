extends CanvasLayer
## Run this scene directly to try the window without touching the player's save.
const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")
const WashTool := preload("res://scripts/cleaning/wash_tool.gd")
const Cream: Color = Color("ffebbf")
const Gold: Color = Color("f6bf69")
const FONT: Font = preload("res://assets/fonts/IMFellEnglish-Regular.ttf")
const TOOLS: Array[String] = ["Sponge", "Soap", "Water jug", "Cloth"]
var surface: Surface
var prop: WashTool
var pane: PortalWindow
var camera: Camera3D
var texture: ImageTexture
var canvas: Control
var tool: Surface.Tool = Surface.Tool.SPONGE
var cursor: Vector2
var dip: AudioStreamPlayer
var rubbing: AudioStreamPlayer
var active: bool = true
var pad: bool = false
var device: int = 0
var message: String = ""
var hold: float = 0.0
var check_time: float = 0.0
var pressed: bool = false
var trigger_down: bool = false


func _ready() -> void:
	set_process(false)
	set_process_input(false)
	SaveGame.path = "user://window_playtest_%s.save" % OS.get_process_id()
	_start.call_deferred()


func _start() -> void:
	var beat: BeatPreset = load("res://data/beats/home_ashore.tres") as BeatPreset
	beat.flags[&"home_first_watch"] = 1
	beat.flags[&"home_at_nells"] = 1
	beat.flags[&"once.nells_step"] = 1
	var world: HomeWaters = (load(beat.scene) as PackedScene).instantiate() as HomeWaters
	BeatStarter.prepare(beat, world, Game.dialogue, Game.quests)
	world.walk.first_watch = true
	world.walk.hand_over_seconds = 0.2
	add_child(world)
	await world.walk.came_ashore
	var player: Player3D = world.walk.player
	var door: Node3D = world.get_node("NellsDoor") as Node3D
	(world.get_node("Islanders/Twin") as Crewmate).set_present(false)
	player.global_position = (world.get_node("NellsStepOut") as Node3D).global_position
	player.velocity = Vector3.ZERO
	player.face_towards(door.global_position)
	player.camera_rig.look_along(door.global_position - player.global_position)
	player.reset_physics_interpolation()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for frame: int in 12:
		await get_tree().physics_frame
	var talk: Conversation = Conversation.find(player)
	for frame: int in 150:
		var delta: Vector3 = door.global_position - player.global_position
		delta.y = 0
		if delta.length() < 0.12 or talk.is_active():
			break
		Input.action_press("move_up")
		await get_tree().physics_frame
	Input.action_release("move_up")
	while talk.is_active():
		await get_tree().physics_frame
	var kitchen: Node3D = world.get_node("NellsCottage") as Node3D
	player.global_position = kitchen.to_global(Vector3(-0.68, 0, -1.75))
	player.controls_enabled = false
	player.hide()
	pane = kitchen.get_node("Window") as PortalWindow
	camera = Camera3D.new()
	pane.add_child(camera)
	camera.position.z = 1.6
	camera.fov = 66
	camera.make_current()
	prop = WashTool.new()
	camera.add_child(prop)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "fov", 52.0, 0.8)
	for hud: Node in world.find_children("*", "CanvasLayer", true, false):
		(hud as CanvasLayer).hide()
	canvas = Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_paint)
	dip = AudioStreamPlayer.new()
	add_child(dip)
	dip.stream = preload("res://assets/audio/water/pot_dip.wav")
	dip.volume_db = -10
	rubbing = AudioStreamPlayer.new()
	add_child(rubbing)
	rubbing.stream = preload("res://assets/audio/combat/cloth1.ogg")
	rubbing.volume_db = -17
	cursor = get_viewport().get_visible_rect().size * 0.5
	_reset()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	set_process_input(true)
	set_process(true)
	print("WINDOW READY ", pane.global_position)


func _reset() -> void:
	surface = Surface.new()
	# A ship traced through the salt in the upper right pane.
	var lines: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(116,58),Vector2(128,70),Vector2(159,69),Vector2(170,56),Vector2(116,58)]),
		PackedVector2Array([Vector2(141,57),Vector2(140,19),Vector2(120,52),Vector2(139,51)]),
		PackedVector2Array([Vector2(147,27),Vector2(163,50),Vector2(147,51),Vector2(147,27)])]
	for line: PackedVector2Array in lines:
		for i: int in range(1, line.size()):
			for step: int in 64:
				var p: Vector2 = line[i - 1].lerp(line[i], step / 64.0)
				for x: int in range(-2, 3):
					for y: int in range(-2, 3):
						if x*x + y*y < 5:
							surface.mask.set_pixel(int(p.x) + x, int(p.y) + y, Color(0.085, 0, 0))
	texture = ImageTexture.create_from_image(surface.mask)
	var glass: ShaderMaterial = pane.material_override as ShaderMaterial
	glass.set_shader_parameter("wash_map", texture)
	glass.set_shader_parameter("washing", true)
	_select(0)


func _select(index: int) -> void:
	tool = wrapi(index, 0, 4) as Surface.Tool
	surface.lift()
	hold = 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pad = false
		cursor = (event as InputEventMouse).position
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.18):
		device = event.device
		pad = true
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		active = not active
		surface.lift()
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "fov", 52.0 if active else 69.0, 0.42)
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if active else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: Key = (event as InputEventKey).keycode
		if key >= KEY_1 and key <= KEY_4:
			_select(key - KEY_1)
		elif key == KEY_R:
			_reset()
	elif event is InputEventMouseButton and event.is_pressed():
		var button: MouseButton = (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
			_select(tool + (1 if button == MOUSE_BUTTON_WHEEL_DOWN else -1))
		elif button == MOUSE_BUTTON_RIGHT:
			_refresh()
	elif event is InputEventJoypadButton and event.is_pressed():
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER: _select(tool - 1)
			JOY_BUTTON_RIGHT_SHOULDER: _select(tool + 1)
			JOY_BUTTON_X: _refresh()
			JOY_BUTTON_Y: _reset()
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	if tool == Surface.Tool.SOAP or not active or surface.complete:
		return
	surface.refresh(tool)
	prop.dipping = 0.42
	dip.play()
	message = ["Sponge rinsed", "", "Jug refilled", "Cloth wrung out"][tool]
	hold = 1.1


func _bounds() -> Rect2:
	var half: Vector2 = pane.size * 0.5
	var top: Vector2 = camera.unproject_position(pane.to_global(Vector3(-half.x, half.y, 0)))
	return Rect2(top, canvas.size - top * 2.0)


func _process(delta: float) -> void:
	var bounds: Rect2 = _bounds()
	hold -= delta
	if pad:
		var squeeze: bool = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.5
		if squeeze and not trigger_down:
			_refresh()
		trigger_down = squeeze
		var stick: Vector2 = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.16:
			cursor += stick * delta * 185.0
		cursor = cursor.clamp(bounds.position, bounds.end - Vector2.ONE)
	var pressure: float = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) if pad else float(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	pressed = active and pressure > 0.1 and bounds.has_point(cursor) and not surface.complete
	if pressed:
		var before: int = surface.revision
		surface.stroke((cursor - bounds.position) / bounds.size, tool, pressure)
		if before != surface.revision:
			texture.update(surface.mask)
			if tool == Surface.Tool.RINSE:
				if not dip.playing:
					dip.play()
			elif not rubbing.playing:
				rubbing.pitch_scale = randf_range(0.87, 1.16)
				rubbing.play()
	else:
		surface.lift()
	check_time -= delta
	if check_time <= 0 and not surface.complete:
		check_time = 0.3
		if surface.finish_if_clean():
			texture.update(surface.mask)
	prop.visible = active and not surface.complete
	var contact: Vector2 = (cursor - bounds.position) / bounds.size
	var shadow: float = 0.46 if pressed else 0.22
	if not prop.visible or tool == Surface.Tool.RINSE:
		shadow = 0.0
	(pane.material_override as ShaderMaterial).set_shader_parameter(
			"contact", Vector3(contact.x, contact.y, shadow))
	if prop.visible:
		prop.follow(camera, cursor, tool, surface.used[tool], pressure if pressed else 0.0,
				bounds.size.y * Surface.RADIUS / Surface.SIDE, delta)
	canvas.queue_redraw()


func _label(pos: Vector2, words: String, size: int, color: Color = Cream) -> void:
	canvas.draw_string(FONT, pos, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _paint() -> void:
	var centre: Vector2 = canvas.size * 0.5
	var left: float = centre.x - 224
	var y: float = centre.y - 98
	var dark: Color = Color("1e1714e8")
	if not active or surface.complete:
		canvas.draw_rect(Rect2(centre.x - 111, canvas.size.y - 30, 222, 24), dark)
		_label(Vector2(centre.x - 99, canvas.size.y - 14), ("Clear as day     ·     Y / R to replay" if surface.complete else "Taking a break     ·     A / Enter to return"), 11)
		return
	canvas.draw_rect(Rect2(left, y, 114, 196), dark)
	canvas.draw_line(Vector2(left+6,y+25), Vector2(left+108,y+25), Gold, 0.6)
	_label(Vector2(left+9,y+18), "Nell’s window", 15, Gold)
	for i: int in 4:
		var h: float = y + 42 + i * 18
		if i == tool:
			canvas.draw_rect(Rect2(left+5,h-13,104,17), Color("765239"))
		_label(Vector2(left+11,h), "%d    %s" % [i+1,TOOLS[i]], 12)
	var amount: float = surface.used[tool]
	var state_name: String = ["None", "Ready", "Full", "Dry"][tool]
	if amount > 0.08:
		state_name = ["Building up", "", "In use", "Damp"][tool]
	if amount > 0.8:
		state_name = ["High", "", "Low", "Soaked"][tool]
	if amount >= 1.0:
		state_name = ["Full", "", "Empty", "Soaked"][tool]
	canvas.draw_line(Vector2(left+6,y+107), Vector2(left+108,y+107), Gold, 0.6)
	var gauge: String = ["Salt", "Soap", "Water", "Moisture"][tool]
	_label(Vector2(left+9,y+122), gauge + "  ·  " + state_name, 10, Gold)
	if tool != Surface.Tool.SOAP:
		canvas.draw_rect(Rect2(left+9,y+128,96,3), Color("634e40"))
		var fill: float = 1.0 - amount if tool == Surface.Tool.RINSE else amount
		canvas.draw_rect(Rect2(left+9,y+128,96*fill,3), Gold if tool == Surface.Tool.SPONGE else Color("83c7d5"))
	var action: String = ["Rinse sponge", "", "Refill jug", "Wring cloth"][tool]
	var verb: String = ["Wipe", "Lather", "Pour", "Dry"][tool]
	_label(Vector2(left+9,y+148), ("RT   " if pad else "Hold left   ") + verb, 10)
	if not action.is_empty():
		_label(Vector2(left+9,y+164), ("LT   " if pad else "Right   ") + action, 10)
	_label(Vector2(left+9,y+181), "LB / RB   Tools" if pad else "Wheel   ·   Tools", 10)
	if pressed and tool == Surface.Tool.RINSE and amount < 1.0:
		for i: int in 9:
			var t: float = fposmod(Time.get_ticks_msec() * 0.003 + i * 0.37, 1.0)
			var offset: Vector2 = Vector2(-t * (3 + i), 13 * t * t - t * (i % 4) * 4)
			canvas.draw_circle(cursor + offset, 1.45 - t, Color(0.75, 0.94, 1, 1.0 - t))
	var hint: String = "Wet   ·   Soap   ·   Scrub with sponge   ·   Rinse   ·   Dry"
	if _bounds().has_point(cursor):
		var uv: Vector2 = (cursor - _bounds().position) / _bounds().size
		var state: Color = surface.mask.get_pixel(int(uv.x * Surface.SIDE), int(uv.y * Surface.SIDE))
		if tool == Surface.Tool.SOAP and state.g < 0.15:
			hint = "Wet the glass with the sponge first"
		elif state.b > 0.2 and state.r > 0.12:
			hint = "Scrub the suds with the sponge"
		elif state.b > 0.2:
			hint = "Use the jug to rinse away suds"
		elif state.r < 0.1 and state.g > 0.15:
			hint = "Dry with the cloth"
		elif state.r > 0.2 and state.g > 0.35:
			hint = "Lather with soap"
	if hold > 0: hint = message
	if amount > 0.8: hint = action + ("   ·   LT" if pad else "   ·   Right click")
	var width: float = FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	canvas.draw_rect(Rect2(centre.x - width/2 - 9, canvas.size.y-23,width+18,19),dark)
	_label(Vector2(centre.x-width/2,canvas.size.y-10),hint,11)
