extends GameTestSuite
## Tests for the rehearsal room's fixed sequence (#415): it covers everything
## a face does, is the same every time, and says what a face can't do. The
## room itself needs the art, so it isn't run here.


func _called(steps: Array[RehearsalScript.Step]) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for step: RehearsalScript.Step in steps:
		names.append(step.called)
	return names


func test_the_sequence_covers_idle_walk_every_mood_blink_gaze_mouths_and_a_transition() -> void:
	var names: PackedStringArray = _called(RehearsalScript.steps())

	for expected: String in ["idle", "walk", "mood_smile", "mood_worried", "mood_angry",
			"mood_surprised", "mood_sad", "mood_smile_half", "blink", "gaze_left", "gaze_right",
			"gaze_up", "gaze_down", "mouth_a", "mouth_o", "mouth_i",
			"transition_smile_to_sad"]:
		assert_bool(names.has(expected)).override_failure_message(expected).is_true()


func test_it_is_the_same_every_time() -> void:
	assert_array(_called(RehearsalScript.steps(4))).is_equal(_called(RehearsalScript.steps(4)))


func test_it_can_be_cut_down_to_some_steps() -> void:
	var some: Array[RehearsalScript.Step] = RehearsalScript.only(RehearsalScript.steps(),
			PackedStringArray(["idle", "blink", "nonsense"]))

	assert_array(_called(some)).contains_exactly(["idle", "blink"])
	assert_int(RehearsalScript.only(RehearsalScript.steps(), PackedStringArray()).size()) \
			.is_equal(RehearsalScript.steps().size())


func test_a_moving_step_saves_several_pictures_a_still_one() -> void:
	for step: RehearsalScript.Step in RehearsalScript.steps():
		if step.act in [RehearsalScript.Act.WALK, RehearsalScript.Act.BLINK,
				RehearsalScript.Act.TRANSITION]:
			assert_int(step.frames).is_greater(1)
		if step.act == RehearsalScript.Act.MOOD:
			assert_int(step.frames).is_equal(1)


func test_pictures_are_named_in_order() -> void:
	var step: RehearsalScript.Step = RehearsalScript.steps()[1]

	assert_str(RehearsalScript.frame_name("boy", 1, step, 2)).is_equal("boy_01_walk_2")


func test_the_report_says_what_each_kind_of_face_cannot_do() -> void:
	var by_name: Dictionary[String, RehearsalScript.Step] = {}
	for step: RehearsalScript.Step in RehearsalScript.steps():
		by_name[step.called] = step

	assert_str(RehearsalScript.answer(FaceMoods.Kind.SHAPES, by_name["mood_angry"])).is_equal("ok")
	assert_str(RehearsalScript.answer(FaceMoods.Kind.PAINT, by_name["mood_angry"])).is_equal("n/a")
	assert_str(RehearsalScript.answer(FaceMoods.Kind.PAINT, by_name["mood_sad"])) \
			.starts_with("nearest")
	assert_str(RehearsalScript.answer(FaceMoods.Kind.PAINT, by_name["mouth_a"])).starts_with("n/a")
	assert_str(RehearsalScript.answer(FaceMoods.Kind.SHAPES, by_name["mouth_a"])).is_equal("ok")
	assert_str(RehearsalScript.answer(FaceMoods.Kind.PAINT, by_name["gaze_left"])).is_equal("ok")
