extends GameTestSuite
## Tests for LockOn: picking the best target, locking and letting go, and
## what locking on does to the player, the camera and the lantern.
##
## The player stands at the origin facing -Z. Crabs here are told to notice
## nothing (notice_range 0), so they stand still and never hit.

const AHEAD: Vector3 = Vector3(0, 0, -4)


# --- Choosing a target ---------------------------------------------------------

func test_nearest_picks_the_closest_in_reach() -> void:
	var near: Node3D = _marker(Vector3(0, 0, -3))
	var far: Node3D = _marker(Vector3(5, 0, 0))

	assert_object(LockOn.nearest(Vector3.ZERO, [far, near], 9.0)).is_same(near)


func test_nearest_ignores_what_is_out_of_reach() -> void:
	var far: Node3D = _marker(Vector3(0, 0, -20))

	assert_object(LockOn.nearest(Vector3.ZERO, [far], 9.0)).is_null()


func test_best_prefers_what_you_look_at_unless_the_other_is_much_nearer() -> void:
	var ahead: Node3D = _marker(Vector3(0, 0, -5))
	var behind: Node3D = _marker(Vector3(0, 0, 3.5))
	assert_object(LockOn.best(Vector3.ZERO, Vector3.FORWARD, [behind, ahead], 9.0)).is_same(ahead)
	behind.position.z = 1.0
	assert_object(LockOn.best(Vector3.ZERO, Vector3.FORWARD, [behind, ahead], 9.0)).is_same(behind)


func test_distance_ignores_height() -> void:
	assert_float(LockOn.flat_distance(Vector3(0, 5, 0), Vector3(3, -2, 4))).is_equal_approx(
			5.0, 0.001)


# --- Pressing the button ---------------------------------------------------------

func test_a_press_locks_on_to_the_crab_in_reach() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	await hold(runner, "lock_on")

	assert_object(_lock_on(player).target).is_same(crab)
	assert_object(player.lock_target).is_same(crab)
	assert_object(player.camera_rig.look_target).is_same(crab)
	await release(runner, "lock_on")


func test_holding_instead_letting_go_releases_the_target() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_lock_on(player).mode = LockOn.Mode.HOLD
	_passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")

	await release(runner, "lock_on")

	assert_object(_lock_on(player).target).is_null()
	assert_object(player.lock_target).is_null()
	assert_object(player.camera_rig.look_target).is_null()


func test_it_picks_the_nearer_of_two_crabs() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_passive_crab(player, Vector3(6, 0, 0))
	var near: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	await hold(runner, "lock_on")

	assert_object(_lock_on(player).target).is_same(near)
	await release(runner, "lock_on")


func test_with_nothing_in_reach_the_camera_swings_behind_you() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_passive_crab(player, Vector3(0, 0, -30))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	# The camera looks off to the left; the player still faces -Z.
	player.camera_rig.yaw = PI / 2.0

	await hold(runner, "lock_on")

	assert_object(_lock_on(player).target).is_null()
	assert_float(player.camera_rig.yaw).is_equal_approx(0.0, 0.01)
	await release(runner, "lock_on")


func test_lock_on_lets_go_when_the_target_gets_too_far() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")

	crab.global_position = Vector3(0, 0, -(_lock_on(player).release_distance + 2.0))
	await physics_ticks(runner, 3)

	assert_object(_lock_on(player).target).is_null()
	# Walked away from, it isn't taken up again by the next fight.
	crab.global_position = AHEAD
	_lock_on(player).resume()
	assert_object(_lock_on(player).target).is_null()
	await release(runner, "lock_on")


func test_lock_on_lets_go_when_the_crab_dies() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	crab.health_override = 1
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")

	crab.cycle.engage()
	crab.cycle.tick(crab.windup_seconds + crab.attack_seconds)
	crab.take_strike()
	await physics_ticks(runner, 3)

	assert_bool(crab.is_dead()).is_true()
	assert_object(_lock_on(player).target).is_null()
	await release(runner, "lock_on")


func test_you_cant_lock_on_while_you_cant_act() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	player.controls_enabled = false

	await hold(runner, "lock_on")

	assert_object(_lock_on(player).target).is_null()
	await release(runner, "lock_on")


# --- Letting go and changing target ---------------------------------------------------------------

func test_a_second_press_lets_go() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await press(runner, "lock_on")
	assert_object(_lock_on(player).target).is_same(crab)

	await press(runner, "lock_on")
	assert_object(_lock_on(player).target).is_null()


func test_it_goes_to_the_next_target_that_way_and_no_further() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var ahead: Crab = _passive_crab(player, AHEAD)
	var right: Crab = _passive_crab(player, Vector3(4, 0, -4))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await press(runner, "lock_on")
	assert_object(_lock_on(player).target).is_same(ahead)

	_lock_on(player).switch(-1.0)
	assert_object(_lock_on(player).target).is_same(ahead)
	_lock_on(player).switch(1.0)
	assert_object(_lock_on(player).target).is_same(right)
	_lock_on(player).switch(-1.0)
	assert_object(_lock_on(player).target).is_same(ahead)


func test_when_one_falls_it_goes_to_the_next() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var ahead: Crab = _passive_crab(player, AHEAD)
	var other: Crab = _passive_crab(player, Vector3(5, 0, -4))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await press(runner, "lock_on")

	ahead.remove_from_group(LockOn.GROUP)
	await physics_ticks(runner, 2)

	assert_object(_lock_on(player).target).is_same(other)


