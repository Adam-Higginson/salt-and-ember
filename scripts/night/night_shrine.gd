extends Node
## A second visit to the woodland stone. The storm and save flags belong to
## the night director. One cancellable timeline owns the actors until rescue.

signal hummed
signal rescued

enum ShrineBeat { OFF, INTRO, HUM, SWEEP, SEARCH, RESCUE }

const NightNotice = preload("res://scripts/night/night_notice.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const BODY: PackedScene = preload("res://scenes/prototype/lantern_body.tscn")
const HOLLOW: PackedScene = preload("res://hollow/foe.tscn")
const CLINK: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
const WIND: AudioStream = preload("res://assets/audio/combat/swing.tres")
const STEP: AudioStream = preload("res://assets/audio/combat/footstep02.ogg")
const Takes = preload("res://scripts/night/night_recordings.gd")
const Shadow = preload("res://scripts/weather/mist_shadow.gd")
# Face of the inscription and the axis across it, in world space.
const FRONT: Vector3 = Vector3(-0.938, 0, -0.347)
const ACROSS: Vector3 = Vector3(-0.347, 0, 0.938)

var stage: ShrineBeat = ShrineBeat.OFF

var _player: Player3D
var _twin: Crewmate
var _hero: CharacterModel
var _clem: CharacterModel
var _walk: HomeWalk
var _air: Ambience
var _storm: IslandStorm
var _stone: Node3D
var _ground: Terrain3D
var _spirit: LanternSpirit
var _sleeping: LanternFace
var _camera: Camera3D
var _notice: NightNotice = NightNotice.new()
var _voice: Voice
var _veil: ColorRect
var _marks: ShaderMaterial
var _key: OmniLight3D
var _contact: Marker3D
var _shade: Crab
var _finger: Shadow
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
	_storm = world.get_node(^"IslandStorm") as IslandStorm
	_air = _storm.weather.get_node(^"Ambience") as Ambience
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
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 2
	_camera.add_child(layer)
	_veil = ColorRect.new()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vapour: ShaderMaterial = ShaderMaterial.new()
	vapour.shader = preload("res://scripts/night/shrine_veil.gdshader")
	_veil.material = vapour
	_veil.color = Color("a3b9cf")
	_veil.modulate.a = 0.0
	layer.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for child: Node in _stone.get_children(true):
		if child is MeshInstance3D:
			_marks = (child as MeshInstance3D).material_overlay as ShaderMaterial
			if _marks != null:
				break
	_frame(_centre + FRONT * 2.95 + Vector3.UP * 1.62,
			_stone.global_position + Vector3.UP * 0.96, 39)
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
	var pad: bool = not Input.get_connected_joypads().is_empty()
	var device: ActionPrompt.Device = ActionPrompt.Device.PAD if pad \
			else ActionPrompt.Device.KEYBOARD_MOUSE
	var button: String = ActionPrompt.button_name(&"interact", device)
	_notice.show_text("%s    Hum Nell’s song" % button, 3600.0)


func _input(event: InputEvent) -> void:
	if stage != ShrineBeat.HUM or _walk.conversation.is_active() \
			or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	_sequence.kill()
	_notice.clear()
	stage = ShrineBeat.SWEEP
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
	_sequence.tween_callback(_turn)
	_line(&"worked")
	_sequence.tween_method(_glow, 3.0, 0.0, 0.18)
	_sequence.tween_callback(_sound.bind(WIND, -4.0, 0.42))
	_sequence.tween_method(_reach, 0.0, 1.0, 1.08)
	_sequence.tween_interval(0.25)
	_sequence.tween_property(_veil, "modulate:a", 1.0, 0.29)
	_sequence.tween_callback(_lost)
	_sequence.tween_property(_veil, "modulate:a", 0.13, 0.9)
	_line(&"clem")
	_sequence.tween_callback(_search)
	_sequence.tween_interval(2.1)
	_sequence.tween_callback(_voice.cue.bind(&"lost", 1.5))
	_sequence.tween_interval(1.5)
	_sequence.tween_callback(_sound.bind(STEP, -8.0, 0.67))
	_sequence.tween_interval(0.6)
	_sequence.tween_callback(_sound.bind(STEP, -5.0, 0.58))
	_sequence.tween_interval(2.8)
	_sequence.tween_callback(_mask)
	_sequence.tween_method(_loom, 0.0, 1.0, 2.1)
	_sequence.tween_callback(_sound.bind(CLINK, -5.0))
	_sequence.tween_interval(0.42)
	_sequence.tween_callback(_ember)
	_sequence.tween_method(_wake, 0.0, 1.0, 2.75)
	_sequence.tween_callback(_shield)
	_sequence.tween_method(_flare, 0.0, 1.0, 1.8)
	_sequence.tween_callback(_close)
	_line(&"alright")
	_sequence.tween_callback(_spirit.face().direct.bind("determined"))
	_sequence.tween_interval(0.7)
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
	if _marks != null:
		_marks.set_shader_parameter(&"song", level)


func _turn() -> void:
	# It passes behind Clem during the apparent reprieve. The shot can
	# wait for dialogue indefinitely, but the movement happens just once.
	_finger = Shadow.new()
	add_child(_finger)
	_finger.rotation.y = -1.92
	_finger.scale = Vector3.ONE * .265
	_finger.appear(Shadow.Shape.CURL, _centre + ACROSS * 2.11 - FRONT * .78
			- Vector3.UP * 1.13, -ACROSS * .37 - Vector3.UP * .33, 2.2)
	_player.face_towards(_twin.global_position)
	_twin.face_towards(_player.global_position)
	_key.light_color = Color("cee5ff")
	_frame(_centre + FRONT * 2.1 + Vector3.UP * 1.3,
			_centre + Vector3.UP, 37)
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.reach_for = _contact


func _reach(amount: float) -> void:
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.reach = smoothstep(0.0, 0.8, amount)
	if amount > 0.47:
		_frame(_contact.global_position + FRONT * 1.32 + Vector3.UP * 0.23,
				_contact.global_position, 25)
	var pull: Vector3 = _twin.global_position
	_storm.draw_point = Vector4(pull.x, pull.y, pull.z, 9.0 * amount)
	_veil.modulate.a = 0.48 * amount


func _lost() -> void:
	_air.submerged = true
	_sound(Takes.clip(Takes.INHALE, WIND), -13., .85)
	_storm.draw_point = Vector4.ZERO
	_twin.set_present(false)
	_glow(0.0)
	_storm.closed_depth_fog = 0.28
	_storm.ease_dial(&"fog", 1.0)
	_frame(_centre + FRONT * 3.4 + Vector3.UP * 1.45,
			_centre + Vector3.UP * 0.83, 42)


func _lower_arms() -> void:
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.reach = 0.0
			actor.reach_for = null


func _search() -> void:
	_air.submerged = false
	stage = ShrineBeat.SEARCH
	_lower_arms()
	_previous.make_current()
	_player.camera_rig.look_along(ACROSS)
	_player.controls_enabled = true


func _physics_process(_delta: float) -> void:
	if stage == ShrineBeat.SEARCH:
		var drift: Vector3 = _player.global_position - _centre
		drift.y = 0
		if drift.length() > 3.8:
			_player.global_position -= drift - drift.limit_length(3.8)


func _mask() -> void:
	_air.hushed = true
	stage = ShrineBeat.RESCUE
	_player.controls_enabled = false
	_player.reset_motion()
	_camera.make_current()
	_shade = HOLLOW.instantiate() as Crab
	_shade.collision_layer = 0
	_shade.collision_mask = 0
	add_child(_shade)
	_shade.remove_from_group(LockOn.GROUP)
	_shade.set_physics_process(false)
	_shade.global_position = _site(2.65, 1.82)
	_shade.look_at(_shade.global_position - ACROSS)
	_shade.reset_physics_interpolation()
	# The camera takes the child's place for a single close-up.
	_player.hide()
	_key.light_energy = 0.98
	_key.global_position = _shade.global_position + FRONT * 1.3 - ACROSS + Vector3.UP * 2


func _loom(amount: float) -> void:
	var mask: Vector3 = _shade.global_position + Vector3.UP * 1.64 - ACROSS * 0.56
	var distance: float = lerpf(3.45, 0.61, smoothstep(0, 1, amount))
	_frame(mask - ACROSS * distance - Vector3.UP * 0.09, mask, 44)
	_veil.modulate.a = lerpf(0.71, 0.0, smoothstep(0.12, 0.88, amount))


func _ember() -> void:
	_storm.closed_depth_fog = _saved_fog
	_storm.ease_dial(&"fog", 1.0)
	_veil.hide()
	var spot: Vector3 = _sleeping.global_position
	_frame(spot + FRONT * 0.86 + Vector3.UP * 0.69, spot + Vector3.UP * 0.04, 38)
	_key.global_position = spot + FRONT * 0.52 + Vector3.UP * 0.34
	_key.light_color = Color("ffb553")
	_sleeping.set_process(true)
	_sound(CLINK, -6.0, 1.35)


func _wake(amount: float) -> void:
	var spark: float = maxf(0.0, sin(minf(1.0, amount / 0.31) * PI)) * 0.43
	var flame: float = spark + smoothstep(0.4, 0.76, amount)
	_repel(_sleeping.global_position, flame * 1.6)
	_sleeping.swell = flame
	_sleeping.strength = flame
	_key.light_energy = 0.11 + flame * 0.9
	if amount > 0.86:
		_sleeping.expression = LanternFace.Look.SURPRISED
	elif amount > 0.52:
		_sleeping.expression = LanternFace.Look.TIRED


func _shield() -> void:
	_air.hushed = false
	_sound(Takes.clip(Takes.RUSH, WIND), -13., .68)
	_player.global_position = _site(2.65, -0.81)
	_player.reset_physics_interpolation()
	_player.face_towards(_shade.global_position)
	_player.show()
	_contact.global_position = _sleeping.global_position
	_sleeping.hide()
	_spirit.hold_at(_contact, true)
	_spirit.show()
	_spirit.face_actor(_shade)
	_spirit.face().direct("determined")
	_key.omni_range = 5.4
	_storm.ease_dial(&"fog", 0.6, 1.75)
	_sound(Hum.recording(), -9.0)
	_frame(_centre + FRONT * 2.12 + Vector3.UP * 1.58,
			_centre + ACROSS * 0.35 + Vector3.UP, 58)


func _flare(amount: float) -> void:
	var rise: float = smoothstep(0.0, 0.31, amount)
	var away: float = smoothstep(0.29, 0.98, amount)
	var flash: float = sin(PI * smoothstep(0.24, 0.81, amount))
	_contact.global_position = _sleeping.global_position.lerp(_centre + Vector3.UP * 1.24, rise)
	_key.global_position = _contact.global_position + FRONT * 0.4
	_repel(_contact.global_position, 1.6 + away * 3.8 + flash * 2.8)
	_key.light_energy = 0.8 + 10.2 * flash
	_spirit.face().swell = 1.0 + flash
	_shade.global_position = _site(2.65, 1.82 + away * 4.1) - Vector3.UP * away * away * 2.3
	_shade.rotation.z = -0.46 * away


func _repel(origin: Vector3, radius: float) -> void:
	_storm.sanctuary = Vector4(origin.x, origin.y, origin.z, radius)


func _close() -> void:
	_shade.queue_free()
	_shade = null
	_contact.global_position = _centre + ACROSS * 0.27 + Vector3.UP * 1.32
	_spirit.face_actor(_player)
	_spirit.face().direct("worried")
	_hero.watch = _spirit
	_frame(_centre + FRONT * 1.26 - ACROSS * 1.32 + Vector3.UP * 1.34,
			_centre + Vector3.UP * 1.12, 41)


func _finish() -> void:
	_release()
	_spirit.snap_to_player()
	_player.camera_rig.look_along(FRONT)
	rescued.emit()


func _release() -> void:
	_air.submerged = false
	_air.hushed = false
	if is_instance_valid(_finger):
		_finger.queue_free()
	_storm.draw_point = Vector4.ZERO
	_storm.sanctuary = Vector4.ZERO
	_notice.clear()
	stage = ShrineBeat.OFF
	_sequence.kill()
	_glow(0.0)
	_lower_arms()
	_hero.watch = null
	_storm.closed_depth_fog = _saved_fog
	_twin.directed = _directed
	_previous.make_current()
	_player.show()
	_player.controls_enabled = true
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
	for node: Node in [_camera, _key, _contact, _voice, _shade]:
		if is_instance_valid(node):
			node.queue_free()
