extends GameTestSuite
## Exercise the actual island, including the F3 shortcut and both performances.

var _saved: Dictionary


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.restore(_saved)


func test_a_fresh_game_does_not_give_you_the_lantern_at_the_title() -> void:
	var opening: FlowBeat = OpeningFlow.default_beats()[0]
	var world: HomeWaters = opening.scene.instantiate() as HomeWaters
	auto_free(world)
	opening.prepare.call(world)
	assert_bool(world.walk.first_watch).is_true()
	assert_str(str(world.walk.view_talk)).is_equal("opening_cinematic")
	world.walk.hold_seconds = 0.0
	world.walk.hand_over_seconds = 0.1
	world.title.settle_seconds = 0.05
	world.title.pullback_seconds = 0.1
	world.title.lettering_fade = 0.05
	var runner: GdUnitSceneRunner = scene_runner(world)
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(runner, 45)
	assert_bool(Game.dialogue.is_set(&"home_first_watch")).is_true()
	world.walk.conversation.stop()
	await physics_ticks(runner, 45)
	var spirit: LanternSpirit = world.walk.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_false()
	assert_bool(Game.quests.is_active(&"home_sail")).is_true()
	assert_bool(world.walk.player.controls_enabled).is_true()


func test_the_home_tune_wakes_a_friend_then_the_bells_release_the_boat() -> void:
	var world: HomeWaters = _moment(&"watch_box")
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 90)
	var walk: HomeWalk = world.walk
	var spirit: LanternSpirit = walk.player.get_node(^"LanternSpirit") as LanternSpirit
	var box: MusicBox = world.get_node(^"Islanders/MusicBox") as MusicBox
	assert_bool(spirit.visible or walk.is_ready()).is_false()
	assert_bool(Game.quests.is_active(&"home_music_box")).is_true()
	assert_bool(box.open_free_play()).is_false()
	_choose(&"twin", 0)
	await physics_ticks(runner, 4)
	assert_bool(box.is_playing()).is_true()
	box.cancel()
	assert_bool(spirit.visible).is_false()
	_choose(&"twin", 0)
	await physics_ticks(runner, 4)
	_play(box)
	assert_bool(spirit.visible and spirit.is_humming()).is_true()
	assert_bool(walk.conversation.is_active()).is_true()
	assert_bool(walk.is_ready()).is_false()
	assert_object(spirit.held).is_not_null()
	await physics_ticks(runner, 70)
	var hands: Vector3 = LanternSpirit.follow_spot(walk.player.global_position,
			walk.player.facing, Vector3(0.13, 1.04, -0.52))
	assert_float(spirit.goal_spot().distance_to(hands)).is_less(0.1)
	walk.conversation.stop()
	await physics_ticks(runner, 55)
	assert_object(spirit.held).is_null()
	assert_bool(Game.quests.is_active(&"home_song_of_chain")).is_true()
	var shortcut: InputEventKey = InputEventKey.new()
	shortcut.keycode = KEY_M
	shortcut.pressed = true
	var watch: Node = world.get_node(^"Islanders/FirstWatch")
	watch.call(&"_unhandled_input", shortcut)
	assert_bool(box.is_playing()).is_true()
	var replies: Array[int] = []
	box.home_tune_played.connect(func() -> void: replies.append(1))
	box.perform_note(4)
	box.perform_note(3)
	_play(box)
	assert_int(replies.size()).is_equal(1)
	assert_bool(walk.is_ready()).is_false()
	box.cancel()
	_choose(&"bell_ringer", 0)
	await physics_ticks(runner, 4)
	_play(box)
	assert_bool(Game.dialogue.is_set(&"home_bell_song")).is_true()
	assert_bool(walk.is_ready()).is_true()
	walk.conversation.stop()


func test_watch_shortcuts_are_in_the_book_and_have_a_way_forward() -> void:
	var goals: Dictionary[StringName, StringName] = {
		&"watch_nets": &"home_nets", &"watch_box": &"home_music_box",
		&"watch_flute": &"home_song_of_chain", &"watch_reply": &"home_last_light",
	}
	for id: StringName in goals:
		var state: DialogueState = DialogueState.new()
		var book: QuestBook = QuestBook.load_default(state)
		book.tree = null
		var preset: BeatPreset = BeatLibrary.find(id)
		assert_array(preset.problems(StoryRegistry.load_default())).is_empty()
		var stub: Node = auto_free(Node.new())
		BeatStarter.prepare(preset, stub, state, book)
		assert_bool(book.is_active(goals[id])).override_failure_message(id).is_true()


func _moment(id: StringName) -> HomeWaters:
	var preset: BeatPreset = BeatLibrary.find(id)
	var world: HomeWaters = (load(preset.scene) as PackedScene).instantiate() as HomeWaters
	auto_free(world)
	BeatStarter.prepare(preset, world, Game.dialogue, Game.quests)
	world.walk.hand_over_seconds = 0.1
	return world


func _play(box: MusicBox) -> void:
	for i: int in 3:
		box.perform_note(i)


func _choose(who: StringName, choice: int) -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(who), Game.dialogue)).is_true()
	for i: int in 24:
		if not talk.is_active():
			break
		if talk.is_choosing():
			talk.choose(choice)
		else:
			talk.advance()
	assert_bool(talk.is_active()).is_false()
