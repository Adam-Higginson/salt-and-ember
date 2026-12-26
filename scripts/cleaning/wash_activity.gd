extends CanvasLayer
## Shared close-up. The host owns the target, player and return camera.
const Kit := preload("res://scripts/cleaning/cleaning_kit.gd")
const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")
const WashTool := preload("res://scripts/cleaning/wash_tool.gd")
const Cream: Color = Color("ffebbf")
const FONT: Font = preload("res://assets/fonts/IMFellEnglish-Regular.ttf")
const Pail := preload("res://scripts/cleaning/pail.gd")
## How long the bucket takes to dip into the river and come up full, in seconds.
const DIP_SECONDS: float = 1.6
## How long the full bucket is held up to be seen before the job is done.
const REST_SECONDS: float = 0.6

var pail: Pail
var _dipped: float = 0.0
var opened: bool = false
var done: bool = false
var pouring: AudioStreamPlayer
var drag_start: float = 0.0
var dragging: bool = false
var surface: Surface
var prop: WashTool
var pane: MeshInstance3D
var brush: bool = false
var bristle_sound: AudioStreamWAV
var camera: Camera3D
var texture: ImageTexture
var canvas: Control
var tool: Kit.Tool:
	get:
		return surface.tool
var cursor: Vector2
var dip: AudioStreamPlayer
var rubbing: AudioStreamPlayer
var squeak: AudioStreamPlayer
var release_tool: bool = false
var active: bool = true
var pad: bool = false
const WashPad := preload("res://scripts/cleaning/wash_pad.gd")
var controls: WashPad = WashPad.new()
var hold: float = 0.0
var check_time: float = 0.0
var pressed: bool = false



signal finished(success: bool)
var in_game: bool = false
var introductory: bool = false
## The water is kept for the next job: the bucket rinses but can't be tipped, and
## a job is done once it's wiped dry.
var keeps_water: bool = false
## Only the river: the dirty water tipped out at [member pane] and the bucket filled again.
var emptying: bool = false
## How dirty the water already is, and how much one job adds to that.
var dirt_before: float = 0.0
var dirt_per_job: float = 1.0
## Said when this job is done, in place of the usual words.
var closing_note: String = ""
var returning: bool = false
const Mud := preload("res://scripts/cleaning/muddy_boards.gd")
const Brush := preload("res://scripts/cleaning/scrub_brush.gd")
const SPAN := Vector2(1.8,1.26)
var damp_map: ImageTexture
var last_revision: int = -1
var drying: float = 1.


static func make_floor(kitchen: Node3D, location: Vector3) -> MeshInstance3D:
	var patch: MeshInstance3D = MeshInstance3D.new()
	var film: ShaderMaterial = ShaderMaterial.new()
	var boards: QuadMesh = QuadMesh.new()
	boards.size = SPAN
	patch.mesh = boards
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.rotation_degrees.x = -90.
	patch.position = location
	film.shader = preload("res://scripts/cleaning/mud.gdshader")
	patch.material_override = film
	kitchen.add_child(patch)
	return patch


func begin() -> void:
	camera = Camera3D.new()
	pane.add_child(camera)
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	if brush:
		prop = Brush.new()
		camera.position = Vector3(-.38,0,1.68)
		# Camera projection ignores inherited scale. Match the smaller stair patches.
		camera.position.z *= pane.global_basis.x.length()
	else:
		prop = WashTool.new()
		camera.position.z = 1.6
	camera.fov = 66
	camera.make_current()
	pail = Pail.new()
	camera.add_child(pail)
	pouring = AudioStreamPlayer.new()
	add_child(pouring)
	pouring.stream = preload("res://assets/audio/water/brass_tap.ogg")
	camera.add_child(prop)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "fov", 52.0, 0.8)
	canvas = Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	InputGlyphs.smooth(canvas)
	canvas.draw.connect(_paint)
	dip = AudioStreamPlayer.new()
	add_child(dip)
	dip.stream = preload("res://assets/audio/water/pot_dip.wav")
	dip.volume_db = -10
	rubbing = AudioStreamPlayer.new()
	add_child(rubbing)
	rubbing.stream = preload("res://assets/audio/combat/cloth1.ogg")
	rubbing.volume_db = -17
	if brush:
		bristle_sound = _bristle_sound()
	squeak = AudioStreamPlayer.new()
	add_child(squeak)
	squeak.stream = _glass_sound()
	squeak.volume_db = -26
	cursor = get_viewport().get_visible_rect().size * 0.5
	_reset()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	set_process_input(true)
	set_process(true)
	Input.joy_connection_changed.connect(_connection)
	for id: int in Input.get_connected_joypads():
		_connection(id,true)
		if not in_game:
			print("PAD ",id, " ", Input.get_joy_name(id))
	if emptying and controls.device >= 0:
		# The bucket's already up. Only a stick held down on the way in has to let go first.
		controls.armed = absf(Input.get_joy_axis(controls.device, JOY_AXIS_RIGHT_Y)) < .2
	if not in_game:
		print("FLOOR READY " if brush else "WINDOW READY ", pane.global_position)


