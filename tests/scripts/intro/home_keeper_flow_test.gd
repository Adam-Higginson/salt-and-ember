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
	var at: Vector3 = _place_of(&"NellsStepOut")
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
	# A lesson ignored until it gave up: a load mustn't start it again (#1028).
	ControlLessons.showings[ControlLessons.Lesson.MAP] = ControlLessons.MOST_SHOWINGS
	var flow: OpeningFlow = auto_free(OpeningFlow.new())
	flow.auto_begin = false
	# Loaded here at once: a test's clock runs away while a thread loads them.
	flow.beats = OpeningFlow.default_beats()
	add_child(flow)
	# As the pause screen and the game over screen leave it.
	VoyageCover.raise(get_tree()).begin_loading()
	flow.begin()
	assert_bool(await wait_for_signal(flow.beat_started, 20.0)).is_true()
	var home: HomeWaters = flow.scene as HomeWaters
	hold_islanders_still(home)
	if not home.walk.player.controls_enabled:
		await wait_for_signal(home.walk.came_ashore, 12.0)
	await ticks(HomeKeeper.SETTLE_TICKS + 6)
	assert_float(home.walk.player.global_position.distance_to(at)).is_less(0.5)
	assert_bool(home.walk.player.toolbar.has_item(&"bread")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_journal_shared")).is_true()
	assert_str(Game.hero_name).is_equal("Ola")
	assert_bool(VoyageSlots.being_played).is_true()
	assert_bool(OpeningFlow.straight_back).is_false()
	assert_int(ControlLessons.showings.get(ControlLessons.Lesson.MAP, 0)) \
			.is_equal(ControlLessons.MOST_SHOWINGS)
	ControlLessons.showings.clear()
	if VoyageCover.is_up():
		await VoyageCover.current.lifted
	assert_bool(VoyageCover.is_up()).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_bool(get_tree().root.gui_disable_input).is_false()
	assert_bool(get_tree().root.disable_3d).is_false()
	assert_str((home.get_node(^"Keeper") as HomeKeeper).why_not()).is_empty()


# Read from the scene's file: the island itself takes seconds to build.
func _place_of(mark: StringName) -> Vector3:
	var nodes: SceneState = SCENE.get_state()
	for node: int in nodes.get_node_count():
		if nodes.get_node_name(node) != mark:
			continue
		for property: int in nodes.get_node_property_count(node):
			match nodes.get_node_property_name(node, property):
				&"transform":
					var transform: Transform3D = nodes.get_node_property_value(node, property)
					return transform.origin
				&"position":
					return nodes.get_node_property_value(node, property)
	fail("There's no %s" % mark)
	return Vector3.ZERO
