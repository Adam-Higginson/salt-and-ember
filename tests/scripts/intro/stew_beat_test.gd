extends GameTestSuite
## Tests for StewBeat (#299), the stew at the jetty cottage: the door opens
## once you have the fish and herbs, your twin takes them, you fillet the fish
## once on their board and put the herbs in their pot, your twin takes over,
## and nothing goes with you. Run on the real home waters scene, with the
## screen fade left out so every step is instant.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _stew: StewBeat = null
var _player: Player3D = null


func before_test() -> void:
	_clear_flags()
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_stew = root.get_node(^"Stew") as StewBeat
	_stew.fade = null
	# Home waters on its own starts at the oars with you put away: bring you out.
	_player = root.get_node(^"Player") as Player3D
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.visible = true
	_player.controls_enabled = true
	_stew.empty_hands()


func after_test() -> void:
	_clear_flags()
	# Models the counters dropped (a fish that became a fillet) are freed at
	# the end of a frame: let that happen so they aren't left as orphans.
	await physics_ticks(_runner, 3)


func _clear_flags() -> void:
	Game.dialogue.reset()


func _talk() -> Conversation:
	return _world.get_node(^"Story/Conversation") as Conversation


func _have_everything() -> void:
	Game.dialogue.set_flag(StewBeat.FISH_FLAG)
	Game.dialogue.set_flag(StewBeat.HERBS_FLAG)
	Game.dialogue.set_flag(StewBeat.BELLS_FLAG)


# Goes in and through the hand-over talk to the fillet.
func _go_in_to_the_fillet() -> void:
	_have_everything()
	_stew.enter()
	await physics_ticks(_runner, 3)
	_talk().stop()
	await physics_ticks(_runner, 3)


func _cut_the_fish() -> void:
	for cut: int in 3:
		_stew.board.cut_with(_player, _stew.knife)


func test_the_door_opens_with_the_fish_and_herbs_once_the_bells_have_rung() -> void:
	assert_int(_stew.phase).is_equal(StewBeat.Phase.WAITING)
	assert_str(_stew.prompt()).is_empty()
	assert_bool(_stew.door.enabled).is_false()

	Game.dialogue.set_flag(StewBeat.FISH_FLAG)
	assert_int(_stew.phase).is_equal(StewBeat.Phase.WAITING)

	Game.dialogue.set_flag(StewBeat.HERBS_FLAG)
	assert_int(_stew.phase).is_equal(StewBeat.Phase.WAITING)

	Game.dialogue.set_flag(StewBeat.BELLS_FLAG)
	assert_int(_stew.phase).is_equal(StewBeat.Phase.READY)
	assert_bool(_stew.door.enabled).is_true()
	assert_str(_stew.prompt()).is_not_empty()


func test_going_in_puts_you_in_the_kitchen_with_your_twin() -> void:
	_have_everything()
	var outside_twin: Crewmate = _stew.porch_twin
	_stew.enter()
	await physics_ticks(_runner, 3)

	assert_int(_stew.phase).is_equal(StewBeat.Phase.HAND_OVER)
	assert_float(_player.global_position.distance_to(_stew.inside.global_position)) \
			.is_less(0.5)
	assert_bool(_stew.kitchen_twin.is_present()).is_true()
	assert_bool(outside_twin.is_present()).is_false()
	# The door doesn't open a second time.
	assert_bool(_stew.door.enabled).is_false()


func test_the_hand_over_talk_ends_with_the_fish_on_the_board_and_a_knife_in_hand() -> void:
	await _go_in_to_the_fillet()

	assert_int(_stew.phase).is_equal(StewBeat.Phase.FILLET)
	var contents: Array[ItemInstance] = _stew.board.slot.get_item().contents.get_contents()
	assert_int(contents.size()).is_equal(1)
	assert_str(String(contents[0].item.id)).is_equal("herring")
	assert_bool(_player.toolbar.has_tool(&"chefs_knife")).is_true()
	assert_object(_player.toolbar.selected_tool()).is_same(_stew.knife)


func test_one_fillet_gives_you_the_herbs_whatever_the_cuts() -> void:
	await _go_in_to_the_fillet()
	# Ungraded cuts, as a ragged hand would make: nothing is judged.
	_cut_the_fish()
	await physics_ticks(_runner, 5)

	assert_int(_stew.phase).is_equal(StewBeat.Phase.HERBS)
	var contents: Array[ItemInstance] = _stew.board.slot.get_item().contents.get_contents()
	assert_str(String(contents[0].item.id)).is_equal("herring_fillet")
	assert_str(String(_player.toolbar.top().item.id)).is_equal("herbs")


func test_the_herbs_before_the_fillet_do_nothing() -> void:
	await _go_in_to_the_fillet()
	# A pot isn't the board: nothing in it moves the beat on early.
	_stew.begin_done_talk()
	assert_int(_stew.phase).is_equal(StewBeat.Phase.FILLET)


func test_herbs_in_the_pot_start_your_twins_last_words() -> void:
	await _go_in_to_the_fillet()
	_cut_the_fish()
	await physics_ticks(_runner, 5)

	assert_bool(_stew.pot.slot.use_with(_player.toolbar)).is_true()

	assert_int(_stew.phase).is_equal(StewBeat.Phase.DONE_TALK)
	# Not done until they've spoken.
	assert_bool(Game.dialogue.is_set(StewBeat.STEW_FLAG)).is_false()