func _bristle_sound() -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(8200)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 696
	var low: float = 0.
	var high: float = 0.
	for i: int in 4100:
		var noise: float = rng.randf_range(-1.,1.)
		low = lerpf(low,noise,.08)
		high = lerpf(high,noise,.55)
		var envelope: float = sin(PI*i/4100.) * (.8 + .2*sin(.035*i))
		samples.encode_s16(i*2,int((high-low)*envelope*25000.))
	sound.data = samples
	return sound


func _glass_sound() -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(7000)
	var phase: float = 0.
	for i: int in 3500:
		var t: float = i / 3500.
		phase += TAU * (820. + 480.*sin(t*PI) + 42.*sin(t*32.)) / sound.mix_rate
		var wave: float = (sin(phase) + .14*sin(phase*2.)) * sin(t*PI)**2
		samples.encode_s16(i*2, int(wave*22000.))
	sound.data = samples
	return sound


func _connection(id: int, connected: bool) -> void:
	if connected and controls.device < 0:
		controls.reset(id)
		pad = true
	elif not connected and controls.device == id:
		controls.reset(-1)
		pad = false
		surface.lift()


func _reset() -> void:
	_reset_surface()
	release_tool = false
	opened = false
	dragging = false
	done = false
	active = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if camera.fov < 65. or camera.fov > 67.:
		camera.fov = 52.
	pouring.stop()
	pail.tilt = 0.0
	pail.flow = 0.0
	pail.bloom = 0.0
	pail.lower = 0.0
	_dipped = 0.0
	hold = 9.0
	if emptying:
		opened = true
		return
	_select(0)


func _reset_surface() -> void:
	if emptying:
		surface = Surface.new(Vector2i(8, 8), 4.)
		surface.washed = true
		surface.complete = true
		surface.kit.dirt = dirt_before
		return
	if brush:
		_reset_floor()
	else:
		_reset_glass()
	if introductory:
		surface.soil_load *= 1.85
		surface.radius *= 1.13
	if keeps_water:
		surface.kit.dirt = dirt_before
		surface.kit.clouding = dirt_per_job


func _reset_floor() -> void:
	var film: ShaderMaterial = pane.material_override as ShaderMaterial
	var mud: Mud = Mud.new()
	surface = mud
	texture = ImageTexture.create_from_image(mud.mask)
	damp_map = ImageTexture.create_from_image(mud.damp)
	film.set_shader_parameter("wash_map", texture)
	film.set_shader_parameter("damp_map", damp_map)
	last_revision = -1
	drying = 1.


func _reset_glass() -> void:
	if in_game and not introductory:
		surface = Surface.new(Vector2i(192,192), 15., [Rect2i(0,0,96,192), Rect2i(96,0,96,192)], 9)
		texture = ImageTexture.create_from_image(surface.mask)
		(pane.material_override as ShaderMaterial).set_shader_parameter("wash_map", texture)
		return
	surface = Surface.new(Vector2i(192,192), 15., [Rect2i(0,0,96,96), Rect2i(96,0,96,96),
			Rect2i(0,96,96,96), Rect2i(96,96,96,96)], 9)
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


func _select(index: int) -> void:
	if opened or surface.washed:
		return
	surface.select_tool(wrapi(index, 0, 2) as Kit.Tool)


func _bucket() -> void:
	if not active or done or emptying:
		return
	if surface.washed and not surface.complete:
		return
	opened = not opened
	release_tool = true
	controls.armed = absf(controls.stick.y) < .2
	dragging = false
	surface.lift()
	if opened:
		surface.select_tool(Kit.Tool.SPONGE)
		if surface.complete:
			surface.squeeze(tool,1.)
		dip.play()
		pail.ripple = 1.0
	else:
		pouring.stop()
		pail.flow = 0.0
		if surface.complete and surface.kit.water <= 0.0:
			done = true
			return
		surface.kit.refill()
		pail.tilt = 0.0
	hold = 0.0


