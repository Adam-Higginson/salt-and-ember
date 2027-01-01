extends Node3D
## The first push. Cut on the step into the skiff and back to the rope job.
## Blender time stops at the end of an acting beat until the reader advances.
const Cast := preload("res://scripts/first_voyage/repair/inspection_cast.gd")
const Parts := preload("res://scripts/first_voyage/repair/boat_parts.gd")
const Faces := preload("res://scripts/first_voyage/balcony_faces.gd")
const Work := preload("res://scripts/first_voyage/pier_work.gd")
const SEAM := Vector3(.565, -.012, .63)
var cast := Cast.new()
var words := Conversation.new()
var camera := Camera3D.new()
var seconds := 0.0
var _hull: Parts
var _coil: Node3D
var _light := OmniLight3D.new()
var _focus := CameraAttributesPractical.new()
var _clem := Faces.Twin.new()
var _hero := Faces.Twin.new()
var _gate := -1
var _limit := 0.0
var _held := 0.0
var _black := ColorRect.new()
var _fade_time := 0.0


func start(boat: Rowboat, parts: Parts, player: Player3D) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_hull = parts
	cast.boat = boat
	add_child(cast)
	cast.setup(Game.look == PlayerLook.Body.GIRL)
	_clem.bind(cast.twin)
	_hero.bind(cast.hero)
	_coil = Work.COIL.instantiate() as Node3D
	add_child(_coil)
	_coil.position = Work.FEET + Vector3(-.48, 0, -.08)
	_coil.scale = Vector3.ONE * .78
	add_child(_light)
	_light.light_color = Color("ffdfbc")
	_light.light_specular = .09
	_light.omni_range = 2.5
	add_child(camera)
	camera.near = .025
	camera.attributes = _focus
	_focus.dof_blur_far_enabled = true
	camera.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	words.box = preload("res://ui/dialogue_box.tscn").instantiate() as DialogueBox
	layer.add_child(words.box)
	layer.add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	add_child(words)
	words.cue.connect(_cue)
	frame(0.0)
	words.play(&"stranded_lantern", player, &"first_push")


func finish() -> void:
	set_process(false)
	_black.hide()
	_hull.set_seep(-1.0)
	_hero.release()
	_clem.release()
	hide()
	queue_free()


func _cue(key: StringName, args: PackedStringArray) -> void:
	if key == &"wait" and not words.is_skipping():
		_limit = args[0].to_float()
		_gate = words.hold(self)
		_held = 0.0


func _process(delta: float) -> void:
	var last := seconds
	seconds = _advance(delta)
	if last < 5.6 and seconds >= 5.6:
		_sound(preload("res://assets/audio/reef/wood_step_1.wav"), -13.0, .87)
	if last < 8.7 and seconds >= 8.7:
		_sound(preload("res://assets/audio/reef/splash_2.wav"), -20.0, 1.48)
	if last < 12.42 and seconds >= 12.42:
		var laugh := "res://assets/third_party/elevenlabs/balcony/reply.ogg"
		if ResourceLoader.exists(laugh):
			_sound(load(laugh) as AudioStream, 2.0, 1.0)
	if seconds >= _limit:
		if _gate < 0:
			_held += delta
		else:
			var ticket := _gate
			_gate = -1
			# Finish each gesture beneath its line. A longer read holds the
			# composition with live blinks instead of cutting away early.
			for stop: float in [3.96, 13.94, 15.96, 19.55, 21.96, 25.95, 27.96, 28.0]:
				if stop > seconds:
					_limit = stop
					break
			words.release(ticket)
			if is_queued_for_deletion():
				return
	frame(seconds)


# Pause the acting clock while the twins board or disembark off camera.
# Wait for the reader to dismiss the last line before fading out.
func _advance(delta: float) -> float:
	var next := minf(_limit, seconds + delta)
	for cut: float in [4.0, 22.0]:
		if seconds < cut and next >= cut - .04 and _limit >= cut:
			_fade_time += delta
			_black.modulate.a = smoothstep(0, .48, _fade_time)
			if _fade_time < .68:
				return cut - .04
			_fade_time = 0.0
			return cut
		if seconds >= cut and seconds < cut + .65:
			_black.modulate.a = 1.0 - smoothstep(cut + .08, cut + .65, next)
	return next


