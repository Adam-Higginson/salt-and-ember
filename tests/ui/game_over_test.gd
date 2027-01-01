extends GameTestSuite
## The game over screen (#903): it goes back to the last save and to nothing else, it
## can't be answered by a blow still being struck, and with no save you try again.

var _player: Player3D
var _runner: GdUnitSceneRunner
var _went_to: Array[String] = []


func before_test() -> void:
	use_test_saves()
	erase_test_save()
	Game.new_game()
	Game.set_hero_name("Ola")
	_went_to = []
	_player = new_player_3d_on_floor()
	_runner = scene_runner(_player.get_parent())
	duellist_of(_player).has_an_ending = true
	await physics_ticks(_runner, 2)


func after_test() -> void:
	var over: GameOver = GameOver.find(get_tree())
	if over != null:
		over.free()
	get_tree().paused = false
	OpeningFlow.straight_back = false
	HomeKeeper.rested = false
	VoyageSlots.being_played = false
	use_test_saves()
	erase_test_save()
	Game.new_game()


func test_continue_goes_back_to_the_last_save_with_full_hearts() -> void:
	VoyageSlots.begin(1)
	_keep(1)
	_keep(2)
	var over: GameOver = await _beaten()

	assert_bool(get_tree().paused).is_true()
	assert_array(_went_to).is_empty()
	over.carry_on()

	assert_array(_went_to).is_equal([OpeningFlow.FLOW_SCENE])
	assert_int(_kept_at()).is_equal(2)
	assert_bool(OpeningFlow.straight_back).is_true()
	assert_bool(HomeKeeper.rested).is_true()
	assert_bool(VoyageSlots.being_played).is_false()
	assert_bool(get_tree().paused).is_false()
	# It's the loading screen now, and nothing can be chosen twice.
	assert_bool(VoyageCover.is_up()).is_true()
	over.carry_on()
	assert_int(_went_to.size()).is_equal(1)


func test_a_loss_is_not_saved_over_the_save() -> void:
	VoyageSlots.begin(1)
	_keep(1)
	var over: GameOver = await _beaten()
	assert_int(_kept_at()).is_equal(1)
	assert_bool(duellist_of(_player).is_busy()).is_true()
	over.carry_on()
	assert_int(_kept_at()).is_equal(1)


func test_an_early_press_only_brings_the_choices() -> void:
	VoyageSlots.begin(1)
	_keep(1)
	var over: GameOver = _begin()
	over.carry_on()
	assert_array(_went_to).is_empty()
	assert_bool(over.is_asking()).is_false()
	await over.asked
	assert_bool(over.is_asking()).is_true()
	assert_array(_went_to).is_empty()


func test_with_no_voyage_being_played_you_try_the_fight_again() -> void:
	var over: GameOver = await _beaten()
	assert_str(GameOver.last_save()).is_empty()
	over.carry_on()
	assert_array(_went_to).is_empty()
	assert_bool(duellist_of(_player).is_down).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_int(duellist_of(_player).hearts.halves).is_equal(6)


func test_a_fight_that_keeps_your_place_goes_on_without_loading() -> void:
	VoyageSlots.begin(1)
	_keep(1)
	duellist_of(_player).keeps_place = true
	var over: GameOver = await _beaten()
	over.carry_on()
	assert_array(_went_to).is_empty()
	assert_bool(duellist_of(_player).is_down).is_false()
	assert_bool(VoyageSlots.being_played).is_true()
	assert_int(_kept_at()).is_equal(1)


func test_there_is_a_hint_for_whatever_beats_you() -> void:
	for foe: StringName in [&"stumpback", &"hollow", &"crab", &"fall", &"drowned", &""]:
		assert_str(GameOver.HINTS[foe]).is_not_empty()


func test_it_goes_if_the_place_is_left_some_other_way() -> void:
	var over: GameOver = await _beaten()
	_player.get_parent().remove_child(_player)
	assert_bool(over.is_queued_for_deletion()).is_true()
	assert_bool(get_tree().paused).is_false()
	_player.queue_free()


func _begin() -> GameOver:
	duellist_of(_player).receive_hit(6, Vector3.ZERO)
	var over: GameOver = GameOver.begin(duellist_of(_player))
	over.changer = func(path: String) -> void: _went_to.append(path)
	over.guard_seconds = 0.0
	return over


func _beaten() -> GameOver:
	var over: GameOver = _begin()
	await over.asked
	return over


func _keep(at: int) -> void:
	var save: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, Game.hero_name)
	save["test_at"] = at
	assert_bool(VoyageSlots.keep(VoyageSlots.Kind.AUTO, save, SaveGame.EVENING)).is_true()


func _kept_at() -> int:
	return str(SaveGame.read().get("test_at", 0)).to_int()
