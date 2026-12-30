extends "res://scripts/great_mooring/blockout.gd"
## A two-sided counterweighted shutter. The room never moves the player across
## the threshold. Both travellers must leave the sill before the pawl lets go.

enum Phase { CLOSED, ALIGN, LIFT, OPEN, FALL, REVERSE }

const Room = preload("res://scripts/great_mooring/room.gd")
const Blend = preload("res://scripts/great_mooring/lift_blend.gd")
const Pose = preload("res://scripts/great_mooring/lift_pose.gd")
const Sound = preload("res://scripts/great_mooring/lift_sound.gd")
const BAR: float = 0.38
const DROP: float = 0.55

var phase: Phase = Phase.CLOSED
var leaf: Node3D = Node3D.new()
var elapsed: float = 0.0
var _blends: Array[Blend] = []
var _pose: Pose = Pose.new()
var _sound: Sound = Sound.new()
var _camera: Camera3D = Camera3D.new()
var _player: Player3D
var _clem: Crewmate
var _stop: CollisionShape3D = CollisionShape3D.new()
var _spirit: LanternSpirit
var _offset: Vector3
var _from: Vector3
var _stand: Vector3
var _approach: float
var _side: float
var _shoulder: float
var _dust: Array[CPUParticles3D] = []


func build() -> void:
	add_child(_sound)
	leaf.name = "Shutter"
	# The manual animation clock advances the hands on the physics tick.
	# A separately interpolated handle trails them during the fast heave.
	leaf.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(leaf)
	var wall: StaticBody3D = StaticBody3D.new()
	var bounds: BoxShape3D = BoxShape3D.new()
	bounds.size = Vector3(4, 4.4, 0.34)
	_stop.shape = bounds
	_stop.position.y = 2.2
	wall.add_child(_stop)
	add_child(wall)
	# Two riveted faces sandwich the oak core. The handle has the same
	# clearance whichever side the player approaches.
	if fit(MODEL_SHUTTER, Vector3(0, 2.2, 0.09), Vector3(3.72, 4.44, 0.22),
			Basis.IDENTITY, leaf):
		fit(MODEL_SHUTTER, Vector3(0, 2.2, -0.09), Vector3(3.72, 4.44, 0.22),
				Basis(Vector3.UP, PI), leaf)
	else:
		_plain_panel()
	for side: float in [-1, 1]:
		var post: Vector3 = Vector3(side * 1.74, 2.13, 0)
		if not fit(MODEL_OAK, post, Vector3(0.39, 4.42, 0.81)):
			block(post, Vector3(0.39, 4.42, 0.81), END)
		# Dark runners and two burnished edges where the shutter rubs.
		block(Vector3(side * 1.535, 2.15, 0), Vector3(0.085, 4.35, 0.48), Color("20252c"))
		for face: float in [-1, 1]:
			block(Vector3(side * 1.503, 2.15, face * 0.241),
					Vector3(0.018, 4.35, 0.024), Color("836849"))
		_handle(side)
		_drift(side)
		_lamp(Vector3(side * 1.54, 2.16, side * 0.57), 3.3, 0.55)
		_lamp_glow(side)
	if not fit(MODEL_SLUICE_HEADER, Vector3(0, 3.98, 0), Vector3(3.79, 0.78, 1.15)):
		block(Vector3(0, 3.98, 0), Vector3(3.79, 0.78, 1.15), END)
	_camera.fov = 53
	add_child(_camera)


func _lamp_glow(side: float) -> void:
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color("ffba64")
	glow.light_energy = 0.48
	glow.omni_range = 2.2
	glow.position = Vector3(0, 1.04, side * 1.27)
	add_child(glow)


func _plain_panel() -> void:
	var panel: BoxMesh = BoxMesh.new()
	panel.size = Vector3(3.72, 4.45, 0.32)
	panel.material = Finish.surface(OAK)
	var board: MeshInstance3D = MeshInstance3D.new()
	board.mesh = panel
	board.position.y = 2.2
	leaf.add_child(board)


func _handle(side: float) -> void:
	var bar: Vector3 = Vector3(0, Pose.REST, side * BAR)
	var first: int = leaf.get_child_count()
	drum(bar, 0.017, 0.88, GOLD, Vector3.RIGHT, leaf)
	for end: float in [-1, 1]:
		var grip: Vector3 = bar + Vector3.RIGHT * end * 0.43
		var back: Vector3 = Vector3.BACK * side
		drum(grip, 0.036, 0.06, GOLD, Vector3.RIGHT, leaf)
		drum(grip - back * 0.13, 0.026, 0.26, IRON, Vector3.BACK, leaf)
		drum(grip - back * 0.215, 0.089, 0.088, IRON, Vector3.BACK, leaf)
		drum(grip - back * 0.168, 0.065, 0.024, GOLD, Vector3.BACK, leaf)
		drum(grip - back * 0.147, 0.043, 0.028, IRON, Vector3.BACK, leaf)
		for inset: float in [0.06, 0.082]:
			drum(grip - Vector3.RIGHT * end * inset, 0.024, 0.011, GOLD, Vector3.RIGHT, leaf)
	# A worn finish on the grip, with a darker oxide on the sockets.
	var wash: ShaderMaterial = Finish.surface(GOLD, false) as ShaderMaterial
	for i: int in range(first, leaf.get_child_count()):
		var part: MeshInstance3D = leaf.get_child(i) as MeshInstance3D
		var metal: ShaderMaterial = ShaderMaterial.new()
		metal.shader = preload("res://shaders/great_mooring/shutter_metal.gdshader")
		metal.set_shader_parameter(&"wash", wash.get_shader_parameter(&"brush"))
		metal.set_shader_parameter(&"iron", part.get_active_material(0) == Finish.surface(IRON, false))
		part.material_override = metal


