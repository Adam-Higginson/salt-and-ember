extends CanvasLayer
## Run this scene directly to try the window without touching the player's save.
const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")
const WashTool := preload("res://scripts/cleaning/wash_tool.gd")
const Cream: Color = Color("ffebbf")
const FONT: Font = preload("res://assets/fonts/IMFellEnglish-Regular.ttf")
const Pail := preload("res://scripts/cleaning/pail.gd")
var pail: Pail
var opened: bool = false
var done: bool = false
var pouring: AudioStreamPlayer
var drag_start: float = 0.0
var dragging: bool = false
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
	pail = Pail.new()
	camera.add_child(pail)
	pouring = AudioStreamPlayer.new()
	add_child(pouring)
	pouring.stream = preload("res://assets/audio/water/brass_tap.ogg")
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
	opened = false
	dragging = false
	done = false
	active = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	pouring.stop()
	pail.tilt = 0.0
	pail.flow = 0.0
	pail.bloom = 0.0
	hold = 9.0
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
	tool = wrapi(index, 0, 2) as Surface.Tool
	surface.lift()


func _bucket() -> void:
	if not active or done:
		return
	opened = not opened
	dragging = false
	surface.lift()
	if opened:
		dip.play()
		pail.ripple = 1.0
	else:
		pouring.stop()
		pail.flow = 0.0
		if surface.complete and surface.water <= 0.0:
			done = true
			return
		surface.refill()
		pail.tilt = 0.0
	hold = 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pad = false
		cursor = (event as InputEventMouse).position
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			dragging = opened and event.is_pressed()
			drag_start = cursor.y
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(
			(event as InputEventJoypadMotion).axis_value) > 0.18):
		device = event.device
		pad = true
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		if opened:
			_bucket()
		else:
			active = not active
			surface.lift()
			create_tween().set_trans(Tween.TRANS_SINE).tween_property(
					camera, "fov", 52.0 if active else 69.0, 0.42)
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if active else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: Key = (event as InputEventKey).keycode
		if key == KEY_1 or key == KEY_2:
			_select(key - KEY_1)
		elif key == KEY_R:
			_reset()
	elif event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: _select(tool + 1)
			MOUSE_BUTTON_RIGHT: _bucket()
	elif event is InputEventJoypadButton and event.is_pressed():
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER: _select(tool + 1)
			JOY_BUTTON_X: _bucket()
			JOY_BUTTON_Y: _reset()
	get_viewport().set_input_as_handled()


func _bounds() -> Rect2:
	var half: Vector2 = pane.size * 0.5
	var top: Vector2 = camera.unproject_position(pane.to_global(Vector3(-half.x, half.y, 0)))
	return Rect2(top, canvas.size - top * 2.0)


func _process(delta: float) -> void:
	var bounds: Rect2 = _bounds()
	hold -= delta
	if pad:
		var trigger: bool = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.5
		if trigger and not trigger_down:
			_bucket()
		trigger_down = trigger
		var stick: Vector2 = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
				Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.16 and not opened:
			cursor += stick * delta * 185.0
		cursor = cursor.clamp(bounds.position, bounds.end - Vector2.ONE)
	var pressure: float = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) if pad else float(
			Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	pressed = active and pressure > 0.1 and not done
	pail.visible = active and not done
	if opened:
		_work_bucket(delta, pressure)
	else:
		_wipe(bounds, pressure, delta)
	pail.update_view(camera, surface, opened, delta)
	var contact: Vector2 = (cursor - bounds.position) / bounds.size
	var shadow: float = 0.46 if pressed else 0.22
	if not prop.visible or opened:
		shadow = 0.0
	(pane.material_override as ShaderMaterial).set_shader_parameter(
			"contact", Vector3(contact.x, contact.y, shadow))
	canvas.queue_redraw()


func _wipe(bounds: Rect2, pressure: float, delta: float) -> void:
	if pressed and bounds.has_point(cursor) and not surface.complete:
		var before: int = surface.revision
		surface.stroke((cursor - bounds.position) / bounds.size, tool, pressure)
		if before != surface.revision:
			texture.update(surface.mask)
			if not rubbing.playing:
				rubbing.pitch_scale = randf_range(0.87, 1.16)
				rubbing.play()
	else:
		surface.lift()
	check_time -= delta
	if check_time <= 0 and not surface.complete:
		check_time = 0.3
		if surface.finish_if_clean():
			texture.update(surface.mask)
			_select(0)
	prop.visible = active and not surface.complete
	if prop.visible:
		prop.follow(camera, cursor, tool, surface.used[tool], pressure if pressed else 0.0,
				bounds.size.y * Surface.RADIUS / Surface.SIDE, delta)


func _work_bucket(delta: float, pressure: float) -> void:
	var target: float = 0.0
	if pad:
		target = clampf((Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y) - .18) / .74, 0., 1.)
	elif Input.is_key_pressed(KEY_E):
		target = 1.0
	elif dragging and pressed:
		target = clampf((cursor.y - drag_start - 10.) / 65., 0., 1.)
	if surface.water <= 0.0:
		target = 1.0
		if surface.complete and hold <= 0:
			done = true
			opened = false
			return
	pail.tilt = move_toward(pail.tilt, target, delta * (0.57 if target > pail.tilt else 1.4))
	var amount: float = surface.pour(pail.tilt, delta)
	pail.flow = move_toward(pail.flow, minf(1.0, amount / maxf(.45*delta,.00001)), delta*6.)
	if amount > 0.0:
		pail.ripple = .82
		hold = 1.45
		if not pouring.playing:
			pouring.play()
	pouring.volume_db = linear_to_db(maxf(.0001, pail.flow*.48))
	if pail.flow <= 0.0:
		pouring.stop()
	prop.visible = pail.tilt < .06 and target == 0.0
	if not prop.visible:
		return
	var centre: Vector2 = canvas.size * .5
	var drained: float = surface.squeeze(tool, pressure*delta*1.15) if pressed else 0.0
	if drained > 0.0:
		if tool == Surface.Tool.SPONGE:
			pail.bloom = minf(1.0, pail.bloom + drained*4.0)
		pail.ripple = 1.0
		if not dip.playing:
			dip.play()
	prop.follow(camera, centre + Vector2(-14, -89 + 23 * prop.press), tool, surface.used[tool],
			pressure, 29.0, delta)
	prop.scale.x *= 1.0 - .43 * prop.press
	prop.scale.y *= 1.0 - .16 * prop.press


