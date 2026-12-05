extends GameTestSuite
## Cues in the words the Script panel's chips use.


func test_a_camera() -> void:
	assert_str(_label("@shot at_the_window")).is_equal("At the window")
	assert_str(_label("@shot twin_close cut")).is_equal("Twin close · cut")
	assert_str(_label("@shot free")).is_equal("Your own camera")
	assert_str(String(_family("@shot wide"))).is_equal("camera")


func test_a_performance_names_who_only_when_it_is_not_the_speaker() -> void:
	assert_str(_label("@anim twin Sitting_Exit", &"twin")).is_equal("Standing up")
	assert_str(_label("@anim twin Sitting_Idle loop", &"lantern")) \
			.is_equal("Your twin: Sitting idle · loop")
	assert_str(_label("@anim player Walk hold", &"twin")).is_equal("You: Walk · hold")


func test_moves_say_whether_the_conversation_waits_for_them() -> void:
	assert_str(_label("@play bell_swings")).is_equal("Bell swings · waits")
	assert_str(_label("@start drifting")).is_equal("Drifting · plays under")
	assert_str(_label("@queue offered")).is_equal("Offered · next")


func test_people_moving() -> void:
	assert_str(_label("@walk twin by_the_window")).is_equal("Your twin walks to By the window")
	assert_str(_label("@walk player home")).is_equal("You walk to home")
	assert_str(_label("@send heron doorway")).is_equal("Heron sets off to Doorway")
	assert_str(_label("@face twin player")).is_equal("Your twin faces you")
	assert_str(_label("@face player lantern")).is_equal("You face the lantern")
	assert_str(_label("@place twin seat_left")).is_equal("Your twin at Seat left")
	assert_str(_label("@go lantern middle")).is_equal("The lantern floats to Middle")
	assert_str(_label("@hide twin")).is_equal("Hide your twin")
	assert_str(_label("@show player")).is_equal("Show you")
	assert_str(_label("@home lantern")).is_equal("The lantern goes home")


func test_pauses_and_waiting() -> void:
	assert_str(_label("@wait 1.50")).is_equal("Pause 1.5 s")
	assert_str(_label("@wait 2.0")).is_equal("Pause 2 s")
	assert_str(_label("@wait_for any")).is_equal("Wait for a button")
	assert_str(_label("@wait_for interact Take his hand")) \
			.is_equal("Wait for Interact “Take his hand”")


func test_sound_music_and_fades() -> void:
	assert_str(_label("@sound bell")).is_equal("Bell")
	assert_str(_label("@music sunset_sit 3.0")).is_equal("Music: Sunset sit · 3 s")
	assert_str(_label("@music crossfade sunset_sit")) \
			.is_equal("Music crossfades to Sunset sit")
	assert_str(_label("@music stop 2.0")).is_equal("Music stops · 2 s")
	assert_str(_label("@fade in 2.0")).is_equal("Fade in · 2 s")
	assert_str(_label("@fade white")).is_equal("Fade to white")


func test_flags_are_said_plainly() -> void:
	assert_str(_label("set home_workshop_met")).is_equal("Remember: Home workshop met")
	assert_str(_label("set visits + 1")).is_equal("Add 1 to Visits")
	assert_str(_label("set visits - 2")).is_equal("Take 2 from Visits")
	assert_str(_label("set mood = 3")).is_equal("Mood is 3")
	assert_str(_label("clear news_fish")).is_equal("Forget: News fish")


func test_other_cues_read_as_their_words() -> void:
	assert_str(_label("@lightning")).is_equal("Lightning")
	assert_str(_label("@muffle on")).is_equal("Muffle on")
	assert_str(String(_family("@muffle on"))).is_equal("other")


func test_names_can_come_from_the_location() -> void:
	var titles: Callable = func(kind: StringName, id: String) -> String:
		return "Wide, the cottage" if kind == ScriptCue.SHOT else ScriptCue.plain_name(kind, id)

	var line: DlgLine = DlgLine.classify("@shot wide cut")

	assert_str(ScriptCue.label(line, titles)).is_equal("Wide, the cottage · cut")


func test_every_cue_the_game_knows_gets_a_label() -> void:
	for verb: StringName in CueList.USAGE:
		var line: DlgLine = DlgLine.classify("@%s one two three" % verb)

		assert_str(ScriptCue.label(line)).override_failure_message(String(verb)).is_not_empty()


func _label(text: String, speaker: StringName = &"") -> String:
	return ScriptCue.label(DlgLine.classify(text), Callable(), speaker)


func _family(text: String) -> StringName:
	return ScriptCue.family(DlgLine.classify(text))
