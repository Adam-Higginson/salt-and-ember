extends GameTestSuite

const Wood = preload("res://scripts/first_voyage/bay_wood.gd")


func test_the_stick_survives_a_reload_and_bounces_off_even_an_open_crab() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	stand_firm(hero)
	var crab: Crab = new_crab(hero, Vector3(0, 0, -1.3))
	var runner: GdUnitSceneRunner = scene_runner(hero.get_parent())
	var fighter: Duellist = duellist_of(hero)
	var bounced: Array[Node3D] = []
	fighter.glanced.connect(func(foe: Node3D) -> void: bounced.append(foe))
	assert_bool(hero.toolbar.add_tool(Wood.STICK)).is_true()
	hero.toolbar.restore(hero.toolbar.to_dict())
	assert_bool(fighter.stick_selected()).is_true()
	for i: int in 140:
		if crab.cycle.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(crab.cycle.is_open()).is_true()
	assert_bool(fighter.press_knife()).is_true()
	# Changing slots after the swing begins must not turn wood into a knife.
	hero.toolbar.select_knife()
	await physics_ticks(runner, 30)
	assert_array(bounced).contains_exactly([crab])
	assert_int(crab.cycle.damage_taken).is_zero()
	assert_bool(fighter.is_charging()).is_false()


func test_the_sapling_cannot_take_the_last_half_heart_and_the_stick_can_win() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var enemy := Stumpback.new()
	enemy.sapling = true
	enemy.position = Vector3(0.0, 0.0, -1.6)
	hero.get_parent().add_child(enemy)
	var runner: GdUnitSceneRunner = scene_runner(hero.get_parent())
	await physics_ticks(runner, 4)
	var fighter: Duellist = duellist_of(hero)
	hero.toolbar.add_tool(Wood.STICK)
	fighter.hearts.hurt(fighter.hearts.halves - 1)
	fighter.reset_woodland_duel(enemy)
	enemy.begin()
	(hero.get_node(^"LockOn") as LockOn).press()
	for tick: int in 600:
		enemy.advance(1.0 / 60.0, hero, fighter, null)
		if enemy.is_open() and not fighter.is_striking():
			fighter.strike()
		if enemy.life == 0:
			break
		await physics_ticks(runner, 1)
	assert_int(fighter.hearts.halves).is_equal(1)
	assert_int(enemy.life).is_zero()
