extends GameTestSuite
## How the library's pictures frame what they show. Drawing needs a screen, so
## only the framing is tested.


func test_the_box_round_a_thing_takes_in_its_meshes_where_they_stand() -> void:
	var thing: Node3D = auto_free(Node3D.new())
	thing.add_child(_cube(Vector3.ZERO))
	var lid: MeshInstance3D = _cube(Vector3(0, 2, 0))
	thing.add_child(lid)
	var hidden: MeshInstance3D = _cube(Vector3(50, 0, 0))
	hidden.visible = false
	thing.add_child(hidden)

	var box: AABB = WorldAssetPicture.bounds_of(thing)

	assert_vector(box.position).is_equal(Vector3(-0.5, -0.5, -0.5))
	assert_vector(box.size).is_equal(Vector3(1, 3, 1))


func test_something_with_nothing_to_see_has_no_box() -> void:
	var thing: Node3D = auto_free(Node3D.new())
	thing.add_child(Marker3D.new())

	assert_vector(WorldAssetPicture.bounds_of(thing).size).is_equal(Vector3.ZERO)


func test_the_view_holds_every_corner() -> void:
	var box: AABB = AABB(Vector3(2, 0, -1), Vector3(1, 4, 2))

	var camera: Transform3D = WorldAssetPicture.camera_for(box)
	var height: float = WorldAssetPicture.view_size(box, camera)

	var inverse: Transform3D = camera.affine_inverse()
	for corner: int in 8:
		var seen: Vector3 = inverse * box.get_endpoint(corner)
		assert_float(absf(seen.x)).is_less(height / 2.0)
		assert_float(absf(seen.y)).is_less(height / 2.0)
		# In front of the camera, which looks down its own -Z.
		assert_float(seen.z).is_less(0.0)


func _cube(at: Vector3) -> MeshInstance3D:
	var cube: MeshInstance3D = MeshInstance3D.new()
	cube.mesh = BoxMesh.new()
	cube.position = at
	return cube
