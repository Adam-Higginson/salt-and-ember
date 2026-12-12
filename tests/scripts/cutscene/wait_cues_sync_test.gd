extends GameTestSuite
## Tests for [code]@sync[/code], which holds a cutscene until the music has
## reached a given second of its track so that a cut lands where it was
## composed to, however much time the engine has lost along the way.


func test_sync_is_a_cue_the_waits_handler_answers() -> void:
	var waits: WaitCues = WaitCues.new()
	auto_free(waits)

	assert_array(waits.cues()).contains([&"sync"])


func test_sync_is_written_with_a_time_and_an_optional_fallback() -> void:
	assert_str(_error("sync 34.70")).is_empty()
	assert_str(_error("sync 34.70 13.45")).is_empty()


func test_sync_without_a_time_is_a_mistake() -> void:
	for written: String in ["sync", "sync soon", "sync -1", "sync 34.70 soon",
			"sync 1 2 3"]:
		assert_str(_error(written)).override_failure_message("@%s" % written) \
				.contains(CueList.USAGE[&"sync"])


func _error(written: String) -> String:
	var words: PackedStringArray = written.split(" ", false)
	return CueList.error_in(StringName(words[0]), words.slice(1))


func test_a_playing_track_is_waited_for() -> void:
	var music: Dictionary = {"position": 12.5, "length": 139.69, "silent": false}

	assert_float(WaitCues.position_in(music, 21.25)).is_equal_approx(12.5, 0.01)


func test_a_silent_track_is_not_waited_for() -> void:
	# The recordings live in the art repository, so a clone without it plays a
	# silent track sitting at nought. Waiting for that never ends.
	var music: Dictionary = {"position": 0.0, "length": 0.0, "silent": true}

	assert_float(WaitCues.position_in(music, 21.25)).is_equal(-1.0)


func test_a_track_too_short_to_reach_the_mark_is_not_waited_for() -> void:
	var music: Dictionary = {"position": 3.0, "length": 10.0, "silent": false}

	assert_float(WaitCues.position_in(music, 21.25)).is_equal(-1.0)


func test_with_no_music_at_all_there_is_nothing_to_wait_for() -> void:
	assert_float(WaitCues.position_in({}, 21.25)).is_equal(-1.0)
