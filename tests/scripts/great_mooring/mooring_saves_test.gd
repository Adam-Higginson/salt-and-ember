extends MooringSuite
## Stopping in any room of the Great Mooring, and going on from there.

const STEPS: Dictionary[String, Array] = {
	"falls": [],
	"mill": ["mill_shutter_disturbed"],
	"sluices": ["mill_shutter_disturbed"],
	"crossing": ["mill_shutter_disturbed", "sluices"],
	"nest": ["mill_shutter_disturbed", "sluices", "parted", "keeper", "launcher", "culvert", "freed",
			"met", "loft", "stair", "vault"],
}
const DEEPER: Array[String] = ["nest", "clem_back", "chain"]


func _path() -> String:
	return "user://mooring_%s_%d.cfg" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func _keep(space: String, solved: Array) -> void:
	var save: ConfigFile = ConfigFile.new()
	save.set_value("trial", "space", space)
	save.set_value("trial", "solved", solved)
	save.save(_path())


func _load(space: String, solved: Array) -> void:
	if is_instance_valid(trial):
		trial.get_parent().remove_child(trial)
	_keep(space, solved)
	await open("saved", _path())
	await physics_ticks(runner, 12)


func test_every_place_you_can_stop_is_somewhere_you_can_go_on_from() -> void:
	var stops: Array[Array] = []
	for space: String in STEPS:
		stops.append([space, STEPS[space]])
	stops.append(["falls", ["guards"]])
	var solved: Array = STEPS["nest"].duplicate()
	stops.append(["crossing", solved.slice(0, 3)])
	stops.append(["crossing", solved.slice(0, 4)])
	stops.append(["crossing", solved.slice(0, 5)])
	stops.append(["mill", solved.slice(0, 6)])
	stops.append(["mill", solved.slice(0, 7)])
	stops.append(["mill", solved.slice(0, 8)])
	stops.append(["mill", solved.slice(0, 9)])
	# With the stone still to be moved, this side of the bars or in with it.
	for space: String in ["nest", "vault"]:
		stops.append([space, solved.slice(0, 10)])
	stops.append(["vault", solved.duplicate()])
	# The teeth are up, and then down in the cistern with more and more of it torn away.
	for key: String in ["teeth", "gullet_met", "gullet_right", "gullet_left"]:
		solved.append(key)
		stops.append(["gullet", solved.duplicate()])
	for key: String in DEEPER:
		solved.append(key)
		stops.append(["chamber", solved.duplicate()])
	for stop: Array in stops:
		var space: String = stop[0]
		var kept: Array = stop[1]
		await _load(space, kept)
		var where: String = "%s with %s" % [space, kept]
		assert_bool(player.is_on_floor()).override_failure_message("In the air: " + where).is_true()
		assert_bool(player.controls_enabled).is_true()
		for key: String in kept:
			assert_bool(trial.done(key)).is_true()
		# They stay where they were put, and Clem is there whenever the story has them.
		var from: Vector3 = player.global_position
		await physics_ticks(runner, 30)
		assert_float(player.global_position.distance_to(from)).override_failure_message(
				"Slid away: " + where).is_less(0.1)
		var together: bool = "parted" not in kept or "clem_back" in kept
		var twin: Node3D = trial.get_node(^"Clem") as Node3D
		if together:
			assert_float(twin.global_position.distance_to(from)).override_failure_message(
					"No Clem: " + where).is_less(3.0)
		# What you own you still hold, once.
		var held: int = 0
		for i: int in Toolbar.SLOT_COUNT:
			if player.toolbar.get_tool(i) == Grapple.TOOL:
				held += 1
		assert_int(held).override_failure_message("Launchers: " + where).is_equal(
				1 if "launcher" in kept else 0)
		assert_bool((trial.spaces["crossing"] as Crossing).chest.is_opened()).is_equal("launcher" in kept)