func _drift(side: float) -> void:
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.93
	dust.amount = 43
	dust.lifetime = 0.52
	dust.position = Vector3(0, 0.04, side * 0.25)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.55, 0.01, 0.05)
	dust.direction = Vector3(0, 1, side)
	dust.spread = 53.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 2.1
	dust.gravity = Vector3.DOWN * 6
	var fleck: SphereMesh = SphereMesh.new()
	fleck.radius = 0.013
	fleck.height = 0.026
	fleck.radial_segments = 5
	fleck.rings = 3
	fleck.material = Finish.surface(Color("a89873"), false)
	dust.mesh = fleck
	add_child(dust)
	_dust.append(dust)


func offer(room: Room) -> void:
	var player: Player3D = room.player
	if phase != Phase.CLOSED or not player.controls_enabled or not player.is_on_floor():
		return
	if player.is_dodging() or player.is_stumbling() or player.camera_rig.held_shot():
		return
	var local: Vector3 = to_local(player.global_position)
	if absf(local.x) > 1.46:
		return
	var side: float = signf(local.z)
	if _blends.is_empty() and absf(local.z) < 3.0:
		for person: Node in [player, room.clem]:
			var blend: Blend = Blend.new()
			blend.watch(person)
			if blend.body:
				_blends.append(blend)
	if not room.use(to_global(Vector3(0, 0, side * BAR)), "Lift door", 1.96):
		return
	_player = player
	_clem = room.clem
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	_offset = _spirit.follow_offset
	_side = side
	_shoulder = -1.0 if to_local(_clem.global_position).x > 0.0 else 1.0
	_spirit.follow_offset = Vector3(-_shoulder * side * 1.06, 1.72, 0.36)
	for blend: Blend in _blends:
		if is_instance_valid(blend):
			blend.begin()
	_pose.prepare(player)
	_from = player.global_position
	_stand = to_global(Vector3(0, 0.001, side * (BAR + Pose.REACH)))
	_approach = maxf(0.24, _from.distance_to(_stand) / 1.94)
	player.controls_enabled = false
	player.reset_motion()
	player.turn_towards(_stand + Vector3.FORWARD * side * 2, 0.19)
	# Cut across the companion's lane, then push in on the free shoulder.
	_frame(0)
	player.camera_rig.hold_shot(_camera, true)
	elapsed = 0
	phase = Phase.ALIGN


func _frame(weight: float) -> void:
	_camera.position = Vector3(_shoulder * 1.41, 1.26 - 0.08 * weight, _side * (2.88 - 0.45 * weight))
	_camera.look_at(to_global(Vector3(0, 0.82, _side * 0.58)))


func _physics_process(delta: float) -> void:
	if phase == Phase.CLOSED:
		return
	var before: float = elapsed
	elapsed += delta
	match phase:
		Phase.ALIGN:
			_frame(smoothstep(0, _approach + 0.46, elapsed))
			var goal: Vector3 = _from.lerp(_stand, smoothstep(0.0, _approach, elapsed))
			var step: Vector3 = goal - _player.global_position
			step.y = 0
			_player.move_and_collide(step)
			_player.travel = step / delta
			if elapsed >= _approach:
				_player.reset_motion()
				_player.face_towards(global_position)
				_pose.start(_player)
				elapsed = 0
				phase = Phase.LIFT
		Phase.LIFT:
			_frame(smoothstep(0, _approach + 0.46, _approach + elapsed))
			_pose.sample(elapsed)
			leaf.position.y = Pose.rise(elapsed)
			if before < Pose.HEAVE and elapsed >= Pose.HEAVE:
				_sound.start_lift()
			if before < 2.1 and elapsed >= 2.1:
				_sound.latch()
			if elapsed >= Pose.DURATION:
				_release()
				_stop.disabled = true
				phase = Phase.OPEN
		Phase.OPEN:
			if _clear(4.6, 1.05):
				_sound.drop()
				elapsed = 0
				phase = Phase.FALL
		Phase.FALL:
			if not _clear(1.55, 0.96):
				_sound.start_lift()
				phase = Phase.REVERSE
				return
			leaf.position.y = Pose.rise(Pose.DURATION) * (1.0 - pow(minf(elapsed / DROP, 1), 2))
			if elapsed >= DROP:
				_stop.disabled = false
				_sound.slam()
				for blend: Blend in _blends:
					if is_instance_valid(blend):
						blend.lifting = false
				for dust: CPUParticles3D in _dust:
					dust.restart()
				phase = Phase.CLOSED
		Phase.REVERSE:
			var top: float = Pose.rise(Pose.DURATION)
			leaf.position.y = move_toward(leaf.position.y, top, delta * 11)
			if is_equal_approx(leaf.position.y, top):
				_sound.latch()
				phase = Phase.OPEN


func _clear(hero_gap: float, clem_gap: float) -> bool:
	var hero: float = to_local(_player.global_position).z
	var twin: float = to_local(_clem.global_position).z
	return absf(hero) > hero_gap and twin * signf(hero) > clem_gap


func _release() -> void:
	_pose.finish()
	if is_instance_valid(_spirit):
		_spirit.follow_offset = _offset
	if is_instance_valid(_player):
		_player.controls_enabled = true
		if is_instance_valid(_player.camera_rig) and _player.camera_rig.held_shot() == _camera:
			_player.camera_rig.release_shot(true)


func _exit_tree() -> void:
	for blend: Blend in _blends:
		if is_instance_valid(blend):
			blend.queue_free()
	if phase in [Phase.ALIGN, Phase.LIFT]:
		_release()
