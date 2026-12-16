extends GameTestSuite
## Play the actual dialogue against the quest book, including returning to the same door.

const HELPERS: Array[StringName] = [&"kit", &"fern", &"may", &"tess", &"mara"]


func test_any_two_different_households_can_prepare_for_the_fleet() -> void:
	for first: StringName in HELPERS:
		for second: StringName in HELPERS:
			if first == second:
				continue
			var state: DialogueState = DialogueState.new()
			var book: QuestBook = QuestBook.load_default(state)
			book.start(&"home_errand")
			# Word of the flag is what opens Three sails now (home_sail.tres);
			# it reaches you in scene 5, before any of this.
			state.set_flag(&"home_blue_flag")
			_talk(state, &"nell")
			assert_bool(book.is_done(&"home_sail")).is_false()
			state.set_flag(&"find_hideout_spyglass")
			_talk(state, &"nell")
			assert_bool(book.is_done(&"home_sail")).is_true()
			assert_bool(book.is_active(&"home_company")).is_true()
			_talk(state, first, 1)
			assert_bool(state.is_set(&"home_helped")).is_false()
			_talk(state, first)
			_talk(state, first)
			_talk(state, &"nell")
			assert_bool(state.is_set(&"home_helped")).is_true()
			assert_bool(state.is_set(&"home_welcome")).is_false()
			_talk(state, second)
			assert_bool(state.is_set(&"home_welcome")).is_true()
			assert_bool(book.is_done(&"home_company")).is_false()
			_talk(state, &"nell")
			assert_bool(book.is_done(&"home_company")).is_true()
			assert_bool(state.is_set(&"home_stew")).is_false()


func test_nell_can_wait_for_another_household_and_still_close_the_jobs() -> void:
	var state: DialogueState = DialogueState.new()
	state.restore({&"home_notice": 1, &"home_first_watch": 1, &"home_helped": 1,
			&"home_welcome": 1, &"home_help_tess": 1, &"home_help_fern": 1})
	_talk(state, &"nell", 1)
	assert_bool(state.is_set(&"home_reported")).is_false()
	_talk(state, &"kit")
	assert_int(state.value(&"home_hands")).is_equal(1)
	state.clear(&"home_hands")
	_talk(state, &"nell")
	assert_bool(state.is_set(&"home_reported")).is_true()
	_talk(state, &"kit")
	assert_bool(state.is_set(&"home_hands")).is_false()


func test_once_every_door_is_done_nell_never_offers_another_job() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_welcome")
	for who: StringName in HELPERS:
		state.set_flag(StringName("home_help_" + String(who)))
	# Choice 1 would defer the report if the question were still offered.
	_talk(state, &"nell", 1)
	assert_bool(state.is_set(&"home_reported")).is_true()


func test_the_twins_only_discuss_signing_up_after_nell_reads_the_notice() -> void:
	for progress: int in 3:
		var state: DialogueState = DialogueState.new()
		if progress > 0:
			state.set_flag(&"find_hideout_spyglass")
		if progress == 2:
			state.set_flag(&"home_notice")
		var talk: DialogueRunner = DialogueRunner.new()
		assert_bool(talk.start(DialogueLibrary.find(&"twin"), state)).is_true()
		var lines: String = ""
		for step: int in 16:
			if not talk.is_active() or talk.is_choosing():
				break
			lines += talk.line.text + " "
			talk.advance()
		assert_bool(talk.is_choosing()).is_true()
		assert_bool(state.is_set(&"home_asked")).is_true()
		assert_bool(lines.contains("spyglass")).is_equal(progress == 0)
		assert_bool(lines.contains("jetty")).is_equal(progress == 1)
		var sign_up: bool = false
		for option: DialogueStep in talk.choices:
			if option.target == &"measure":
				sign_up = true
		assert_bool(sign_up).is_equal(progress == 2)


func test_the_last_light_waits_for_the_tower_only_on_the_new_watch() -> void:
	var state: DialogueState = DialogueState.new()
	var book: QuestBook = QuestBook.load_default(state)
	var supper: Dictionary = {&"home_asked": 1, &"home_fish": 1, &"home_herbs": 1,
			&"home_chain": 1, &"home_bells": 1, &"home_stew": 1, &"home_first_watch": 1}
	state.restore(supper)
	assert_bool(book.is_started(&"home_last_light")).is_false()
	for flag: StringName in [&"home_reported", &"home_roll_read", &"home_watch_agreed",
			&"home_net_clear", &"home_lantern_awake"]:
		state.set_flag(flag)
		assert_bool(book.is_started(&"home_last_light")).is_false()
	state.set_flag(&"home_bell_song")
	assert_bool(book.is_active(&"home_last_light")).is_true()
	supper.erase(&"home_first_watch")
	state.restore(supper)
	assert_bool(book.is_active(&"home_last_light")).is_true()


func _talk(state: DialogueState, who: StringName, choice: int = 0) -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(who), state)).is_true()
	for step: int in 16:
		if not talk.is_active():
			return
		if talk.is_choosing():
			talk.choose(choice)
		else:
			talk.advance()
	assert_bool(talk.is_active()).is_false()
