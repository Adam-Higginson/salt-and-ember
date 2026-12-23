extends GameTestSuite
## Our own plants on the island (tools/props) carry their colours in their
## vertices, and are drawn with the same leaf material as the kit's.

const FERN: String = "res://assets/placeholder/home_props/broad_fern.glb"


func test_a_plant_with_no_picture_is_drawn_in_its_own_colours() -> void:
	var fern: IslandModelStore.Info = IslandModelStore.info(FERN)
	assert_object(fern).is_not_null()
	for mesh: Mesh in fern.meshes:
		for surface: int in mesh.get_surface_count():
			assert_int((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) \
					.is_not_equal(0)
			var leaf: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
			assert_that(leaf.get_shader_parameter(&"painted")).is_equal(true)
			assert_that(leaf.get_shader_parameter(&"fades")).is_equal(true)


func test_a_plant_with_a_picture_keeps_it() -> void:
	var source: StandardMaterial3D = StandardMaterial3D.new()
	source.albedo_texture = PlaceholderTexture2D.new()
	var leaf: ShaderMaterial = IslandLeaves.material_for(source, 1.0)
	assert_that(leaf.get_shader_parameter(&"painted")).is_equal(false)
