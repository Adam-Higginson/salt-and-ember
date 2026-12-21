extends Node
## A second visit to the woodland stone. The storm and save flags belong to
## the night director. One cancellable timeline owns the actors until rescue.
## The song works, then something answers it: the fog takes hold of Clem and the
## player hangs on until the two of them finish the tune and wake the lantern.

signal hummed
signal rescued

enum ShrineBeat { OFF, INTRO, HUM, SONG, PULL, RESCUE }

const NightNotice = preload("res://scripts/night/night_notice.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const Pull = preload("res://scripts/night/shrine_pull.gd")
const Boulder = preload("res://scripts/night/shrine_boulder.gd")
const BODY: PackedScene = preload("res://scenes/prototype/lantern_body.tscn")
const HOLLOW: PackedScene = preload("res://hollow/foe.tscn")
const CLINK: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
const WIND: AudioStream = preload("res://assets/audio/combat/swing.tres")
const MIST: AudioStream = preload("res://assets/audio/briar/mist.wav")
# Face of the inscription and the axis across it, in world space.
const FRONT: Vector3 = Vector3(-0.938, 0, -0.347)
const ACROSS: Vector3 = Vector3(-0.347, 0, 0.938)

var stage: ShrineBeat = ShrineBeat.OFF

var _player: Player3D
var _twin: Crewmate
var _hero: CharacterModel
var _clem: CharacterModel
var _walk: HomeWalk
var _duellist: Duellist
var _storm: IslandStorm
var _stone: Node3D
var _ground: Terrain3D
var _spirit: LanternSpirit
var _sleeping: LanternFace
var _camera: Camera3D
var _notice: NightNotice = NightNotice.new()
var _voice: Voice
var _pull: Pull
var _boulder: Boulder
var _marks: ShaderMaterial
var _key: OmniLight3D
var _contact: Marker3D
var _shade: Crab
var _sequence: Tween
var _centre: Vector3
var _previous: Camera3D
var _before: Transform3D
var _directed: bool
var _saved_fog: float


func setup(world: Node3D, player: Player3D) -> void:
	add_child(_notice)
	_player = player
	_walk = world.get_node(^"Walk") as HomeWalk
	_twin = world.get_node(^"Islanders/Twin") as Crewmate
	_hero = player.get_node(^"Model/Character") as CharacterModel
	_duellist = player.get_node(^"Duellist") as Duellist
	_storm = world.get_node(^"IslandStorm") as IslandStorm
	_stone = world.get_node(^"ShrineWood/ShrineStone") as Node3D
	_ground = GroundSnap.terrain_in(get_tree())
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	_sleeping = BODY.instantiate() as LanternFace
	_sleeping.strength = 0.0
	_sleeping.swell = 0.0
	_sleeping.expression = LanternFace.Look.ASLEEP
	add_child(_sleeping)
	_sleeping.remove_from_group(LanternFace.GROUP)
	_sleeping.set_process(false)
	_place_lantern.call_deferred()


## Stands the great stone in the wood, once the night has begun.
func raise_stone() -> void:
	if _boulder != null:
		return
	_boulder = Boulder.new()
	add_child(_boulder)
	if not _boulder.raise(_stone, _site(1.5, 0.0).y):
		_boulder.queue_free()
		_boulder = null


func sync_sleeping(awake: bool) -> void:
	_sleeping.visible = not awake


func begin() -> void:
	if stage != ShrineBeat.OFF:
		return
	stage = ShrineBeat.INTRO
	_previous = get_viewport().get_camera_3d()
	_before = _twin.global_transform
	_directed = _twin.directed
	_twin.directed = true
	_twin.set_present(true)
	(_twin.get_node(^"Walker") as GroundWalker).stop()
	_clem = (_twin.get_node(^"Animator") as CrewAnimator).character
	_saved_fog = _storm.closed_depth_fog
	_player.controls_enabled = false
	# The knife would come out again every frame, in the hand that holds hers.
	_duellist.set_process(false)
	_duellist.knife.hide()
	_player.add_collision_exception_with(_twin)
	_player.reset_motion()
	_walk.hud.hide()
	_centre = _site(2.65, 0.0)
	_player.global_position = _site(2.65, -0.69)
	_twin.global_position = _site(2.65, 0.69)
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_player.face_towards(_stone.global_position)
	_twin.face_towards(_stone.global_position)
	_contact = Marker3D.new()
	add_child(_contact)
	_contact.global_position = _centre + Vector3.UP * 0.94
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.near = 0.02
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.make_current()
	_key = OmniLight3D.new()
	add_child(_key)
	_key.global_position = _site(1.7, 0.0) + Vector3.UP * 1.45
	_key.omni_range = 5.0
	_key.light_color = Color("b3d8ff")
	_key.light_energy = 0.7
	_key.light_volumetric_fog_energy = 0.12
	_voice = Voice.new()
	add_child(_voice)
	_pull = Pull.new()
	add_child(_pull)
	_pull.held_on.connect(_held)
	for child: Node in _stone.get_children(true):
		if child is MeshInstance3D:
			_marks = (child as MeshInstance3D).material_overlay as ShaderMaterial
			if _marks != null:
				break
	_frame(_centre + FRONT * 2.6 + Vector3.UP * 1.1,
			_stone.global_position + Vector3.UP * 1.1, 46)
	_sequence = create_tween()
	_line(&"start_hum")
	_sequence.tween_callback(_prompt)


func reset() -> void:
	if stage == ShrineBeat.OFF:
		return
	_release()
	_twin.global_transform = _before
	_twin.reset_physics_interpolation()
	_twin.set_present(true)
	_sleeping.show()
	_spirit.hide()


func _site(forward: float, side: float) -> Vector3:
	var spot: Vector3 = _stone.global_position + FRONT * forward + ACROSS * side
	spot.y = GroundSnap.height_or_sea(_ground, spot.x, spot.z)
	return spot


func _place_lantern() -> void:
	if not is_inside_tree():
		return
	_sleeping.global_position = _site(1.68, -0.64) + Vector3.UP * 0.24
	_sleeping.look_at(_sleeping.global_position + FRONT)
	_sleeping.reset_physics_interpolation()


func _prompt() -> void:
	stage = ShrineBeat.HUM
	_notice.show_text("%s    Hum Nell’s song" % _button(), 3600.0)


func _button() -> String:
	var pad: bool = not Input.get_connected_joypads().is_empty()
	var device: ActionPrompt.Device = ActionPrompt.Device.PAD if pad \
			else ActionPrompt.Device.KEYBOARD_MOUSE
	return ActionPrompt.button_name(&"interact", device)


func _input(event: InputEvent) -> void:
	if stage != ShrineBeat.HUM or _walk.conversation.is_active() \
			or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	_sequence.kill()
	_notice.clear()
	stage = ShrineBeat.SONG
	_sequence = create_tween()
	_sound(Hum.recording(), -10.0)
	_key.light_color = Color("ffbf66")
	_frame(_site(3.85, 0) + Vector3.UP * 1.66,
			_stone.global_position + Vector3.UP, 29)
	for i: int in Hum.LENGTHS.size():
		if i == 1:
			_sequence.tween_callback(_sound.bind(Hum.recording(), -13.0, 0.995, 0.55))
		_sequence.tween_method(_glow, float(i), float(i + 1), Hum.LENGTHS[i])
	_sequence.tween_callback(func() -> void: hummed.emit())
	_sequence.tween_interval(0.45)
	_sequence.tween_callback(_delight)
	_sequence.tween_method(_reach, 0.0, 1.0, 0.8)
	_line(&"worked")
	_sequence.tween_interval(0.35)
	_sequence.tween_callback(_answer)
	_sequence.tween_method(_glow, 3.0, 0.0, 1.3)
	_sequence.tween_interval(0.5)
	_sequence.tween_callback(_fog_comes)
	_sequence.tween_method(_creep, 0.0, 1.0, 2.3)
	_sequence.tween_callback(_seize)


# She has held on: both hands now, and Clem is hauled closer. Then the end of
# the tune, whole, before anything else happens. The children do this part.
func _held() -> void:
	_notice.clear()
	stage = ShrineBeat.RESCUE
	_sequence = create_tween()
	_sequence.tween_method(_pull.wind, 2.4, 0.25, 1.15).set_trans(Tween.TRANS_SINE)
	_sequence.tween_callback(_together)
	_sequence.tween_method(_strain, 0.0, 1.0, Hum.melody_seconds() + 0.55)
	_sequence.tween_callback(_ember)
	_sequence.tween_method(_wake, 0.0, 1.0, 2.1)
	_sequence.tween_callback(_shield)
	_sequence.tween_method(_flare, 0.0, 1.0, 1.8)
	_sequence.tween_interval(0.35)
	_sequence.tween_callback(_close)
	_line(&"alright")
	_sequence.tween_callback(_notice_beacon)
	_sequence.tween_interval(0.9)
	_line(&"better")
	_sequence.tween_callback(_finish)


func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.fov = fov


func _line(section: StringName) -> void:
	_sequence.tween_callback(_read.bind(section))


func _read(section: StringName) -> void:
	var shot: Tween = _sequence
	shot.pause()
	await Voice.talk(_walk.conversation, section)
	if shot.is_valid():
		shot.play()


func _sound(stream: AudioStream, db: float, pitch: float = 1.0, offset: float = 0.0) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = db
	sound.pitch_scale = pitch
	_camera.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play(offset)


func _glow(level: float) -> void:
	_key.light_energy = 0.48 + level * 0.68
	if _boulder != null:
		_boulder.sing(level / Hum.LENGTHS.size())
	elif _marks != null:
		_marks.set_shader_parameter(&"song", level)


# It worked. Clem is the one who takes a hand, because she's happy.
func _delight() -> void:
	_player.global_position = _site(2.65, -0.47)
	_twin.global_position = _site(2.65, 0.47)
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_player.face_towards(_twin.global_position + FRONT * 0.5)
	_twin.face_towards(_player.global_position + FRONT * 0.5)
	_contact.global_position = _centre + FRONT * 0.12 + Vector3.UP * 0.74
	_frame(_centre + FRONT * 2.5 + Vector3.UP * 1.25, _centre + Vector3.UP * 0.98, 38)
	_feel(_hero, &"smile", 1.0)
	_feel(_clem, &"smile", 1.0)
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.reach_for = _contact


func _reach(amount: float) -> void:
	if _clem != null:
		_clem.reach = smoothstep(0.0, 0.6, amount)
	if _hero != null:
		_hero.reach = smoothstep(0.35, 1.0, amount)


# The carving dies away note by note. Clem's smile goes before her head turns.
func _answer() -> void:
	_sound(Hum.recording(), -7.0, 0.42)
	_key.light_color = Color("cee5ff")
	_feel(_clem, &"worried", 1.0, 0.5)
	var face: Vector3 = _twin.global_position + Vector3.UP * 1.12
	_frame(face + FRONT * 1.05 - ACROSS * 0.62 + Vector3.UP * 0.06, face - ACROSS * 0.06, 34)
	var turn: Tween = _sequence_child()
	turn.tween_interval(0.85)
	turn.tween_callback(_look_right)


func _look_right() -> void:
	_twin.face_towards(_twin.global_position + ACROSS + FRONT * 0.75)
	_feel(_clem, &"surprised", 0.8, 0.2)


# A side movement that dies with the timeline it belongs to.
func _sequence_child() -> Tween:
	return _camera.create_tween()


# Low in the grass: the fog has a side it comes from, and something in it.
func _fog_comes() -> void:
	_sound(MIST, -6.0, 0.8)
	_sound(WIND, -8.0, 0.42)
	_feel(_hero, &"worried", 1.0)
	_player.face_towards(_site(2.65, 3.0))
	_shade = HOLLOW.instantiate() as Crab
	_shade.collision_layer = 0
	_shade.collision_mask = 0
	add_child(_shade)
	_shade.remove_from_group(LockOn.GROUP)
	_shade.set_physics_process(false)
	_shade.global_position = _site(2.2, 3.6)
	_shade.look_at(_shade.global_position - ACROSS)
	_shade.reset_physics_interpolation()
	_key.light_energy = 0.7
	_frame(_site(5.1, 0.35) + Vector3.UP * 0.34, _site(2.65, 0.55) + Vector3.UP * 0.72, 48)


func _creep(amount: float) -> void:
	_storm.closed_depth_fog = lerpf(_saved_fog, _saved_fog + 0.06, amount)
	_shade.global_position = _site(2.2, lerpf(3.6, 2.9, amount))


func _seize() -> void:
	stage = ShrineBeat.PULL
	_lower_arms()
	_key.light_energy = 0.0
	_shade.hide()
	_storm.closed_depth_fog = _saved_fog
	_pull.ready_up(_hero, _clem, Transform3D(
			Basis(ACROSS.normalized(), Vector3.UP, ACROSS.normalized().cross(Vector3.UP)),
			_stone.global_position))
	_pull.begin(_camera)
	_notice.show_text("Hold %s    Don’t let go" % _button(), 3600.0, true)


func _together() -> void:
	_pull.rest_on(&"brace")
	_pull.loose_camera()
	_key.light_color = Color("b3d8ff")
	_key.light_energy = 1.0
	_key.global_position = _site(4.4, 0.2) + Vector3.UP * 1.7
	_frame(_site(5.0, 0.0) + Vector3.UP * 0.98, _site(3.1, -0.02) + Vector3.UP * 0.82, 38)
	_feel(_hero, &"worried", 0.45, 0.3)
	_feel(_clem, &"worried", 0.7, 0.3)
	_sound(Hum.recording(), -9.0)
	_sound(Hum.recording(), -12.0, 0.995)


func _strain(amount: float) -> void:
	_pull.wind(0.62 + 0.2 * sin(amount * 7.0))
	_frame(_site(lerpf(5.0, 4.75, amount), 0.0) + Vector3.UP * 0.98,
			_site(3.1, -0.02) + Vector3.UP * 0.82, 38)


func _feel(actor: CharacterModel, mood: StringName, much: float, seconds: float = 0.2) -> void:
	var face: FacePerformer = FacePerformer.of(actor)
	if face != null:
		face.set_mood(mood, much, seconds)


func _lower_arms() -> void:
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.reach = 0.0
			actor.reach_for = null


func _ember() -> void:
	_storm.closed_depth_fog = _saved_fog
	var spot: Vector3 = _sleeping.global_position
	_frame(spot + FRONT * 0.86 + Vector3.UP * 0.69, spot + Vector3.UP * 0.04, 38)
	_key.global_position = spot + FRONT * 0.52 + Vector3.UP * 0.34
	_key.light_color = Color("ffb553")
	_sleeping.set_process(true)
	_sound(CLINK, -6.0, 1.35)


func _wake(amount: float) -> void:
	var spark: float = maxf(0.0, sin(minf(1.0, amount / 0.31) * PI)) * 0.43
	var flame: float = spark + smoothstep(0.4, 0.76, amount)
	_sleeping.swell = flame
	_sleeping.strength = flame
	_key.light_energy = 0.11 + flame * 0.9
	if amount > 0.86:
		_sleeping.expression = LanternFace.Look.SURPRISED
	elif amount > 0.52:
		_sleeping.expression = LanternFace.Look.TIRED


func _shield() -> void:
	_pull.stop()
	_shade.show()
	_shade.global_position = _site(2.65, 1.9)
	_player.global_position = _site(2.65, -0.62)
	_twin.global_position = _site(2.75, -0.08)
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_player.face_towards(_shade.global_position)
	_twin.face_towards(_shade.global_position)
	_feel(_hero, &"surprised", 1.0)
	_feel(_clem, &"surprised", 1.0)
	_contact.global_position = _sleeping.global_position
	_sleeping.hide()
	_spirit.hold_at(_contact, true)
	_spirit.show()
	_spirit.face_actor(_shade)
	_spirit.face().direct("determined")
	_key.omni_range = 8.0
	_storm.ease_dial(&"fog", 0.6, 1.75)
	_sound(Hum.recording(), -9.0)
	_frame(_centre + FRONT * 2.12 + Vector3.UP * 1.58,
			_centre + ACROSS * 0.35 + Vector3.UP, 58)


func _flare(amount: float) -> void:
	var rise: float = smoothstep(0.0, 0.31, amount)
	var away: float = smoothstep(0.29, 0.98, amount)
	var flash: float = sin(PI * smoothstep(0.24, 0.81, amount))
	_contact.global_position = _sleeping.global_position.lerp(
			_site(2.75, 0.52) + Vector3.UP * 1.3, rise)
	_key.global_position = _contact.global_position + FRONT * 0.4
	_key.light_energy = 0.8 + 16.0 * flash
	_spirit.face().swell = 1.0 + flash
	_shade.global_position = _site(2.65, 1.9 + away * 4.1) - Vector3.UP * away * away * 2.3
	_shade.rotation.z = -0.46 * away


func _close() -> void:
	_shade.queue_free()
	_shade = null
	_contact.global_position = _site(2.95, 0.72) + Vector3.UP * 1.12
	_key.global_position = _contact.global_position + FRONT * 0.4
	_key.light_energy = 1.1
	_player.face_towards(_contact.global_position + FRONT * 0.6)
	_twin.face_towards(_contact.global_position + FRONT * 0.6)
	_feel(_hero, &"smile", 0.5)
	_feel(_clem, &"smile", 0.7)
	_spirit.face_actor(_camera)
	_spirit.face().direct("tired")
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.watch = _spirit
	_frame(_site(5.0, 0.3) + Vector3.UP * 1.05, _site(2.8, 0.05) + Vector3.UP * 0.92, 40)


# He is the first to see that the big light has gone.
func _notice_beacon() -> void:
	# The end of a conversation lets everyone in it go, him too.
	_spirit.hold_at(_contact, true)
	_spirit.face_actor(_camera)
	_spirit.face().direct("worried")
	_feel(_hero, &"worried", 0.6, 0.4)
	_feel(_clem, &"worried", 0.6, 0.4)


func _finish() -> void:
	_release()
	_spirit.snap_to_player()
	_player.camera_rig.look_along(FRONT)
	rescued.emit()


func _release() -> void:
	_notice.clear()
	stage = ShrineBeat.OFF
	_sequence.kill()
	_glow(0.0)
	_lower_arms()
	_pull.stop()
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.watch = null
			var face: FacePerformer = FacePerformer.of(actor)
			if face != null:
				face.release()
	_storm.closed_depth_fog = _saved_fog
	_twin.directed = _directed
	_previous.make_current()
	_player.show()
	_player.controls_enabled = true
	_duellist.set_process(true)
	_player.remove_collision_exception_with(_twin)
	_walk.hud.show()
	_spirit.let_go()
	_spirit.face_actor(null)
	_spirit.face().release()
	_spirit.face().swell = 1.0
	_sleeping.set_process(false)
	_sleeping.expression = LanternFace.Look.ASLEEP
	_sleeping.swell = 0
	_sleeping.strength = 0
	_sleeping.snap()
	for node: Node in [_camera, _key, _contact, _voice, _shade, _pull]:
		if is_instance_valid(node):
			node.queue_free()
