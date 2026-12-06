extends GameTestSuite
## Tests for the face that moves ([FaceRig] and [FaceSpec]): a blink's
## shape, where the eyes look, expressions easing in and adding up, and the
## sums the shader repeats. None of it needs the art.

const NEAR: float = 0.001


func test_a_blink_shuts_quickly_holds_and_opens_more_slowly() -> void:
	assert_float(FaceRig.blink_amount(0.0)).is_equal(0.0)
	assert_float(FaceRig.blink_amount(FaceRig.BLINK_SHUT * 0.5)).is_between(0.01, 0.99)
	assert_float(FaceRig.blink_amount(FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD * 0.5)).is_equal(1.0)
	var opening: float = FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD + FaceRig.BLINK_OPEN * 0.5
	assert_float(FaceRig.blink_amount(opening)).is_between(0.01, 0.99)
	assert_float(FaceRig.blink_amount(1.0)).is_equal(0.0)
	assert_bool(FaceRig.BLINK_OPEN > FaceRig.BLINK_SHUT).is_true()


func test_the_eyes_look_along_a_direction_and_only_so_far() -> void:
	assert_vector(FaceRig.gaze_for(Vector3(0.0, 0.0, 1.0))).is_equal_approx(Vector2.ZERO,
			Vector2(NEAR, NEAR))
	# To the character's left is +X; up is -Y in the gaze.
	assert_float(FaceRig.gaze_for(Vector3(0.2, 0.0, 1.0)).x).is_greater(0.0)
	assert_float(FaceRig.gaze_for(Vector3(0.0, 0.2, 1.0)).y).is_less(0.0)
	assert_vector(FaceRig.gaze_for(Vector3(5.0, 0.0, 1.0))).is_equal_approx(Vector2(1.0, 0.0),
			Vector2(NEAR, NEAR))
	assert_vector(FaceRig.gaze_for(Vector3.ZERO)).is_equal(Vector2.ZERO)


func test_easing_gets_most_of_the_way_in_the_time_given() -> void:
	assert_float(FaceRig.ease_towards(0.0, 1.0, 0.0, 0.016)).is_equal(1.0)
	assert_float(FaceRig.ease_towards(0.0, 1.0, 0.3, 0.3)).is_between(0.9, 0.999)
	# The same after one long step as after many short ones.
	var stepped: float = 0.0
	for step: int in 10:
		stepped = FaceRig.ease_towards(stepped, 1.0, 0.3, 0.03)
	assert_float(stepped).is_equal_approx(FaceRig.ease_towards(0.0, 1.0, 0.3, 0.3), NEAR)


func test_an_expression_eases_in_and_another_adds_to_it() -> void:
	var rig: FaceRig = _new_rig()

	rig.express(&"smile", 1.0, 0.2)
	rig.advance(0.05)
	assert_float(rig.weights[0]).is_between(0.01, 0.99)
	rig.express(&"worry", 0.5, 0.0)
	for step: int in 60:
		rig.advance(0.05)

	assert_float(rig.weights[0]).is_equal_approx(1.0, NEAR)
	assert_float(rig.weights[1]).is_equal_approx(0.5, NEAR)
	# What the expressions ask of the lower lids adds up too.
	assert_float(rig.squint).is_equal_approx(0.4 + 0.5 * 0.2, NEAR)

	rig.relax(0.0)
	rig.advance(0.05)
	assert_float(rig.weights[0]).is_equal(0.0)
	assert_float(rig.weights[1]).is_equal(0.0)


func test_a_blink_shuts_the_eyes_over_an_expression_and_says_when_done() -> void:
	var rig: FaceRig = _new_rig()
	var blinks: Array[int] = [0]
	rig.blinked.connect(func() -> void: blinks[0] += 1)
	rig.express(&"smile", 1.0, 0.0)

	rig.blink()
	rig.advance(FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD * 0.5)
	assert_float(rig.lid).is_equal(1.0)
	assert_float(rig.weights[0]).is_equal(1.0)
	rig.advance(1.0)

	assert_float(rig.lid).is_equal(0.0)
	assert_int(blinks[0]).is_equal(1)


func test_held_half_shut_the_eyes_stay_so_and_a_blink_still_shuts_them() -> void:
	var rig: FaceRig = _new_rig()
	rig.shut = 0.5

	rig.advance(0.1)
	assert_float(rig.lid).is_equal_approx(0.5, NEAR)
	rig.blink()
	rig.advance(FaceRig.BLINK_SHUT + FaceRig.BLINK_HELD * 0.5)

	assert_float(rig.lid).is_equal(1.0)


func test_the_eyes_settle_where_they_are_told_to_look() -> void:
	var rig: FaceRig = _new_rig()
	rig.gaze = Vector2(1.0, -0.5)

	for step: int in 30:
		rig.advance(0.05)

	assert_vector(rig.looking).is_equal_approx(Vector2(1.0, -0.5), Vector2(NEAR, NEAR))


