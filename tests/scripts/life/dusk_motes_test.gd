extends GameTestSuite
## Tests for DuskMotes. They are soft round glows, never squares (#306): their picture
## fades to black at the rim, and an added black adds nothing.


func test_a_motes_glow_fades_to_nothing_at_its_rim() -> void:
	var motes: DuskMotes = auto_free(DuskMotes.new())
	var quad: QuadMesh = motes._glow_quad()
	var material: StandardMaterial3D = quad.material as StandardMaterial3D
	assert_int(material.blend_mode).is_equal(BaseMaterial3D.BLEND_MODE_ADD)
	var picture: Image = (material.albedo_texture as GradientTexture2D).get_image()
	var corner: Color = picture.get_pixel(0, 0)
	var middle: Color = picture.get_pixel(picture.get_width() / 2, picture.get_height() / 2)
	assert_float(corner.r + corner.g + corner.b).is_less(0.05)
	assert_float(middle.r).is_greater(0.8)
