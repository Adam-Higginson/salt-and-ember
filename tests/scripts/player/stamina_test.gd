extends GameTestSuite
## Tests for the breath spent sprinting (#1182): what costs it, what running out does, and
## how it comes back.


func before_test() -> void:
	Game.dialogue.clear(&"home_winded")


func after_test() -> void:
	before_test()


func test_spending_it_all_leaves_you_winded_until_it_is_full() -> void:
	var stamina: Stamina = Stamina.new()
	var emptied: Array[bool] = []
	stamina.emptied.connect(func() -> void: emptied.append(true))
	stamina.spend(0.9)
	assert_bool(stamina.is_winded).is_false()

	stamina.spend(0.5)
	assert_float(stamina.left).is_equal(0.0)
	assert_bool(stamina.is_winded).is_true()
	assert_int(emptied.size()).is_equal(1)

	stamina.rest(2.0, 0.0, 4.0)
	stamina.spend(0.1)
	assert_float(stamina.left).is_equal_approx(0.5, 0.001)
	assert_bool(stamina.is_winded).is_true()

	stamina.rest(2.0, 0.0, 4.0)
	assert_bool(stamina.is_full()).is_true()
	assert_bool(stamina.is_winded).is_false()


func test_a_gasp_ends_being_winded_and_never_takes_breath_away() -> void:
	var stamina: Stamina = Stamina.new()
	stamina.spend(1.0)
	stamina.gasp(0.25)
	assert_bool(stamina.is_winded).is_false()
	assert_float(stamina.left).is_equal(0.25)
	stamina.refill()
	stamina.gasp(0.25)
	assert_bool(stamina.is_full()).is_true()


func test_tiring_a_winded_player_empties_them_again_and_says_so() -> void:
	var stamina: Stamina = Stamina.new()
	var emptied: Array[bool] = []
	stamina.emptied.connect(func() -> void: emptied.append(true))
	stamina.spend(1.0)
	stamina.rest(2.0, 0.0, 4.0)
	stamina.tire(0.2)
	assert_float(stamina.left).is_equal_approx(0.3, 0.001)
	stamina.tire(0.9)
	assert_float(stamina.left).is_equal(0.0)
	assert_bool(stamina.is_winded).is_true()
	assert_int(emptied.size()).is_equal(2)


func test_it_waits_before_it_fills_however_long_the_steps_are() -> void:
	var fine: Stamina = Stamina.new()
	var coarse: Stamina = Stamina.new()
	for stamina: Stamina in [fine, coarse]:
		stamina.spend(0.8)
	for i: int in 10:
		fine.rest(0.05, 1.0, 10.0)
	assert_float(fine.left).is_equal_approx(0.2, 0.001)

	for i: int in 30:
		fine.rest(0.05, 1.0, 10.0)
	coarse.rest(2.0, 1.0, 10.0)
	assert_float(fine.left).is_equal_approx(0.3, 0.001)
	assert_float(coarse.left).is_equal_approx(fine.left, 0.001)

	# Running again starts the wait over.
	fine.spend(0.1)
	fine.rest(0.9, 1.0, 10.0)
	assert_float(fine.left).is_equal_approx(0.2, 0.001)


func test_only_running_spends_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	await walk(runner, "move_up", 20)
	assert_bool(player.stamina.is_full()).is_true()

	runner.simulate_action_press("sprint")
	await physics_ticks(runner, 20)
	assert_bool(player.stamina.is_full()).is_true()

	await walk(runner, "move_up", 20)
	assert_bool(player.stamina.is_full()).is_false()
	runner.simulate_action_release("sprint")


func test_out_of_breath_you_jog_and_then_can_run_again() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	player.breath_pause = 0.05
	player.winded_pause = 0.05
	player.breath_refill_seconds = 0.5
	player.stamina.spend(0.99)
	runner.simulate_action_press("sprint")
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 15)

	assert_bool(player.stamina.is_winded).is_true()
	assert_bool(player.is_sprinting()).is_false()
	assert_float(player.move_speed).is_equal(player.speed)
	assert_bool(Game.dialogue.is_set(&"home_winded")).is_true()

	await physics_ticks(runner, 45)
	assert_bool(player.stamina.is_winded).is_false()
	assert_bool(player.is_sprinting()).is_true()
	runner.simulate_action_release("move_up")
	runner.simulate_action_release("sprint")


func test_a_dodge_is_free() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var move: DodgeMove = DodgeMove.new()
	move.seconds = 0.5
	runner.simulate_action_press("sprint")
	assert_bool(player.dodge(move, Vector3.FORWARD)).is_true()
	await physics_ticks(runner, 10)
	assert_bool(player.is_dodging()).is_true()
	assert_bool(player.stamina.is_full()).is_true()
	runner.simulate_action_release("sprint")


func test_the_ring_shows_only_while_there_is_something_to_say() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var hud: Hud3D = new_hud_3d(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var ring: StaminaRing = hud.get_node(^"%StaminaRing") as StaminaRing
	assert_bool(ring.is_wanted()).is_false()

	player.stamina.spend(0.5)
	assert_bool(ring.is_wanted()).is_true()

	player.controls_enabled = false
	assert_bool(ring.is_wanted()).is_false()


func test_stock_speeds_refill_only_after_the_normal_rest_pause() -> void:
	var ring := Stamina.new()
	ring.meal_recovery = 1.2
	ring.spend(0.75)
	ring.rest(0.5, 0.5, 2.0)
	assert_float(ring.left).is_equal(0.25)
	ring.rest(0.5, 0.5, 2.0)
	assert_float(ring.left).is_equal_approx(0.55, 0.001)
	ring.rest(1.0, 0.5, 2.0)
	assert_bool(ring.is_full()).is_true()
