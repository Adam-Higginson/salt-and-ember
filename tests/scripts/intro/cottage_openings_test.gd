extends GameTestSuite
## Long triangles can cross a doorway without any of their corners lying inside it.

const Openings = preload("res://scripts/intro/cottage_openings.gd")


func test_a_cut_leaves_the_surround_back_wall_and_shared_source_intact() -> void:
	var house: Node3D = auto_free(Node3D.new())
	add_child(house)
	house.rotation.y = 0.6
	var original: BoxMesh = BoxMesh.new()
	original.size = Vector3(4, 4, 2)
	var wall: MeshInstance3D = MeshInstance3D.new()
	wall.mesh = original
	house.add_child(wall)
	wall.position.x = 0.5
	var cut: AABB = AABB(Vector3(-0.5, -1, 0.5), Vector3(1, 2, 1))
	Openings.new().fit(wall, house, [cut])
	# Probe either half of the opening, its two jambs, the back and the untouched source.
	assert_bool(_solid(wall.mesh, -0.86, 1)).is_false()
	assert_bool(_solid(wall.mesh, -0.12, 1)).is_false()
	assert_bool(_solid(wall.mesh, -1.08, 1)).is_true()
	assert_bool(_solid(wall.mesh, 0.08, 1)).is_true()
	assert_bool(_solid(wall.mesh, -0.86, -1)).is_true()
	assert_bool(_solid(original, -0.86, 1)).is_true()


func _solid(mesh: Mesh, x: float, side: float) -> bool:
	var faces: PackedVector3Array = mesh.get_faces()
	var start: Vector3 = Vector3(x, 0.2, side * 1.5)
	var end: Vector3 = Vector3(x, 0.2, 0.0)
	for i: int in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(start, end, faces[i], faces[i + 1],
				faces[i + 2]) != null:
			return true
	return false
