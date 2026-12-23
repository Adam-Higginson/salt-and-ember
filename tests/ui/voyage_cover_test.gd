extends GameTestSuite
## The picture over a change of scene (#903): nothing can happen in the game under it
## as it closes, and it leaves nothing held once it has gone.


func before_test() -> void:
	use_test_saves()
	erase_test_save()


func after_test() -> void:
	if VoyageCover.is_up():
		VoyageCover.current.free()
	get_tree().paused = false
	get_tree().root.gui_disable_input = false
	OpeningFlow.straight_back = false
	VoyageSlots.being_played = false
	use_test_saves()
	erase_test_save()
	Game.new_game()


func test_the_game_holds_still_until_the_scene_changes() -> void:
	var cover: VoyageCover = VoyageCover.raise(get_tree())
	var held_then: Array[bool] = []
	cover.close_over(func() -> void: held_then.append(get_tree().paused))
	assert_bool(get_tree().paused).is_true()
	assert_array(held_then).is_empty()
	while held_then.is_empty():
		await get_tree().process_frame
	assert_array(held_then).is_equal([false])
	assert_bool(get_tree().root.gui_disable_input).is_false()

	cover.lift(0.0)
	await cover.lifted
	assert_bool(VoyageCover.is_up()).is_false()
	assert_bool(get_tree().paused).is_false()


func test_taken_away_as_it_closes_it_lets_the_game_go_on() -> void:
	var cover: VoyageCover = VoyageCover.raise(get_tree())
	cover.close_over(func() -> void: pass)
	cover.free()
	assert_bool(get_tree().paused).is_false()
	assert_bool(get_tree().root.gui_disable_input).is_false()


func test_being_beaten_while_leaving_for_a_save_does_not_strand_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var cover: VoyageCover = VoyageCover.raise(get_tree())
	cover.begin_loading()
	assert_object(GameOver.begin(duellist_of(player))).is_null()
	assert_object(VoyageCover.current).is_same(cover)
	# Clearing away, you're playing again, and can be beaten.
	cover.lift(0.0)
	duellist_of(player).has_an_ending = true
	duellist_of(player).receive_hit(6, Vector3.ZERO)
	var over: GameOver = GameOver.begin(duellist_of(player))
	assert_object(over).is_not_null()
	await cover.lifted
	assert_object(VoyageCover.current).is_same(over)


func test_a_load_that_fails_leaves_the_cover_up_to_try_again() -> void:
	var cover: VoyageCover = VoyageCover.raise(get_tree())
	var flow: OpeningFlow = OpeningFlow.new()
	flow.auto_begin = false
	add_child(flow)
	flow._cover = cover
	assert_array(await flow._load_scenes(["res://no_such_scene.tscn"])).is_empty()
	assert_bool(cover.failed).is_true()
	flow.free()
	assert_bool(VoyageCover.is_leaving()).is_true()


func test_the_flow_takes_the_cover_with_it_if_it_is_left() -> void:
	var cover: VoyageCover = VoyageCover.raise(get_tree())
	cover.lift_seconds = 0.05
	var flow: OpeningFlow = OpeningFlow.new()
	flow.auto_begin = false
	add_child(flow)
	flow._cover = cover
	flow.free()
	await cover.lifted
	assert_bool(VoyageCover.is_up()).is_false()


func test_nothing_is_saved_over_the_save_being_gone_back_to() -> void:
	VoyageSlots.begin(1)
	Game.set_hero_name("Ola")
	var save: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue)
	assert_bool(VoyageSlots.keep(VoyageSlots.Kind.QUICK, save, SaveGame.EVENING)).is_true()
	CoveKeeper.returning = {"left": "over"}
	assert_bool(VoyageKeeper.go_back(get_tree(), VoyageKeeper.quick_file(), false,
			func(_path: String) -> void: pass)).is_true()
	# Nor does anything of a cove that never opened go along.
	assert_dict(CoveKeeper.returning).is_empty()
	var kept: Dictionary = SaveGame.read()
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 1)
	var bed: Bedside = auto_free(Bedside.new())
	bed._save(player)
	assert_dict(SaveGame.read()).is_equal(kept)
