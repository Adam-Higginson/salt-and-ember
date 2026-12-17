extends GameTestSuite
## A material that cuts its holes with alpha scissor needs a texture that has
## holes in it. Flatten that alpha and nothing survives the threshold, so the
## whole surface stops drawing with no error anywhere: that is how the crab
## pot lost its netting (#486).

const MATERIALS: String = "res://assets/placeholder/materials"


func test_every_alpha_scissor_material_has_a_texture_with_holes() -> void:
	var names: PackedStringArray = DirAccess.get_files_at(MATERIALS)
	assert_int(names.size()).is_greater(0)
	var checked: int = 0
	for name: String in names:
		if not name.ends_with(".tres"):
			continue
		var material: StandardMaterial3D = load("%s/%s" % [MATERIALS, name]) \
				as StandardMaterial3D
		if material == null \
				or material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			continue
		var texture: Texture2D = material.albedo_texture
		assert_object(texture).override_failure_message(
				"%s scissors on alpha but has no albedo texture to scissor" % name) \
				.is_not_null()
		checked += 1
		var solid: int = 0
		var clear: int = 0
		for place: Vector2i in _alphas(texture, material.alpha_scissor_threshold):
			solid += place.x
			clear += place.y
		assert_int(solid).override_failure_message(
				"%s scissors at %.2f and not one pixel of its texture survives, so "
				% [name, material.alpha_scissor_threshold]
				+ "every surface using it draws nothing at all").is_greater(0)
		assert_int(clear).override_failure_message(
				"%s scissors on alpha but its texture has no holes, so the scissor "
				% name + "does nothing: it wants a plain opaque material").is_greater(0)
	assert_int(checked).override_failure_message(
			"no alpha scissor material was found to check").is_greater(0)


## How many sampled pixels of [param texture] are kept and cut, as one (kept, cut).
func _alphas(texture: Texture2D, threshold: float) -> Array[Vector2i]:
	var image: Image = texture.get_image()
	if image == null:
		return []
	if image.is_compressed():
		image.decompress()
	var kept: int = 0
	var cut: int = 0
	for y: int in range(0, image.get_height(), 4):
		for x: int in range(0, image.get_width(), 4):
			if image.get_pixel(x, y).a >= threshold:
				kept += 1
			else:
				cut += 1
	return [Vector2i(kept, cut)]
