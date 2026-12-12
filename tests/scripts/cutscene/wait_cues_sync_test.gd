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


func test_with_no_music_there_is_nothing_to_wait_for() -> void:
	# Without this a cutscene would hold for ever in a clone that has no art
	# repository, because the recordings live there and a silent track sits at
	# nought.
	var waits: WaitCues = WaitCues.new()
	auto_free(waits)
	Audio.stop_music(0.0)

	assert_float(waits._music_position(21.25)).is_equal(-1.0)


func test_a_track_too_short_to_reach_the_mark_is_not_waited_for() -> void:
	var waits: WaitCues = WaitCues.new()
	auto_free(waits)
	Audio.stop_music(0.0)

	assert_float(waits._music_position(99999.0)).is_equal(-1.0)


func test_every_shot_ends_with_its_sync_so_a_section_plays_on_its_own() -> void:
	var script: String = FileAccess.get_file_as_string(
			"res://data/dialogue/opening_cinematic.dlg")

	var jumps: int = 0
	var lines: PackedStringArray = script.split("\n")
	for i: int in lines.size():
		if not lines[i].strip_edges().begins_with("-> "):
			continue
		if lines[i].strip_edges() == "-> END":
			continue
		if lines[i - 1].strip_edges().begins_with("~ "):
			# A section that only points at the first shot holds nothing.
			continue
		jumps += 1
		assert_str(lines[i - 1].strip_edges()).override_failure_message(
				"A shot has to hold itself, so its @sync goes last, right "
				+ "above the jump to the next shot: line %d is '%s'."
				% [i + 1, lines[i - 1].strip_edges()]) \
				.starts_with("@sync ")
	assert_int(jumps).is_equal(12)


func test_the_opening_cinematic_syncs_every_cut_to_the_cue_sheet() -> void:
	var script: String = FileAccess.get_file_as_string(
			"res://data/dialogue/opening_cinematic.dlg")
	var expected: PackedStringArray = PackedStringArray([
		"21.25", "34.70", "41.0", "54.45", "64.00", "77.75", "89.00",
		"100.35", "110.25", "123.60", "128.55", "133.00", "137.50"])

	var found: PackedStringArray = PackedStringArray()
	for line: String in script.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("@sync "):
			found.append(trimmed.split(" ")[1])

	assert_array(found).override_failure_message(
			"The cue sheet in docs/cinematic/production.md and the @sync times "
			+ "in the opening cinematic have to say the same thing.") \
			.is_equal(expected)