func test_when_your_twin_takes_over_the_stew_is_made_and_nothing_goes_with_you() -> void:
	await _go_in_to_the_fillet()
	_cut_the_fish()
	await physics_ticks(_runner, 5)
	_stew.pot.slot.use_with(_player.toolbar)
	await physics_ticks(_runner, 3)
	var finished: Array[bool] = [false]
	_stew.finished.connect(func() -> void: finished[0] = true)

	_talk().stop()
	await physics_ticks(_runner, 5)

	assert_bool(finished[0]).is_true()
	assert_int(_stew.phase).is_equal(StewBeat.Phase.DONE)
	assert_bool(Game.dialogue.is_set(StewBeat.STEW_FLAG)).is_true()
	# Back on the doorstep, with your twin at the door and the kitchen empty.
	assert_float(_player.global_position.distance_to(_stew.outside.global_position)) \
			.is_less(0.5)
	assert_bool(_stew.porch_twin.is_present()).is_true()
	assert_bool(_stew.kitchen_twin.is_present()).is_false()
	# The knife, the herbs and the fish stay at home.
	assert_bool(_player.toolbar.has_tool(&"chefs_knife")).is_false()
	assert_bool(_player.toolbar.is_empty()).is_true()
	assert_bool(_stew.door.enabled).is_false()


func test_both_pots_can_still_be_delivered_after_supper_with_full_hands() -> void:
	var pots: Node = _world.get_node(^"SideJobs/CrabPots")
	var basket: Dropoff = _world.get_node(^"SideJobs/FishermanBasket") as Dropoff
	for name_of_pot: String in ["Pot1", "Pot2"]:
		assert_bool((pots.get_node(name_of_pot) as Haul).pick_up(_player)).is_true()
	var loaf: Item = load("res://data/items/loaf.tres") as Item
	for i: int in Toolbar.SLOT_COUNT - 2:
		_player.toolbar.add(ItemInstance.new(loaf))
	var packed: Array[ItemInstance] = _player.toolbar.get_items()
	await _go_in_to_the_fillet()
	assert_bool(_player.toolbar.has_item(&"crab")).is_false()
	_cut_the_fish()
	await physics_ticks(_runner, 5)
	assert_bool(_stew.pot.slot.use_with(_player.toolbar)).is_true()
	await physics_ticks(_runner, 3)
	_talk().stop()
	await physics_ticks(_runner, 5)
	assert_array(_player.toolbar.get_items()).contains_exactly(packed)
	assert_bool(basket.put_in(_player)).is_true()
	assert_bool(basket.put_in(_player)).is_true()
	assert_bool(basket.is_complete()).is_true()


func test_the_toolbar_is_emptied_of_tools_and_food_alike() -> void:
	_player.toolbar.add_tool(_stew.knife)
	_player.toolbar.add(ItemInstance.new(_stew.fish))

	_stew.empty_hands()

	assert_array(_player.toolbar.get_tools()).is_empty()
	assert_bool(_player.toolbar.is_empty()).is_true()


func test_your_twin_waves_as_you_board_once_the_stew_is_made() -> void:
	_have_everything()
	# Before it's made, no wave.
	_stew.wave()
	assert_str(String(_stew.porch_animator.idle_animation)).is_not_equal(
			String(_stew.wave_animation))

	await _go_in_to_the_fillet()
	_cut_the_fish()
	await physics_ticks(_runner, 5)
	_stew.pot.slot.use_with(_player.toolbar)
	await physics_ticks(_runner, 3)
	_talk().stop()
	await physics_ticks(_runner, 5)

	_stew.wave()
	assert_str(String(_stew.porch_animator.idle_animation)).is_equal(
			String(_stew.wave_animation))


func test_the_stand_in_leaves_the_stew_to_the_real_thing() -> void:
	var walk: HomeWalk = _world.get_node(^"Walk") as HomeWalk
	assert_bool(walk.stand_in_flags.has(&"home_stew")).is_false()
	assert_bool(walk.missing().has(&"stew")).is_true()


func test_a_game_loaded_after_the_stew_is_made_stays_made() -> void:
	Game.dialogue.set_flag(StewBeat.STEW_FLAG)
	_have_everything()
	assert_int(_stew.phase).is_equal(StewBeat.Phase.DONE)
	assert_bool(_stew.door.enabled).is_false()


# The beat is entered carrying what the errand really gives you: the herring
# from the quest and the thyme and parsley you picked. The tests above enter by
# setting flags with an empty toolbar. This guards the hand-over (the knife and
# the pot herbs arriving) against a change to the toolbar's size or order.
# Added while investigating #455 (withdrawn).
func test_the_stew_finishes_for_a_player_carrying_the_errands_real_items() -> void:
	# The player starts with the chef's knife (player.tscn start_tools).
	_player.toolbar.set_tool(0, _stew.knife)
	var herring: Item = load("res://data/items/herring.tres") as Item
	var thyme: Item = load("res://data/items/thyme.tres") as Item
	var parsley: Item = load("res://data/items/parsley.tres") as Item
	assert_bool(_player.toolbar.add(ItemInstance.new(herring))).is_true()
	assert_bool(_player.toolbar.add(ItemInstance.new(thyme))).is_true()
	assert_bool(_player.toolbar.add(ItemInstance.new(parsley))).is_true()

	await _go_in_to_the_fillet()
	_cut_the_fish()
	await physics_ticks(_runner, 5)
	assert_int(_stew.phase).is_equal(StewBeat.Phase.HERBS)
	# The pot herbs really arrived in your hands.
	assert_bool(_player.toolbar.has_item(&"herbs")).is_true()

	assert_bool(_stew.pot.slot.use_with(_player.toolbar)).is_true()
	await physics_ticks(_runner, 3)
	_talk().stop()
	await physics_ticks(_runner, 5)

	assert_int(_stew.phase).is_equal(StewBeat.Phase.DONE)
	assert_bool(Game.dialogue.is_set(StewBeat.STEW_FLAG)).is_true()
