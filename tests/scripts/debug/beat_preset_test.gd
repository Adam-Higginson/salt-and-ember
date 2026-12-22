extends GameTestSuite
## Tests for the beat presets (#325): every one saved in data/beats is
## valid against the story registry, and starting one sets exactly its flags.

const HOME: String = "res://scenes/prototype/intro/home_waters.tscn"


func test_the_starting_presets_are_there() -> void:
	for id: StringName in [&"home_opening", &"home_ashore", &"home_stew"]:
		assert_object(BeatLibrary.find(id)).is_not_null()
	assert_object(BeatLibrary.find(&"no_such_beat")).is_null()


func test_every_preset_is_valid() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	for preset: BeatPreset in BeatLibrary.all():
		assert_str(preset.title).is_not_empty()
		assert_array(preset.problems(registry)).is_empty()


func test_a_misspelt_flag_is_a_problem() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.flags = {&"home_fsh": 1}
	var problems: PackedStringArray = preset.problems(StoryRegistry.load_default())
	assert_int(problems.size()).is_equal(1)
	assert_str(problems[0]).contains("home_fish")


func test_a_misspelt_beat_of_the_night_is_a_problem() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.night = &"celler"
	assert_int(preset.problems(StoryRegistry.load_default()).size()).is_equal(1)


func test_a_missing_scene_or_cutscene_is_a_problem() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.scene = "res://scenes/nowhere.tscn"
	preset.run = "no_such_cutscene"
	assert_int(preset.problems(StoryRegistry.load_default()).size()).is_equal(2)
	preset.scene = HOME
	preset.run = "home_wake.no_such_section"
	assert_int(preset.problems(StoryRegistry.load_default()).size()).is_equal(1)


func test_the_id_is_the_file_name() -> void:
	assert_str(String(BeatLibrary.find(&"home_stew").id())).is_equal("home_stew")
	var fresh: BeatPreset = BeatPreset.new()
	fresh.title = "Cove Arrival"
	assert_str(String(fresh.id())).is_equal("cove_arrival")


func test_preparing_sets_exactly_the_presets_flags() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"ship_met_heron")
	var preset: BeatPreset = BeatLibrary.find(&"home_stew")
	var stand_in: Node = auto_free(Node.new())
	BeatStarter.prepare(preset, stand_in, state)
	assert_bool(state.is_set(&"ship_met_heron")).is_false()
	for flag: StringName in preset.flags:
		assert_bool(state.is_set(flag)).is_true()
	assert_int(state.to_dict().size()).is_equal(preset.flags.size())


func test_the_opening_starts_without_the_title() -> void:
	var waters: HomeWaters = (load(HOME) as PackedScene).instantiate() as HomeWaters
	waters.title.pullback_seconds = 0.2
	assert_bool(waters.title.enabled).is_false()
	BeatStarter.prepare(BeatLibrary.find(&"home_opening"), waters, DialogueState.new())
	assert_bool(waters.title.enabled).is_true()
	auto_free(waters)
	var runner: GdUnitSceneRunner = scene_runner(waters)
	var walk: HomeWalk = waters.walk
	if waters.title.phase != HomeTitle.Phase.DONE:
		await wait_for_signal(waters.title.started, 8.0)
	assert_int(waters.title.phase).is_equal(HomeTitle.Phase.DONE)
	assert_bool(walk.walks).is_true()
	assert_bool(walk.is_talking()).is_true()
	await physics_ticks(runner, 2)
	Conversation.find(waters).stop()
	await physics_ticks(runner, 2)


func test_the_ashore_beat_leaves_you_free_to_walk() -> void:
	var waters: HomeWaters = (load(HOME) as PackedScene).instantiate() as HomeWaters
	waters.title.pullback_seconds = 0.2
	BeatStarter.prepare(BeatLibrary.find(&"home_ashore"), waters, DialogueState.new())
	auto_free(waters)
	var runner: GdUnitSceneRunner = scene_runner(waters)
	var walk: HomeWalk = waters.walk
	assert_str(String(walk.view_talk)).is_empty()
	if walk.phase == HomeWalk.Phase.ASHORE:
		await wait_for_signal(walk.came_ashore, 8.0)
	await physics_ticks(runner, 2)
	assert_bool(walk.is_talking()).is_false()
	assert_bool(walk.player.controls_enabled).is_true()


