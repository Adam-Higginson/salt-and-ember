extends GameTestSuite
## A high moth cannot be swatted. Once it drops into a dive, both weapons work.


func _moth(hero: Player3D) -> Wickwing:
	var moth: Wickwing = Wickwing.new()
	moth.hero = hero
	moth.position = Vector3(0.0, 0.0, -1.6)
	hero.get_parent().add_child(moth)
	return moth


func test_a_single_cut_interrupts_the_first_dive_and_releases_both_targets() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var moth: Wickwing = _moth(hero)
	var runner: GdUnitSceneRunner = scene_runner(hero.get_parent())
	assert_bool(moth.is_in_group(LockOn.GROUP)).is_false()
	moth.active = true
	await physics_ticks(runner, 2)
	assert_bool(moth.take_strike(Vector3.ZERO, 10, false)).is_false()
	for tick: int in 180:
		if moth.flight == Wickwing.Flight.DIVE:
			break
		await physics_ticks(runner, 1)
	assert_int(moth.flight).is_equal(Wickwing.Flight.DIVE)
	assert_bool(moth.hook.is_loose()).is_true()
	assert_bool(moth.take_strike(Vector3.ZERO, 10, false)).is_true()
	assert_bool(moth.is_in_group(LockOn.GROUP)).is_false()
	assert_bool(moth.hook.is_loose()).is_false()
	assert_bool(moth.take_strike(Vector3.ZERO, 10, false)).is_false()
	var health: int = duellist_of(hero).hearts.halves
	await physics_ticks(runner, 35)
	assert_int(duellist_of(hero).hearts.halves).is_equal(health)


func test_an_unopposed_dive_hits_once() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var moth: Wickwing = _moth(hero)
	var runner: GdUnitSceneRunner = scene_runner(hero.get_parent())
	var before: int = duellist_of(hero).hearts.halves
	moth.active = true
	for tick: int in 210:
		await physics_ticks(runner, 1)
		if moth.flight == Wickwing.Flight.RECOVER:
			break
	assert_int(moth.flight).is_equal(Wickwing.Flight.RECOVER)
	await physics_ticks(runner, 12)
	assert_int(duellist_of(hero).hearts.halves).is_equal(before - 1)


func test_hook_pulls_a_high_moth_out_of_flight_before_it_can_attack() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var moth: Wickwing = _moth(hero)
	moth.active = true
	var runner: GdUnitSceneRunner = scene_runner(hero.get_parent())
	await physics_ticks(runner, 3)
	var before: float = hero.global_position.distance_to(moth.global_position)
	var health: int = duellist_of(hero).hearts.halves
	assert_bool(moth.hook.is_loose()).is_true()
	moth.hook.tugged.emit()
	moth.hook.give_way(hero.global_position)
	await physics_ticks(runner, 25)
	assert_bool(moth.dead).is_true()
	assert_float(hero.global_position.distance_to(moth.global_position)).is_less(before)
	assert_int(duellist_of(hero).hearts.halves).is_equal(health)


func test_two_moths_never_hang_in_one_place() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var moth: Wickwing = _moth(hero)
	var other: Wickwing = _moth(hero)
	other.position += Vector3(0.1, 0, 0)
	var runner: GdUnitSceneRunner = scene_runner(hero.get_parent())
	moth.active = true
	other.active = true
	await physics_ticks(runner, 45)
	assert_float(moth.global_position.distance_to(other.global_position)).is_greater(0.6)
