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
const PIVOT := Vector3(0, 11.78, 0)
const GRIP_LENGTH := 3.13
# The child draws up both knees as the line drops through the low point.
# Carry the same fraction of its vertical movement into the launch.
const BOOT_TRAVEL := 0.55
const CENTRE := Brook.CENTRE
const Plants = preload("res://scripts/first_voyage/bay_planting.gd")
const COINS = preload("res://scenes/props/home/loose_coins.tscn")
const Rider = preload("res://scripts/first_voyage/spring_rider.gd")
const RELEASE_X := 2.23
## How high the spring stands, in its own space.
const SPRING := 7.375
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


## How high the spring stands at [param at], or -INF outside it (#1210).
func level_at(at: Vector3) -> float:
	var here: Vector3 = to_local(at)
	if Vector2(here.x, here.z).length() > 3.1 or here.y > SPRING:
		return -INF
	return to_global(Vector3(0.0, SPRING, 0.0)).y


func setup(hero: Player3D) -> void:
	add_to_group(Traces.WATERS)
	_hero = hero
	_rider.setup(hero)
	_rider.palm_placed.connect(_refresh_grip)
	position = BayFrame.point(CENTRE.x, CENTRE.y, 0.0)
	rotation.y = BayFrame.FACING
	# Old limbs lodged between the roots. The upper one carries the swing.
	var trunk: Node3D = Art.place(self, OAK)
	_shade()
	_spring()
	var planting := get_parent().get_node(^"WestBay/BayPlanting") as Plants
	planting.crown_spring(self, trunk)
	for step: int in 20:
		var start: Vector3 = _log_point(step / 20.0)
		var end: Vector3 = _log_point((step + 1) / 20.0)
		var axis: Basis = Basis.looking_at(end - start)
		# Keep the crown walkable without pinching a swimmer against the
		# steep rock where the stream runs underneath the arch.
		var depth: float = 0.23 if step >= 4 and step < 16 else 0.56
		solid((start + end) * 0.5 - axis.y * depth * 0.5,
				Vector3(0.95, depth, start.distance_to(end) + 0.04), axis.get_euler())
	Rail.bind(self, PIVOT, Vector3.BACK, 0.284, 0.047, 5)
	add_child(_rope)
	_grip = PIVOT + Vector3.DOWN * GRIP_LENGTH
	_rope.hang(PIVOT, _grip, _hero)
	# At rest the rope is vertical, so its cross product with UP would vanish.
	_rope._fibre.set_shader_parameter(&"side", Vector3.BACK)
	_rope.set_physics_process(false)
	_rope.custom_aabb = AABB(Vector3(-5, -8, -2), Vector3(10, 9, 4))
	_knot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_knot)
	Rail.bind(_knot, Vector3.DOWN * 0.125, Vector3.UP, 0.027, 0.014, 5)
	_rope._fibre.set_shader_parameter(&"radius", 0.023)
	# A spliced eye beyond the hand wrap, turning with the line.
	Rail.bind(_knot, Vector3.DOWN * 0.30, Vector3.RIGHT, 0.123, 0.024, 1)
	for part: Node in find_children("*", "MeshInstance3D", true, false):
		var fibre := (part as MeshInstance3D).material_override as ShaderMaterial
		if fibre != null and fibre.shader == Rail.FIBRE:
			fibre.set_shader_parameter(&"sun_bleached", 1.0)
	_hinge()


func _hinge() -> void:
	# A point mass at foot height drives both the loaded and empty swing.
	# The player sweeps against the world, so the ballast has no contact mask.
	_weight.position = PIVOT + Vector3.DOWN * PIVOT.distance_to(REST)
	_weight.collision_layer = 0
	_weight.collision_mask = 0
	_weight.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_weight.linear_damp = 0.12
	_weight.angular_damp = 0.1
	_weight.gravity_scale = 1.27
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
	# Boarding takes the player out of the physics space. The empty swing
	# still returns under the island's normal gravity while the twins row.
	var gravity: float
	if _hero.can_process():
		gravity = _hero.get_gravity().length()
	else:
		gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	var fall := gravity * _weight.gravity_scale
	var balance: float = fall * x / maxf(1.0, PIVOT.y - _weight.position.y)
	_weight.apply_central_force(global_basis.x * (pull + balance))