func _stream(start: Vector2, length_px: float, width: float, dirty: float) -> void:
	var time: float = Time.get_ticks_msec() * .001
	var colour: Color = Color("83caca").lerp(Color("78503a"), sqrt(dirty))
	for i: int in 15:
		var points: PackedVector2Array = []
		var side: float = (i - 7) / 7.0
		for j: int in 22:
			var t: float = j / 21.0
			var x: float = side*width*(1.0 - .48*t) + sin(t*14.0-time*11.0+side)*t*2.0
			points.append(start + Vector2(x, length_px*t))
		var shade: Color = colour.lightened(.11 + .07*sin(time*8.+i*3.))
		if i == 1 or i == 12:
			shade = colour.lightened(.49)
		shade.a = .83
		canvas.draw_polyline(points, shade, maxf(1.,width*.19), true)
	for i: int in 18:
		var f: float = fposmod(time*1.7+i*.37, 1.)
		var drop: Vector2 = Vector2(sin(i*77.)*width*(1.+f*.65), length_px*f*f)
		canvas.draw_circle(start + drop, .65 + f, colour.lightened(.55))


func _paint() -> void:
	var centre: Vector2 = canvas.size * .5
	var bucket_key: String = "LT" if pad else "Right click"
	var tip_key: String = "Stick down" if pad else "Drag down or hold E"
	var scrub_key: String = "RT" if pad else "Hold left"
	var change: String = "LB / RB" if pad else "Wheel"
	var hint: String = ""
	if not active:
		hint = "Taking a break    ·    A / Enter to return"
	elif done:
		hint = "Clear as day    ·    Y / R to replay"
	elif opened:
		if pail.flow > .01:
			_stream(pail.spout - Vector2(0,9), canvas.size.y - pail.spout.y + 9, 18.*pail.flow, surface.dirt)
		elif surface.water <= 0 and hold > .75:
			var f: float = fposmod(hold*4.,1.)
			canvas.draw_circle(pail.spout + Vector2(0,80.*(1.-f)), 1.8, Color("af916c"))
		if surface.water <= 0:
			hint = "Every last drop" if surface.complete else bucket_key + " to refill and return"
		elif pail.tilt > .06:
			hint = tip_key + " to keep pouring"
		else:
			if pressed and pail.ripple > .45:
				_stream(centre + Vector2(-14,-54), 28., 3.*prop.press, surface.dirt)
			var verb: String = "squeeze sponge" if tool == 0 else "wring cloth"
			hint = scrub_key + " to " + verb + "    ·    " + tip_key + " to pour    ·    " + bucket_key + " to return"
	elif surface.complete:
		hint = "Glass sparkling clean    ·    " + bucket_key + " to empty the bucket"
	elif surface.used[tool] > .78:
		hint = bucket_key + (" to rinse the sponge" if tool == 0 else " to wring out the cloth")
	elif not pressed and _bounds().has_point(cursor):
		var uv: Vector2 = (cursor - _bounds().position) / _bounds().size
		var patch: Color = surface.mask.get_pixel(int(uv.x*Surface.SIDE), int(uv.y*Surface.SIDE))
		if tool == Surface.Tool.SPONGE and patch.b > .2 and patch.r < .1:
			hint = change + " for the cloth    ·    Wipe away the suds"
		elif tool == Surface.Tool.CLOTH and patch.r > .25:
			hint = change + " for the sponge    ·    Scrub away the salt"
	if hint.is_empty() and hold > 0.0:
		hint = scrub_key + " to scrub    ·    " + change + " for cloth    ·    " + bucket_key + " for bucket"
	if not hint.is_empty():
		var width: float = FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		canvas.draw_rect(Rect2(centre.x-width/2-9,canvas.size.y-23,width+18,19),Color("1e1714e8"))
		canvas.draw_string(FONT, Vector2(centre.x-width/2,canvas.size.y-10), hint,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Cream)
