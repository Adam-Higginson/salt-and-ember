extends NightKeeperSuite
## The twins sleep without their scarves, and have them on again once dressed,
## also when the night is picked up again with Continue.


func test_the_scarves_are_off_in_bed_and_back_once_dressed() -> void:
	Game.new_game()
	Checkpoint.trying = &"window"
	await _open(Callable())
	var hero: CharacterModel = _hero()
	var clem: CharacterModel = _clem()
	assert_bool(await play_until(func() -> bool:
		return hero.scarf_off and clem.scarf_off, 6.0)) \
			.override_failure_message("a twin went to bed in their scarf").is_true()
	# The waking scene is a minute of waiting; run its clock faster.
	Engine.time_scale = 4.0
	assert_bool(await play_until(func() -> bool:
		return not hero.scarf_off and not clem.scarf_off, 120.0)) \
			.override_failure_message("a twin got dressed without their scarf").is_true()


# Continue never puts them back to bed: it goes on from the kitchen, dressed.
func test_a_continued_night_has_the_scarves_on() -> void:
	await open_house(&"window")
	await ticks(90)
	assert_bool(_hero().scarf_off).is_false()
	assert_bool(_clem().scarf_off).is_false()


func test_taking_the_scarf_off_reaches_the_body_that_wears_it() -> void:
	var model: CharacterModel = auto_free(CharacterModel.new())
	var shape: ArrayMesh = ArrayMesh.new()
	var arrays: Array = BoxMesh.new().surface_get_arrays(0)
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shape.surface_set_name(0, "Material_0")
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = CharacterStyle.SHADER
	shape.surface_set_material(0, paint)
	var body: MeshInstance3D = auto_free(MeshInstance3D.new())
	body.mesh = shape
	model._whole_parts = CharacterParts.new()
	model._apply_twin_detail(body)
	model.scarf_off = true
	assert_float(paint.get_shader_parameter(&"scarf_off")).is_equal(1.0)
	model.scarf_off = false
	assert_float(paint.get_shader_parameter(&"scarf_off")).is_equal(0.0)


func after_test() -> void:
	Engine.time_scale = 1.0
	Checkpoint.stop_trying()
	super()


func _hero() -> CharacterModel:
	return player().get_node(^"Model/Character") as CharacterModel


func _clem() -> CharacterModel:
	return twin().get_node(^"Model/Character") as CharacterModel
