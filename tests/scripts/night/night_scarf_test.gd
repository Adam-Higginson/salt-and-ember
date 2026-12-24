extends NightKeeperSuite
## The twins sleep without their scarves, and have them on again once dressed,
## also when the night is picked up again with Continue.


# play_until presses through every line, which is the only way to hurry the waking talk:
# it is not a cutscene, so it can't be skipped.
func test_the_scarves_are_off_in_bed_and_back_once_dressed() -> void:
	await _start_in_bed()
	assert_bool(await play_until(_dressed, 120.0)) \
			.override_failure_message("a twin got dressed without their scarf").is_true()


# Continue never puts them back to bed: it goes on from the kitchen, dressed.
func test_a_continued_night_has_the_scarves_on() -> void:
	await open_house(&"window")
	# The night takes the scarf off as it lays the hero down, then goes straight to the
	# kitchen. Seeing both proves it got there.
	assert_bool(await play_until(func() -> bool: return _hero().scarf_off, 20.0)) \
			.override_failure_message("the continued night never began").is_true()
	assert_bool(await play_until(_dressed, 20.0)) \
			.override_failure_message("a twin is in the kitchen without their scarf").is_true()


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


func _start_in_bed() -> void:
	Game.new_game()
	Checkpoint.trying = &"window"
	await _open(Callable())
	assert_bool(await play_until(func() -> bool:
		return _hero().scarf_off and _clem().scarf_off, 6.0)) \
			.override_failure_message("a twin went to bed in their scarf").is_true()
	# The waking scene is a minute of waiting; run its clock faster.
	Engine.time_scale = 4.0


func _dressed() -> bool:
	return not _hero().scarf_off and not _clem().scarf_off


func _hero() -> CharacterModel:
	return player().get_node(^"Model/Character") as CharacterModel


func _clem() -> CharacterModel:
	return twin().get_node(^"Model/Character") as CharacterModel
