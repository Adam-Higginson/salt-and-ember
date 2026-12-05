extends GameTestSuite
## What the running game says is playing, in the dock's words.

const TALK: String = """~ start
? home_workshop_met
-> again
@shot the_whole_room cut
twin: One.
lantern: Two.
@play bell_swings
lantern: Three.

~ again
twin: Four.
"""


func test_a_line_is_placed_among_its_sections_spoken_lines() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_dict(WorkspaceNowPlaying.position_in(document, &"start", 5)) \
			.is_equal({"index": 1, "total": 3})
	assert_dict(WorkspaceNowPlaying.position_in(document, &"start", 8)) \
			.is_equal({"index": 3, "total": 3})
	assert_dict(WorkspaceNowPlaying.position_in(document, &"again", 11)) \
			.is_equal({"index": 1, "total": 1})


func test_a_cue_the_script_waits_at_counts_as_the_line_before_it() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_dict(WorkspaceNowPlaying.position_in(document, &"start", 7)) \
			.is_equal({"index": 2, "total": 3})


func test_it_says_nothing_it_cant_tell() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	# Before the first spoken line, in a section that isn't there, or no file.
	assert_dict(WorkspaceNowPlaying.position_in(document, &"start", 4)).is_empty()
	assert_dict(WorkspaceNowPlaying.position_in(document, &"nowhere", 5)).is_empty()
	assert_dict(WorkspaceNowPlaying.position_in(null, &"start", 5)).is_empty()
	assert_dict(WorkspaceNowPlaying.position_in(document, &"start", 0)).is_empty()


func test_a_line_reads_as_who_said_what() -> void:
	assert_str(WorkspaceNowPlaying.line_text({"index": 3, "total": 5}, "The lantern",
			"Warm stones…")).is_equal("Line 3 of 5 · The lantern: “Warm stones…”")
	assert_str(WorkspaceNowPlaying.line_text({}, "", "Hm.")).is_equal("“Hm.”")
	assert_str(WorkspaceNowPlaying.line_text({}, "", "")).is_empty()
	# Between lines (a move or a walk is happening) it isn't "on" a line.
	assert_str(WorkspaceNowPlaying.line_text({"index": 3, "total": 5}, "", "")) \
			.is_equal("After line 3 of 5")


func test_clocks_and_moves() -> void:
	assert_str(WorkspaceNowPlaying.clock(0.0)).is_equal("0:00")
	assert_str(WorkspaceNowPlaying.clock(92.7)).is_equal("1:32")
	var clip: Dictionary = LinkMessages.clip("bell_swings", 1.42, 3.0)
	assert_str(WorkspaceNowPlaying.move_text(clip)).is_equal("Bell swings · 1.4 of 3.0 s")
	assert_float(WorkspaceNowPlaying.move_progress(clip)).is_equal_approx(0.473, 0.01)
	assert_float(WorkspaceNowPlaying.move_progress(LinkMessages.clip("x", 4.0, 0.0))) \
			.is_equal(0.0)


func test_the_music_clock_carries_on_between_messages() -> void:
	var music: Dictionary = {"track": "sunset_sit", "title": "Sunset (placeholder)",
			"position": 118.0, "length": 120.0, "loop": true, "fading": ""}

	assert_str(WorkspaceNowPlaying.music_text(music, 5.0)) \
			.is_equal("Sunset (placeholder) · 0:03 of 2:00")
	music["loop"] = false
	assert_str(WorkspaceNowPlaying.music_text(music, 5.0)) \
			.is_equal("Sunset (placeholder) · 2:00 of 2:00")


func test_music_says_when_it_fades_or_cant_be_heard() -> void:
	var music: Dictionary = {"title": "Tune", "fading": "in", "silent": true}

	assert_str(WorkspaceNowPlaying.music_text(music, 0.0)) \
			.is_equal("Tune · fading in · silent: the recording isn't on this computer")
	var lowered: Dictionary = {"title": "Tune", "ducked": true}
	assert_str(WorkspaceNowPlaying.music_text(lowered, 0.0)) \
			.is_equal("Tune · lowered while people talk")


func test_anything_playing_includes_music() -> void:
	assert_bool(WorkspaceNowPlaying.is_anything({})).is_false()
	assert_bool(WorkspaceNowPlaying.is_anything({"conversation": "workshop"})).is_true()
	assert_bool(WorkspaceNowPlaying.is_anything({"music": {"title": "x"}})).is_true()


func test_the_status_line_names_the_conversation_else_the_moment() -> void:
	assert_str(WorkspaceNowPlaying.summary({}, "", "Workshop: try things out")) \
			.is_equal("▶ Playing: Workshop: try things out")
	assert_str(WorkspaceNowPlaying.summary({"waiting": true}, "Workshop", "Moment")) \
			.is_equal("▶ Playing: Workshop (waiting for you)")
	assert_str(WorkspaceNowPlaying.summary({}, "", "")).is_equal("▶ Playing")
