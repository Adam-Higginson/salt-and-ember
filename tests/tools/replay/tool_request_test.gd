extends GameTestSuite
## The trace and film tools stop when they can't do what they were asked,
## rather than record something else (#599).

const HOME: String = "res://scenes/prototype/intro/home_waters.tscn"
const ASHORE: String = "res://data/beats/home_ashore.tres"


func test_a_beat_that_fits_the_scene_is_put_in_it() -> void:
	var scene: Node = _scene_with_a_starter()

	assert_str(ToolRequest.put_beat(scene, HOME, ASHORE)).is_empty()

	var starter: StartAtBeat = scene.get_child(0) as StartAtBeat
	assert_str(String(starter.preset.id())).is_equal("home_ashore")


func test_a_beat_that_cannot_be_loaded_is_refused() -> void:
	var scene: Node = _scene_with_a_starter()

	assert_str(ToolRequest.put_beat(scene, HOME, "res://data/beats/no_such.tres")) \
			.contains("there is no beat")
	assert_str(ToolRequest.put_beat(scene, HOME, "res://data/items/tomato.tres")) \
			.contains("isn't a BeatPreset")


func test_a_beat_for_another_scene_is_refused() -> void:
	assert_str(ToolRequest.put_beat(_scene_with_a_starter(),
			"res://scenes/prototype/sea.tscn", ASHORE)).contains("is for")


func test_a_scene_with_nowhere_to_put_a_beat_is_refused() -> void:
	var bare: Node = auto_free(Node.new())

	assert_str(ToolRequest.put_beat(bare, HOME, ASHORE)).contains("no StartAtBeat")


func test_a_beat_with_something_wrong_in_it_is_refused() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.flags = {&"home_no_such_flag": 1}

	assert_str(ToolRequest.preset_problem(preset, _scene_with_a_starter(), HOME)) \
			.contains("has problems")


func test_a_mark_that_is_not_there_is_remembered_as_a_failure() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.spawn = &"no_such_mark"
	var commands: DebugCommands = DebugCommands.new(get_tree(), Game.dialogue,
			StoryRegistry.load_default(), Game.quests)

	BeatStarter.settle(preset, commands)

	assert_int(commands.beat_failures.size()).is_equal(1)


func test_options_that_would_be_passed_over_are_refused() -> void:
	assert_str(_problem(["--baet", ASHORE])).contains("no option --baet")
	assert_str(_problem(["--beat=" + ASHORE])).contains("no option")
	assert_str(_problem(["--beat"])).contains("--beat needs a value")
	assert_str(_problem(["--beat", "--ticks", "5"])).contains("--beat needs a value")
	assert_str(_problem(["--repro-seed=x"])).contains("whole number")


func test_options_written_properly_are_taken() -> void:
	assert_str(_problem(["--repro-seed", "7", "--scene", HOME, "--beat", ASHORE,
			"--ticks", "5", "--input", "move_up:0-5", "--out", "a.jsonl"])).is_empty()
	assert_str(_problem(["--repro-seed=7", "--compare", "a.jsonl", "b.jsonl"])).is_empty()


func _problem(args: Array) -> String:
	return ToolRequest.option_problem(PackedStringArray(args))


func _scene_with_a_starter() -> Node:
	var scene: Node = auto_free(Node.new())
	scene.add_child(StartAtBeat.new())
	return scene
