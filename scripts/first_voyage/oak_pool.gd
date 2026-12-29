extends "res://scripts/first_voyage/bay_joinery.gd"
## A rope tied over the spring. Either bank works, and dropping early is safe.
signal landed(dry: bool)

const Brook = preload("res://scripts/first_voyage/oak_brook.gd")
const Art = preload("res://scripts/first_voyage/bay_carving.gd")
const OAK = preload("res://assets/first_voyage/spring_oak.glb")
const CREAK = preload("res://assets/audio/ship/hull_creak_1.ogg")
const SWISH = preload("res://assets/audio/ui/linen.wav")
const SPLASH = preload("res://assets/audio/reef/splash_2.wav")
const STEP = preload("res://assets/audio/reef/wood_step_2.wav")
const BANK := 3.25
const PIVOT := Vector3(0, 14.96, 0)
const CENTRE := Brook.CENTRE
const Plants = preload("res://scripts/first_voyage/bay_planting.gd")
const COINS = preload("res://scenes/props/home/loose_coins.tscn")
const Rider = preload("res://scripts/first_voyage/spring_rider.gd")
const RELEASE_X := 2.23
const REST := Vector3(BANK, 8.22, 0)

var active: bool = false
var pocketed: bool = false
var coins: LooseCoins
var frog := BayFrog.new()

var _guide: float
var _weight := RigidBody3D.new()
var _rider := Rider.new()
var _free: float = 0.0
var _start: Vector3
var _queue: int = 0
var _push: float
var _hero: Player3D
var _rope := Rail.new()
var _knot := Node3D.new()
var _from: float = 1.0
var _grip: Vector3
var _ticket: int
var _age: float
var _wet: bool = false
var _pitch: float = 0.79
var _log: bool = false
var _waiting: bool = false


func setup(hero: Player3D) -> void:
	_hero = hero
	_rider.setup(hero)
	_rider.palm_placed.connect(_refresh_grip)
	position = BayFrame.point(CENTRE.x, CENTRE.y, 0.0)
	rotation.y = BayFrame.FACING
	# Old limbs lodged between the roots. The upper one carries the swing.
	Art.place(self, OAK)
	_shade()
	_spring()
	for step: int in 12:
		var x: float = (step - 5.5) * 0.687
		var top: float = 8.8 - 0.046 * x * x
		solid(Vector3(x, top - 0.35, -2.3 - 0.18 * cos(x * 0.69)),
				Vector3(0.705, 0.7, 0.89), Vector3(0, 0, -0.092 * x))
	Rail.bind(self, PIVOT, Vector3.RIGHT, 0.347, 0.047, 5)
	add_child(_rope)
	_grip = Vector3(2.72, 9.79, 0)
	_rope.hang(PIVOT, _grip, _hero)
	_rope.set_physics_process(false)
	_rope.custom_aabb = AABB(Vector3(-5, -8, -2), Vector3(10, 9, 4))
	_knot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_knot)
	Rail.bind(_knot, Vector3.DOWN * 0.125, Vector3.UP, 0.027, 0.014, 5)
	_rope._fibre.set_shader_parameter(&"radius", 0.017)
	_hinge()


func _hinge() -> void:
	# A point mass at foot height drives both the loaded and empty swing.
	# The player sweeps against the world, so the ballast has no contact mask.
	_weight.position = REST
	_weight.collision_layer = 0
	_weight.collision_mask = 0
	_weight.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_weight.linear_damp = 0.12
	_weight.angular_damp = 0.1
	_weight.gravity_scale = 1.88
	var ball := CollisionShape3D.new()
	var size := SphereShape3D.new()
	size.radius = 0.12
	ball.shape = size
	_weight.add_child(ball)
	add_child(_weight)
	var hinge := HingeJoint3D.new()
	hinge.position = PIVOT
	add_child(hinge)
	hinge.node_a = hinge.get_path_to(_weight)


func _return_to_bank(side: float, delta: float) -> void:
	if _free > 0.0:
		_free -= delta
		return
	var x: float = _weight.position.x
	var speed: float = _weight.linear_velocity.dot(global_basis.x)
	# Gravity acts along the arc. Ease back to a reachable place after the backswing.
	var pull: float = clampf((side * BANK - x) * 4.4, -6.0, 6.0) - speed
	pull *= 8.0
	var fall: float = _hero.get_gravity().length() * _weight.gravity_scale
	var balance: float = fall * x / maxf(1.0, PIVOT.y - _weight.position.y)
	_weight.apply_central_force(global_basis.x * (pull + balance))


