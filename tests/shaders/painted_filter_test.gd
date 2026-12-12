extends GameTestSuite
## The painted filter's look can't be tested, but it can be kept compiling and
## kept at the sampling we chose (#471).


func test_both_copies_of_the_filter_compile() -> void:
	for compare: String in ["compare_equal", "compare_not_equal"]:
		var screen: MeshInstance3D = auto_free(PaintedPicture.make_filter(compare, 1.5))
		var material: ShaderMaterial = screen.mesh.surface_get_material(0) as ShaderMaterial

		# A shader that fails to compile has no uniforms, even headless.
		assert_int(material.shader.get_shader_uniform_list().size()).is_greater(0)


func test_the_brush_is_sampled_three_steps_each_way() -> void:
	# 4 costs more for the same picture; 2 is grainy far off and flickers more.
	assert_str(PaintedPicture.FILTER.code).contains("const int TAPS = 3;")
