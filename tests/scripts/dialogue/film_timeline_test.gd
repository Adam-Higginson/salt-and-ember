extends GameTestSuite
## Tests for [FilmTimeline]: where a film's script says its music, clips and
## poses have got to as it reaches a section.

const FILM: String = """
@music song
@wait 2
@start sail
-> sitting
~ sitting
@anim twin Sitting_Idle loop
@sync 10
-> walking
~ walking
@walk twin bench
@wait 1
-> end
~ end
heron: The end.
~ never
@wait 0
"""


func test_the_clock_follows_the_waits_and_the_music() -> void:
	var timeline: FilmTimeline = _at(&"walking")

	assert_bool(timeline.found).is_true()
	assert_float(timeline.music_time).is_equal_approx(10.0, 0.001)
	assert_str(String(timeline.music)).is_equal("song")


func test_a_clip_and_a_pose_are_as_old_as_the_time_since_their_cue() -> void:
	var timeline: FilmTimeline = _at(&"walking")

	assert_float(timeline.clips[&"sail"]).is_equal_approx(8.0, 0.001)
	assert_float(timeline.poses[&"twin"]).is_equal_approx(8.0, 0.001)


func test_walking_somewhere_ends_a_pose_but_not_a_clip() -> void:
	var timeline: FilmTimeline = _at(&"end")

	assert_bool(timeline.poses.has(&"twin")).is_false()
	assert_float(timeline.clips[&"sail"]).is_equal_approx(9.0, 0.001)


func test_a_lone_answer_is_given_as_a_skip_gives_it() -> void:
	var script: String = "~ start\n@wait 2\nheron: Well?\n- (Yes.) -> on\n~ on\n@wait 1\nheron: Good."
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	var timeline: FilmTimeline = FilmTimeline.read(tree, &"on", {})

	assert_bool(timeline.found).is_true()
	assert_float(timeline.clock).is_equal_approx(2.0, 0.001)


func test_a_section_that_is_only_a_choice_of_two_is_reached() -> void:
	var script: String = "~ start\n@wait 2\n-> menu\n~ menu\n- One -> on\n- Two -> on\n~ on\nheron: Good."
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	var timeline: FilmTimeline = FilmTimeline.read(tree, &"menu", {})

	assert_bool(timeline.found).is_true()
	assert_float(timeline.clock).is_equal_approx(2.0, 0.001)
	assert_bool(FilmTimeline.read(tree, &"on", {}).found).is_false()


func test_what_holds_the_script_unmeasured_is_named_until_a_sync_sets_the_clock() -> void:
	var script: String = "~ start\n@music song\n@walk twin door\n@sync 4\n-> on\n~ on\n@walk twin home\nheron: So.\n-> end\n~ end\n@wait 1"
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	assert_array(FilmTimeline.read(tree, &"on", {}).untimed).is_empty()
	assert_array(FilmTimeline.read(tree, &"end", {}).untimed).contains_exactly(
			["@walk", "a line's wait to be read"])


func test_every_cue_is_known_to_hold_the_script_or_not() -> void:
	for cue: StringName in CueList.USAGE:
		assert_bool(cue in [&"wait", &"sync"] or FilmTimeline.UNTIMED.has(cue)
				or FilmTimeline.UNHELD.has(cue)) \
				.override_failure_message("@%s: say in FilmTimeline whether it holds" % cue) \
				.is_true()


func test_a_section_the_script_never_reaches_is_not_found() -> void:
	assert_bool(_at(&"never").found).is_false()


func test_an_answer_lets_the_read_pass_a_question() -> void:
	var script: String = "~ start\n@wait 2\n-> menu\n~ menu\n- One -> on\n- Two -> far\n~ on\n@wait 1\n-> end\n~ far\n@wait 9\n-> end\n~ end\nheron: Good."
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	# Told nothing, it stops where the question is asked, and says where.
	var stopped: FilmTimeline = FilmTimeline.read(tree, &"end", {})
	assert_bool(stopped.found).is_false()
	assert_str(String(stopped.stopped_at)).is_equal("menu")
	assert_int(stopped.stopped_choices).is_equal(2)

	# Told which reply to give, it goes on, down the branch it was told: the
	# clock is the proof, because the two branches wait for different times.
	var first: FilmTimeline = FilmTimeline.read(tree, &"end", {}, PackedInt32Array([0]))
	assert_bool(first.found).is_true()
	assert_float(first.clock).is_equal_approx(3.0, 0.001)
	var second: FilmTimeline = FilmTimeline.read(tree, &"end", {}, PackedInt32Array([1]))
	assert_bool(second.found).is_true()
	assert_float(second.clock).is_equal_approx(11.0, 0.001)


func test_an_answer_that_is_not_one_of_the_replies_stops_the_read() -> void:
	var script: String = "~ start\n-> menu\n~ menu\n- One -> on\n- Two -> on\n~ on\nheron: Good."
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	# Out of range stops it, rather than quietly standing in for the one meant.
	var timeline: FilmTimeline = FilmTimeline.read(tree, &"on", {}, PackedInt32Array([5]))

	assert_bool(timeline.found).is_false()
	assert_str(String(timeline.stopped_at)).is_equal("menu")


func test_a_film_that_never_goes_there_names_no_question() -> void:
	# The two faults are different: a question in the way can be answered, and
	# a section the film never reaches cannot. The refusal has to tell them
	# apart, so stopped_at is empty for the second.
	var script: String = "~ start\n@wait 1\n-> end\n~ elsewhere\nheron: Adrift.\n~ end\nheron: Good."
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	var timeline: FilmTimeline = FilmTimeline.read(tree, &"elsewhere", {})

	assert_bool(timeline.found).is_false()
	assert_str(String(timeline.stopped_at)).is_equal("")


func _at(section: StringName) -> FilmTimeline:
	var tree: DialogueTree = DialogueScript.parse(FILM.strip_edges(), &"test")
	assert_array(tree.errors).is_empty()
	return FilmTimeline.read(tree, section, {})