func test_asking_for_a_section_skips_the_opening_cutscene() -> void:
	var waters: HomeWaters = (load(HOME) as PackedScene).instantiate() as HomeWaters
	var request: LaunchRequest = LaunchRequest.make(&"home_opening", "cutscene_demo")

	BeatStarter.prepare(BeatLibrary.find(&"home_opening"), waters, DialogueState.new(), null,
			request)

	assert_bool(waters.title.enabled).is_true()
	assert_str(String(waters.walk.view_talk)).is_empty()
	# Into the tree so that everything it makes is freed with it.
	auto_free(waters)
	var runner: GdUnitSceneRunner = scene_runner(waters)
	await physics_ticks(runner, 2)


func test_a_requests_quest_stage_replaces_the_presets() -> void:
	var state: DialogueState = DialogueState.new()
	var book: QuestBook = QuestBook.new(state, QuestBook.load_all())
	book.tree = null
	var commands: DebugCommands = DebugCommands.new(get_tree(), state,
			StoryRegistry.load_default(), book)
	var preset: BeatPreset = BeatPreset.new()
	preset.quest = &"home_errand"
	preset.stage = &"herbs"

	BeatStarter.settle(preset, commands,
			LaunchRequest.make(&"any", "", &"home_errand", &"stew"))

	assert_str(String(book.current_stage(&"home_errand").id)).is_equal("stew")


func test_asking_for_a_quest_stage_leaves_out_the_moments_own_cutscene() -> void:
	var state: DialogueState = DialogueState.new()
	var book: QuestBook = QuestBook.new(state, QuestBook.load_all())
	book.tree = null
	var commands: DebugCommands = DebugCommands.new(get_tree(), state,
			StoryRegistry.load_default(), book)
	var preset: BeatPreset = BeatPreset.new()
	preset.run = "cutscene_demo"

	var said: PackedStringArray = BeatStarter.settle(preset, commands,
			LaunchRequest.make(&"any", "", &"home_errand", &"stew"))

	# Only the quest jump said anything: no cutscene was asked for.
	assert_int(said.size()).is_equal(1)
	assert_str(said[0]).contains("home_errand")


func test_asking_for_a_quest_stage_skips_the_opening_cutscene() -> void:
	var waters: HomeWaters = (load(HOME) as PackedScene).instantiate() as HomeWaters
	var request: LaunchRequest = LaunchRequest.make(&"home_opening", "", &"home_errand",
			&"stew")

	BeatStarter.prepare(BeatLibrary.find(&"home_opening"), waters, DialogueState.new(), null,
			request)

	assert_bool(waters.title.enabled).is_true()
	assert_str(String(waters.walk.view_talk)).is_empty()
	# Into the tree so that everything it makes is freed with it.
	auto_free(waters)
	var runner: GdUnitSceneRunner = scene_runner(waters)
	await physics_ticks(runner, 2)


func test_presets_come_in_picker_order() -> void:
	var ids: Array[StringName] = []
	var story: Array[StringName] = [&"home_opening", &"home_ashore", &"home_stew"]
	for preset: BeatPreset in BeatLibrary.all():
		# The demo beats (#328) come after, and can be deleted: not checked here.
		if story.has(preset.id()):
			ids.append(preset.id())
	assert_array(ids).is_equal(story)


func test_a_run_of_just_a_dot_is_a_problem_not_a_crash() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.run = "."
	assert_int(preset.problems(StoryRegistry.load_default()).size()).is_equal(1)