func test_it_comes_back_only_if_the_player_never_let_go() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	_lock_on(player).resume()
	assert_object(_lock_on(player).target).is_null()
	await press(runner, "lock_on")
	_lock_on(player).release()
	_lock_on(player).resume()
	assert_object(_lock_on(player).target).is_same(crab)
	await press(runner, "lock_on")
	_lock_on(player).resume()
	assert_object(_lock_on(player).target).is_null()


func test_anything_in_the_group_can_be_locked_on_to() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var post: Node3D = _marker(AHEAD)
	post.add_to_group(LockOn.GROUP)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await press(runner, "lock_on")

	assert_object(_lock_on(player).target).is_same(post)
	assert_int(LockOn.sign_of(post)).is_equal(LockOn.Sign.WATCH)
	assert_float(LockOn.point_of(post).y).is_greater(post.global_position.y)


func test_the_arrow_says_strike_only_while_strikes_count() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	crab.set_physics_process(false)
	assert_int(LockOn.sign_of(crab)).is_equal(LockOn.Sign.WATCH)
	crab.cycle.engage()
	assert_int(LockOn.sign_of(crab)).is_equal(LockOn.Sign.WATCH)
	crab.cycle.tick(crab.cycle.windup_seconds + crab.cycle.attack_seconds)
	assert_int(LockOn.sign_of(crab)).is_equal(LockOn.Sign.STRIKE)


# --- What locking on does --------------------------------------------------------

func test_locked_on_you_face_the_target_while_walking_sideways() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")

	await walk(runner, "move_right", 30)

	assert_float(player.global_position.x).is_greater(1.0)
	var to_crab: Vector3 = crab.global_position - player.global_position
	to_crab.y = 0.0
	assert_float(player.facing.dot(to_crab.normalized())).is_greater(0.99)
	await release(runner, "lock_on")


func test_strafing_either_way_keeps_range_with_an_offset_camera() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")
	await physics_ticks(runner, 60)
	for action: String in ["move_left", "move_right"]:
		var start: Vector3 = player.global_position
		await walk(runner, action, 60)
		var distance: float = LockOn.flat_distance(player.global_position, crab.global_position)
		assert_float(distance).is_equal_approx(4.0, 0.18)
		assert_float(start.distance_to(player.global_position)).is_greater(2.5)
	await release(runner, "lock_on")


func test_approach_tracks_a_moving_target_and_releases_to_the_camera() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 2)
	crab.global_position = player.global_position + Vector3.RIGHT * 1.2
	assert_float(player.stick_direction().dot(Vector3.RIGHT)).is_greater(0.99)
	crab.global_position = player.global_position
	assert_float(player.stick_direction().length()).is_equal_approx(1.0, 0.01)
	await press(runner, "lock_on")
	var view: Vector3 = Player3D.camera_relative(Vector2.UP, player.camera_rig.view_yaw)
	assert_float(player.stick_direction().dot(view)).is_greater(0.99)
	runner.simulate_action_release("move_up")


func test_let_go_you_face_the_way_you_walk_again() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_passive_crab(player, AHEAD)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await press(runner, "lock_on")
	await press(runner, "lock_on")

	await walk(runner, "move_right", 10)

	assert_float(player.facing.dot(Vector3.RIGHT)).is_greater(0.99)


func test_the_camera_swings_round_to_look_at_the_target() -> void:
	var player: Player3D = new_player_3d_on_floor()
	# Off to the player's right: the camera must turn a quarter turn to see it.
	_passive_crab(player, Vector3(4, 0, 0))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	await hold(runner, "lock_on")
	await physics_ticks(runner, 90)

	# Looking along +X is a yaw of minus a quarter turn; the camera sits a
	# little to one side of that, so the player doesn't hide the target.
	var behind: float = -PI / 2.0 + deg_to_rad(player.camera_rig.lock_side_degrees)
	assert_float(angle_difference(player.camera_rig.yaw, behind)).is_equal_approx(0.0, 0.05)
	assert_float(rad_to_deg(player.camera_rig.pitch)).is_equal_approx(
			player.camera_rig.lock_pitch_degrees, 2.0)
	await release(runner, "lock_on")


func test_the_lantern_hovers_over_the_target_and_comes_back() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = _passive_crab(player, AHEAD)
	var spirit: LanternSpirit = player.get_node("LanternSpirit") as LanternSpirit
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	await hold(runner, "lock_on")
	await physics_ticks(runner, 90)

	assert_object(spirit.watching()).is_same(crab)
	var over_crab: Vector3 = crab.global_position + Vector3.UP * spirit.hover_height
	assert_float(spirit.global_position.distance_to(over_crab)).is_less(0.6)

	await release(runner, "lock_on")
	await press(runner, "lock_on")
	await physics_ticks(runner, 90)

	assert_object(spirit.watching()).is_null()
	assert_float(spirit.global_position.distance_to(player.global_position)).is_less(2.5)


func _lock_on(player: Player3D) -> LockOn:
	return player.get_node("LockOn") as LockOn


# A crab that never notices the player: it stands where it's put.
func _passive_crab(player: Player3D, pos: Vector3) -> Crab:
	var crab: Crab = new_crab(player, pos)
	crab.notice_range = 0.0
	return crab


func _marker(pos: Vector3) -> Node3D:
	var marker: Node3D = Node3D.new()
	auto_free(marker)
	marker.position = pos
	# In the tree, so it has a place in the world.
	add_child(marker)
	return marker
