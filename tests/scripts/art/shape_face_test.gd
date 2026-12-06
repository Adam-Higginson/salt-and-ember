extends GameTestSuite
## Tests for the blend-shape face ([ShapeFace]): the mood that goes with what
## the character is doing, moods easing in and out, and blinks. None of it
## needs the art.


func _face() -> ShapeFace:
	var face: ShapeFace = ShapeFace.new()
	auto_free(face)
	face.chance_seed = 7
	return face


func test_a_cut_looks_fierce_a_dodge_startled_and_a_find_glad() -> void:
	assert_str(String(ShapeFace.mood_for(CharacterModel.Pose.STRIKE, false, false))).is_equal("angry")
	assert_str(String(ShapeFace.mood_for(CharacterModel.Pose.DODGE, false, false))).is_equal("surprised")
	assert_str(String(ShapeFace.mood_for(CharacterModel.Pose.IDLE, true, false))).is_equal("joy")
	assert_str(String(ShapeFace.mood_for(CharacterModel.Pose.IDLE, false, false))).is_equal("")
	assert_str(String(ShapeFace.mood_for(CharacterModel.Pose.IDLE, false, true))).is_equal("fun")
	assert_float(ShapeFace.strength_for(CharacterModel.Pose.IDLE, true)).is_equal(1.0)
	assert_bool(ShapeFace.strength_for(CharacterModel.Pose.PARRY, false)
			< ShapeFace.strength_for(CharacterModel.Pose.STRIKE, false)).is_true()


func test_a_mood_eases_in_and_the_last_one_eases_out() -> void:
	var face: ShapeFace = _face()
	face.advance(face.mood_seconds * 0.5, &"angry", 1.0)
	assert_float(face.weights[&"angry"]).is_between(0.4, 0.6)
	face.advance(face.mood_seconds, &"angry", 1.0)
	assert_float(face.weights[&"angry"]).is_equal(1.0)
	face.advance(face.mood_seconds * 0.5, &"joy", 1.0)
	assert_float(face.weights[&"angry"]).is_between(0.4, 0.6)
	assert_float(face.weights[&"joy"]).is_between(0.4, 0.6)
	face.advance(face.mood_seconds, &"", 0.0)
	assert_float(face.weights[&"angry"]).is_equal(0.0)
	assert_float(face.weights[&"joy"]).is_equal(0.0)


func test_it_blinks_by_itself_and_opens_again() -> void:
	var face: ShapeFace = _face()
	var most: float = 0.0
	for tick: int in 600:
		face.advance(1.0 / 60.0, &"", 0.0)
		most = maxf(most, face.lid)
	assert_float(most).is_equal(1.0)
	face.blink()
	face.advance(FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD * 0.5, &"", 0.0)
	assert_float(face.lid).is_equal(1.0)
	face.advance(1.0, &"", 0.0)
	assert_float(face.lid).is_equal(0.0)


func test_a_smile_that_narrows_the_eyes_holds_the_blink_back() -> void:
	var face: ShapeFace = _face()
	face.advance(1.0, &"joy", 1.0)
	face.blink()
	face.advance(FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD * 0.5, &"joy", 1.0)
	assert_float(face.lid).is_equal(1.0)
	assert_float(face.blink_weight()).is_equal(0.0)


func test_a_mood_asked_for_by_hand_is_kept_and_an_unknown_one_ignored() -> void:
	var face: ShapeFace = _face()
	face.express(&"sorrow", 0.5)
	assert_str(String(face.asked)).is_equal("sorrow")
	assert_float(face.asked_weight).is_equal(0.5)
	face.express(&"nonsense")
	assert_str(String(face.asked)).is_equal("")
