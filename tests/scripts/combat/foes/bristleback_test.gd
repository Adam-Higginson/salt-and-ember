extends GameTestSuite


func _bug(player: Player3D, at: Vector3) -> Bristleback:
	var bug: Bristleback = Bristleback.new()
	bug.position = at
	bug.hero = player
	bug.active = true
	player.get_parent().add_child(bug)
	return bug


func test_a_roll_hits_once_from_either_side_of_a_physics_step() -> void:
	var player: Player3D = new_player_3d_on_floor()
	stand_firm(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	for gap: float in [2.0, 2.05]:
		var before: int = duellist_of(player).hearts.halves
		var shell: Bristleback = _bug(player, player.global_position + Vector3.FORWARD * gap)
		for tick: int in 120:
			await physics_ticks(runner, 1)
			if shell.motion == Bristleback.Motion.OPEN:
				break
		assert_int(shell.motion).is_equal(Bristleback.Motion.OPEN)
		assert_int(duellist_of(player).hearts.halves).is_equal(before - 1)
		shell.queue_free()
		await physics_ticks(runner, 100)


func test_killing_blow_keeps_rolling_but_removes_target_and_hits_each_neighbour_once() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var shell: Bristleback = _bug(player, Vector3(0, 0, -3))
	var other: Bristleback = _bug(player, Vector3(1.2, 0, -3))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	shell.motion = Bristleback.Motion.ROLL
	assert_bool(shell.take_strike(Vector3.RIGHT, shell.life, true)).is_true()
	assert_bool(shell.is_in_group(LockOn.GROUP)).is_false()
	assert_bool(shell.take_strike(Vector3.RIGHT, 1, false)).is_false()
	var before: int = other.life
	await physics_ticks(runner, 7)
	assert_int(other.life).is_less(before)
	var struck: int = other.life
	await physics_ticks(runner, 6)
	assert_int(other.life).is_equal(struck)


func test_interrupted_tuck_cannot_launch_an_attack() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var bug: Bristleback = _bug(player, Vector3(0, 0, -2))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	assert_int(bug.motion).is_equal(Bristleback.Motion.TUCK)
	assert_bool(bug.take_strike(Vector3.FORWARD, 1, false)).is_true()
	assert_int(bug.motion).is_equal(Bristleback.Motion.FLINCH)


func test_roll_in_progress_cannot_damage_player_during_dialogue() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var shell: Bristleback = _bug(player, Vector3(0, 0, -2))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	assert_int(shell.motion).is_equal(Bristleback.Motion.TUCK)
	var hearts: Hearts = duellist_of(player).hearts
	var before: int = hearts.halves
	player.controls_enabled = false
	await physics_ticks(runner, 74)
	assert_int(hearts.halves).is_equal(before)


func test_two_that_stand_in_one_another_walk_apart_and_leave_the_dead_alone() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var bug: Bristleback = _bug(player, Vector3(0, 0, -5.5))
	var other: Bristleback = _bug(player, Vector3(0.1, 0, -5.5))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	assert_float(bug.global_position.distance_to(other.global_position)).is_greater(0.45)
	other.retire()
	assert_vector(bug.elbow_room(5.0)).is_equal(Vector3.ZERO)