func _shade() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = Plants.BARK
	paint.set_shader_parameter(&"drawn", true)
	paint.set_shader_parameter(&"mossy", 0.23)
	paint.set_shader_parameter(&"tint", Color("a89584"))
	for a: Node in find_children("*", "MeshInstance3D", true, false):
		var part := a as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var mat: Material = part.mesh.surface_get_material(i)
			if mat.resource_name not in ["Ochre", "Gold rim"]:
				part.set_surface_override_material(i, paint)


func _spring() -> void:
	for i: int in 9:
		var p: Vector3 = [Vector3(-2.7,7.12,1.15), Vector3(-2.2,7.1,1.65),
				Vector3(-1.57,7.03,1.93), Vector3(-3.6,7.82,2.08), Vector3(2.21,7.05,1.64),
				Vector3(2.75,7.49,1.31), Vector3(1.54,7.14,-1.79), Vector3(-2.1,7.08,-1.44),
				Vector3(-1.34,7.05,-1.65)][i]
		var size: float = [1.55, 1.03, 0.75, 1.65, 1.1, 1.3, 0.94, 1.63, 1.0][i]
		art(Plants.WEED_ROCK if i%3 else Plants.MOSS_BOULDER, p,
				Vector3(1.14,0.79,0.94)*size, i * 2.39)
	var stone := Vector3(1.83, 7.65, 1.22)
	art(Plants.MOSS_BOULDER, stone - Vector3.UP * 0.62, Vector3(1.1,0.62,1), 0.8)
	coins = COINS.instantiate() as LooseCoins
	coins.get_node(^"GroundSnap").free()
	coins.position = stone
	add_child(coins)
	coins.hide()
	(coins.get_node(^"Reach") as Interactable3D).enabled = false
	add_child(frog)
	frog.top_level = true
	frog.become("frog", 1.3, 18)
	frog.nerve = 2.35
	frog.settle(to_global(stone), to_global(Vector3(0, 7.34, 0.55)))
	var rim: OmniLight3D = light_at(Vector3(-3.3, 10.7, 0.6), 2.7, 5.8)
	rim.light_color = Color("ffe2ad")


func restore(taken: bool) -> void:
	pocketed = taken
	coins.visible = not pocketed and frog.state == BayFrog.State.UNDER
	(coins.get_node(^"Reach") as Interactable3D).enabled = false


func near_coin() -> bool:
	return not pocketed and frog.state == BayFrog.State.UNDER and coins.visible \
			and _hero.is_on_floor() and not active and \
			_hero.global_position.distance_to(coins.global_position) < 1.68


func on_bank() -> bool:
	var p: Vector3 = to_local(_hero.global_position)
	return absf(absf(p.x) - BANK) < 0.92 and absf(p.z) < 1.1 \
			and absf(p.y - 8.15) < 0.73 and _hero.is_on_floor() and not active and not _waiting \
			and absf(_weight.position.x - BANK * signf(p.x)) < 0.64 \
			and absf(_weight.linear_velocity.dot(global_basis.x)) < 2.4


func _sound(clip: AudioStream, point: Vector3, level: float, speed: float) -> void:
	var cue := AudioStreamPlayer3D.new()
	add_child(cue)
	cue.global_position = point
	cue.volume_db = level
	cue.pitch_scale = speed
	cue.stream = clip
	cue.finished.connect(cue.queue_free)
	cue.play()


func take() -> void:
	if not on_bank():
		return
	active = true
	_free = 0.0
	_queue = 0
	_start = to_local(_hero.global_position)
	_from = signf(_start.x)
	_age = 0
	_push = clampf(-_hero.velocity.dot(global_basis.x) * _from, 0.0, 4.0)
	_guide = _hero.camera_rig.yaw
	_ticket = _hero.take_controls()
	_hero.set_physics_process(false)
	_hero.reset_motion()
	_rider.take(-global_basis.x * _from)
	_sound(CREAK, to_global(PIVOT + Vector3.DOWN * 2), -12, 1.28)


