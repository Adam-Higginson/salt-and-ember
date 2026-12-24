extends GameTestSuite
## Tests for FloatingWords: a few words popping up, rising, fading and going.
## (How they look isn't tested.)


func test_they_say_their_words_and_rise() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var label: FloatingWords = _say(player.get_parent(), Vector3(0, 1, 0))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	assert_str(label.text).is_equal("Perfect!")
	assert_object(label.modulate).is_equal(Color.GOLD)
	await physics_ticks(runner, 20)
	assert_float(label.global_position.y).is_greater(1.1)


func test_they_fade_and_go() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var label: FloatingWords = _say(player.get_parent(), Vector3(0, 1, 0))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	assert_float(label.modulate.a).is_less(1.0)

	await physics_ticks(runner, 20)

	assert_bool(is_instance_valid(label)).is_false()


func test_they_face_the_camera_and_show_through() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var label: FloatingWords = _say(player.get_parent(), Vector3.ZERO)
	scene_runner(player.get_parent())

	assert_int(label.billboard).is_equal(BaseMaterial3D.BILLBOARD_ENABLED)
	assert_bool(label.no_depth_test).is_true()


func test_in_a_running_world_they_rise_from_where_they_were_made() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node3D = player.get_parent() as Node3D
	world.position = Vector3(5, 0, 0)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 1)

	var label: FloatingWords = _say(world, Vector3(2, 1, 3))
	await physics_ticks(runner, 2)

	assert_float(label.global_position.x).is_equal_approx(2.0, 0.3)
	assert_float(label.global_position.z).is_equal_approx(3.0, 0.15)


func _say(parent: Node, at: Vector3) -> FloatingWords:
	return FloatingWords.spawn_words(parent, at, "Perfect!", Color.GOLD)
