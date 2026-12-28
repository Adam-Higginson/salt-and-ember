extends GameTestSuite
## Tests for the console's commands (#325): flags are checked against the
## registry, goto and run need a scene to act on, and beat hands a preset to
## whoever starts it.

var _state: DialogueState = null
var _commands: DebugCommands = null
var _started: Array[BeatPreset] = []


func before_test() -> void:
	_state = DialogueState.new()
	_started = []
	_commands = DebugCommands.new(
			Engine.get_main_loop() as SceneTree, _state, StoryRegistry.load_default())
	_commands.beat_starter = func(preset: BeatPreset) -> void: _started.append(preset)


func test_flag_set_and_clear() -> void:
	_commands.execute("flag set home_fish")
	assert_bool(_commands.ok).is_true()
	assert_bool(_state.is_set(&"home_fish")).is_true()
	_commands.execute("flag set home_fish 3")
	assert_int(_state.value(&"home_fish")).is_equal(3)
	_commands.execute("flag clear home_fish")
	assert_bool(_commands.ok).is_true()
	assert_bool(_state.is_set(&"home_fish")).is_false()


func test_flag_set_takes_a_family_name() -> void:
	_commands.execute("flag set talked.heron 2")
	assert_bool(_commands.ok).is_true()
	assert_int(_state.value(&"talked.heron")).is_equal(2)


func test_a_misspelt_flag_is_refused_with_a_guess() -> void:
	var answer: String = _commands.execute("flag set home_fsh")
	assert_bool(_commands.ok).is_false()
	assert_str(answer).contains("home_fish")
	assert_bool(_state.is_set(&"home_fsh")).is_false()
	_commands.execute("flag clear home_fsh")
	assert_bool(_commands.ok).is_false()


func test_flag_lists_what_is_set() -> void:
	assert_str(_commands.execute("flag")).contains("No flags")
	_state.set_flag(&"home_at_nells")
	_state.set_flag(&"home_asked")
	assert_str(_commands.execute("flag")).contains("home_asked = 1")


func test_bad_lines_are_errors_not_crashes() -> void:
	for line: String in ["flag set", "flag nonsense home_fish", "goto", "run", "dance",
			"beat no_such_beat", "run .", "goto"]:
		_commands.execute(line)
		assert_bool(_commands.ok).is_false()
	assert_str(_commands.execute("")).is_empty()
	assert_bool(_commands.ok).is_true()
	assert_str(_commands.execute("help")).contains("goto")


func test_beat_with_no_name_lists_the_presets() -> void:
	var answer: String = _commands.execute("beat")
	assert_bool(_commands.ok).is_true()
	assert_str(answer).contains("home_opening")


func test_beat_hands_the_preset_over() -> void:
	_commands.execute("beat home_stew")
	assert_bool(_commands.ok).is_true()
	assert_int(_started.size()).is_equal(1)
	assert_str(String(_started[0].id())).is_equal("home_stew")


func test_goto_puts_the_player_at_a_mark() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	new_marker(world, &"marks", "Hearth", Transform3D(Basis.IDENTITY, Vector3(5, 0, -3)))
	var runner: GdUnitSceneRunner = scene_runner(world)
	var spot: String = _commands.execute("goto Hearth")
	assert_bool(_commands.ok).is_true()
	assert_str(spot).contains("Hearth")
	assert_vector(player.global_position).is_equal_approx(
			Vector3(5, 0, -3), Vector3(0.1, 0.1, 0.1))
	_commands.execute("goto Nowhere")
	assert_bool(_commands.ok).is_false()
	await physics_ticks(runner, 1)


func test_run_plays_a_cutscene_and_refuses_a_bad_one() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var conversation: Conversation = new_conversation(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	_commands.execute("run no_such_cutscene")
	assert_bool(_commands.ok).is_false()
	_commands.execute("run home_wake.no_such_section")
	assert_bool(_commands.ok).is_false()
	assert_bool(conversation.is_active()).is_false()
	_commands.execute("run home_wake")
	assert_bool(_commands.ok).is_true()
	assert_bool(conversation.is_active()).is_true()
	conversation.stop()
	await physics_ticks(runner, 1)


func test_run_needs_a_conversation() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	_commands.execute("run home_wake")
	assert_bool(_commands.ok).is_false()
	await physics_ticks(runner, 1)


func test_quest_lists_the_quests_and_set_jumps_without_rewards() -> void:
	var quest: Quest = load("res://data/quests/home_errand.tres") as Quest
	var book: QuestBook = QuestBook.new(_state, [quest])
	var commands: DebugCommands = DebugCommands.new(
			Engine.get_main_loop() as SceneTree, _state, StoryRegistry.load_default(), book)
	assert_str(commands.execute("quest")).is_equal("home_errand: not started")
	var answer: String = commands.execute("quest set home_errand herbs")
	assert_bool(commands.ok).is_true()
	assert_str(answer).is_equal("home_errand: herbs (3/6)")
	assert_bool(_state.is_set(&"home_fish")).is_true()
	assert_str(commands.execute("quest")).is_equal("home_errand: herbs (3/6)")
	commands.execute("quest set home_errand asked")
	assert_str(commands.execute("quest")).is_equal("home_errand: asked (1/6)")
	commands.execute("quest set home_errand nope")
	assert_bool(commands.ok).is_false()
	commands.execute("quest set nope asked")
	assert_bool(commands.ok).is_false()
	commands.execute("quest begin")
	assert_bool(commands.ok).is_false()


func test_crafts_lists_and_pays_the_crafts() -> void:
	var crafts: Crafts = Crafts.new()
	_commands.crafts = crafts
	assert_str(_commands.execute("crafts")).contains("cleaning: level 1")
	var source: StringName = crafts.craft(Crafts.COOKING).home_path[0]
	_commands.execute("crafts give cooking %s" % source)
	assert_bool(_commands.ok).is_true()
	assert_int(crafts.xp(Crafts.COOKING)).is_greater(0)
	for line: String in ["crafts give", "crafts give baking %s" % source,
			"crafts give cooking no_such_dish"]:
		_commands.execute(line)
		assert_bool(_commands.ok).is_false()


func test_a_look_is_tried_on_and_taken_off() -> void:
	var own: String = "res://data/characters/cast/nell.tres"
	_commands.execute("look nell nell_otter")
	assert_bool(_commands.ok).is_true()
	assert_bool(CharacterModel.tried_looks.has(own)).is_true()
	_commands.execute("look nell nobody_we_know")
	assert_bool(_commands.ok).is_false()
	_commands.execute("look nell")
	assert_bool(CharacterModel.tried_looks.has(own)).is_false()
