extends GameTestSuite
## Clothes hide the body under them on a sculpted body, whose points follow
## more bones than the shaders are told of.


# Two triangles: the first on bone 0 at the origin, the second on bone 1, up.
func _two_triangles() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP,
			Vector3(0, 5, 0), Vector3(1, 5, 0), Vector3(0, 6, 0)])
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	for point: int in 6:
		bones.append_array([0 if point < 3 else 1, 0, 0, 0, 0, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 3, 4, 5])
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return mesh


func _corners(mesh: ArrayMesh) -> Array:
	var indices: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	return Array(indices)


func test_what_hangs_off_a_covered_bone_is_not_drawn() -> void:
	assert_array(_corners(ThirdPartyModel.without_covered(_two_triangles(), 1 << 1))) \
			.is_equal([0, 1, 2])


func test_what_lies_in_the_covered_box_is_not_drawn_whatever_its_bone() -> void:
	var low: AABB = AABB(Vector3(-1, -1, -1), Vector3(3, 3, 3))
	assert_array(_corners(ThirdPartyModel.without_covered(_two_triangles(), 0, low))) \
			.is_equal([3, 4, 5])


func test_nothing_covered_draws_it_all() -> void:
	assert_array(_corners(ThirdPartyModel.without_covered(_two_triangles(), 0))).has_size(6)
