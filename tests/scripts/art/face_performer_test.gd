extends GameTestSuite
## Tests for the one face interface (#415): the mood words, what each kind of
## face does with them, intensity, transitions and gaze, on [ShapeFace] and
## [FaceRig] alike. None of it needs the art.

const NEAR: float = 0.001


func _shapes() -> ShapeFace:
	var face: ShapeFace = auto_free(ShapeFace.new())
	face.chance_seed = 3
	return face


func _paint() -> FaceRig:
	var spec: FaceSpec = FaceSpec.new()
	spec.expressions = PackedStringArray(["smile", "worry", "notice"])
	spec.lids = PackedFloat32Array([0.0, 0.0, 0.0])
	spec.squints = PackedFloat32Array([0.0, 0.0, 0.0])
	var rig: FaceRig = auto_free(FaceRig.new())
	rig.spec = spec
	rig.blinks = false
	rig.wanders = false
	return rig


func test_the_mood_words_are_known_and_a_misspelling_is_not() -> void:
	for word: String in FaceMoods.NAMES:
		assert_bool(FaceMoods.knows(word)).is_true()
	assert_bool(FaceMoods.knows(FaceMoods.AUTO)).is_true()
	assert_bool(FaceMoods.knows("hapy")).is_false()


func test_every_mood_word_has_an_answer_for_both_kinds_of_face() -> void:
	for kind: FaceMoods.Kind in [FaceMoods.Kind.SHAPES, FaceMoods.Kind.PAINT]:
		for word: String in FaceMoods.NAMES:
			var how: FaceMoods.Support = FaceMoods.support(kind, StringName(word))
			if how != FaceMoods.Support.NONE:
				var wanted: Dictionary = FaceMoods.target(kind, StringName(word), 1.0)
				if word != "neutral":
					var named: StringName = wanted["name"]
					assert_str(String(named)).is_not_empty()


func test_painted_faces_lack_anger_and_say_so() -> void:
	assert_int(FaceMoods.support(FaceMoods.Kind.PAINT, &"angry")) \
			.is_equal(FaceMoods.Support.NONE)
	assert_int(FaceMoods.support(FaceMoods.Kind.PAINT, &"sad")) \
			.is_equal(FaceMoods.Support.NEAREST)
	assert_int(FaceMoods.support(FaceMoods.Kind.SHAPES, &"angry")) \
			.is_equal(FaceMoods.Support.EXACT)
	assert_str(FaceMoods.describe(FaceMoods.Kind.PAINT, &"sad")).contains("worry")
	assert_str(FaceMoods.describe(FaceMoods.Kind.PAINT, &"angry")).is_equal("no")


func test_a_blend_shape_face_wears_a_mood_at_the_intensity_asked() -> void:
	var face: ShapeFace = _shapes()

	var how: FaceMoods.Support = face.set_mood(&"smile", 0.5, 0.0)
	face.advance(0.1, face.asked, face.asked_weight)

	assert_int(how).is_equal(FaceMoods.Support.EXACT)
	assert_float(face.weights[&"fun"]).is_equal_approx(0.5, NEAR)
	# Worried is a lighter sorrow.
	face.set_mood(&"worried", 1.0, 0.0)
	face.advance(0.1, face.asked, face.asked_weight)
	assert_float(face.weights[&"fun"]).is_equal(0.0)
	assert_float(face.weights[&"sorrow"]).is_equal_approx(0.6, NEAR)


func test_a_transition_takes_the_seconds_it_is_given() -> void:
	var face: ShapeFace = _shapes()
	face.set_mood(&"surprised", 1.0, 2.0)

	face.advance(1.0, face.asked, face.asked_weight)
	assert_float(face.weights[&"surprised"]).is_equal_approx(0.5, NEAR)
	face.advance(1.0, face.asked, face.asked_weight)
	assert_float(face.weights[&"surprised"]).is_equal_approx(1.0, NEAR)


func test_a_partial_smile_uses_the_full_cue_and_can_be_interrupted() -> void:
	var face: ShapeFace = _shapes()
	face.set_mood(&"smile", 0.24, 0.0)
	face.advance(0.01, face.asked, face.asked_weight)
	face.set_mood(&"smile", 0.68, 0.6)
	face.advance(0.3, face.asked, face.asked_weight)
	assert_float(face.weights[&"fun"]).is_equal_approx(0.46, NEAR)
	face.set_mood(&"surprised", 0.18, 0.4)
	face.advance(0.2, face.asked, face.asked_weight)
	assert_float(face.weights[&"fun"]).is_equal_approx(0.23, NEAR)
	assert_float(face.weights[&"surprised"]).is_equal_approx(0.09, NEAR)
	face.advance(0.25, face.asked, face.asked_weight)
	assert_float(face.weights[&"fun"]).is_equal(0.0)
	assert_float(face.weights[&"surprised"]).is_equal_approx(0.18, NEAR)


func test_release_during_a_timed_mood_returns_to_the_normal_rate() -> void:
	var face: ShapeFace = _shapes()
	face.set_mood(&"smile", 0.8, 3.0)
	face.advance(1.5, face.asked, face.asked_weight)
	face.release()
	face.advance(face.mood_seconds, &"", 0.0)
	assert_float(face.weights[&"fun"]).is_equal(0.0)


