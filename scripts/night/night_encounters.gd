extends Node3D
## The trees below the shrine, the knocking at Nell's, then the crossing to the pier.
## The controller owns story checkpoints. Defeat retries only the current foe.

signal cleared

enum Phase { OFF, BRIAR, LISTEN, TURN, DUEL, AFTER }

const Hollow = preload("res://hollow/hollow.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const FOE: PackedScene = preload("res://hollow/foe.tscn")
## Among the trees where something darted on the way up, far enough from the
## stone that the rescue has a quiet walk after it.
const BRIAR: Vector3 = Vector3(-25.0, 23.9, 77.5)
const DOOR: Vector3 = Vector3(-24.98, 14.35, 32.56)
const QUAY: Vector3 = Vector3(29.25, 1.62, 10.32)
## How near a waiting Hollow is before Clem should hang back.
const UNEASY: float = 11.0
const KNOCKS: Array[float] = [0.25, 0.68, 1.11]

var phase: Phase = Phase.OFF
var briar: Stumpback
var hollow: Hollow

var _ground: Terrain3D
var _player: Player3D
var _fighter: Duellist
var _lock: LockOn
var _quay: bool
var _here: Vector3
var _spawn: Vector3
var _blows: int
var _time: float
var _camera: Camera3D
var _previous: Camera3D
var _tap: AudioStreamPlayer3D
var _door_yaw: float
var _target_yaw: float
var _warned: bool = false
var _voice: Voice


func setup(world: Node3D, player: Player3D) -> void:
	_ground = GroundSnap.terrain_in(world.get_tree())
	_player = player
	_fighter = player.get_node(^"Duellist") as Duellist
	_lock = player.get_node(^"LockOn") as LockOn
	if not _fighter.hurt.is_connected(_hurt):
		_fighter.hurt.connect(_hurt)
	if not is_instance_valid(_voice):
		_voice = Voice.new()
		add_child(_voice)


func start_briar() -> void:
	reset()
	_spawn = BRIAR
	_spawn.y = GroundSnap.height_or_sea(_ground, BRIAR.x, BRIAR.z)
	_here = _player.global_position
	briar = Stumpback.new()
	add_child(briar)
	briar.retry_requested.connect(_begin_briar)
	briar.felled.connect(_won)
	_begin_briar()


func start_hollow() -> void:
	_listen(false)


func start_quay() -> void:
	_listen(true)


func reset() -> void:
	if phase == Phase.TURN:
		_end_shot()
	if phase != Phase.OFF:
		_fighter.reset_woodland_duel(null)
		_voice.hush()
	for foe: Node3D in [briar, hollow]:
		if is_instance_valid(foe):
			if foe.is_in_group(LockOn.GROUP):
				foe.remove_from_group(LockOn.GROUP)
			foe.queue_free()
	briar = null
	hollow = null
	phase = Phase.OFF


## Whether there's a fight on, or one close enough to walk into. One that is
## only waiting further down the hill doesn't count.
func is_near() -> bool:
	if phase == Phase.LISTEN:
		return _player.global_position.distance_to(_spawn) < UNEASY
	return phase != Phase.OFF


func _begin_briar() -> void:
	phase = Phase.BRIAR
	_blows = 0
	briar.global_position = _spawn
	briar.rotation.y = atan2(_here.x - _spawn.x, _here.z - _spawn.z)
	briar.reset_physics_interpolation()
	briar.begin()
	briar.rig.sound(&"roots")
	_fighter.reset_woodland_duel(briar)
	_face_enemy()


func _face_enemy() -> void:
	_player.global_position = _here
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(_spawn)
	_player.camera_rig.look_along(_spawn - _here)
	if _lock.mode == LockOn.Mode.HOLD and Input.is_action_pressed(&"lock_on"):
		_lock.press()


func _listen(quay: bool) -> void:
	reset()
	_quay = quay
	_spawn = QUAY if quay else DOOR
	phase = Phase.LISTEN
	_time = 0.0
	hollow = FOE.instantiate() as Hollow
	add_child(hollow)
	hollow.set_physics_process(false)
	hollow.remove_from_group(LockOn.GROUP)
	hollow.died.connect(_won)
	hollow.global_position = _spawn
	_door_yaw = PI if quay else deg_to_rad(-145.0)
	hollow.rotation.y = _door_yaw
	hollow.hand_raised = 0.0 if quay else 1.0
	hollow.reset_physics_interpolation()
	_tap = hollow.get_node(^"Tap") as AudioStreamPlayer3D
	_tap.unit_size = 13.0
	_tap.max_distance = 35.0


func _physics_process(delta: float) -> void:
	if phase == Phase.OFF:
		return
	var pos: Vector3 = _player.global_position
	var distance: float = pos.distance_to(_spawn)
	match phase:
		Phase.BRIAR:
			if not _player.controls_enabled:
				_fighter.combo.cancel_charge()
				return
			var radius: float = LockOn.flat_distance(_spawn, pos)
			if radius > 4.6:
				_player.global_position -= Duellist.flat_direction(_spawn, pos) * (radius - 4.6)
			briar.advance(delta, _player, _fighter, _ground)
			var gap: float = LockOn.flat_distance(pos, briar.global_position)
			if gap < 1.05:
				var away: Vector3 = Duellist.flat_direction(briar.global_position, pos)
				if away.is_zero_approx():
					away = briar.global_basis.z
				_player.global_position += away * (1.05 - gap)
		Phase.LISTEN:
			if not _quay:
				_knock(delta)
			# Through the kitchen wall the Hollow can hear us, but it can't reach us.
			var in_lane: bool = _quay or hollow.to_local(pos).z > -0.35
			if not _quay and not _warned and in_lane and distance < 12.0 and _player.controls_enabled:
				_warned = true
				_voice.cue(&"closer", 1.95)
			if in_lane and distance < 7.0 and _player.controls_enabled and _player.is_on_floor():
				_here = pos
				if _quay:
					_begin_duel()
				else:
					_shot()
		Phase.TURN:
			_turn(delta)
		Phase.DUEL:
			hollow.set_physics_process(_player.controls_enabled)
			# Don't strand a foe in a garden or under the pier after a long chase.
			if distance > 14.0 or hollow.global_position.y < _spawn.y - 6.0:
				_listen(_quay)
		Phase.AFTER:
			_time += delta
			if _time > (2.7 if is_instance_valid(hollow) else 0.7):
				var next: bool = is_instance_valid(hollow) and not _quay
				reset()
				if next:
					start_quay()
				cleared.emit()


func _knock(delta: float) -> void:
	hollow.knock = 0.0
	for stamp: float in KNOCKS:
		if _time < stamp and _time + delta >= stamp:
			_tap.play()
		hollow.knock += 1.0 - smoothstep(0.0, 0.15, absf(_time - stamp))
	_time = fmod(_time + delta, 4.9)


func _shot() -> void:
	phase = Phase.TURN
	_time = 0.0
	_previous = get_viewport().get_camera_3d()
	_voice.hush()
	_player.reset_motion()
	_player.controls_enabled = false
	_player.face_towards(_spawn)
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.global_position = hollow.to_global(Vector3(-1.28, 1.54, 2.1))
	_camera.look_at(_spawn + Vector3.UP * 1.5)
	_camera.fov = 34.0
	_camera.make_current()
	_target_yaw = atan2(_spawn.x - _here.x, _spawn.z - _here.z)


func _turn(delta: float) -> void:
	_time += delta
	var shoulder: float = smoothstep(1.45, 2.18, _time)
	hollow.knock = 0.0
	hollow.hand_raised = 1.0 - smoothstep(1.23, 1.78, _time)
	hollow.mask_yaw = 2.58 * smoothstep(0.38, 1.03, _time) * (1.0 - shoulder)
	hollow.rotation.y = lerp_angle(_door_yaw, _target_yaw, shoulder)
	if _time >= 2.25:
		_end_shot()
		_begin_duel()


func _end_shot() -> void:
	_camera.queue_free()
	if is_instance_valid(_previous):
		_previous.make_current()
	_player.controls_enabled = true


func _begin_duel() -> void:
	phase = Phase.DUEL
	_blows = 0
	_fighter.reset_woodland_duel(null, _retry)
	hollow.add_to_group(LockOn.GROUP)
	hollow.set_physics_process(true)
	_face_enemy()


func _retry() -> void:
	hollow.cycle.reset()
	hollow.global_position = _spawn
	hollow.velocity = Vector3.ZERO
	hollow.reset_physics_interpolation()
	hollow.unfolding = 0.0
	_blows = 0
	_fighter.reset_woodland_duel(null, _retry)
	_face_enemy()


func _hurt(_halves: int) -> void:
	if phase in [Phase.BRIAR, Phase.DUEL]:
		_blows += 1


func _won() -> void:
	var source: StringName = &"night_briar"
	var foe: Node3D = briar
	if phase == Phase.DUEL:
		source = &"hollow_quay" if _quay else &"hollow_door"
		foe = hollow
	else:
		var fall: Tween = briar.create_tween()
		fall.tween_property(briar, "rotation:x", PI * 0.5, 0.54).set_trans(Tween.TRANS_QUAD)
	phase = Phase.AFTER
	_time = 0.0
	var quality: float = 1.0 - minf(1.0, _blows / 3.0)
	Game.crafts.grant(Crafts.COMBAT, source, quality, foe.global_position + Vector3.UP)
	_fighter.reset_woodland_duel(null)
