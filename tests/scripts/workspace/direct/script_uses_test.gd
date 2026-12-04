extends GameTestSuite
## Where conversations use a shot or a mark, as the selection card says it.

const TALK: String = """~ start
@place twin by_the_window
@shot twin_close
twin: Hello.
# @shot twin_close in a note doesn't count
you: Hi.
@shot twin_close cut
@walk twin by_the_bench
twin: Bye.
@shot free
@shot the_whole_room
"""


func test_a_shot_is_used_with_the_thing_said_after_it() -> void:
	var uses: Array[ScriptUses.Use] = ScriptUses.in_text(&"talk", TALK,
			ScriptUses.SHOT_CUES, "twin_close")

	assert_array(uses.map(func(use: ScriptUses.Use) -> int: return use.line)) \
			.contains_exactly([1, 3])
	assert_int(uses[0].number).is_equal(3)
	assert_str(String(uses[0].conversation)).is_equal("talk")


func test_a_cue_after_everything_said_comes_with_the_last_of_it() -> void:
	var uses: Array[ScriptUses.Use] = ScriptUses.in_text(&"talk", TALK,
			ScriptUses.SHOT_CUES, "the_whole_room")

	assert_int(uses[0].line).is_equal(3)


func test_a_mark_is_found_in_the_cues_that_name_one() -> void:
	assert_array(ScriptUses.in_text(&"talk", TALK, ScriptUses.MARK_CUES, "by_the_window")) \
			.has_size(1)
	assert_array(ScriptUses.in_text(&"talk", TALK, ScriptUses.MARK_CUES, "by_the_bench")) \
			.has_size(1)
	assert_array(ScriptUses.in_text(&"talk", TALK, ScriptUses.MARK_CUES, "twin")).is_empty()


func test_the_shots_a_conversation_asks_for() -> void:
	assert_array(Array(ScriptUses.shot_names(TALK))) \
			.contains_exactly(["twin_close", "the_whole_room"])
