extends GameTestSuite
## Tests for reading where a shot looks from, as the game shows it.


func test_a_camera_shot_keeps_its_place_and_field_of_view() -> void:
	var lens: Camera3D = Camera3D.new()
	lens.position = Vector3(1, 2, 3)
	lens.fov = 40.0
	_add(lens)

	var pose: ShotPose = ShotPose.of(lens)

	assert_vector(pose.transform.origin).is_equal_approx(Vector3(1, 2, 3), Vector3.ONE * 0.001)
	assert_float(pose.fov).is_equal_approx(40.0, 0.001)


func test_a_marker_shot_is_seen_with_the_games_own_field_of_view() -> void:
	var marker: Marker3D = Marker3D.new()
	_add(marker)

	assert_float(ShotPose.of(marker).fov).is_equal_approx(ShotPose.GAME_FOV, 0.001)


func test_scale_is_dropped_as_a_camera_ignores_it() -> void:
	var marker: Marker3D = Marker3D.new()
	marker.scale = Vector3(3, 3, 3)
	_add(marker)

	assert_vector(ShotPose.of(marker).transform.basis.get_scale()) \
			.is_equal_approx(Vector3.ONE, Vector3.ONE * 0.001)


func test_other_nodes_are_not_shots() -> void:
	var node: Node3D = Node3D.new()
	_add(node)

	assert_object(ShotPose.of(node)).is_null()


func test_applying_a_pose_moves_the_camera_there() -> void:
	var camera: Camera3D = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	_add(camera)
	var at: Transform3D = Transform3D(Basis(Vector3.UP, 1.0), Vector3(4, 5, 6))

	ShotPose.new(at, 30.0).apply_to(camera)

	assert_vector(camera.global_position).is_equal_approx(at.origin, Vector3.ONE * 0.001)
	assert_float(camera.fov).is_equal_approx(30.0, 0.001)
	assert_int(camera.keep_aspect).is_equal(Camera3D.KEEP_HEIGHT)


func test_the_games_field_of_view_is_the_player_rigs() -> void:
	var player: Node = (load("res://scenes/prototype/player.tscn") as PackedScene).instantiate()
	auto_free(player)
	var camera: Camera3D = player.get_node("CameraRig/Camera3D") as Camera3D

	assert_float(ShotPose.GAME_FOV).is_equal_approx(camera.fov, 0.001)


# Puts [param node] in the tree, where global transforms work.
func _add(node: Node) -> void:
	add_child(node)
	auto_free(node)
