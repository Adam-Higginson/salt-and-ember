extends GameTestSuite
## Tests for Eater (#950): what cooked food gives back, that it costs you a
## moment, and that nothing but swallowing it uses it up.

const JAR: Item = preload("res://data/items/jar.tres")
const CRAB: Item = preload("res://data/items/pan_seared_crab.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const NightFlask = preload("res://scripts/night/night_flask.gd")


# Pouring the flask is part of the story, which the next suite shouldn't inherit.
func after_test() -> void:
	Game.new_game()


# --- How much ----------------------------------------------------------------------

func test_better_cooking_heals_more_and_the_best_fills_every_heart() -> void:
	var most: int = 6
	var last: int = 0
	for stars: int in range(1, ItemInstance.MAX_QUALITY + 1):
		var gives: int = Eater.halves_from(ItemInstance.new(CRAB, stars), most)
		assert_int(gives).is_greater(last)
		last = gives
	assert_int(last).is_equal(most)


func test_the_hot_chocolate_fills_every_heart_however_many_there_are() -> void:
	var drink: ItemInstance = NightFlask.full().contents.get_contents()[0]

	assert_int(Eater.halves_from(drink, 6)).is_equal(6)
	assert_int(Eater.halves_from(drink, 14)).is_equal(14)


# --- Drinking ------------------------------------------------------------------------

func test_use_drinks_it_after_a_moment_standing_still_and_brings_the_knife_back() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var hearts: Hearts = duellist_of(player).hearts

	await press(runner, "use_tool")
	runner.simulate_action_release("use_tool")
	assert_bool(_eater(player).is_eating()).is_true()
	assert_int(hearts.halves).is_equal(2)
	var stood: Vector3 = player.global_position
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 20)
	runner.simulate_action_release("move_up")
	assert_float(player.global_position.distance_to(stood)).is_less(0.15)
	await physics_ticks(runner, 100)

	assert_bool(hearts.is_full()).is_true()
	assert_bool(_eater(player).is_eating()).is_false()
	assert_bool(_eater(player).has_food_in_hand()).is_false()
	assert_object(player.toolbar.selected_tool()).is_not_null()


func test_a_blow_breaks_it_off_and_you_keep_the_drink() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	_eater(player).begin()
	await physics_ticks(runner, 10)

	duellist_of(player).receive_hit(1, player.global_position + Vector3.FORWARD)
	await physics_ticks(runner, 120)

	assert_int(duellist_of(player).hearts.halves).is_equal(1)
	assert_bool(_eater(player).is_eating()).is_false()
	assert_bool(_eater(player).has_food_in_hand()).is_true()


func test_the_cork_comes_out_to_drink_and_is_back_if_you_are_stopped() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var eater: Eater = _eater(player)
	eater.begin()
	await physics_ticks(runner, ceili(eater.cork_at * Engine.physics_ticks_per_second) + 3)
	assert_bool(_corked(player)).is_false()

	duellist_of(player).receive_hit(1, player.global_position + Vector3.FORWARD)
	# Over at once; the cork goes in as the arm comes down.
	assert_bool(eater.is_eating()).is_false()
	await physics_ticks(runner, _coming_down(player))
	assert_bool(_corked(player)).is_true()


func test_putting_it_away_as_the_arm_comes_down_leaves_it_corked_and_brings_the_knife() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var eater: Eater = _eater(player)
	var flask: int = player.toolbar.selected_index
	eater.begin()
	await physics_ticks(runner, ceili(eater.cork_at * Engine.physics_ticks_per_second) + 3)
	eater.stop()
	await physics_ticks(runner, 2)

	player.toolbar.select_knife()
	assert_bool(duellist_of(player).is_knife_out()).is_true()
	await physics_ticks(runner, _coming_down(player))
	assert_bool(_carried(player).is_flask()).is_false()
	assert_bool(_carried(player).is_lowering()).is_false()

	player.toolbar.select(flask)
	await physics_ticks(runner, 5)
	assert_bool(_corked(player)).is_true()


func test_putting_it_away_halfway_wastes_nothing() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	_eater(player).begin()
	await physics_ticks(runner, 10)
	var flask: int = player.toolbar.selected_index

	player.toolbar.select_knife()
	await physics_ticks(runner, 120)
	player.toolbar.select(flask)

	assert_int(duellist_of(player).hearts.halves).is_equal(2)
	assert_bool(_eater(player).has_food_in_hand()).is_true()


func test_with_every_heart_full_it_stays_shut() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	duellist_of(player).hearts.refill()
	await physics_ticks(runner, 30)

	assert_str(_eater(player).prompt()).is_empty()
	assert_bool(_eater(player).begin()).is_false()
	# And Use doesn't swing a knife you aren't holding.
	assert_bool(duellist_of(player).is_knife_out()).is_false()


