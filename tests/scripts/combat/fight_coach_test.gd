extends GameTestSuite
## Whoever is with you in a fight says a thing as often as it's written, then leaves it be (#902).


func test_each_moment_is_spoken_of_once_for_each_section_until_it_starts_over() -> void:
	var coach: FightCoach = auto_free(FightCoach.new())
	var heard: Array[String] = []
	scene_runner(coach)
	for _round: int in 2:
		var said: int = _times_told(coach, &"briar_punch")
		assert_int(said).is_equal(_written(&"briar_punch"))
		coach.start_over()
		assert_bool(coach.is_busy()).is_false()
		heard.append(str(said))
	assert_str(heard[0]).is_equal(heard[1])


func test_clem_speaks_in_the_first_fight_and_the_lantern_in_the_rest() -> void:
	for line: Remark in DialogueLibrary.remarks(FightCoach.FILE):
		var first: bool = String(line.moment).begins_with("briar_")
		assert_array(line.speakers).is_equal([&"twin" if first else &"lantern"])


func test_everything_the_fights_call_out_is_written() -> void:
	for script: String in ["res://scripts/intro/woodland_ambush.gd",
			"res://scripts/night/night_encounters.gd", "res://scripts/night/night_crossing.gd",
			"res://scripts/intro/net_crab_creature.gd"]:
		var calls: Array[RegExMatch] = RegEx.create_from_string("oach\\.tell\\(&\"(\\w+)\"") \
				.search_all(FileAccess.get_file_as_string(script))
		assert_array(calls).is_not_empty()
		for call: RegExMatch in calls:
			assert_int(_written(StringName(call.get_string(1)))) \
					.override_failure_message("%s has no line" % call.get_string(1)).is_greater(0)


func _times_told(coach: FightCoach, moment: StringName) -> int:
	var times: int = 0
	for _i: int in 10:
		coach.hush()
		coach.tell(moment)
		times += int(coach.is_busy())
	return times


func _written(moment: StringName) -> int:
	return DialogueLibrary.remarks(FightCoach.FILE).filter(func(line: Remark) -> bool:
		return line.moment == moment).size()
