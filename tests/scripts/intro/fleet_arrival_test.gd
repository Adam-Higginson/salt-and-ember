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
