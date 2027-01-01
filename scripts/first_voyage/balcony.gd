extends Node3D
## The twins at the rail. Cue times are absolute seconds on the Blender timeline.
## The dialogue reader owns each pause. Never run the reaction before the reply.
const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const BOY := preload("res://data/characters/cast/twin_boy.tres")
const GIRL := preload("res://data/characters/cast/twin_girl.tres")
const PLAYER_EXIT := Vector3(-0.47, 0, -0.39)
const CLEM_EXIT := Vector3(-2.15, 0, -1.05)
const ANSWER := 21.5

var hero: CharacterModel
var twin: CharacterModel
var faces := preload("res://scripts/first_voyage/balcony_faces.gd").new()
var focus := CameraAttributesPractical.new()
var camera: Camera3D
var words: Conversation
var seconds := 0.0
var _limit := 0.0
var _gate := -1
var _held := 0.0
var _old_focus: CameraAttributes
var _bounce := OmniLight3D.new()
var _laugh := AudioStreamPlayer.new()
var _chuckle := AudioStreamPlayer.new()


func stage(shot: Camera3D, dialogue: Conversation, girl: bool) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = shot
	_old_focus = shot.attributes
	focus.dof_blur_far_enabled = true
	camera.attributes = focus
	camera.make_current()
	words = dialogue
	words.cue.connect(_on_cue)
	hero = _actor(GIRL if girl else BOY, "res://assets/placeholder/anims/balcony/hero_girl.glb"
			if girl else "res://assets/placeholder/anims/balcony/hero_boy.glb")
	twin = _actor(BOY if girl else GIRL, "res://assets/placeholder/anims/balcony/clem_boy.glb"
			if girl else "res://assets/placeholder/anims/balcony/clem_girl.glb")
	faces.setup(hero, twin)
	_voice(_laugh, "res://assets/third_party/elevenlabs/balcony/clem.ogg", -7.0)
	_voice(_chuckle, "res://assets/third_party/elevenlabs/balcony/reply.ogg", 8.0)
	_bounce.light_color = Color("ffe0ba")
	_bounce.omni_range = 2.4
	_bounce.light_specular = 0.12
	add_child(_bounce)
	frame(0.0)


# Keep the voices with the shot so skipping also ends their tails.
func _voice(sound: AudioStreamPlayer, path: String, level: float) -> void:
	add_child(sound)
	if ResourceLoader.exists(path):
		sound.stream = load(path) as AudioStream
	sound.volume_db = level


func _actor(parts: CharacterParts, path: String) -> CharacterModel:
	var actor := CharacterModel.new()
	actor.parts_override = parts
	add_child(actor)
	if ResourceLoader.exists(path):
		actor.learn(&"Balcony", path)
	return actor


func _on_cue(cue: StringName, args: PackedStringArray) -> void:
	if cue != &"wait" or words.is_skipping():
		return
	_gate = words.hold(self)
	_limit = args[0].to_float()
	_held = 0.0


func _process(delta: float) -> void:
	if _gate < 0 and seconds >= _limit:
		_held += delta
	var previous := seconds
	var next := seconds + delta
	seconds = minf(next, _limit)
	if _gate >= 0 and seconds >= _limit:
		var ticket := _gate
		_gate = -1
		if seconds < 4.5:
			_limit = 4.4
		elif seconds < 10.0:
			_limit = 9.95
		elif seconds < 19.2:
			_limit = 19.15
		elif seconds < ANSWER:
			_limit = ANSWER
		elif seconds < 26.5:
			_limit = 26.4
		else:
			_limit = 30.7
		words.release(ticket)
		if is_queued_for_deletion():
			return
		seconds = minf(next, _limit)
	if previous < 22.16 and seconds >= 22.16 and _laugh.stream != null:
		_laugh.play()
	if previous < 22.96 and seconds >= 22.96 and _chuckle.stream != null:
		_chuckle.play()
	frame(seconds)


func finish() -> void:
	set_process(false)
	words.cue.disconnect(_on_cue)
	camera.attributes = _old_focus
	faces.clear()
	hide()
	queue_free()


