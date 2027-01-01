extends GameTestSuite

const PAN: Item = preload("res://data/items/frying_pan.tres")


func _frog(player: Player3D) -> Guttergob:
	var frog: Guttergob = Guttergob.new()
	frog.hero = player
	frog.position = Vector3(0, 0, -4)
	player.get_parent().add_child(frog)
	frog.active = true
	return frog


func test_a_returned_pebble_can_defeat_the_spitter() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var frog: Guttergob = _frog(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.toolbar.add(ItemInstance.new(PAN))
	await physics_ticks(runner, 2)
	var fighter: Duellist = duellist_of(player)
	var before: int = fighter.hearts.halves
	frog._aim = player.global_position + Vector3.UP
	frog._spit()
	for tick: int in 60:
		await physics_ticks(runner, 1)
		if frog._pebble == null or frog._pebble.global_position.z > -1.1:
			break
	assert_bool(fighter.raise_pan()).is_true()
	for tick: int in 25:
		await physics_ticks(runner, 1)
		if frog._returning:
			break
	assert_bool(frog._returning).is_true()
	for tick: int in 60:
		await physics_ticks(runner, 1)
		if frog.dead or frog._pebble == null:
			break
	assert_int(fighter.hearts.halves).is_equal(before)
	assert_bool(frog.dead).is_true()


func test_a_wall_intercepts_a_stone_even_in_one_long_step() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var frog: Guttergob = _frog(player)
	player.get_parent().add_child(static_box(Vector3(6, 3, 0.1), Vector3(0, 1, -2)))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var before: int = duellist_of(player).hearts.halves
	frog._aim = player.global_position + Vector3.UP
	frog._spit()
	frog._fly(1.0)
	assert_object(frog._pebble).is_null()
	assert_int(duellist_of(player).hearts.halves).is_equal(before)
	frog._haul(player.global_position)
	assert_int(frog.phase).is_equal(Guttergob.Phase.STUN)


func test_hook_interrupts_windup_and_delivers_a_vulnerable_target() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var frog: Guttergob = _frog(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	frog._enter(Guttergob.Phase.INFLATE, 0.1, &"Inflate")
	frog._hook.tugged.emit()
	await physics_ticks(runner, 10)
	assert_object(frog._pebble).is_null()
	frog._hook.give_way(player.global_position)
	await physics_ticks(runner, 40)
	assert_float(frog.global_position.distance_to(player.global_position)).is_less(2.0)
	assert_bool(frog.take_strike(Vector3.ZERO, frog.life, false)).is_true()
	assert_bool(frog._hook.is_loose()).is_false()


func test_a_dodge_after_aim_is_committed_avoids_the_pebble() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var frog: Guttergob = _frog(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var before: int = duellist_of(player).hearts.halves
	frog._aim = player.global_position + Vector3.UP
	frog._spit()
	place_player_3d(runner, Vector3(2, 0, 0))
	await physics_ticks(runner, 48)
	assert_int(duellist_of(player).hearts.halves).is_equal(before)
	assert_bool(frog.take_strike(Vector3.ZERO, frog.life, false)).is_true()
	assert_object(frog._pebble).is_null()


func test_an_unanswered_shot_hurts_only_once() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var frog: Guttergob = _frog(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var before: int = duellist_of(player).hearts.halves
	frog._aim = player.global_position + Vector3.UP
	frog._spit()
	await physics_ticks(runner, 48)
	assert_int(duellist_of(player).hearts.halves).is_equal(before - 1)
	assert_object(frog._pebble).is_null()


func test_turns_only_in_the_air_and_stays_planted_for_the_shot() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var frog: Guttergob = _frog(player)
	frog.rotation.y = PI * 0.6
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var yaw: float = frog.global_rotation.y
	var turned: bool = false
	for tick: int in 120:
		await physics_ticks(runner, 1)
		if not is_equal_approx(yaw, frog.global_rotation.y):
			assert_float(frog.global_position.y).is_greater(frog.home.y)
			turned = true
			yaw = frog.global_rotation.y
		if frog.phase == Guttergob.Phase.INFLATE:
			break
	assert_bool(turned).is_true()
	assert_int(frog.phase).is_equal(Guttergob.Phase.INFLATE)
	place_player_3d(runner, Vector3(4, 0, -4))
	await physics_ticks(runner, 12)
	assert_float(frog.global_rotation.y).is_equal_approx(yaw, 0.001)
