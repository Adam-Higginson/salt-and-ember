extends "res://scripts/great_mooring/room.gd"
## Shared stonework and equipment in the lower reaches of the mill.

const Launcher = preload("res://scripts/great_mooring/cistern/claw.gd")
const COLD: Color = Color("57c8df")
const DEEP: Color = Color("0c445b")

var claw: Grapple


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
			span(base + Vector3.UP * 4, base + Vector3(-side * 3, 7, 0), 0.85, 1.1, STONE)
			z += 5.0
		for y: float in [0.2, 4, 7]:
			block(Vector3(0, y, side * (half_z - 0.6)), Vector3(half_x * 2, 0.35, 0.3), END)
	block(Vector3.UP * height, Vector3(half_x * 2, 1, half_z * 2), DARK)
	lamp(Vector3(0, 5, 0), COLD, maxf(half_z, half_x) * 1.35, 3.8)


func deck(at: Vector3, width: float, length: float, wood: bool = false) -> void:
	block(at + Vector3.DOWN * 0.31, Vector3(width, 0.62, length),
			OAK if wood else STONE, Basis.IDENTITY, true)
	var count: int = ceili(length / (0.42 if wood else 1.8))
	for i: int in count:
		var z: float = (float(i) + 0.5) / count - 0.5
		block(at + Vector3(0, 0.003, z * length), Vector3(width, 0.01, 0.025), DARK)


func door(at: Vector3, angle: float = 0.0) -> void:
	var axes: Basis = Basis(Vector3.UP, angle)
	block(at + axes.y * 1.8, Vector3(3.0, 3.6, 0.28), Color("121f2c"), axes, true)
	for side: float in [-1.0, 1.0]:
		block(at + axes.x * side * 1.7 + axes.y * 1.8, Vector3(0.4, 3.6, 0.55), END, axes)
	block(at + axes.y * 3.7, Vector3(4.2, 0.5, 0.75), BOARD, axes)
	_lamp(at + axes.y * 2.3 + axes.x * 1.7 + axes.z * 0.55, 6)


func piece(size: Vector3, color: Color, at: Vector3, holder: Node3D) -> MeshInstance3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	if color == GLOW or color == COLD:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.6
	shape.material = mat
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
	piece(size, BOARD, deck_shape.position, raft)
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