func test_in_a_story_fight_with_every_heart_full_use_is_the_knifes() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var fighter: Duellist = duellist_of(player)
	fighter.hearts.refill()
	fighter.reset_woodland_duel(null, func() -> void: pass)
	await physics_ticks(runner, 30)
	var cuts: Array[int] = [0]
	fighter.cut_started.connect(func(_cut: KnifeCut) -> void: cuts[0] += 1)

	await press(runner, "use_tool")
	runner.simulate_action_release("use_tool")
	await physics_ticks(runner, 3)

	assert_int(cuts[0]).is_equal(1)
	assert_bool(_eater(player).is_eating()).is_false()
	assert_bool(fighter.is_knife_out()).is_true()


func test_in_a_story_fight_and_hurt_use_drinks() -> void:
	var player: Player3D = _hurt_with_a_flask()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	duellist_of(player).reset_woodland_duel(null, func() -> void: pass)
	await physics_ticks(runner, 30)

	await press(runner, "use_tool")
	runner.simulate_action_release("use_tool")

	assert_bool(_eater(player).is_eating()).is_true()


func test_food_you_did_not_cook_and_an_empty_flask_are_no_use() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	duellist_of(player).hearts.hurt(4)

	player.toolbar.add(ItemInstance.new(TOMATO))
	assert_bool(_eater(player).can_eat()).is_false()
	var jar: ItemInstance = ItemInstance.new(JAR)
	player.toolbar.add(jar)
	assert_bool(_eater(player).can_eat()).is_false()
	jar.contents.add_item(ItemInstance.new(TOMATO))
	assert_bool(_eater(player).can_eat()).is_false()


# --- Keeping it ----------------------------------------------------------------------

func test_a_save_keeps_whether_it_is_full() -> void:
	var player: Player3D = _hurt_with_a_flask()
	scene_runner(player.get_parent())
	var full: Dictionary = player.toolbar.to_dict()
	player.toolbar.top().contents.remove_item(_eater(player).food_in_hand())
	var empty: Dictionary = player.toolbar.to_dict()

	player.toolbar.restore(full)
	assert_bool(_eater(player).has_food_in_hand()).is_true()
	player.toolbar.restore(empty)
	assert_bool(_eater(player).has_food_in_hand()).is_false()
	assert_str(String(player.toolbar.top().item.id)).is_equal("flask")


func test_with_a_full_bag_the_flask_waits_for_room_and_comes_once() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	while player.toolbar.add(ItemInstance.new(TOMATO)):
		pass
	var night: NightFlask = auto_free(NightFlask.new())
	night.setup(player)
	Game.dialogue.set_flag(NightFlask.POURED)

	assert_bool(night.hand_over()).is_false()
	assert_int(Game.dialogue.value(NightFlask.POURED)).is_equal(1)
	player.toolbar.take_top()
	assert_bool(night.hand_over()).is_true()

	# The only room was in the hand, so the knife is what you hold instead.
	assert_bool(player.toolbar.has_item(&"flask")).is_true()
	assert_object(player.toolbar.selected_tool()).is_not_null()
	assert_int(Game.dialogue.value(NightFlask.POURED)).is_equal(NightFlask.IN_BAG)


func test_poured_with_an_empty_hand_it_goes_in_the_bag_and_not_the_hand() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	var night: NightFlask = _night_with(player)
	# The first empty slot is where the flask will go.
	_empty_the_hand(player)

	assert_bool(night.hand_over()).is_true()

	assert_bool(player.toolbar.has_item(&"flask")).is_true()
	assert_bool(_eater(player).has_food_in_hand()).is_false()


func test_poured_while_the_candle_is_carried_it_is_not_in_the_hand_after() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var night: NightFlask = _night_with(player)
	player.get_parent().add_child(night)
	await physics_ticks(runner, 2)
	_empty_the_hand(player)
	player.toolbar.carry(HandTool.new())
	Game.dialogue.set_flag(NightFlask.POURED)
	await physics_ticks(runner, 3)
	assert_bool(player.toolbar.has_item(&"flask")).is_true()

	player.toolbar.put_down_carried()
	await physics_ticks(runner, 3)
	assert_bool(_eater(player).has_food_in_hand()).is_false()


func _night_with(player: Player3D) -> NightFlask:
	var night: NightFlask = auto_free(NightFlask.new())
	night.setup(player)
	return night


func _empty_the_hand(player: Player3D) -> void:
	for slot: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(slot) == null and player.toolbar.get_item(slot) == null:
			player.toolbar.select(slot)
			return


func _carried(player: Player3D) -> CarriedStack3D:
	return player.get_node(^"CarriedStack") as CarriedStack3D


# Long enough for a drink that was broken off to be lowered.
func _coming_down(player: Player3D) -> int:
	return ceili(_carried(player).lower_seconds * Engine.physics_ticks_per_second) + 5


func _corked(player: Player3D) -> bool:
	return (_carried(player).shown().find_child("Cork", true, false) as Node3D).visible


func _eater(player: Player3D) -> Eater:
	return player.get_node(^"Eater") as Eater


# On one heart, with the flask in hand.
func _hurt_with_a_flask() -> Player3D:
	var player: Player3D = new_player_3d_on_floor()
	player.ready.connect(func() -> void:
		duellist_of(player).hearts.hurt(4)
		player.toolbar.add(NightFlask.full()), CONNECT_ONE_SHOT)
	return player
