extends GameTestSuite

var _prior: Dictionary


func before_test() -> void:
	_prior = Game.dialogue.to_dict()
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.restore(_prior)


func test_hear_the_roll_once_and_ask_again_after_waiting() -> void:
	for reply: int in 4:
		for first: int in 2:
			var state: DialogueState = DialogueState.new()
			var book: QuestBook = QuestBook.load_default(state)
			state.set_flag(&"home_crossing_reply", reply)
			state.set_flag(&"home_stew" if first == 0 else &"home_reported")
			assert_bool(book.is_started(&"home_landing")).is_false()
			state.set_flag(&"home_reported" if first == 0 else &"home_stew")
			assert_bool(book.is_active(&"home_landing")).is_true()
			_talk(state, &"vale", [first, reply % 2])
			assert_bool(book.is_done(&"home_landing")).is_true()
			assert_bool(book.is_active(&"home_watch")).is_true()
			_talk(state, &"vale", [])
			_talk(state, &"nell", [1])
			assert_bool(state.is_set(&"home_watch_agreed")).is_false()
			_talk(state, &"nell", [0])
			assert_bool(book.is_done(&"home_watch")).is_true()
			_talk(state, &"nell", [])
			_talk(state, &"vale", [])


func test_the_promenade_address_needs_no_choice_or_supper_flags() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"find_twins_flag")
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(&"vale"), state, &"town")).is_true()
	for step: int in 20:
		if not talk.is_active() or talk.is_choosing():
			break
		talk.advance()
	assert_bool(talk.is_active()).is_false()
	assert_bool(talk.visited_sections().has(&"crossing")).is_true()
	assert_bool(state.is_set(&"home_roll_read")).is_false()


func test_early_arrival_keeps_the_roll_for_after_supper() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"find_twins_flag")
	_talk(state, &"vale", [])
	assert_bool(state.is_set(&"home_roll_read")).is_false()
	state.set_flag(&"home_reported")
	_talk(state, &"vale", [])
	assert_bool(state.is_set(&"home_roll_read")).is_false()
	state.set_flag(&"home_quay_heard")
	state.set_flag(&"home_stew")
	_talk(state, &"vale", [1])
	assert_bool(state.is_set(&"home_roll_read")).is_true()


func test_one_landing_restores_the_households_and_the_old_boat_route() -> void:
	var water: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")
	var world: Node = water.instantiate()
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 3)
	var walk: HomeWalk = world.get_node(^"Walk") as HomeWalk
	var vale: Crewmate = world.get_node(^"Islanders/Landing/Vale") as Crewmate
	var pilot: Crewmate = world.get_node(^"Islanders/Landing/Orrin") as Crewmate
	var tess: Crewmate = world.get_node(^"Islanders/Neighbours/Tess") as Crewmate
	var fern: Crewmate = world.get_node(^"Islanders/Neighbours/Fern") as Crewmate
	var shop: Vector3 = tess.position
	var beds: Vector3 = fern.position
	assert_bool(vale.is_present() or pilot.is_present()).is_false()
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs", &"home_chain",
			&"home_bells", &"home_stew"]:
		Game.dialogue.set_flag(flag)
	assert_bool(walk.is_ready()).is_true()
	Game.dialogue.set_flag(&"home_reported")
	await physics_ticks(runner, 3)
	assert_bool(vale.is_present() and pilot.is_present()).is_true()
	assert_float(tess.position.distance_to(vale.position)).is_less(5.0)
	assert_float(fern.position.distance_to(vale.position)).is_less(6.0)
	assert_bool(walk.is_ready()).is_false()
	_talk(Game.dialogue, &"vale", [1, 1])
	var saved: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.reset()
	await physics_ticks(runner, 3)
	assert_bool(vale.is_present() or pilot.is_present()).is_false()
	assert_vector(tess.position).is_equal_approx(shop, Vector3.ONE * 0.05)
	assert_vector(fern.position).is_equal_approx(beds, Vector3.ONE * 0.05)
	Game.dialogue.restore(saved)
	assert_bool(vale.is_present()).is_true()
	assert_bool(walk.is_ready()).is_false()
	_talk(Game.dialogue, &"nell", [0])
	assert_bool(walk.is_ready()).is_true()


func test_the_launch_docks_after_supper_even_if_skipped() -> void:
	var world: HomeWaters = (load("res://scenes/prototype/intro/home_waters.tscn")
			as PackedScene).instantiate() as HomeWaters
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	var landing: Node = world.get_node(^"Islanders/Landing")
	var boat: Node3D = landing.get_node(^"ReturnerLaunch") as Node3D
	var vale: Crewmate = landing.get_node(^"Vale") as Crewmate
	var berth: Vector3 = boat.position
	var post: Vector3 = vale.position
	var stew: StewBeat = world.get_node(^"Stew") as StewBeat
	for flag: StringName in [&"home_first_watch", &"home_reported", &"home_stew"]:
		Game.dialogue.set_flag(flag)
	var original: Camera3D = world.get_viewport().get_camera_3d()
	for skip: bool in [true, false]:
		stew.player.controls_enabled = true
		stew.finished.emit()
		assert_bool(stew.player.controls_enabled).is_false()
		assert_float(boat.position.distance_to(berth)).is_greater(10.0)
		if skip:
			var event: InputEventAction = InputEventAction.new()
			event.action = &"interact"
			event.pressed = true
			landing.call(&"_input", event)
		else:
			await physics_ticks(runner, 250)
		assert_bool(stew.player.controls_enabled).is_true()
		assert_vector(boat.position).is_equal(berth)
		assert_vector(vale.position).is_equal(post)
		assert_object(world.get_viewport().get_camera_3d()).is_same(original)


func _talk(state: DialogueState, who: StringName, choices: Array[int]) -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(who), state)).is_true()
	for step: int in 50:
		if not talk.is_active():
			break
		if talk.is_choosing():
			assert_bool(choices.is_empty()).is_false()
			if choices.is_empty():
				return
			talk.choose(choices[0])
			choices.remove_at(0)
		else:
			talk.advance()
	assert_bool(talk.is_active()).is_false()
	assert_array(choices).is_empty()
