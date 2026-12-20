extends GameTestSuite
## Tests for fading foliage near the follow camera (#635): the rules (leaves
## between the camera and the player thin out, nothing else does, the fade
## is continuous so nothing pops, only leaf materials take part) rather than
## how any number was tuned.

const CAMERA: Vector3 = Vector3(0.0, 2.6, 6.5)
const FOCUS: Vector3 = Vector3(0.0, 0.6, 0.0)


func after_test() -> void:
	FoliageFade.clear_view()


func _amount(point: Vector3) -> float:
	return FoliageFade.amount_at(point, CAMERA, FOCUS)


func test_leaves_between_camera_and_player_fade() -> void:
	assert_float(_amount(Vector3(0.0, 1.8, 3.0))).is_greater(0.9)


func test_leaves_beside_the_line_stay() -> void:
	assert_float(_amount(Vector3(5.0, 1.8, 3.0))).is_equal(0.0)


func test_leaves_behind_the_player_stay() -> void:
	assert_float(_amount(Vector3(0.0, 1.8, -4.0))).is_equal(0.0)


func test_the_canopy_over_the_player_stays() -> void:
	assert_float(_amount(Vector3(0.0, 4.0, 0.0))).is_equal(0.0)


func test_everything_just_in_front_of_the_camera_fades() -> void:
	# Even off to the side of the line.
	assert_float(_amount(CAMERA + Vector3(1.4, 0.0, -0.5))).is_greater(0.5)


func test_low_leaves_stay_when_the_floor_is_set() -> void:
	var low: Vector3 = Vector3(0.0, 0.4, 3.0)
	assert_float(FoliageFade.amount_at(low, CAMERA, FOCUS, FoliageFade.TUBE,
			FoliageFade.NEAR, FoliageFade.CLEAR, 1.5)).is_equal(0.0)


func test_the_fade_is_continuous_so_nothing_pops() -> void:
	var previous: float = _amount(Vector3(2.5, 1.8, 3.0))
	var biggest_step: float = 0.0
	for step: int in 100:
		var x: float = 2.5 - 0.025 * float(step + 1)
		var now: float = _amount(Vector3(x, 1.8, 3.0))
		biggest_step = maxf(biggest_step, absf(now - previous))
		previous = now
	assert_float(biggest_step).is_less(0.1)


func test_a_view_of_zero_turns_the_fade_off() -> void:
	assert_float(FoliageFade.amount_at(Vector3(0.0, 1.8, 3.0), CAMERA, FOCUS, 0.0)).is_equal(0.0)


func test_leaf_materials_take_part_and_bark_does_not() -> void:
	var leaves: ShaderMaterial = IslandLeaves.material_for(_source("Leaves_C.png"), 3.0)
	var grass: ShaderMaterial = IslandLeaves.material_for(_source("Grass_1.png"), 0.5)
	var bark: ShaderMaterial = IslandLeaves.material_for(_source("Bark_1.png"), 3.0)
	var rock: ShaderMaterial = IslandLeaves.material_for(_source("Rocks_1.png"), 1.0)
	var trunk_only: ShaderMaterial = IslandLeaves.landmark_material_for(_source("Tree.png"), 6.0)
	assert_bool(_flag(leaves, &"fades")).is_true()
	assert_bool(_flag(grass, &"fades")).is_true()
	assert_bool(_flag(bark, &"fades")).is_false()
	assert_bool(_flag(rock, &"fades")).is_false()
	assert_bool(_flag(trunk_only, &"fades")).is_false()


func test_the_view_reaches_every_tracked_material_and_clears() -> void:
	var leaves: ShaderMaterial = IslandLeaves.material_for(_source("Leaves_C.png"), 3.0)
	FoliageFade.set_view(CAMERA, FOCUS, 0.0)
	assert_bool(FoliageFade.is_active()).is_true()
	assert_float(_number(leaves, &"fade_tube")).is_greater(0.0)
	var camera: Vector3 = leaves.get_shader_parameter(&"fade_camera")
	assert_vector(camera).is_equal(CAMERA)
	FoliageFade.clear_view()
	assert_bool(FoliageFade.is_active()).is_false()
	assert_float(_number(leaves, &"fade_tube")).is_equal(0.0)


func test_a_material_made_while_fading_starts_faded() -> void:
	FoliageFade.set_view(CAMERA, FOCUS, 0.0)
	var late: ShaderMaterial = IslandLeaves.material_for(_source("Leaves_late_C.png"), 2.0)
	assert_float(_number(late, &"fade_tube")).is_greater(0.0)


func test_the_follow_camera_fades_only_while_it_is_the_current_camera() -> void:
	var target: Node3D = auto_free(Node3D.new())
	add_child(target)
	var camera: FollowCamera = auto_free(FollowCamera.new())
	camera.target = target
	add_child(camera)
	camera.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(FoliageFade.is_active()).is_true()
	camera.fade_foliage = false
	await get_tree().process_frame
	assert_bool(FoliageFade.is_active()).is_false()


func test_the_planters_trees_use_the_fading_materials() -> void:
	var planter: TreePlanter = auto_free((load("res://scenes/atmosphere/tree_planter.tscn")
			as PackedScene).instantiate() as TreePlanter)
	var list: Array[Dictionary] = [{"tree": "common_tree_1", "pos": Vector3(0, 0, 0),
			"yaw": 0, "scale": 1.0}]
	planter.placements = list
	add_child(planter)
	var fading: int = 0
	for node: Node in planter.find_children("*", "MultiMeshInstance3D", true, false):
		var drawn: MultiMeshInstance3D = node as MultiMeshInstance3D
		var mesh: Mesh = drawn.multimesh.mesh
		for surface: int in mesh.get_surface_count():
			var material: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
			if material != null and _flag(material, &"fades"):
				fading += 1
	# Without the art (CI) the planter draws plain stand-ins, which have no leaves.
	if IslandModelStore.has_art:
		assert_int(fading).is_greater(0)
	else:
		assert_int(planter.planted_count()).is_equal(1)


func _flag(material: ShaderMaterial, name: StringName) -> bool:
	var value: bool = material.get_shader_parameter(name)
	return value


func _number(material: ShaderMaterial, name: StringName) -> float:
	var value: float = material.get_shader_parameter(name)
	return value


func _source(file: String) -> StandardMaterial3D:
	var image: Image = Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	# The leaf factory tells leaf textures from bark by the file's name.
	texture.take_over_path("res://tests/fade_fake/" + file)
	var source: StandardMaterial3D = StandardMaterial3D.new()
	source.albedo_texture = texture
	return source