func _shade() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/spring_oak.gdshader")
	paint.set_shader_parameter(&"grain", preload("res://assets/first_voyage/spring_bark.png"))
	var moss := paint.duplicate() as ShaderMaterial
	moss.set_shader_parameter(&"cushion", true)
	for a: Node in find_children("*", "MeshInstance3D", true, false):
		var part := a as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var mat: Material = part.mesh.surface_get_material(i)
			if mat.resource_name.begins_with("Velvet"):
				part.set_surface_override_material(i, moss)
			elif mat.resource_name == "Timber":
				part.set_surface_override_material(i, paint)
			elif mat.resource_name in ["Ochre", "Gold rim"]:
				var cap := paint.duplicate() as ShaderMaterial
				cap.set_shader_parameter(&"fungus", 1 if mat.resource_name == "Ochre" else 2)
				part.set_surface_override_material(i, cap)


# Same curved centreline as the oak carving. Keep footfalls on the walkable crown.
func _log_point(t: float) -> Vector3:
	var along: float = (t - 0.5) * 8.3
	return Vector3(-6.25 + 3.8 * t + 5.4 * t * t, 9.17 - 0.068 * along * along,
			1.96 - 9.7 * t + 5.0 * t * t)


func _on_log(point: Vector3) -> bool:
	if point.y < 8.12 or point.z > 2.0:
		return false
	for i: int in range(2, 18):
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(point,
				_log_point(i / 20.0), _log_point((i + 1) / 20.0))
		if absf(near.y - point.y) < 0.22 and point.distance_to(near) < 0.64:
			return true
	return false


func _spring() -> void:
	for i: int in 9:
		var p: Vector3 = [Vector3(-2.7,6.7,1.15), Vector3(-2.2,6.68,1.65),
				Vector3(-1.57,6.61,1.93), Vector3(-3.6,7.82,2.08), Vector3(2.21,6.83,2.51),
				Vector3(2.75,7.27,2.18), Vector3(1.54,7.14,-1.79), Vector3(-2.1,6.85,-2.15),
				Vector3(-1.34,6.93,-2.18)][i]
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
	var tie: OmniLight3D = light_at(Vector3(1.07, 12.52, 0.62), 2.7, 3.45)
	tie.light_color = Color("ffdc94")
	var shade: OmniLight3D = light_at(Vector3(-3.77, 8.05, 0.12), 0.75, 1.85)
	shade.light_color = Color("ffdebc")
	shade.light_negative = true
	_understorey()
	_dress_stones()


func _dress_stones() -> void:
	var slate := ShaderMaterial.new()
	slate.shader = preload("res://shaders/painted_slate.gdshader")
	slate.set_shader_parameter(&"spring_stone", true)
	slate.set_shader_parameter(&"waterline", to_global(Vector3(0, 7.375, 0)).y)
	slate.set_shader_parameter(&"mossy", 0.83)
	for child: Node in get_children():
		var prop := child as ThirdPartyModel
		if prop == null or prop.path != Plants.MOSS_BOULDER:
			continue
		for piece: Node in prop.find_children("*", "MeshInstance3D", true, false):
			(piece as MeshInstance3D).material_override = slate