func _input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back")
	if in_game:
		get_viewport().set_input_as_handled()
		if returning:
			return
		if back and (not opened or emptying):
			returning = true
			finished.emit(done)
			return
		if event.is_action_pressed("ui_accept"):
			return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pad = false
		cursor = (event as InputEventMouse).position
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			dragging = opened and event.is_pressed()
			drag_start = cursor.y
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(motion.axis_value) > .2:
			pad = true
		if (motion.device == controls.device or absf(motion.axis_value) > .2) and controls.axis(motion):
			_bucket()
	elif event is InputEventJoypadButton:
		pad = true
		if event.device != controls.device:
			controls.reset(event.device)
	elif event is InputEventKey:
		pad = false
	if back or event.is_action_pressed("ui_accept"):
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
		elif key == KEY_R and not in_game:
			_reset()
	elif event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: _select(tool + 1)
			MOUSE_BUTTON_RIGHT: _bucket()
	elif event is InputEventJoypadButton and event.is_pressed():
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER: _select(tool + 1)
			JOY_BUTTON_X: _bucket()
			JOY_BUTTON_Y:
				if done and not in_game:
					_reset()
	get_viewport().set_input_as_handled()


func _bounds() -> Rect2:
	if brush:
		var corner: Vector2 = camera.unproject_position(pane.to_global(Vector3(-SPAN.x,SPAN.y,0)*.5))
		var bottom: Vector2 = camera.unproject_position(pane.to_global(Vector3(SPAN.x,-SPAN.y,0)*.5))
		return Rect2(corner,bottom-corner)
	var half: Vector2 = (pane as PortalWindow).size * 0.5
	var top: Vector2 = camera.unproject_position(pane.to_global(Vector3(-half.x, half.y, 0)))
	return Rect2(top, canvas.size - top * 2.0)


func _process(delta: float) -> void:
	var bounds: Rect2 = _bounds()
	hold -= delta
	if pad:
		if not opened:
			cursor += controls.direction() * delta * 185.0
		cursor = cursor.clamp(bounds.position, bounds.end - Vector2.ONE)
	var pressure: float = controls.pressure if pad else float(
			Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if pressure <= .1:
		release_tool = false
	pressed = active and pressure > 0.1 and not done and not release_tool
	pail.visible = active and not done
	if opened:
		_work_bucket(delta, pressure)
	else:
		_wipe(bounds, pressure, delta)
	var room: float = absf((camera.global_position - pane.global_position).dot(
			pane.global_basis.z.normalized()))
	pail.update_view(camera, surface.kit, opened, delta, room)
	var contact: Vector2 = (cursor - bounds.position) / bounds.size
	var shadow: float = 0.46 if pressed else 0.22
	if not prop.visible or opened:
		shadow = 0.0
	if not emptying:
		(pane.material_override as ShaderMaterial).set_shader_parameter(
				"contact", Vector3(contact.x, contact.y, shadow))
	canvas.queue_redraw()
	if brush and not emptying:
		_update_damp(delta)
	if done and in_game and not returning:
		returning = true
		await get_tree().create_timer(0.85 if closing_note.is_empty() else 2.6).timeout
		finished.emit(true)


func _update_damp(delta: float) -> void:
	var film: ShaderMaterial = pane.material_override as ShaderMaterial
	if last_revision != surface.revision:
		last_revision = surface.revision
		damp_map.update((surface as Mud).damp)
	if surface.complete:
		drying = move_toward(drying,0.,delta/9.)
	film.set_shader_parameter("drying",drying)


func _wipe(bounds: Rect2, pressure: float, delta: float) -> void:
	if pressed and bounds.has_point(cursor) and not surface.complete:
		var before: int = surface.revision
		var moisture: float = surface.kit.used[1]
		surface.stroke((cursor - bounds.position) / bounds.size, tool, pressure)
		if before != surface.revision:
			texture.update(surface.mask)
			if not brush and surface.kit.used[1] > moisture and not squeak.playing:
				squeak.pitch_scale = randf_range(.82,1.12)
				squeak.play()
			if not rubbing.playing:
				rubbing.pitch_scale = randf_range(0.87, 1.16)
				if brush:
					rubbing.stream = bristle_sound if tool == 0 else preload("res://assets/audio/combat/cloth1.ogg")
				rubbing.play()
	else:
		surface.lift()
	check_time -= delta
	if check_time <= 0 and not surface.complete:
		check_time = 0.3
		var already_washed: bool = surface.washed
		if surface.finish_if_clean():
			texture.update(surface.mask)
			create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera,"fov",59.,.8)
			done = keeps_water
		elif not already_washed and surface.washed:
			texture.update(surface.mask)
			release_tool = true
	prop.visible = active and not surface.complete
	if prop.visible:
		prop.follow(camera, cursor, tool, surface.kit.used[tool], pressure if pressed else 0.0,
				bounds.size.y * surface.radius / surface.mask.get_height(), delta)


