extends GameTestSuite
## Tests for DuskMotes. They are soft round glows, never squares (#306): their picture
## fades to black at the rim, and an added black adds nothing.


func test_a_motes_glow_fades_to_nothing_at_its_rim() -> void:
	var motes: DuskMotes = auto_free(DuskMotes.new())
	var quad: QuadMesh = motes._glow_quad()
	var material: StandardMaterial3D = quad.material as StandardMaterial3D
	assert_int(material.blend_mode).is_equal(BaseMaterial3D.BLEND_MODE_ADD)
	var picture: GradientTexture2D = material.albedo_texture as GradientTexture2D
	assert_int(picture.fill).is_equal(GradientTexture2D.FILL_RADIAL)
	# Bright in the middle, black (adding nothing) at the rim.
	var middle: Color = picture.gradient.get_color(0)
	var rim: Color = picture.gradient.get_color(picture.gradient.get_point_count() - 1)
	assert_float(middle.r).is_greater(0.8)
	assert_float(rim.r + rim.g + rim.b).is_less(0.05)