func test_a_big_change_of_gaze_brings_a_blink_only_if_it_blinks() -> void:
	var still: FaceRig = _new_rig()
	still.gaze = Vector2(1.0, 0.0)
	still.advance(FaceRig.BLINK_SHUT)
	assert_float(still.lid).is_equal(0.0)

	var lively: FaceRig = _new_rig()
	lively.blinks = true
	lively.gaze = Vector2(1.0, 0.0)
	lively.advance(0.01)
	lively.advance(FaceRig.BLINK_SHUT)
	assert_float(lively.lid).is_greater(0.5)


func test_an_expression_it_does_not_have_changes_nothing() -> void:
	var rig: FaceRig = _new_rig()

	rig.express(&"sneeze", 1.0, 0.0)
	rig.advance(0.1)

	assert_float(rig.weights[0]).is_equal(0.0)
	assert_float(rig.weights[1]).is_equal(0.0)


func test_a_push_moves_the_paint_most_at_its_middle_and_by_its_weight() -> void:
	var spec: FaceSpec = _new_spec()
	var full: PackedFloat32Array = PackedFloat32Array([1.0, 0.0])
	var half: PackedFloat32Array = PackedFloat32Array([0.5, 0.0])

	assert_vector(spec.push_at(Vector2(0.4, 0.8), full)).is_equal_approx(Vector2(0.0, -0.02),
			Vector2(NEAR, NEAR))
	assert_vector(spec.push_at(Vector2(0.4, 0.8), half)).is_equal_approx(Vector2(0.0, -0.01),
			Vector2(NEAR, NEAR))
	# A radius away it has fallen to 1/e; far away, to nothing.
	assert_float(spec.push_at(Vector2(0.45, 0.8), full).y).is_equal_approx(-0.02 / exp(1.0), NEAR)
	assert_float(spec.push_at(Vector2(0.9, 0.2), full).length()).is_less(NEAR)
	# The other expression's push is elsewhere and off.
	assert_int(spec.push_count()).is_equal(2)
	assert_vector(spec.moves_for(full)[1]).is_equal(Vector2.ZERO)


func test_a_spec_without_its_art_says_so_and_leaves_a_material_alone() -> void:
	var spec: FaceSpec = _new_spec()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/stylised_character.gdshader") as Shader

	spec.apply(material)

	assert_bool(spec.has_art()).is_false()
	assert_that(material.get_shader_parameter(&"face_on")).is_null()


func test_the_edges_go_to_the_shader_a_row_for_each_eye() -> void:
	var spec: FaceSpec = _new_spec()
	spec.left_edges = PackedFloat32Array([0.1, 0.2, 0.3, 0.4])
	spec.right_edges = PackedFloat32Array([0.5, 0.6, 0.7, 0.8])

	var image: Image = spec.edges_texture().get_image()

	assert_int(image.get_width()).is_equal(FaceSpec.EDGE_SAMPLES)
	assert_int(image.get_height()).is_equal(2)
	assert_float(image.get_pixel(0, 0).g).is_equal_approx(0.2, NEAR)
	assert_float(image.get_pixel(0, 1).a).is_equal_approx(0.8, NEAR)


func test_a_mesh_without_a_second_uv_set_has_no_plate() -> void:
	var plain: ArrayMesh = _triangle(false)
	var with_plate: ArrayMesh = _triangle(true)

	assert_bool(FaceRig.has_plate(plain)).is_false()
	assert_bool(FaceRig.has_plate(with_plate)).is_true()
	assert_bool(FaceRig.has_plate(BoxMesh.new())).is_false()


# A face with a smile (a push at the mouth's corner, lower lids up 0.4) and a
# worry (a push at the brow, lower lids up 0.2), and no art.
func _new_spec() -> FaceSpec:
	var spec: FaceSpec = FaceSpec.new()
	spec.expressions = PackedStringArray(["smile", "worry"])
	spec.lids = PackedFloat32Array([0.0, 0.0])
	spec.squints = PackedFloat32Array([0.4, 0.2])
	spec.pushes = PackedFloat32Array([
		0.0, 0.4, 0.8, 0.05, 0.04, 0.0, -0.02,
		1.0, 0.4, 0.5, 0.05, 0.04, 0.0, -0.03,
	])
	return spec


# A rig that does nothing unasked: no blinking, no wandering eyes.
func _new_rig() -> FaceRig:
	var rig: FaceRig = auto_free(FaceRig.new())
	rig.spec = _new_spec()
	rig.blinks = false
	rig.wanders = false
	return rig


func _triangle(second_uvs: bool) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	if second_uvs:
		arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
