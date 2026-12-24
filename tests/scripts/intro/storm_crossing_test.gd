extends GameTestSuite
## Play the F3 crossing from the jetty through the rescue, without skipping distance.

const CROSSING: PackedScene = preload("res://scenes/prototype/intro/storm_crossing.tscn")


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_forward_alone_reaches_the_dark_beacon_and_hands_off() -> void:
	var flow: OpeningFlow = CROSSING.instantiate() as OpeningFlow
	# Keep disk I/O out of the simulated clock, as in OpeningFlowTest.
	assert_bool(flow.start_at_jetty).is_true()
	flow.beats = OpeningFlow.default_beats(flow.start_at_jetty)
	auto_free(flow)
	var runner: GdUnitSceneRunner = scene_runner(flow)
	assert_bool(await signal_within_ticks(runner, flow.beat_started, 1800)).is_true()
	var waters: HomeWaters = flow.scene as HomeWaters
	hold_islanders_still(waters)
	assert_bool(waters.boat.controls_enabled).is_true()
	var storm: IslandStorm = waters.get_node(^"IslandStorm") as IslandStorm
	assert_float(storm.fog).is_equal(1.0)
	# Sit there, and you're told how to row; row, and the words go.
	await physics_ticks(runner, int((HomeWaters.ROW_NUDGE + 0.5) * 60.0))
	assert_bool(waters.row_prompt.is_prompting).is_true()
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 5)
	assert_bool(waters.row_prompt.is_prompting).is_false()
	var ticks: int = 0
	while not waters.at_buoy and ticks < 60 * 40:
		await physics_ticks(runner, 1)
		ticks += 1
	runner.simulate_action_release("move_up")
	print("Storm crossing seconds at full pull: ", ticks / 60.0)
	var last_guide: Vector3 = waters.guide_position()
	assert_bool(waters.at_buoy).is_true()
	# Even at full pull there's time for everything he has to say.
	for moment: StringName in HomeWaters.STORM_CUES:
		assert_array(waters.played).contains([moment])
	assert_bool(waters.boat.controls_enabled).is_false()
	assert_bool(await signal_within_ticks(runner, flow.beat_started, 1800)).is_true()
	var rescue: StormBreak = flow.scene as StormBreak
	assert_bool(rescue.buoy_lamp.lit).is_false()
	assert_vector(rescue.approach_from).is_equal_approx(last_guide, Vector3.ONE * 0.1)
	assert_bool(await signal_within_ticks(runner, flow.beat_started, 60 * 110)).is_true()
	var grave: IntoTheGrave = flow.scene as IntoTheGrave
	grave.pace = 0.1
	await _read_until(runner, grave, IntoTheGrave.Beat.SWIM)
	assert_bool(grave.is_swimming()).is_true()
	runner.simulate_action_press("move_up")
	await _read_until(runner, grave, IntoTheGrave.Beat.GIVING)
	runner.simulate_action_release("move_up")
	await _read_until(runner, grave, IntoTheGrave.Beat.DONE)
	if flow.current != &"lost_ship":
		assert_bool(await signal_within_ticks(runner, flow.beat_started, 1800)).is_true()
	assert_str(String(flow.current)).is_equal("lost_ship")
	# In the water, with the ship still to be found.
	var adrift: Adrift = flow.scene.get_node(^"Adrift") as Adrift
	assert_int(adrift.beat).is_equal(Adrift.Beat.SURFACING)
	assert_bool(Game.dialogue.is_set(LostShip.FOUND)).is_false()


func test_home_waters_opened_by_itself_still_goes_on_to_the_beacon() -> void:
	# Held here so the scenes are in memory already: the disk doesn't keep simulated time.
	var beats: Array[FlowBeat] = OpeningFlow.default_beats(true)
	var waters: HomeWaters = beats[0].scene.instantiate() as HomeWaters
	beats[0].prepare.call(waters)
	var runner: GdUnitSceneRunner = scene_runner(waters)
	hold_islanders_still(waters)
	var flow: OpeningFlow = OpeningFlow.follow_on(waters)
	auto_free(flow)
	await physics_ticks(runner, 30)
	waters.reached_buoy.emit()
	# The runner's own scene is the one that goes, so wait on the tree.
	for i: int in 1800:
		if flow.current == &"sweep":
			break
		await get_tree().physics_frame
	assert_str(String(flow.current)).is_equal("sweep")
	assert_bool(flow.scene is StormBreak).is_true()


func test_turning_away_then_releasing_the_oars_cannot_strand_the_boat() -> void:
	var home: FlowBeat = OpeningFlow.default_beats(true)[0]
	var waters: HomeWaters = home.scene.instantiate() as HomeWaters
	home.prepare.call(waters)
	auto_free(waters)
	var runner: GdUnitSceneRunner = scene_runner(waters)
	hold_islanders_still(waters)
	var start: Vector3 = waters.boat.global_position
	runner.simulate_action_press("move_right")
	await walk(runner, "move_up", 60 * 8)
	runner.simulate_action_release("move_right")
	await physics_ticks(runner, 60 * 4)
	assert_float(waters.boat.velocity.length()).is_less(0.1)
	var lead: Vector3 = waters.guide_position() - waters.boat.global_position
	assert_float(lead.dot(waters.buoy.global_position - waters.boat.global_position)).is_greater(0.0)
	var waiting: Vector3 = waters.guide_position()
	await physics_ticks(runner, 120)
	assert_float(waiting.distance_to(waters.guide_position())).is_less(1.0)
	var route: Vector3 = waters.buoy.global_position - start
	var here: Vector3 = waters.boat.global_position - start
	assert_float(here.dot(route)).is_greater(0.0)
	assert_float(absf(here.dot(route.normalized().cross(Vector3.UP)))).is_less(route.length() * 0.2)
	runner.simulate_action_press("move_up")
	var reached: bool = await signal_within_ticks(runner, waters.reached_buoy, 60 * 40)
	runner.simulate_action_release("move_up")
	assert_bool(reached).is_true()


func _read_until(runner: GdUnitSceneRunner, grave: IntoTheGrave,
		there: IntoTheGrave.Beat) -> void:
	for i: int in 1500:
		if grave.beat == there:
			return
		await physics_ticks(runner, 4)
		grave.conversation.press()
