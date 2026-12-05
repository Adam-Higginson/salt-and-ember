extends GameTestSuite
## The audio cues the workspace writes are ones the game reads.


func test_every_way_of_starting_music_is_a_cue_the_game_reads() -> void:
	for way: WorkspaceAudioCues.Way in WorkspaceAudioCues.music_ways():
		var args: PackedStringArray = WorkspaceAudioCues.music_args(&"sunset_sit", way)

		assert_str(CueList.error_in(WorkspaceAudioCues.MUSIC, args)) \
				.override_failure_message(way.words).is_empty()
		assert_str(String(WorkspaceAudioCues.named_in(WorkspaceAudioCues.MUSIC, args))) \
				.is_equal("sunset_sit")


func test_every_way_of_stopping_music_is_a_cue_the_game_reads() -> void:
	for way: WorkspaceAudioCues.Way in WorkspaceAudioCues.stop_ways():
		var args: PackedStringArray = WorkspaceAudioCues.stop_args(way)

		assert_str(CueList.error_in(WorkspaceAudioCues.MUSIC, args)) \
				.override_failure_message(way.words).is_empty()
		assert_str(String(WorkspaceAudioCues.named_in(WorkspaceAudioCues.MUSIC, args))) \
				.is_empty()


func test_a_sound_cue_names_its_sound() -> void:
	var args: PackedStringArray = WorkspaceAudioCues.sound_args(&"gull")

	assert_str(CueList.error_in(WorkspaceAudioCues.SOUND, args)).is_empty()
	assert_str(WorkspaceAudioCues.written(WorkspaceAudioCues.SOUND, args)) \
			.is_equal("@sound gull")
	assert_str(String(WorkspaceAudioCues.named_in(WorkspaceAudioCues.SOUND, args))) \
			.is_equal("gull")


func test_cues_are_written_and_said_in_plain_words() -> void:
	var ways: Array[WorkspaceAudioCues.Way] = WorkspaceAudioCues.music_ways()
	var fade: PackedStringArray = WorkspaceAudioCues.music_args(&"sunset_sit", ways[0])
	var cross: PackedStringArray = WorkspaceAudioCues.music_args(&"sunset_sit",
			_way(ways, "Crossfade over 2 s"))
	var stop: PackedStringArray = WorkspaceAudioCues.stop_args(
			WorkspaceAudioCues.stop_ways()[0])

	assert_str(WorkspaceAudioCues.written(&"music", fade)).is_equal("@music sunset_sit 2.0")
	assert_str(WorkspaceAudioCues.written(&"music", cross)) \
			.is_equal("@music crossfade sunset_sit 2.0")
	assert_str(WorkspaceAudioCues.written(&"music", stop)).is_equal("@music stop 2.0")
	assert_str(WorkspaceAudioCues.describe(&"music", fade, "Sunset")) \
			.is_equal("Fade in Sunset over 2 s")
	assert_str(WorkspaceAudioCues.describe(&"music", cross, "Sunset")) \
			.is_equal("Crossfade to Sunset over 2 s")
	assert_str(WorkspaceAudioCues.describe(&"music", stop)) \
			.is_equal("Fade the music out over 2 s")
	assert_str(WorkspaceAudioCues.describe(&"music", PackedStringArray(["stop", "0"]))) \
			.is_equal("Stop the music at once")
	assert_str(WorkspaceAudioCues.describe(&"sound", PackedStringArray(["gull"]))) \
			.is_equal("Sound: Gull")


func test_a_track_never_takes_a_word_the_cue_uses_itself() -> void:
	var taken: Array[StringName] = [&"low_tide"]

	assert_str(String(WorkspaceAudioCues.id_for("Stop", taken))).is_not_equal("stop")
	assert_str(String(WorkspaceAudioCues.id_for("Crossfade", taken))) \
			.is_not_equal("crossfade")
	assert_str(String(WorkspaceAudioCues.id_for("Low tide!", taken))).is_equal("low_tide_2")
	assert_str(String(WorkspaceAudioCues.id_for("  ???  ", taken, "sound"))).is_equal("sound")


func test_a_cue_before_a_reply_goes_before_the_whole_choice() -> void:
	var document: DlgDocument = DlgDocument.new()
	document.load_bytes(("~ start\nfisher: Well?\n- Yes -> yes\n- No -> no\n\n~ yes\n"
			+ "fisher: Good.\n\n~ no\nfisher: Oh.\n").to_utf8_buffer())
	var section: DlgSection = document.section_named(&"start")
	var second: DlgLine = section.statements[2]

	var index: int = WorkspaceAudioCues.index_before(section, second)

	assert_int(index).is_equal(1)
	assert_object(document.insert_cue(&"start", index, &"sound",
			WorkspaceAudioCues.sound_args(&"gull"))).is_not_null()
	assert_str(document.to_bytes().get_string_from_utf8()) \
			.contains("fisher: Well?\n@sound gull\n- Yes -> yes\n- No -> no\n")


func _way(ways: Array[WorkspaceAudioCues.Way], words: String) -> WorkspaceAudioCues.Way:
	for way: WorkspaceAudioCues.Way in ways:
		if way.words == words:
			return way
	fail("No way says '%s'." % words)
	return ways[0]
