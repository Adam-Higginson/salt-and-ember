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


func test_neighbours_only_smile_on_cue() -> void:
	var face: ShapeFace = _face()
	var body: CharacterModel = CharacterModel.new()
	auto_free(body)
	face.model = body
	face.quiet_rest(42)
	for tick: int in 180:
		face._process(0.1)
		assert_float(face.weights[&"fun"]).is_equal(0.0)
	face.express(&"joy")
	face._process(face.mood_seconds)
	assert_float(face.weights[&"joy"]).is_equal(1.0)


func test_ferns_painted_mouth_opens_on_a_vowel_then_closes() -> void:
	var face: ShapeFace = _face()
	face.model = auto_free(CharacterModel.new())
	face.mouth_material = ShaderMaterial.new()
	face.mouth_material.shader = preload("res://shaders/stylised_character.gdshader")
	face.speak_letter("a")
	face._process(0.05)
	var speaking: float = face.mouth_material.get_shader_parameter(&"fern_opening")
	assert_float(speaking).is_greater(0.0)
	face.speak_letter("m")
	face._process(0.15)
	var resting: float = face.mouth_material.get_shader_parameter(&"fern_opening")
	assert_float(resting).is_equal(0.0)


func test_the_mouth_rounds_for_oh_and_widens_for_ee_only_when_the_cast_file_asks() -> void:
	var face: ShapeFace = _face()
	face.model = auto_free(CharacterModel.new())
	face.model.parts_override = CharacterParts.new()
	face.speak_letter("o")
	face._process(0.1)
	assert_float(face.lips(ShapeFace.ROUND_SHAPE)).is_equal(0.0)

	face.model.parts_override.speaks_in_vowels = true
	face.speak_letter("o")
	face._process(0.1)
	assert_float(face.lips(ShapeFace.ROUND_SHAPE)).is_greater(0.3)
	assert_float(face.lips(ShapeFace.WIDE_SHAPE)).is_equal(0.0)
	# A letter that comes too soon is passed over, so quick writing doesn't make them flutter.
	face.speak_letter("e")
	face._process(ShapeFace.VOWEL_HELD)
	assert_float(face.lips(ShapeFace.WIDE_SHAPE)).is_equal(0.0)
	face.speak_letter("e")
	face._process(0.1)
	assert_float(face.lips(ShapeFace.WIDE_SHAPE)).is_greater(face.lips(ShapeFace.ROUND_SHAPE))
	# The end of a line leaves the mouth shut.
	face.speak_letter(".")
	face._process(0.5)
	for shape: StringName in [ShapeFace.SPEECH_SHAPE, ShapeFace.ROUND_SHAPE, ShapeFace.WIDE_SHAPE]:
		assert_float(face.lips(shape)).is_less(0.01)


func test_a_look_being_tried_on_brings_its_own_way_of_talking() -> void:
	var face: ShapeFace = _face()
	face.model = auto_free(CharacterModel.new())
	face.model.parts_override = load("res://data/characters/cast/nell_before.tres") as CharacterParts
	var own: String = face.model.parts_override.resource_path
	var tried: CharacterParts = CharacterParts.new()
	tried.speaks_in_vowels = true
	CharacterModel.tried_looks[own] = tried
	face.speak_letter("o")
	face._process(0.1)
	CharacterModel.tried_looks.erase(own)
	assert_float(face.lips(ShapeFace.ROUND_SHAPE)).is_greater(0.3)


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


func test_sleep_holds_a_blink_then_releases_through_the_opening_motion() -> void:
	var face: ShapeFace = _face()
	face.eyes_closed = true
	face.advance(6.0, &"", 0.0)
	assert_float(face.blink_weight()).is_equal(1.0)
	face.eyes_closed = false
	face.advance(FaceRig.BLINK_OPEN * 0.5, &"", 0.0)
	assert_float(face.blink_weight()).is_between(0.01, 0.99)
	face.advance(FaceRig.BLINK_OPEN, &"", 0.0)
	assert_float(face.blink_weight()).is_equal(0.0)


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


func test_a_character_with_the_face_shapes_is_found_and_one_without_is_not() -> void:
	var rig: Skeleton3D = auto_free(Skeleton3D.new())
	assert_bool(ShapeFace.has_shapes(rig)).is_false()
	assert_bool(ShapeFace.has_shapes(null)).is_false()

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_blend_shape(ShapeFace.BLINK_SHAPE)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	var head: MeshInstance3D = MeshInstance3D.new()
	head.mesh = mesh
	rig.add_child(head)

	assert_bool(ShapeFace.has_shapes(rig)).is_true()


func test_painted_eyes_follow_the_speaker_unless_directed_and_close_with_the_lids() -> void:
	var face: ShapeFace = _face()
	face.model = auto_free(CharacterModel.new())
	var rig: Skeleton3D = auto_free(Skeleton3D.new())
	add_child(rig)
	rig.add_bone("Head")
	face.model.skeleton = rig
	var speaker: Marker3D = auto_free(Marker3D.new())
	add_child(speaker)
	speaker.position = Vector3(1.0, 1.0, 2.0)
	face.model.watch = speaker
	face.eye_material = ShaderMaterial.new()
	face.eye_material.shader = preload("res://shaders/stylised_character.gdshader")
	face._process(1.0)
	var listening: Vector3 = face.eye_material.get_shader_parameter(&"eye_motion")
	assert_float(listening.x).is_greater(0.0)
	assert_float(listening.y).is_greater(0.0)
	face.gaze_ahead(0.0)
	face.blink()
	face._process(FaceRig.BLINK_SHUT)
	var shut: Vector3 = face.eye_material.get_shader_parameter(&"eye_motion")
	assert_vector(shut).is_equal(Vector3(0.0, 0.0, 1.0))
	face.release()
	face._process(1.0)
	var resumed: Vector3 = face.eye_material.get_shader_parameter(&"eye_motion")
	assert_float(resumed.x).is_greater(0.0)
	assert_float(resumed.z).is_equal(0.0)