func test_a_quick_load_goes_on_even_when_the_trial_began_afresh() -> void:
	_keep("mill", STEPS["mill"])
	for quick: bool in [true, false]:
		var fresh: Expedition = SCENE.instantiate() as Expedition
		fresh.resume_trial = false
		fresh.checkpoint_path = _path()
		Expedition.goes_on = quick
		add_child(fresh)
		assert_str(fresh.space).is_equal("mill" if quick else "falls")
		await get_tree().physics_frame
		await get_tree().process_frame
		remove_child(fresh)
		fresh.free()
		assert_bool(Expedition.goes_on).is_false()


func test_a_quick_load_is_the_trials_and_never_reaches_the_pause_screen() -> void:
	await _load("mill", STEPS["mill"])
	var asked: Array[int] = [0]
	trial.start_again = func() -> void: asked[0] += 1
	var press: InputEventAction = InputEventAction.new()
	press.action = &"quick_load"
	press.pressed = true
	trial.get_viewport().push_input(press)
	assert_bool(trial.get_viewport().is_input_handled()).is_true()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(asked[0]).is_equal(1)
	assert_bool(Expedition.goes_on).is_true()
	assert_bool(get_tree().paused).is_false()
	Expedition.goes_on = false


func test_the_wheel_is_stuck_until_the_timber_is_pulled_and_stays_free() -> void:
	await _load("mill", STEPS["nest"].slice(0, 6))
	var hall: Mill = mill()
	assert_bool(hall.is_stuck()).is_true()
	var turned: float = hall._turned
	await physics_ticks(runner, 60)
	assert_float(hall._turned).is_equal(turned)
	if not await pull_timber(hall._jam.loose):
		return
	await until(func() -> bool: return not is_equal_approx(hall._turned, turned), "the wheel turning")
	var kept: Array = trial.flags.keys()
	assert_array(kept).contains(["freed"])
	await _load("mill", kept)
	assert_bool(mill().is_stuck()).is_false()
	# A voyage from before there was any timber.
	kept.erase("freed")
	kept.append("loft")
	await _load("mill", kept)
	assert_bool(mill().is_stuck()).is_false()


func test_clem_stays_up_on_the_walkway_until_the_hoist() -> void:
	await _load("mill", STEPS["nest"].slice(0, 6))
	var clem: Node3D = trial.get_node(^"Clem") as Node3D
	# Back through the culvert to the pool, and into the well again.
	if not await go_to([Vector3(18, -1, 84), Vector3(22.8, -1, 84), Vector3(17, -1, 84),
			Vector3(10.5, -1, 84)], "the culvert and back"):
		return
	assert_float(clem.global_position.y).is_equal_approx(6.0, 0.3)


func test_a_rescue_just_after_loading_never_goes_back_to_the_waterfall() -> void:
	await _load("mill", STEPS["nest"].slice(0, 6))
	# Before a step is taken: walking pushes the oldest places off the list.
	assert_int(trial._return._footings.size()).is_greater(0)
	for footing: Vector3 in trial._return._footings:
		assert_float(footing.distance_to(player.global_position)).is_less(4.0)


func test_after_the_chain_you_can_ride_up_and_leave() -> void:
	var all: Array = STEPS["nest"].duplicate()
	all.append_array(DEEPER)
	await _load("chamber", all)
	assert_bool(((trial.spaces["chamber"] as Chamber)._hum).is_humming).is_true()
	if not await go_to([Vector3(-26, 0, 88), Hoist.SHAFT], "the hoist", 0.4):
		return
	await use("Ride up")
	if not await until(func() -> bool: return player.global_position.y > 5.9, "the hall"):
		return
	await until(func() -> bool: return not trial.hoist.is_moving(), "the hoist to stop")
	await physics_ticks(runner, 60)
	assert_bool(await go_to(round_walk(Mill.HOIST_WAY, 0), "the entrance")).is_true()
	trial.finish()
	assert_bool(FileAccess.file_exists(_path())).is_false()


func test_the_trial_gives_the_campaign_its_story_back() -> void:
	Game.dialogue.clear(Crossing.OWNED)
	await _load("mill", STEPS["nest"])
	assert_bool(Game.dialogue.is_set(Crossing.OWNED)).is_true()
	trial.get_parent().remove_child(trial)
	assert_bool(Game.dialogue.is_set(Crossing.OWNED)).is_false()
