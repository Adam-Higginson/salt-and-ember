extends "res://scripts/great_mooring/room.gd"
## Shared stonework and equipment in the lower reaches of the mill.

const Launcher = preload("res://scripts/great_mooring/cistern/claw.gd")
const COLD: Color = Color("57c8df")
const DEEP: Color = Color("0c445b")

var claw: Grapple
var _catch_light: MeshInstance3D
var _catch_tick: int = -1
var _walker: GroundWalker
var _in_transit: bool = false


func _process(_delta: float) -> void:
	if _catch_light:
		_catch_light.visible = Engine.get_physics_frames() - _catch_tick <= 1 and claw.can_fire()


func vault(half_x: float, half_z: float, height: float = 10.0) -> void:
	var centre: float = (height - 12.0) * 0.5
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * half_x, centre, 0), Vector3(1, height + 12, half_z * 2),
				DARK, Basis.IDENTITY, true)
		block(Vector3(0, centre, side * half_z), Vector3(half_x * 2, height + 12, 1),
				DARK, Basis.IDENTITY, true)
		var z: float = -half_z + 2.0
		while z < half_z:
			var base: Vector3 = Vector3((half_x - 1.0) * side, 0, z)
			block(base + Vector3.UP * centre, Vector3(1, height + 12, 1.4), STONE)
			block(base + Vector3.UP * 3.6, Vector3(1.6, 0.6, 2), END)
			span(base + Vector3.UP * 4, base + Vector3(-side * 3, 7, 0),
					0.85, 1.1, END if room_id == 8 else STONE)
			if height <= 10:
				span(base + Vector3(-side * 3, 7, 0),
						base + Vector3(-side * 4.5, height - 0.75, 0), 0.85, 1.1,
						END if room_id == 8 else STONE)
			for h: float in [3.34, 3.86]:
				block(base + Vector3.UP * h, Vector3(1.66, 0.09, 2.08), IRON)
			for h: int in 9:
				block(base + Vector3.UP * h, Vector3(1.04, 0.033, 1.44), DARK)
			moss(base + Vector3(-0.56 * side, 0.5, 0.4), 0.7, 0.65)
			if side > 0:
				block(Vector3(0, height - 0.72, z), Vector3(half_x * 2, 0.56, 0.8), END)
			z += 5.0
		for y: float in [0.2, 4, 7]:
			block(Vector3(0, y, side * (half_z - 0.6)), Vector3(half_x * 2, 0.35, 0.3), END)
	block(Vector3.UP * height, Vector3(half_x * 2, 1, half_z * 2), DARK)
	lamp(Vector3(0, 5, 0), COLD, maxf(half_z, half_x) * 1.35, 3.8)


func deck(at: Vector3, width: float, length: float, wood: bool = false) -> void:
	block(at + Vector3.DOWN * 0.31, Vector3(width, 0.62, length),
			DARK, Basis.IDENTITY, true)
	var rows: int = ceili(length / (0.47 if wood else 1.35))
	var cols: int = ceili(width / (4.4 if wood else 1.65))
	var step: Vector3 = Vector3(width / cols, 0.09, length / rows)
	for i: int in rows:
		for j: int in cols:
			var offset: Vector3 = Vector3((j + 0.5) * step.x - width * 0.5,
					-0.039, (i + 0.5) * step.z - length * 0.5)
			var tint: Color = Color("834e40") if wood else Color("637384")
			var shade: float = 0.055 * ((i * 29 + j * 11 + i * j) % 4)
			block(at + offset, step - Vector3(0.013, 0, 0.014), tint.darkened(shade))


func door(at: Vector3, angle: float = 0.0) -> void:
	var axes: Basis = Basis(Vector3.UP, angle)
	block(at + axes.y * 1.8, Vector3(3.0, 3.6, 0.28), Color("121f2c"), axes, true)
	for side: float in [-1.0, 1.0]:
		block(at + axes.x * side * 1.7 + axes.y * 1.8, Vector3(0.4, 3.6, 0.55), END, axes)
		for h: float in [0.28, 3.27]:
			var band: Vector3 = at + axes.x * side * 1.7 + axes.y * h
			block(band, Vector3(0.49, 0.22, 0.65), IRON, axes)
			block(band + axes.z * 0.33, Vector3(0.08, 0.08, 0.04), GOLD, axes)
		span(at + axes.x * side * 1.65 + axes.y * 2.62,
				at + axes.x * side * 0.76 + axes.y * 3.56, 0.22, 0.38, OAK)
	block(at + axes.y * 3.7, Vector3(4.2, 0.5, 0.75), BOARD, axes)
	# At the workshop entrance the camera can pull back past the rear jamb.
	if room_id == 8 and at.z > 0:
		_lamp(at + axes.y * 3.7 + axes.z * 0.59, 6)
	else:
		_lamp(at + axes.y * 2.3 + axes.x * 1.7 + axes.z * 0.55, 6)


