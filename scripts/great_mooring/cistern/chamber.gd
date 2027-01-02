extends "res://scripts/great_mooring/room.gd"
## Shared stonework and equipment in the lower reaches of the mill.

const COLD: Color = Color("57c8df")
const DEEP: Color = Color("0c445b")


func _wall_panels(at: Vector3, width: float, height: float, axes: Basis) -> void:
	var columns: int = ceili(width / 8.0)
	var courses: int = ceili((height + 2.0) / 5.0)
	var step: Vector3 = Vector3(width / columns, (height + 2.0) / courses, 0.31)
	for i: int in columns:
		for j: int in courses:
			var centre: Vector3 = at + axes.x * ((i + 0.5) * step.x - width * 0.5)
			centre.y = (j + 0.5) * step.y - 2.0
			if not fit(MODEL_WALL, centre, step, axes):
				return


func _rib(a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	var shape: String = MODEL_WALL if tint == STONE else MODEL_SPOKE
	var axes: Basis = Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	if not fit(shape, (a + b) * 0.5, Vector3(width, a.distance_to(b), depth), axes):
		span(a, b, width, depth, tint)


func deck(at: Vector3, width: float, length: float, wood: bool = false) -> void:
	barrier(at + Vector3.DOWN * 0.31, Vector3(width, 0.62, length), Basis.IDENTITY)
	var panel: String = MODEL_DECK if wood else MODEL_SLAB
	var dressed: bool = ResourceLoader.exists(panel)
	var inset: float = 0.09 if dressed else 0.0
	block(at + Vector3.DOWN * (0.31 + inset * 0.5), Vector3(width, 0.62 - inset, length), DARK)
	if dressed:
		var across: int = ceili(width / (4.8 if wood else 2.8))
		var along: int = ceili(length / (3.6 if wood else 1.9))
		var tile: Vector3 = Vector3(width / across, 0.16, length / along)
		for i: int in along:
			for j: int in across:
				var top: Vector3 = at + Vector3((j + 0.5) * tile.x - width * 0.5,
						-0.073, (i + 0.5) * tile.z - length * 0.5)
				var yaw: float = PI if (i + j) % 2 else 0.0
				fit(panel, top, tile, Basis(Vector3.UP, yaw))
		return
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
	raft.set_meta(&"step_surface", "wood")
	raft.position = at
	var hull: BoxShape3D = BoxShape3D.new()
	hull.size = size
	var deck_shape: CollisionShape3D = CollisionShape3D.new()
	deck_shape.shape = hull
	deck_shape.position = Vector3.DOWN * size.y * 0.5
	raft.add_child(deck_shape)
	if not fit(MODEL_DECK, deck_shape.position, size, Basis.IDENTITY, raft):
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