func test_a_chosen_beat_wins_over_the_scenes_own_preset() -> void:
	var hub: DebugHub = (Engine.get_main_loop() as SceneTree).root.get_node("DebugTools") as DebugHub
	var preset: BeatPreset = BeatPreset.new()
	preset.flags = {&"home_fish": 1}
	for chosen: bool in [true, false]:
		Game.dialogue.reset()
		Game.dialogue.set_flag(&"ship_met_heron")
		var root: Node = Node.new()
		var start: StartAtBeat = StartAtBeat.new()
		start.preset = preset
		root.add_child(start)
		start.owner = root
		hub.chosen_root_id = root.get_instance_id() if chosen else 0
		auto_free(root)
		(Engine.get_main_loop() as SceneTree).root.add_child(root)
		# Stood aside: the flags the hub set are untouched. Otherwise reset to the preset's.
		assert_bool(Game.dialogue.is_set(&"ship_met_heron")).is_equal(chosen)
		assert_bool(Game.dialogue.is_set(&"home_fish")).is_equal(not chosen)
		root.free()
	hub.chosen_root_id = 0
	Game.dialogue.reset()


func test_a_scenes_own_beat_saves_to_a_copy_with_the_link_open() -> void:
	var hub: DebugHub = (Engine.get_main_loop() as SceneTree).root.get_node("DebugTools") as DebugHub
	var had: WorkspaceLink = hub.link
	hub.link = auto_free(WorkspaceLink.new())
	var root: Node = Node.new()
	var start: StartAtBeat = StartAtBeat.new()
	start.preset = BeatPreset.new()
	root.add_child(start)
	start.owner = root
	auto_free(root)

	# F6: nothing was picked, the scene's own node starts the moment.
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	root.free()
	hub.link = had
	Game.dialogue.reset()

	assert_str(SaveGame.path).is_not_equal(test_save)


func test_the_home_beats_put_the_errand_where_the_flags_say_with_no_rewards() -> void:
	var cases: Dictionary[StringName, String] = {
		&"home_ashore": "follow", &"home_stew": "stew"}
	for id: StringName in cases:
		var state: DialogueState = DialogueState.new()
		var book: QuestBook = QuestBook.new(state, QuestBook.load_all())
		book.tree = null
		var stand_in: Node = auto_free(Node.new())
		BeatStarter.prepare(BeatLibrary.find(id), stand_in, state, book)
		assert_bool(book.is_active(&"home_errand")).override_failure_message(id).is_true()
		assert_str(String(book.current_stage(&"home_errand").id)).is_equal(cases[id])


func test_the_kind_is_worked_out_unless_it_is_said() -> void:
	var preset: BeatPreset = BeatPreset.new()
	assert_int(preset.shown_kind()).is_equal(BeatPreset.Kind.PLAY)
	preset.run = "home_wake"
	assert_int(preset.shown_kind()).is_equal(BeatPreset.Kind.CUTSCENE)
	preset.quest = &"home_errand"
	assert_int(preset.shown_kind()).is_equal(BeatPreset.Kind.QUEST)
	preset.kind = BeatPreset.Kind.CONVERSATION
	assert_int(preset.shown_kind()).is_equal(BeatPreset.Kind.CONVERSATION)
	assert_int(BeatLibrary.find(&"home_opening").shown_kind()).is_equal(
			BeatPreset.Kind.CUTSCENE)


func test_a_missing_quest_or_stage_is_a_problem() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	var preset: BeatPreset = BeatPreset.new()
	preset.stage = &"stew"
	assert_str(preset.problems(registry)[0]).contains("names no quest")
	preset.quest = &"no_such_quest"
	assert_str(preset.problems(registry)[0]).contains("no_such_quest")
	preset.quest = &"home_errand"
	preset.stage = &"no_such_stage"
	assert_str(preset.problems(registry)[0]).contains("no_such_stage")
	preset.stage = &"stew"
	assert_array(preset.problems(registry)).is_empty()


func test_settling_jumps_the_presets_quest_to_its_stage() -> void:
	var state: DialogueState = DialogueState.new()
	var book: QuestBook = QuestBook.new(state, QuestBook.load_all())
	book.tree = null
	var commands: DebugCommands = DebugCommands.new(get_tree(), state,
			StoryRegistry.load_default(), book)
	var preset: BeatPreset = BeatPreset.new()
	preset.quest = &"home_errand"
	preset.stage = &"herbs"

	var said: PackedStringArray = BeatStarter.settle(preset, commands)

	assert_str(String(book.current_stage(&"home_errand").id)).is_equal("herbs")
	assert_str(said[0]).contains("herbs")
