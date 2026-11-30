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


func test_the_paths_get_steps_stepping_stones_and_pebbles() -> void:
	var stones: PathStones = auto_free(PathStones.new())
	add_child(stones)
	stones.build(IslandDressing.STONE_MATERIAL)
	var counts: Dictionary[String, int] = {}
	for group: Node in stones.get_children():
		var total: int = 0
		for drawn: Node in group.get_children():
			total += (drawn as MultiMeshInstance3D).multimesh.instance_count
		counts[group.name] = total
	# Each step is one to three stones.
	var steps: int = IslandDressing.step_transforms().size()
	assert_int(counts["Steps"]).is_between(steps, steps * 3)
	assert_int(counts["SteppingStones"]).is_greater(20)
	assert_int(counts["Pebbles"]).is_greater(300)


func test_the_stones_are_quick_to_lay_without_a_ground() -> void:
	# Without a ground each stone reads the island's shape. Making a new shape
	# for every stone took minutes on CI (#333); it should take well under a
	# second, so ten seconds still allows for a slow runner.
	var stones: PathStones = auto_free(PathStones.new())
	add_child(stones)
	var started: int = Time.get_ticks_msec()
	stones.build(IslandDressing.STONE_MATERIAL)
	assert_int(Time.get_ticks_msec() - started).is_less(10000)
