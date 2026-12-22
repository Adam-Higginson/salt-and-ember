extends GameTestSuite
## Tests for the list of cues a script can give the scene: each is read when
## it's written properly, and a mistyped or miswritten one is a mistake that
## says how it should be written.


func test_every_cue_written_properly_is_fine() -> void:
	var fine: Array[String] = [
		"shot stove_nook", "shot stove_nook cut", "shot free", "shot free cut",
		"fade in", "fade out", "fade in 2.0", "fade out 0",
		"title Somewhere at sea", "title Home",
		"wait 1.5", "wait 0", "wait_for interact", "wait_for any",
		"sync 34.70", "sync 34.70 13.45", "sync 0 0",
		"wait_for interact Take his hand", "wait_for any Press any button",
		"place heron doorway", "face heron player", "lead twin nells_way",
		"lead twin nells_way run",
		"anim twin Sitting_Idle", "anim twin Sitting_Enter hold", "anim player Sitting_Idle loop",
		"hide heron", "show heron", "home heron",
		"stage underwater", "stage off", "stage grave cut", "stage off cut",
		"play lantern_descends", "start drifting",
		"queue offered", "say lantern 2.0 Someone in the water!", "say heron 0 Oh",
		"say_in 3.5 lantern 2.0 Come on. Come on.",
		"sound splash", "muffle on", "muffle off", "hush on", "hush off", "lightning",
		"look hook_lantern determined", "look lantern asleep", "look lantern fogged",
		"look lantern mended", "who_are_you", "title_drop", "quest start home_errand",
		"music sunset_sit", "music sunset_sit 0", "music sunset_sit 2.5",
		"music crossfade sunset_sit", "music crossfade sunset_sit 4.0",
		"music stop", "music stop 3",
		"evening dusk", "evening sunset", "evening errand 3.0",
		"night 1", "night 0.5 20", "fog 1.0 30.0", "fog 0", "rain 0.9 10",
		"beacon out", "beacon out 20", "beacon lit", "skip_to island_wide",
	]
	for written: String in fine:
		assert_str(_error(written)).override_failure_message("@%s" % written).is_empty()


func test_a_cue_written_wrongly_says_how_its_written() -> void:
	var wrong: Array[String] = [
		"shot", "shot stove_nook slowly", "shot a b c",
		"fade", "fade sideways", "fade in soon", "fade in -1", "fade in 1 2",
		"title",
		"wait", "wait a moment", "wait -2", "wait 1 2",
		"sync", "sync soon", "sync -1", "sync 34.70 soon", "sync 1 2 3",
		"wait_for", "wait_for ages", "wait_for ages Take his hand",
		"place heron", "place heron doorway now", "face heron",
		"lead twin", "lead twin nells_way slowly", "lead twin nells_way run now",
		"anim", "anim twin", "anim twin Sitting_Idle sometimes", "anim twin Sitting_Idle loop now",
		"hide", "show heron now", "home",
		"stage", "stage a b", "play", "play a b", "start", "sound", "sound a b",
		"queue", "queue a b", "say", "say lantern 2.0", "say lantern loudly Hello",
		"say 2.0 Hello", "say_in 3.5 lantern Hello", "say_in soon lantern 2.0 Hello",
		"say_in 1.0 lantern 2.0",
		"muffle", "muffle half", "muffle on now", "hush", "hush a little", "hush on now",
		"lightning now", "skip_to", "skip_to island_wide now",
		"look", "look lantern", "look lantern grumpy", "look lantern calm now",
		"who_are_you now", "title_drop SALT AND EMBER", "quest", "quest start",
		"quest begin home_errand", "quest start a b",
		"music", "music sunset_sit soon", "music sunset_sit -1", "music sunset_sit 2 3",
		"music crossfade", "music crossfade sunset_sit soon", "music crossfade sunset_sit 1 2",
		"music crossfade stop", "music stop soon", "music stop 1 2",
		"evening", "evening dusk now", "evening dusk 3.0", "evening errand soon",
		"night", "night dark", "night 2", "night 1 soon", "fog", "fog thick", "fog 1 2 3",
		"beacon", "beacon dim", "beacon lit 3.0", "beacon out soon",
	]
	for written: String in wrong:
		var cue: String = written.split(" ")[0]
		assert_str(_error(written)).override_failure_message("@%s" % written) \
				.contains(CueList.USAGE[StringName(cue)])


func test_a_cue_that_doesnt_exist_lists_the_ones_that_do() -> void:
	var error: String = _error("fdae in 2.0")

	assert_str(error).contains("@fdae")
	for cue: StringName in CueList.USAGE:
		assert_str(error).contains("@%s" % cue)


func test_every_cue_says_how_its_written() -> void:
	for cue: StringName in CueList.USAGE:
		assert_str(CueList.USAGE[cue]).contains("@%s" % cue)


# What's wrong with a cue written as [param written], without its @.
func _error(written: String) -> String:
	var words: PackedStringArray = written.split(" ", false)
	return CueList.error_in(StringName(words[0]), words.slice(1))
