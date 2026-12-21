extends GameTestSuite
## Tests for the paths' stones (#306): StoneMesh's stones and PathStones'
## steps, stepping stones and pebbles.


func test_a_stone_is_a_unit_stone_with_its_top_at_zero() -> void:
	for kind: Dictionary in [StoneMesh.PEBBLE, StoneMesh.SLAB]:
		var mesh: ArrayMesh = StoneMesh.build(3, kind)
		var box: AABB = mesh.get_aabb()
		assert_float(box.size.x).is_between(0.9, 1.15)
		assert_float(box.size.z).is_between(0.9, 1.15)
		assert_float(box.end.y).is_between(-0.05, 0.08)
		assert_float(box.position.y).is_between(-1.1, -0.95)


func test_no_two_stones_are_the_same_shape() -> void:
	var a: PackedVector3Array = StoneMesh.build(1, StoneMesh.SLAB).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = StoneMesh.build(2, StoneMesh.SLAB).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var differ: int = 0
	for i: int in mini(a.size(), b.size()):
		if a[i].distance_to(b[i]) > 0.005:
			differ += 1
	assert_int(differ).is_greater(a.size() / 4)


func test_a_stones_faces_point_outwards() -> void:
	# So the outside is drawn, not the inside.
	var mesh: ArrayMesh = StoneMesh.build(5, StoneMesh.SLAB)
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outward: int = 0
	var centre: Vector3 = Vector3(0, -0.5, 0)
	for i: int in vertices.size():
		if normals[i].dot(vertices[i] - centre) > 0.0:
			outward += 1
	assert_int(outward).is_greater(vertices.size() * 9 / 10)



func test_each_plainer_version_has_fewer_triangles_and_closes_the_stone() -> void:
	# The far stones (#714): drawn from the whole stone's own points, so the
	# same stone only with less of it, still shut top and bottom.
	for kind: Dictionary in [StoneMesh.PEBBLE, StoneMesh.SLAB]:
		var vertices: PackedVector3Array = \
				StoneMesh.build(7, kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var points: int = vertices.size()
		var fewer: int = StoneMesh.triangles(7, kind).size()
		for version: int in StoneMesh.PLAINER_EVERY.size():
			var faces: PackedInt32Array = StoneMesh.triangles(7, kind, version)
			assert_int(faces.size()).is_less(fewer)
			fewer = faces.size()
			assert_bool(faces.has(0)).is_true()
			assert_bool(faces.has(points - 1)).is_true()
			for index: int in faces:
				assert_int(index).is_between(0, points - 1)


func test_no_triangle_of_a_stone_is_squashed_to_nothing() -> void:
	for version: int in range(-1, StoneMesh.PLAINER_EVERY.size()):
		var faces: PackedInt32Array = StoneMesh.triangles(4, StoneMesh.PEBBLE, version)
		for t: int in range(0, faces.size(), 3):
			assert_bool(faces[t] != faces[t + 1] and faces[t + 1] != faces[t + 2]
					and faces[t] != faces[t + 2]).is_true()

func _lines() -> Array[PathLine]:
	var controls: PackedVector3Array = PackedVector3Array([Vector3(39.3, 1.6, 15.0),
			Vector3(35.3, 1.6, 16.5), Vector3(31.7, 3.5, 22.5), Vector3(28.3, 5.49, 26.7),
			Vector3(24.2, 7.05, 22.5), Vector3(17.5, 10.13, 23.3), Vector3(13.3, 14.37, 31.7),
			Vector3(4.2, 19.2, 35.8), Vector3(-3.0, 23.3, 39.0)])
	var lines: Array[PathLine] = [PathLine.from_controls(controls, 306)]
	return lines


func test_the_paths_get_steps_stepping_stones_and_pebbles() -> void:
	var stones: PathStones = auto_free(PathStones.new())
	add_child(stones)
	var lines: Array[PathLine] = _lines()
	stones.build(IslandPath.STONE_MATERIAL, lines)
	var counts: Dictionary[String, int] = {}
	for group: Node in stones.get_children():
		var total: int = 0
		for drawn: Node in group.get_children():
			total += (drawn as MultiMeshInstance3D).multimesh.instance_count
		counts[group.name] = total
	# Each step is one to three stones.
	var steps: int = lines[0].steps.size()
	assert_int(counts["Steps"]).is_between(steps, steps * 3)
	assert_int(counts["SteppingStones"]).is_greater(2)
	assert_int(counts["Pebbles"]).is_greater(100)


func test_the_stones_are_quick_to_lay_without_a_ground() -> void:
	var stones: PathStones = auto_free(PathStones.new())
	add_child(stones)
	var started: int = Time.get_ticks_msec()
	stones.build(IslandPath.STONE_MATERIAL, _lines())
	assert_int(Time.get_ticks_msec() - started).is_less(10000)