func let_go(leap: bool) -> void:
	if not active:
		return
	var speed: Vector3 = _weight.linear_velocity
	active = false
	_free = 1.53
	_rider.release(speed)
	_hero.set_physics_process(true)
	_hero.give_back_controls(_ticket)
	# Preserve the tangent on a drop. Jump adds only the child's kick.
	_hero.launch(speed + Vector3.UP * 2.22 if leap else speed)
	_waiting = true
	_sound(SWISH, _hero.global_position + Vector3.UP, -5, 1.14)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_hero):
		return
	var p: Vector3 = to_local(_hero.global_position)
	frog.step(delta, _hero.global_position, _hero.get_real_velocity().length())
	coins.visible = not pocketed and frog.state == BayFrog.State.UNDER
	if _waiting and (_hero.is_on_floor() or p.length_squared() >= 225.0):
		_rider.land()
		_waiting = false
		if _hero.is_on_floor():
			landed.emit(p.y >= 7.36 and p.x * _from < -2.35)
	if active:
		_ride(delta, p)
		return
	var side: float = signf(p.x) if absf(p.x) > 1.8 else signf(_weight.position.x)
	_return_to_bank(side, delta)
	if p.length_squared() < 225.0:
		var wet: bool = p.y < 7.36 and Vector2(p.x, p.z).length() < 3.1 and _hero.is_on_floor()
		if wet and not _wet:
			_sound(SPLASH, _hero.global_position, -6, 1.14)
		_wet = wet
		var log_top: bool = absf(p.z + 2.23) < 0.7 and absf(p.x) < 3.0 \
				and _hero.is_on_floor() and absf(p.y - (8.8 - 0.046 * p.x * p.x)) < 0.2
		if log_top and not _log:
			_sound(STEP, _hero.global_position, -5, _pitch)
			_pitch = 1.61 - _pitch
		_log = log_top


func _ride(delta: float, p: Vector3) -> void:
	_age += delta
	var aim: Vector3 = -global_basis.x * _from - global_basis.z * 0.96
	# Preserve player orbit. Only help when looking straight into the trunk.
	if absf(angle_difference(_guide, _hero.camera_rig.yaw)) < 0.04:
		_guide = rotate_toward(_guide, CameraRig.yaw_along(aim), delta * 0.85)
		_hero.camera_rig.yaw = _guide
	var face: Vector3 = -global_basis.x * _from
	var pivot: Vector3 = to_global(PIVOT)
	if Input.is_action_just_pressed(&"sneak"):
		_queue = -1
	elif Input.is_action_just_pressed(&"jump"):
		_queue = 1
	var up: Vector3 = _weight.global_position.direction_to(pivot)
	var approach: float = _weight.linear_velocity.dot(face)
	var left: float = (p.x * _from + RELEASE_X) / maxf(0.1, approach)
	_rider.anticipate(left if approach > 0.1 else 1.0)
	_rider.ride(_age, up, face, _weight.linear_velocity.length(), delta)
	if _age < 0.30:
		_return_to_bank(_from, delta)
		var stand := Vector3(BANK * _from, _start.y, 0)
		_hero.global_position = to_global(_start.lerp(stand, smoothstep(0, 0.29, _age)))
		return
	if _age - delta < 0.30:
		_sound(SWISH, _hero.global_position, -7, 0.78)
	var effort: float = _hero.stick_direction().dot(face)
	var push: float = (20.0 + 2.0 * _push) * (1.0 - smoothstep(0.39, 0.49, _age))
	_weight.apply_central_force(face * (push + effort * 1.75))
	var wanted: Vector3 = _weight.global_position
	if _age < 0.46:
		wanted = _hero.global_position.lerp(wanted, smoothstep(0.30, 0.46, _age))
	var hit: KinematicCollision3D = _hero.move_and_collide(wanted - _hero.global_position)
	if hit != null and _age > 0.55:
		let_go(false)
	elif _age > 0.42 and _queue != 0:
		let_go(_queue > 0)
	elif p.x * _from < -RELEASE_X:
		let_go(true)
	elif _age > 2.65:
		let_go(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_hero):
		return
	var p: Vector3 = to_local(_hero.global_position)
	if p.length_squared() > 1600.0:
		return
	var at: Vector3 = to_local(_weight.get_global_transform_interpolated().origin)
	var wish: Vector3 = PIVOT + (at - PIVOT).normalized() * 5.93
	if active:
		wish = wish.lerp(to_local(_rider.palm()), smoothstep(0.17, 0.30, _age))
	_grip = wish if active else _grip.lerp(wish, 1.0 - exp(-35.0 * delta))
	_draw_line()


func _refresh_grip() -> void:
	if active and _age >= 0.30:
		_grip = to_local(_rider.palm())
		_draw_line()


func _draw_line() -> void:
	var line: Vector3 = _grip - PIVOT
	_knot.position = _grip
	_knot.quaternion = Quaternion(Vector3.DOWN, line.normalized())
	var tail: Vector3 = line + line.normalized() * 0.205
	var centres := PackedVector3Array()
	for i: int in Rail.LINKS + 1:
		var t: float = float(i) / Rail.LINKS
		centres.append(tail * t + Vector3.DOWN * (0.0 if active else 0.04 * sin(t * PI)))
	_rope._fibre.set_shader_parameter(&"centres", centres)