func _work_bucket(delta: float, pressure: float) -> void:
	if _dipped > 0.0:
		_fill(delta)
		return
	var target: float = 0.0
	if pad:
		target = controls.tip()
	elif Input.is_key_pressed(KEY_E):
		target = 1.0
	elif dragging and pressed:
		target = clampf((cursor.y - drag_start - 10.) / 65., 0., 1.)
	if pail.zoom < 1.0 or keeps_water:
		target = 0.
	if surface.kit.water <= 0.0:
		target = 1.0
		if surface.complete and hold <= 0:
			if emptying:
				_fill(delta)
				return
			done = true
			opened = false
			return
	pail.tilt = move_toward(pail.tilt, target, delta * (0.57 if target > pail.tilt else 1.4))
	var amount: float = surface.kit.pour(pail.tilt, delta)
	pail.flow = move_toward(pail.flow, minf(1.0, amount / maxf(.45*delta,.00001)), delta*6.)
	if amount > 0.0:
		pail.ripple = .82
		hold = 1.45
		if pad and pail.flow > .08 and not pouring.playing:
			Input.start_joy_vibration(controls.device,.12,.06,.18)
		if not pouring.playing:
			pouring.play()
	pouring.pitch_scale = .86 + .22 * pail.flow + .06 * (1.0 - surface.kit.water)
	pouring.volume_db = linear_to_db(maxf(.0001, pail.flow*.48))
	if pail.flow <= 0.0:
		pouring.stop()
	prop.visible = not surface.complete and pail.tilt < .06 and target == 0.0
	if not prop.visible:
		return
	var centre: Vector2 = canvas.size * .5
	var drained: float = surface.squeeze(tool, pressure*delta*1.15) if pressed else 0.0
	if drained > 0.0:
		if tool == Kit.Tool.SPONGE:
			pail.bloom = minf(1.0, pail.bloom + drained*4.0)
		pail.ripple = 1.0
		if not dip.playing:
			dip.play()
	prop.follow(camera, centre + Vector2(-14, -89 + 23 * prop.press), tool, surface.kit.used[tool],
			pressure, 29.0, delta)
	if brush:
		prop.position.y -= .037 * prop.press
		prop.rotation.z += .22 * sin(Time.get_ticks_msec()*.026) * prop.press
	else:
		prop.scale.x *= 1.0 - .43 * prop.press
		prop.scale.y *= 1.0 - .16 * prop.press


# Emptied, it goes down into the river and comes up with clean water.
func _fill(delta: float) -> void:
	if _dipped <= 0.0:
		pouring.stop()
		dip.play()
	_dipped += delta
	prop.visible = false
	pail.flow = 0.0
	pail.tilt = move_toward(pail.tilt, 0.0, delta * 1.4)
	var share: float = minf(1.0, _dipped / DIP_SECONDS)
	pail.lower = sin(PI * share)
	# The water changes while the bucket is at its lowest.
	if share >= 0.5 and surface.kit.water <= 0.0:
		surface.kit.refill()
		pail.ripple = 1.0
		dip.play()
	if _dipped >= DIP_SECONDS + REST_SECONDS:
		done = true
		opened = false