func frame(t: float) -> void:
	hero.hold(&"Balcony", t)
	twin.hold(&"Balcony", t)
	var speaking: StringName = &"clem" if words.is_typing() else &""
	if t >= ANSWER and t < 22.3 and _gate >= 0:
		speaking = &"hero"
	faces.frame(t, speaking, _held)
	_bounce.visible = true
	if t < 4.5:
		_scope(t)
	elif t < 26.5:
		_rail(t)
	else:
		_stairs(t)


func _scope(t: float) -> void:
	var side := Nest.BARREL.cross(Vector3.UP)
	var pivot := Nest.TRIPOD - Nest.BARREL * 0.86
	hero.position = pivot
	twin.position = pivot + side * 0.45 - Nest.BARREL * 0.22
	hero.basis = Basis.looking_at(Nest.BARREL)
	twin.basis = hero.basis
	var u := smoothstep(0.0, 4.5, t)
	_shot(pivot + side * (1.46 + u * 0.34) + Nest.BARREL * (1.55 - u * 0.08) + Vector3.UP * 1.43,
			pivot + side * 0.25 + Vector3.UP * 1.08, 30, 2.03)


func _rail(t: float) -> void:
	var a := Vector3(-Nest.SIDE[3].x, 0, Nest.SIDE[3].y)
	var b := Vector3(-Nest.SIDE[4].x, 0, Nest.SIDE[4].y)
	var side := (a - b).normalized()
	var fore := Vector3.UP.cross(side)
	var centre := (a + b) * 0.5 - fore * 0.26
	hero.position = centre - side * 0.23
	twin.position = centre + side * 0.23
	hero.basis = Basis.looking_at(fore)
	twin.basis = hero.basis
	if t < 10.0:
		var u := smoothstep(4.5, 10.0, t)
		_shot(centre + fore * (3.3 - u * 0.29) + side * -0.64 + Vector3.UP * 0.39,
				centre + Vector3.UP * 0.88, 34, 3.4)
	elif t < 16.0:
		var u := smoothstep(10.0, 16.0, t)
		_bounce.visible = false
		var eye := Vector3(-1.45, 1.36, 2.05)
		var boat := to_local(DayRowing.WEST + Vector3.UP * 0.5)
		# Clear both twins’ hair without changing the angle down to the jetty.
		_shot(eye.move_toward(boat, 1.0), boat,
				lerpf(41, 34, u), 85)
	else:
		var u := smoothstep(16.0, 21.5, t)
		var laugh := smoothstep(ANSWER, 26.5, t)
		var reaction := t >= ANSWER and words.choices_waiting() == 0
		_shot(centre + fore * (1.55 - u * 0.035 - laugh * 0.022) + side * -0.38
				+ Vector3.UP * 1.03, centre + Vector3.UP * (1.205 if reaction else 1.10),
				23.5 if reaction else 30.0, 1.55)


func _stairs(t: float) -> void:
	hero.position = PLAYER_EXIT
	twin.position = CLEM_EXIT
	hero.basis = Basis.looking_at(CLEM_EXIT - PLAYER_EXIT)
	twin.basis = Basis.looking_at(Vector3(-0.9, 0, -0.4)).rotated(Vector3.UP, -1.52)
	var u := smoothstep(26.5, 32.0, t)
	_shot(Vector3(0.62, 1.67, -0.58).lerp(Vector3(0.86, 2.04, -0.57), u),
			CLEM_EXIT + Vector3(0, 0.76, -0.28), 35 + u * 5.0, 5.6)


func _shot(eye: Vector3, target: Vector3, lens: float, far_focus: float) -> void:
	camera.global_position = to_global(eye)
	camera.look_at(to_global(target))
	camera.fov = lens
	focus.dof_blur_amount = 0.064
	focus.dof_blur_far_distance = far_focus
	focus.dof_blur_far_transition = 1.8
	_bounce.position = target + (eye - target).normalized() * 1.10 + Vector3.UP * 0.49 + Vector3.RIGHT * 0.38
	_bounce.light_energy = 0.56
