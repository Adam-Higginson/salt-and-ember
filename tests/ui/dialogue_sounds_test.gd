extends GameTestSuite
## Listen to the signals the conversation sends, including pairs of events
## on one tick. No recording pack is needed.

var _sounds: DialogueSounds
var _talk: Conversation


func before_test() -> void:
	_sounds = DialogueSounds.new()
	_talk = Conversation.new()
	auto_free(_sounds)
	auto_free(_talk)
	add_child(_sounds)
	_sounds.setup(_talk)


func test_an_ordinary_line_and_the_final_advance_are_silent() -> void:
	_talk.line_said.emit(null)
	_talk.advanced.emit()
	_talk.ended.emit(&"test")
	assert_bool(_sounds._touch.playing).is_false()
	assert_bool(_sounds._glass.playing).is_false()


func test_a_manual_turn_only_sounds_when_there_is_another_page() -> void:
	_talk.advanced.emit()
	_talk.line_said.emit(null)
	assert_bool(_sounds._touch.playing).is_true()
	assert_object(_sounds._touch.stream).is_same(DialogueSounds.LINEN)


func test_a_held_cue_does_not_leave_a_turn_pending() -> void:
	_talk.advanced.emit()
	await get_tree().process_frame
	_talk.line_said.emit(null)
	assert_bool(_sounds._touch.playing).is_false()


func test_confirming_a_final_reply_plays_only_wood_through_close() -> void:
	_talk.choice_moved.emit()
	assert_object(_sounds._touch.stream).is_same(DialogueSounds.WOOD)
	_talk.choice_made.emit()
	_talk.ended.emit(&"test")
	assert_bool(_sounds._touch.playing).is_true()
	assert_object(_sounds._touch.stream).is_same(DialogueSounds.REPLY)
	assert_bool(_sounds._glass.playing).is_false()


func test_the_lantern_sounds_once_per_conversation_even_after_a_reply() -> void:
	var lantern: Person = Person.new()
	lantern.id = &"lantern"
	_talk.choice_made.emit()
	_talk.line_said.emit(lantern)
	assert_bool(_sounds._touch.playing).is_true()
	assert_bool(_sounds._glass.playing).is_true()
	_sounds._glass.stop()
	_talk.line_said.emit(null)
	_talk.line_said.emit(lantern)
	assert_bool(_sounds._glass.playing).is_false()
	_talk.set_aside.emit(&"test")
	_talk.started.emit(&"new")
	_talk.line_said.emit(lantern)
	assert_bool(_sounds._glass.playing).is_true()
