extends HomeKeeperSuite
## Loading an evening through the real opening (#878), as the pause screen does it:
## straight to the spot, with no title and no film, and the voyage is being played.


func test_loading_goes_straight_to_the_spot() -> void:
	Game.new_game()
	Game.set_hero_name("Ola")
	VoyageSlots.begin(1)
	for flag: StringName in ASKED:
		Game.dialogue.set_flag(flag)
	Game.dialogue.set_flag(&"home_first_watch")
	var probe: Node = SCENE.instantiate()
	var at: Vector3 = (probe.get_node(^"NellsStepOut") as Node3D).position
	probe.free()
	var toolbar: Toolbar = Toolbar.new()
	toolbar.add(ItemInstance.from_dict({"id": "bread", "quality": 2}))
	var save: Dictionary = SaveGame.capture(null, 1.0, Game.dialogue, Game.look, Game.pockets,
			Game.home_exploration, Game.crafts, Game.hero_name)
	save[HomeKeeper.HERE] = {"at": [at.x, at.y, at.z], "facing": [0, 0, 1],
			"toolbar": toolbar.to_dict()}
	assert_bool(VoyageSlots.keep(VoyageSlots.Kind.QUICK, save, SaveGame.EVENING)).is_true()
	assert_bool(VoyageSlots.go_back_to(VoyageKeeper.quick_file())).is_true()
	VoyageSlots.being_played = false
	OpeningFlow.straight_back = true
	var flow: OpeningFlow = auto_free(OpeningFlow.new())
	add_child(flow)
	assert_bool(await wait_for_signal(flow.beat_started, 20.0)).is_true()
	var home: HomeWaters = flow.scene as HomeWaters
	hold_islanders_still(home)
	if not home.walk.player.controls_enabled:
		await wait_for_signal(home.walk.came_ashore, 12.0)
	await ticks(HomeKeeper.SETTLE_TICKS + 6)
	assert_float(home.walk.player.global_position.distance_to(at)).is_less(0.5)
	assert_bool(home.walk.player.toolbar.has_item(&"bread")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_true()
	assert_str(Game.hero_name).is_equal("Ola")
	assert_bool(VoyageSlots.being_played).is_true()
	assert_bool(OpeningFlow.straight_back).is_false()
	assert_str((home.get_node(^"Keeper") as HomeKeeper).why_not()).is_empty()