func _understorey() -> void:
	# Keep the barefoot landings and the two entrances to the log clear.
	var shelves: Array[Vector4] = [
		Vector4(-3.68, 6.8, -1.92, 1.26), Vector4(-2.93, 6.64, -2.67, 1.0),
		Vector4(-2.95, 6.58, 1.69, 0.91), Vector4(-4.33, 7.54, 2.16, 1.14),
		Vector4(-3.52, 7.43, 1.39, 1.28), Vector4(-4.12, 7.52, -1.4, 1.26),
		Vector4(3.53, 7.53, -2.11, 1.09), Vector4(2.93, 7.14, -1.76, 0.86),
		Vector4(-1.84, 7.29, -3.26, 1.42), Vector4(1.79, 7.34, -3.48, 1.76),
		Vector4(-1.52, 6.74, 2.53, 1.02), Vector4(2.79, 7.08, 2.44, 1.24),
		Vector4(3.13, 7.24, -1.46, 0.92), Vector4(2.18, 6.92, -1.67, 0.78)]
	for i: int in shelves.size():
		var ledge: Vector4 = shelves[i]
		var foot := Vector3(ledge.x, ledge.y, ledge.z)
		var size: float = ledge.w
		art(Plants.MOSS_BOULDER, foot, Vector3(1.24, 0.61, 0.98) * size, i * 1.79)
		var soil: Vector3 = foot + Vector3.UP * size * 0.39 + foot.slide(Vector3.UP) * 0.11
		art(Plants.FERN_BANK, soil, Vector3(1.33, 0.62 + 0.15 * sin(i * 2.9), 1.1) * size, i * 2.38)
		if size > 1.2:
			var bloom: Vector3 = soil + Vector3(0.19, 0.07, -0.18)
			art(Plants.FOXGLOVE, bloom, Vector3(0.45, 1.38, 0.46), i * 1.95)
			art(Plants.COW_PARSLEY, soil, Vector3(0.61, 0.76, 0.57), i * 2.72)
	# Low slate flanks the far landing, below the arc of the rider's feet.
	art(Plants.MOSS_BOULDER, Vector3(-2.74, 7.16, 1.04), Vector3(1.05, 0.88, 0.83), 1.2)
	art(Plants.MOSS_BOULDER, Vector3(-2.84, 7.12, -0.88), Vector3(1.24, 0.81, 0.74), -0.2)
	art(Plants.MOSS_BOULDER, Vector3(-2.82, 6.99, 0.38), Vector3(0.96, 0.94, 0.93), 2.07)
	art(Plants.FERN_BANK, Vector3(-2.81, 7.82, 0.96), Vector3(0.94, 0.43, 0.72), 2.42)
	var sun: OmniLight3D = light_at(Vector3(-1.15, 10.76, -1.6), 3.6, 5.2)
	sun.light_color = Color("ffdf98")
	var roots: Array[Vector4] = [
		Vector4(1.37, 7.65, -4.31, 2.26), Vector4(2.52, 8.24, -4.01, 2.31),
		Vector4(3.94, 8.99, -4.32, 1.82), Vector4(-2.65, 8.0, -4.2, 2.47),
		Vector4(-1.94, 7.61, -3.73, 1.27), Vector4(-4.26, 8.51, -2.72, 1.91),
		Vector4(-4.92, 8.72, -1.59, 1.48), Vector4(-4.75, 8.1, 1.54, 1.21)]
	for i: int in roots.size():
		var at: Vector4 = roots[i]
		var foot := Vector3(at.x, at.y, at.z)
		var size: float = at.w
		art(Plants.MOSS_BOULDER, foot, Vector3(1.1, 0.88, 0.88) * size, 1.7 * i)
		var lip: Vector3 = foot + Vector3.UP * size * 0.44
		art(Plants.FERN_BANK, lip, Vector3(1.01, 0.47 + 0.14 * cos(i * 1.9), 0.93) * size, 2.4 * i)
		if i % 2 == 0 or i == 5:
			art(Plants.FOXGLOVE, lip, Vector3(0.52, 1.38, 0.45), i * 1.4)
	art(Plants.FOXGLOVE, Vector3(1.94, 8.98, -3.21), Vector3(0.66, 1.76, 0.58), 2.38)
	art(Plants.FOXGLOVE, Vector3(2.31, 9.04, -3.21), Vector3(0.54, 1.45, 0.48), -0.66)
	art(Plants.FERN_BANK, Vector3(-2.85, 7.44, 0.86), Vector3(1.28, 0.53, 0.97), 0.46)
	art(Plants.FERN_BANK, Vector3(2.7, 7.58, 1.64), Vector3(0.83, 0.47, 0.66), 1.33)
	var terrain: Terrain3D = get_parent().get_node(^"Island/Terrain") as Terrain3D
	for i: int in 11:
		var foot := Vector3(-4.98 - 0.24 * sin(i), 0.0, 1.49 - i * 0.35)
		var soil_at: Vector3 = to_global(foot)
		foot.y = GroundSnap.height_at(terrain, soil_at.x, soil_at.z) - 0.09
		art(Plants.FERN_BANK, foot, Vector3(1.05, 0.58, 0.8), 2.32 * i)
		if i % 4 == 0:
			art(Plants.COW_PARSLEY, foot, Vector3(0.4, 0.8, 0.4), i * 2.1)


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
	speed.y *= BOOT_TRAVEL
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
	var side: float = 0.0
	if absf(p.x) > 1.8 and absf(p.x) <= BANK + 0.92 and absf(p.z) < 1.6:
		side = signf(p.x)
	_return_to_bank(side, delta)
	if p.length_squared() < 225.0:
		var wet: bool = p.y < 7.36 and Vector2(p.x, p.z).length() < 3.1 and _hero.is_on_floor()
		if wet and not _wet:
			_sound(SPLASH, _hero.global_position, -6, 1.14)
		_wet = wet
		var log_top: bool = _hero.is_on_floor() and _on_log(p)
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
	wanted.y = global_position.y + lerpf(REST.y, _weight.position.y, BOOT_TRAVEL)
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
	var wish: Vector3 = PIVOT + (at - PIVOT).normalized() * GRIP_LENGTH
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