func test_neutral_holds_a_calm_face_and_auto_hands_it_back() -> void:
	var face: ShapeFace = _shapes()
	face.set_mood(&"neutral", 1.0, 0.0)
	assert_str(String(face.asked)).is_not_empty()
	assert_float(face.asked_weight).is_equal(0.0)
	face.set_mood(&"auto", 1.0, 0.0)
	assert_str(String(face.asked)).is_empty()


func test_a_painted_face_wears_the_nearest_expression_and_others_fade() -> void:
	var rig: FaceRig = _paint()
	rig.set_mood(&"smile", 1.0, 0.0)
	rig.advance(0.1)
	assert_float(rig.weights[0]).is_equal_approx(1.0, NEAR)

	var how: FaceMoods.Support = rig.set_mood(&"sad", 0.5, 0.0)
	rig.advance(0.1)

	assert_int(how).is_equal(FaceMoods.Support.NEAREST)
	assert_float(rig.weights[0]).is_equal(0.0)
	assert_float(rig.weights[1]).is_equal_approx(0.5, NEAR)


func test_a_painted_face_leaves_itself_alone_for_a_mood_it_lacks() -> void:
	var rig: FaceRig = _paint()
	rig.set_mood(&"smile", 1.0, 0.0)
	rig.advance(0.1)

	var how: FaceMoods.Support = rig.set_mood(&"angry", 1.0, 0.0)
	rig.advance(0.1)

	assert_int(how).is_equal(FaceMoods.Support.NONE)
	assert_float(rig.weights[0]).is_equal_approx(1.0, NEAR)


func test_a_painted_face_without_a_spec_does_nothing_and_does_not_fail() -> void:
	var rig: FaceRig = auto_free(FaceRig.new())
	assert_int(rig.set_mood(&"smile", 1.0, 0.0)).is_equal(FaceMoods.Support.NONE)


func test_gaze_can_be_pointed_at_a_thing_or_straight_ahead_on_either_face() -> void:
	var target: Node3D = auto_free(Node3D.new())
	var shapes: ShapeFace = _shapes()
	var rig: FaceRig = _paint()

	shapes.gaze_at(target, 0.2)
	rig.gaze_at(target, 0.2)
	assert_object(shapes.look_target).is_same(target)
	assert_object(rig.look_target).is_same(target)

	shapes.gaze_ahead(0.2)
	rig.gaze_ahead(0.2)
	assert_object(shapes.look_target).is_null()
	assert_bool(shapes.looks_ahead).is_true()
	assert_object(rig.look_target).is_null()
	assert_vector(rig.gaze).is_equal(Vector2.ZERO)


func test_eyes_turn_by_degrees_that_match_the_gaze_and_never_further() -> void:
	assert_vector(ShapeFace.eyes_for(Vector2.ZERO)).is_equal(Vector2.ZERO)
	# To the character's left is positive in degrees.
	assert_float(ShapeFace.eyes_for(Vector2(1.0, 0.0)).x).is_equal(FacePerformer.EYE_ASIDE_DEGREES)
	# The gaze's y is negative for up, and the eyes' turn about the side axis
	# is negative for up too (positive tips the face's +Z forward downwards).
	assert_float(ShapeFace.eyes_for(Vector2(0.0, -1.0)).y).is_equal(-FacePerformer.EYE_UP_DEGREES)


func test_releasing_gives_the_face_back_to_itself() -> void:
	var face: ShapeFace = _shapes()
	face.set_mood(&"angry", 1.0, 0.0)
	face.gaze_ahead(0.0)

	face.release()

	assert_str(String(face.asked)).is_empty()
	assert_bool(face.looks_ahead).is_false()


func test_a_face_is_found_on_an_actor_under_its_model() -> void:
	var actor: Node3D = auto_free(Node3D.new())
	var model: Node3D = Node3D.new()
	actor.add_child(model)
	assert_object(FacePerformer.of(actor)).is_null()
	var face: ShapeFace = ShapeFace.new()
	model.add_child(face)
	assert_object(FacePerformer.of(actor)).is_same(face)
	assert_object(FacePerformer.of(null)).is_null()


func test_releasing_a_painted_face_frees_its_gaze_and_expression() -> void:
	var rig: FaceRig = _paint()
	var target: Node3D = auto_free(Node3D.new())
	rig.set_mood(&"smile", 1.0, 0.0)
	rig.gaze_at(target, 0.5)

	rig.release()
	rig.advance(0.5)

	assert_object(rig.look_target).is_null()
	assert_float(rig.weights[0]).is_equal_approx(0.0, NEAR)


func test_a_mark_is_looked_at_exactly_and_a_person_at_head_height() -> void:
	var mark: Marker3D = auto_free(Marker3D.new())
	var person: Node3D = auto_free(Node3D.new())
	add_child(mark)
	add_child(person)
	mark.global_position = Vector3(1.0, 0.2, 2.0)
	person.global_position = Vector3(3.0, 0.0, 0.0)

	assert_vector(FacePerformer.look_point(mark)).is_equal(Vector3(1.0, 0.2, 2.0))
	assert_vector(FacePerformer.look_point(person)).is_equal(Vector3(3.0, 0.0, 0.0))
	var walker: CharacterBody3D = auto_free(CharacterBody3D.new())
	add_child(walker)
	walker.global_position = Vector3(3.0, 0.0, 0.0)
	assert_float(FacePerformer.look_point(walker).y).is_greater(1.0)
