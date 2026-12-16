extends GameTestSuite
## Tests for what the live link to the editor workspace says (#350).


func test_now_says_everything_the_dock_shows() -> void:
	var clips: Array[Dictionary] = [LinkMessages.clip("walk", 0.5, 2.0)]

	var now: Dictionary = LinkMessages.now("intro", "go", 12, "Hello.", "heron", "wide", true,
			clips, {"track": "theme"}, PackedStringArray(["gull"]),
			PackedStringArray(["res://room.tscn"]))

	assert_dict(now).is_equal({
		"conversation": "intro",
		"section": "go",
		"line": 12,
		"text": "Hello.",
		"speaker": "heron",
		"shot": "wide",
		"waiting": true,
		"paused": false,
		"clips": [{"name": "walk", "pos": 0.5, "length": 2.0}],
		"music": {"track": "theme"},
		"sounds": ["gull"],
		"shot_in": ["res://room.tscn"],
	})


func test_music_playing_on_is_not_news_but_a_new_track_is() -> void:
	var first: Dictionary = _quiet({"track": "theme", "position": 1.0})

	assert_str(LinkMessages.signature(_quiet({"track": "theme", "position": 9.0}))) \
			.is_equal(LinkMessages.signature(first))
	assert_str(LinkMessages.signature(_quiet({"track": "night", "position": 1.0}))) \
			.is_not_equal(LinkMessages.signature(first))
	# Reading a signature leaves the message as it was.
	var music: Dictionary = first["music"]
	assert_bool(music.has("position")).is_true()


func test_music_on_its_own_is_not_something_playing() -> void:
	var quiet: Dictionary = _quiet({"track": "theme"})
	assert_bool(LinkMessages.is_playing(quiet)).is_false()

	for key: String in ["conversation", "clips", "sounds"]:
		var busy: Dictionary = quiet.duplicate(true)
		busy[key] = "intro" if key == "conversation" else ["something"]
		assert_bool(LinkMessages.is_playing(busy)).is_true()


func test_a_problem_is_the_workspaces_unless_it_says() -> void:
	assert_dict(LinkMessages.problem("No such moment.")).is_equal(
			{"text": "No such moment.", "kind": "workspace", "file": "", "line": 0})


func _quiet(music: Dictionary) -> Dictionary:
	var clips: Array[Dictionary] = []
	return LinkMessages.now("", "", 0, "", "", "", false, clips, music, PackedStringArray())