func _paint() -> void:
	var centre: Vector2 = canvas.size * .5
	# The words go by the last device used, as every prompt does.
	var on_pad: bool = InputGlyphs.on_pad()
	var bucket_key: String = InputGlyphs.trigger_name(false) if on_pad \
			else InputGlyphs.mouse_button_name(MOUSE_BUTTON_RIGHT)
	var wash: String = "Hold " + (InputGlyphs.trigger_name(true) if on_pad
			else InputGlyphs.mouse_button_name(MOUSE_BUTTON_LEFT))
	var change: String = InputGlyphs.mouse_button_name(MOUSE_BUTTON_WHEEL_UP)
	if on_pad:
		change = "%s / %s" % [InputGlyphs.pad_name(JOY_BUTTON_LEFT_SHOULDER),
				InputGlyphs.pad_name(JOY_BUTTON_RIGHT_SHOULDER)]
	var position_hint: String = ["top left", "top right", "bottom left", "bottom right"][surface.next_region]
	if in_game and not introductory and not brush:
		position_hint = "left pane" if surface.next_region == 0 else "right pane"
	var title: String
	var note: String
	var rows: Array[String] = []
	var stage: int = 0
	if not active:
		title = "Taking a break"
		note = "Your work is safe."
		rows = [(InputGlyphs.pad_name(JOY_BUTTON_A) if on_pad
				else InputGlyphs.key_name(KEY_ENTER)) + "   Resume"]
	elif done:
		title = "Fresh water" if emptying else "Clear as day"
		note = "Every last drop."
		if not closing_note.is_empty():
			note = closing_note
		elif keeps_water:
			note = "Not a drop left on it."
		if not in_game:
			rows.append((InputGlyphs.pad_name(JOY_BUTTON_Y) if on_pad
					else InputGlyphs.key_name(KEY_R)) + "   Play again")
		stage = 1
	elif opened:
		stage = 1
		if _dipped > 0.0:
			title = "Fill it up"
			note = "From the river."
		elif surface.kit.water <= 0:
			title = "Every last drop"
			note = "All done." if surface.complete else "Refill for the rest."
			if not surface.complete:
				rows = [bucket_key + "   Refill"]
		elif surface.complete or pail.tilt > .06:
			title = "Empty the bucket"
			note = "Tip it all the way."
			rows = [(InputGlyphs.stick_name(true) + " down" if on_pad
					else "Hold " + InputGlyphs.key_name(KEY_E)) + "   Pour"]
			if not on_pad:
				rows.append("Drag down   Pour")
		elif surface.kit.used[0] > .001:
			title = "Rinse the sponge"
			note = "Squeeze the dirt out."
			rows = [wash + "   Squeeze", bucket_key + "   Return"]
			if pressed and prop.visible and not brush:
				_squeeze_water(centre + Vector2(-14,-54), surface.kit.dirt)
		else:
			title = "Fresh sponge"
			note = "Back to the glass."
			rows = [bucket_key + "   Return"]
	elif surface.complete:
		title = "One last thing"
		note = "Empty the bucket."
		rows = [bucket_key + "   Pick up"]
		stage = 1
	elif tool == Kit.Tool.CLOTH:
		title = "Polish the glass"
		note = "Wipe the " + position_hint + "." if surface.washed else "Wipe away the suds."
		rows = [wash + "   Polish"]
		if not surface.washed:
			rows.append(change + "   Sponge")
		stage = 2
	elif surface.kit.used[0] >= Kit.RINSE_AT:
		title = "Rinse the sponge"
		note = "It’s spreading dirt."
		var radius: float = _bounds().size.y * surface.radius / surface.mask.get_height()
		for i: int in 3:
			var t: float = fposmod(Time.get_ticks_msec()*.0016 + i*.38,1.)
			var drop: Vector2 = cursor + Vector2((i-1)*radius*.46,radius*(.57+1.7*t*t))
			canvas.draw_line(drop,drop+Vector2.DOWN*(1.+t*3.),Color(.29,.14,.05,1.-t*t),2.2,true)
		rows = [bucket_key + "   Bucket", change + "   Cloth"]
		stage = 1
	else:
		title = "Wash the window"
		note = "Scrub the " + position_hint + "." if surface.next_region > 0 else "Scrub off the salt."
		rows = [(InputGlyphs.stick_name(true) if on_pad
				else InputGlyphs.picture("mouse_move")) + "   Move", wash + "   Scrub",
				bucket_key + "   Bucket", change + "   Cloth"]
	if in_game and not done and (not opened or emptying):
		rows.append((InputGlyphs.pad_name(JOY_BUTTON_B) if on_pad
				else InputGlyphs.key_name(KEY_ESCAPE)) + "   Leave")
	if brush:
		title = title.replace("sponge","brush").replace("Wash the window","Scrub the floor")
		title = title.replace("Polish the glass","Wipe the boards").replace("Clear as day","Good as new")
		note = note.replace("Scrub off the salt.","Wet and scrub the mud.").replace("Back to the glass.","Back to the floor.")
		note = note.replace("Squeeze the dirt out.","Swish out the mud.")
		if tool == Kit.Tool.CLOTH and not opened and not surface.complete:
			note = "Mop up the water."
		for i: int in rows.size():
			rows[i] = rows[i].replace("Sponge","Brush").replace("Squeeze","Swish").replace("Polish","Wipe")
	if release_tool and active and not done and not surface.complete:
		note = "Release %s first." % (InputGlyphs.trigger_name(true) if on_pad
				else InputGlyphs.mouse_button_name(MOUSE_BUTTON_LEFT))
	var x: float = centre.x - 233.
	var y: float = centre.y - 121.
	var box: Rect2 = Rect2(x,y,134,(57 if done or emptying else 91)+rows.size()*16)
	canvas.draw_rect(box,Color("211a17ed"))
	canvas.draw_rect(box.grow(-2),Color("ac8454"),false,.55,true)
	canvas.draw_string(FONT,Vector2(x+9,y+19),title,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ffd18a"))
	canvas.draw_string(FONT,Vector2(x+9,y+34),note,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Cream)
	canvas.draw_line(Vector2(x+9,y+40),Vector2(x+125,y+40),Color("966949"),.6)
	for i: int in rows.size():
		var parts: PackedStringArray = rows[i].split("   ")
		var pos: Vector2 = Vector2(x+9,y+54+16*i)
		canvas.draw_string(FONT,pos,parts[0],HORIZONTAL_ALIGNMENT_LEFT,-1,10,
				Color.WHITE if InputGlyphs.has_picture(parts[0]) else Color("efb76b"))
		canvas.draw_string(FONT,pos+Vector2(61,0),parts[1],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Cream)
	if not done and not emptying:
		_icons(Vector2(x+25,box.end.y-23),stage)


func _icons(origin: Vector2, stage: int) -> void:
	for i: int in 3:
		var p: Vector2 = origin + Vector2(42*i,0)
		var ink: Color = Color("ffcf80") if stage == i else Color("b8a58b")
		if stage == i:
			canvas.draw_rect(Rect2(p-Vector2(19,11),Vector2(38,30)),Color("68432d"))
		if i == 0 and brush:
			canvas.draw_rect(Rect2(p-Vector2(10,4),Vector2(20,5)),Color("c27338"))
			canvas.draw_rect(Rect2(p-Vector2(6,7),Vector2(12,3)),Color("e49a56"))
			for x: int in range(-8,9,2):
				var fibre: Color = Cream.lerp(Color("77452a"),surface.kit.used[0])
				canvas.draw_line(p+Vector2(x,1),p+Vector2(x*1.12,6),fibre,1.5)
		elif i == 0:
			var gold: Color = Color("f4b855").lerp(Color("8e5631"),surface.kit.used[0])
			canvas.draw_circle(p-Vector2(3,0),6,gold)
			canvas.draw_circle(p+Vector2(3,0),6,gold)
			for hole: Vector2 in [Vector2(-5,-2),Vector2(1,-3),Vector2(4,2),Vector2(-2,2)]:
				canvas.draw_circle(p+hole,1.1,Color("764522"))
		elif i == 1:
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-8,-5),p+Vector2(8,-5),
					p+Vector2(6,6),p+Vector2(-6,6)]),Color("ba7846"))
			for h: int in [-3,4]:
				canvas.draw_line(p+Vector2(-7,h),p+Vector2(7,h),Color("4a3026"),1.3)
			if surface.kit.water > 0:
				var liquid: Color = Color("72c7ce").lerp(Color("744331"),sqrt(surface.kit.dirt))
				canvas.draw_line(p+Vector2(-7,-5),p+Vector2(7,-5),liquid,3)
		else:
			var linen: Color = Cream.lerp(Color("94877a"),surface.kit.used[1])
			canvas.draw_rect(Rect2(p-Vector2(8,5),Vector2(16,11)),linen)
			canvas.draw_rect(Rect2(p-Vector2(5,5),Vector2(2,11)),Color("af4b31"))
		var caption: String = ["Wash","Empty" if surface.complete else "Rinse","Polish"][i]
		if brush:
			caption = caption.replace("Wash","Scrub").replace("Polish","Wipe")
		canvas.draw_string(FONT,p+Vector2(-19,16),caption,HORIZONTAL_ALIGNMENT_CENTER,38,9,ink)


func _squeeze_water(start: Vector2, dirt: float) -> void:
	var colour: Color = Color("83caca").lerp(Color("78503a"),sqrt(dirt))
	for i: int in 13:
		var t: float = fposmod(Time.get_ticks_msec()*.004 + i*.29,1.)
		var point: Vector2 = start + Vector2(3.*sin(i*34.),28.*t*t)
		canvas.draw_line(point,point+Vector2(0,2.+4.*t),colour.lightened(.26),1.3,true)