func piece(size: Vector3, color: Color, at: Vector3, holder: Node3D) -> MeshInstance3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	shape.material = coating(color)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = at
	holder.add_child(mesh)
	return mesh


func float_deck(at: Vector3, size: Vector3) -> AnimatableBody3D:
	var raft: AnimatableBody3D = AnimatableBody3D.new()
	raft.position = at
	var hull: BoxShape3D = BoxShape3D.new()
	hull.size = size
	var deck_shape: CollisionShape3D = CollisionShape3D.new()
	deck_shape.shape = hull
	deck_shape.position = Vector3.DOWN * size.y * 0.5
	raft.add_child(deck_shape)
	piece(size, OAK, deck_shape.position, raft)
	for i: int in 6:
		var z: float = (i - 2.5) * size.z / 6
		piece(Vector3(size.x, 0.055, size.z / 6 - 0.012), BOARD if i % 2 else OAK,
				Vector3(0, -0.018, z), raft)
	for side: float in [-1.0, 1.0]:
		piece(Vector3(0.14, size.y + 0.02, size.z + 0.04), END,
				deck_shape.position + Vector3.RIGHT * side * (size.x * 0.5 - 0.24), raft)
	add_child(raft)
	return raft


func equip() -> void:
	if claw != null:
		return
	var noise: Sneaker = Sneaker.new()
	noise.player = player
	noise.can_sneak = false
	add_child(noise)
	noise.process_mode = Node.PROCESS_MODE_DISABLED
	claw = Launcher.new()
	claw.player = player
	claw.sneaker = noise
	add_child(claw)


func fire(hook: Vector3, goal: Vector3 = Vector3.INF) -> bool:
	var target: HookCatch = HookCatch.new()
	target.point = hook
	if goal == Vector3.INF:
		target.kind = HookCatch.Kind.MISS
	else:
		target.kind = HookCatch.Kind.LAND
		target.goal = goal
		target.out = goal.direction_to(player.global_position).slide(Vector3.UP).normalized()
		target.has_over = true
		target.over = goal + target.out * 1.45 + Vector3.UP * 1.05
	return claw.fire_at(target)


func rescue(below: float = -1.4) -> bool:
	if player.global_position.y >= below:
		return false
	if claw != null:
		claw.release(0.0)
	player.reset_motion()
	player.global_position = spawn
	player.reset_physics_interpolation()
	return true


## Light the ring that the next shot will take.
func sight(hook: Vector3, label: String) -> bool:
	if not prompt.is_empty() or not player.is_on_floor() or not claw.can_fire():
		return false
	if _catch_light == null:
		_catch_light = piece(Vector3.ONE * 0.28, GLOW, hook, self)
		piece(Vector3(0.1, 0.72, 0.1), GLOW, Vector3.ZERO, _catch_light)
		piece(Vector3(0.72, 0.1, 0.1), GLOW, Vector3.ZERO, _catch_light)
		piece(Vector3(0.1, 0.1, 0.72), GLOW, Vector3.ZERO, _catch_light)
	_catch_tick = Engine.get_physics_frames()
	_catch_light.position = hook
	return use(hook, label, 32.0)


## Choose a ring by where the player looks. The painted strips remain a fallback.
func alignment(point: Vector3) -> float:
	var camera: Camera3D = player.camera_rig.camera
	if not camera.is_position_in_frustum(point):
		return -1.0
	return -camera.global_basis.z.dot(camera.global_position.direction_to(point))


func place_clem(at: Vector3) -> void:
	clem.set_present(true)
	clem.directed = true
	_walker = clem.get_node(^"Walker") as GroundWalker
	_walker.follow_ground = false
	_walker.stop()
	clem.global_position = at
	clem.reset_physics_interpolation()
	clem.face_towards(player.global_position)
	(clem.get_node(^"Reach") as Interactable3D).enabled = false


func send_across(goal: Vector3) -> void:
	_walker.speed = 4.2
	_walker.walk_to_point(goal, Vector3.BACK)
	(clem.get_node(^"Animator") as CrewAnimator).direct(&"Jog_Fwd", &"loop")
	_in_transit = true


func clem_arrived() -> bool:
	if not _in_transit or _walker.is_walking:
		return false
	_in_transit = false
	(clem.get_node(^"Animator") as CrewAnimator).release_pose()
	return true