func _sound(clip: AudioStream, volume: float, pitch: float) -> void:
	var sound := AudioStreamPlayer.new()
	add_child(sound)
	sound.stream = clip
	sound.volume_db = volume
	sound.pitch_scale = pitch
	sound.play()


func frame(t: float) -> void:
	camera.near = .025
	cast.frame(t)
	_coil.visible = t >= 22.0
	_hull.set_seep(maxf(0, t - 8.0))
	_faces(t)
	if t < 4.0:
		var u := smoothstep(0, 4, t)
		_shot(Vector3(-63.15 - 1.95*u, 2.87, 70.62), Vector3(-68.4, 2.04, 70.26), 35, 8.6)
	elif t < 8.0:
		var u := smoothstep(4, 8, t)
		_aboard(Vector3(2.02, 1.08 - .23*u, -.04), Vector3(.08, .39, .58), 34, 2.5)
	elif t < 11.0:
		var u := smoothstep(8, 11, t)
		_aboard(Vector3(.035 + .09*u, .38, .41), SEAM + Vector3(-.08, -.035, 0), 32, .78)
	elif t < 16.0:
		var u := smoothstep(11, 16, t)
		_aboard(Vector3(1.68 - .14*u, .68, .55), Vector3(.19, .485, .54), 26, 1.81)
	elif t < 22.0:
		var u := smoothstep(19.22, 21.86, t)
		# Rise over the bracing wrist as the eye follows the timber to the fork.
		camera.near = .025 + .33*u
		_aboard(Vector3(.055 + .405*u, .39 + .275*u, .54 + .085*u),
				SEAM + Vector3(-.025, .036 + .174*u, -.665*u), 37 + 3*u, 1.0)
	else:
		var u := smoothstep(22, 28, t)
		_shot(Vector3(-69.99 - u, 2.44 + .65*u, 70.66 - .7*u),
				Vector3(-67.5, 2.04, 70.43), 41 + 5*u, 3 + 9*u)


func _aboard(eye: Vector3, aim: Vector3, fov: float, depth: float) -> void:
	_shot(cast.boat.to_global(eye), cast.boat.to_global(aim), fov, depth)


func _shot(eye: Vector3, aim: Vector3, fov: float, depth: float) -> void:
	camera.global_position = eye
	camera.look_at(aim)
	camera.fov = fov
	_focus.dof_blur_far_distance = depth
	_focus.dof_blur_far_transition = depth * .8
	_focus.dof_blur_amount = .082
	_light.global_position = aim.move_toward(eye, .82) + Vector3.UP * .47
	_light.light_energy = .52


func _faces(t: float) -> void:
	var now := t + _held
	var grin := 1.0 - smoothstep(6, 9, t) + smoothstep(22, 24, t)
	var shock := Faces._beat(t, 9.8, 11, 12.2, 13.7)
	var study := Faces._beat(t, 13, 15, 21.9, 23)
	var laugh := Faces._beat(t, 12.15, 12.64, 13.53, 14.05)
	var first := Faces._blink(t, [1.5, 5.2, 11.98, 15.8, 19.6, 23.9, 27.1])
	var other := Faces._blink(t, [.75, 4.3, 10.45, 14.9, 18.8, 22.4, 26.6])
	_clem.look(.12 * sin(now*2), .53 * (study + shock))
	_clem.eyes(maxf(first, Faces._blink(fmod(_held, 3.74), [1.8])), .45 * study, .8 * shock, .43 * grin)
	_clem.brows(.8 * shock, .53 * study, .58 * grin)
	_clem.mouth(now, words.is_typing(), .88 * grin, .43 * study, 0)
	if not words.is_typing():
		_clem.shape(&"Fcl_MTH_O", .65 * shock)
	_hero.look(-.4 * laugh, .65 * study)
	_hero.eyes(maxf(other, Faces._blink(fmod(_held, 4.13), [2.3])), .49 * study, .1, laugh)
	_hero.brows(.3 * shock, .48 * study * (1.0 - laugh), .75 * laugh)
	_hero.mouth(now, false, .6 * grin + laugh, .35 * study, .65 * laugh)
