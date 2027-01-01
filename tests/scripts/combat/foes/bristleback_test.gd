extends GameTestSuite


func _bug(player: Player3D, at: Vector3) -> Bristleback:
	var bug: Bristleback = Bristleback.new()
	bug.position = at
	bug.hero = player
	bug.active = true
	player.get_parent().add_child(bug)
	return bug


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
