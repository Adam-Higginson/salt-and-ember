extends GameTestSuite
## The Hollow shares the player's normal combat controls, but has no food reward.

const ARENA: String = "res://hollow/arena.tscn"


func test_reveal_then_parry_and_defeat_without_crab_rewards() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var hero: Player3D = runner.find_child("Player") as Player3D
	var enemy: Crab = runner.find_child("Hollow") as Crab
	await physics_ticks(runner, 5)
	await hold(runner, "lock_on")
	assert_object(hero.lock_target).is_same(enemy)
	assert_int(enemy.cycle.state).is_equal(CrabCycle.State.IDLE)
	assert_bool(enemy.take_strike()).is_false()
	var parried: bool = false
	for tick: int in 1500:
		if enemy.is_dead():
			break
		if enemy.cycle.state == CrabCycle.State.WINDUP and enemy.cycle.progress > 0.85:
			runner.simulate_action_pressed("parry")
		if enemy.cycle.state in [CrabCycle.State.STAGGERED, CrabCycle.State.FLIPPED]:
			parried = true
		if enemy.cycle.is_open():
			runner.simulate_action_pressed("use_tool")
		await physics_ticks(runner, 1)
	assert_bool(parried).is_true()
	assert_bool(enemy.is_dead()).is_true()
	await physics_ticks(runner, 3)
	assert_object(hero.lock_target).is_null()
	assert_str(String(enemy.victory_remark)).is_empty()
	assert_int(hero.get_parent().find_children("*", "Pickup3D", true, false).size()).is_equal(0)
	await release(runner, "lock_on")


func test_defeat_resets_the_encounter() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var hero: Player3D = runner.find_child("Player") as Player3D
	var enemy: Crab = runner.find_child("Hollow") as Crab
	await physics_ticks(runner, 5)
	var health: int = enemy.health_left()
	for tick: int in 720:
		if enemy.cycle.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(enemy.take_strike()).is_true()
	await physics_ticks(runner, 80)
	duellist_of(hero).receive_hit(100, Vector3.ZERO)
	await try_again(runner)
	await physics_ticks(runner, 5)
	assert_int(enemy.health_left()).is_equal(health)
	assert_int(enemy.cycle.state).is_equal(CrabCycle.State.IDLE)
	assert_bool(duellist_of(hero).has_pan()).is_true()
