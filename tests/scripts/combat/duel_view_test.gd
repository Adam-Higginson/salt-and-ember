extends GameTestSuite
## A stump in front of the lens is thinned on its own, and gets its own paint back (#902).


func test_a_thinned_stump_leaves_others_alone_and_gets_its_paint_back() -> void:
	var view: DuelView = auto_free(DuelView.new())
	add_child(view)
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://shaders/island_leaf.gdshader")
	var shape: BoxMesh = BoxMesh.new()
	shape.material = paint
	var stump: MeshInstance3D = auto_free(MeshInstance3D.new())
	stump.mesh = shape
	view._thin(stump, 0.3)
	view._thin(stump, 0.9)
	var thin: ShaderMaterial = stump.get_active_material(0) as ShaderMaterial
	assert_object(thin).is_not_same(paint)
	assert_that(thin.get_shader_parameter(&"thinned")).is_equal(0.9)
	assert_that(paint.get_shader_parameter(&"thinned")).is_null()
	view._thin(stump, 0.0)
	assert_object(stump.get_active_material(0)).is_same(paint)
	assert_object(stump.get_surface_override_material(0)).is_null()
