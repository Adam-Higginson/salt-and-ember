extends GameTestSuite
## How much of the world is drawn (#714): the shadow levels scale each sun
## from how its scene made it, the small stones' shadows go off and on, and
## pieces are drawn out to a distance that grows with their size.


func after_test() -> void:
	GameSettings.restore_defaults()


func _sun(shadow: bool = true) -> DirectionalLight3D:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	auto_free(sun)
	sun.shadow_enabled = shadow
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	return sun


func test_a_sun_arriving_takes_the_shadow_level_and_high_reaches_as_far_as_it_was_made() -> void:
	GameSettings.set_shadow_level(1)
	var sun: DirectionalLight3D = _sun()
	assert_bool(sun.shadow_enabled).is_true()
	assert_float(sun.directional_shadow_max_distance).is_less(180.0)
	GameSettings.set_shadow_level(0)
	assert_bool(sun.shadow_enabled).is_true()
	assert_float(sun.directional_shadow_max_distance).is_equal_approx(180.0, 0.01)


func test_no_level_draws_a_suns_shadow_in_four_bands() -> void:
	var sun: DirectionalLight3D = _sun()
	for level: int in GameSettings.SHADOW_LEVELS.size():
		GameSettings.set_shadow_level(level)
		assert_int(sun.directional_shadow_mode).is_equal(
				DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)


func test_each_lower_level_reaches_no_further_and_the_last_is_off() -> void:
	var sun: DirectionalLight3D = _sun()
	var reach: float = INF
	var map: int = 1 << 30
	for level: int in GameSettings.SHADOW_LEVELS.size() - 1:
		GameSettings.set_shadow_level(level)
		assert_bool(sun.shadow_enabled).is_true()
		assert_float(sun.directional_shadow_max_distance).is_less_equal(reach)
		assert_int(PictureDetail.shadow_map()).is_less_equal(map)
		reach = sun.directional_shadow_max_distance
		map = PictureDetail.shadow_map()
	GameSettings.set_shadow_level(GameSettings.SHADOW_LEVELS.size() - 1)
	assert_bool(sun.shadow_enabled).is_false()
	assert_str(GameSettings.shadows_text()).is_equal("Shadows: Off")


func test_a_sun_made_without_a_shadow_never_gets_one() -> void:
	var sun: DirectionalLight3D = _sun(false)
	for level: int in GameSettings.SHADOW_LEVELS.size():
		GameSettings.set_shadow_level(level)
		assert_bool(sun.shadow_enabled).is_false()


# A lamp as a scene brings it: owned by the scene's root.
func _lamp(shadow: bool, in_scene: bool = true) -> OmniLight3D:
	var scene: Node3D = Node3D.new()
	auto_free(scene)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.shadow_enabled = shadow
	scene.add_child(lamp)
	if in_scene:
		lamp.owner = scene
	add_child(scene)
	return lamp


func test_a_lamps_shadow_goes_and_comes_back_and_it_is_known_to_have_one() -> void:
	var lamp: OmniLight3D = _lamp(true)
	var plain: OmniLight3D = _lamp(false)
	GameSettings.set_lamp_shadows(false)
	assert_bool(lamp.shadow_enabled).is_false()
	assert_bool(PictureDetail.made_with_shadow(lamp)).is_true()
	# One arriving later comes without it too.
	var later: OmniLight3D = _lamp(true)
	assert_bool(later.shadow_enabled).is_false()
	GameSettings.set_lamp_shadows(true)
	for mine: OmniLight3D in [lamp, later]:
		assert_bool(mine.shadow_enabled).is_true()
	assert_bool(plain.shadow_enabled).is_false()
	assert_bool(PictureDetail.made_with_shadow(plain)).is_false()


# A lamp beside another shadowed one costs the room twice over (#1060).
func test_a_second_shadow_is_drawn_only_on_high() -> void:
	var lamp: OmniLight3D = _lamp(true)
	lamp.add_to_group(PictureDetail.SECOND_SHADOW_GROUP)
	GameSettings.set_shadow_level(1)
	assert_bool(lamp.shadow_enabled).is_false()
	GameSettings.set_shadow_level(0)
	assert_bool(lamp.shadow_enabled).is_true()


func test_a_shadow_that_is_part_of_the_story_is_never_taken() -> void:
	var staged: OmniLight3D = _lamp(true, false)
	var kept: OmniLight3D = _lamp(true)
	kept.add_to_group(PictureDetail.KEEPS_SHADOW_GROUP)
	GameSettings.set_lamp_shadows(false)
	assert_bool(staged.shadow_enabled).is_true()
	assert_bool(kept.shadow_enabled).is_true()


func test_a_lantern_follows_the_setting_and_its_own_choice() -> void:
	GameSettings.set_lamp_shadows(false)
	var lanterns: Array[Lantern] = []
	for casts: bool in [true, false]:
		var lantern: Lantern = (load("res://scenes/prototype/props/lantern.tscn")
				as PackedScene).instantiate() as Lantern
		auto_free(lantern)
		lantern.casts_shadows = casts
		add_child(lantern)
		lanterns.append(lantern)
		assert_bool((lantern.get_node(^"Light") as Light3D).shadow_enabled).is_false()
	GameSettings.set_lamp_shadows(true)
	for lantern: Lantern in lanterns:
		assert_bool((lantern.get_node(^"Light") as Light3D).shadow_enabled) \
				.is_equal(lantern.casts_shadows)


func test_a_lantern_marked_to_keep_its_shadow_keeps_it() -> void:
	GameSettings.set_lamp_shadows(false)
	var lantern: Lantern = (load("res://scenes/prototype/props/lantern.tscn")
			as PackedScene).instantiate() as Lantern
	auto_free(lantern)
	lantern.add_to_group(PictureDetail.KEEPS_SHADOW_GROUP)
	add_child(lantern)
	assert_bool((lantern.get_node(^"Light") as Light3D).shadow_enabled).is_true()


func test_high_draws_the_shadow_map_the_project_set() -> void:
	var made: int = ProjectSettings.get_setting(
			"rendering/lights_and_shadows/directional_shadow/size")
	assert_int(PictureDetail.shadow_map()).is_equal(made)


func test_the_small_stones_shadows_go_off_and_come_back() -> void:
	var stone: MultiMeshInstance3D = MultiMeshInstance3D.new()
	auto_free(stone)
	stone.add_to_group(PictureDetail.SMALL_STONES_GROUP)
	add_child(stone)
	GameSettings.toggle_stone_shadows()
	assert_int(stone.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_str(GameSettings.stone_shadows_text()).is_equal("Pebble shadows: Off")
	GameSettings.toggle_stone_shadows()
	assert_int(stone.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_a_piece_is_drawn_further_the_bigger_it_is_and_the_farther_the_setting() -> void:
	var previous: float = INF
	for level: int in GameSettings.DRAW_DISTANCES.size():
		GameSettings.set_draw_distance(level)
		assert_float(PictureDetail.reach(1.0)).is_greater(0.0)
		assert_float(PictureDetail.reach(1.0)).is_less_equal(previous)
		assert_float(PictureDetail.reach(10.0)).is_greater(PictureDetail.reach(1.0))
		previous = PictureDetail.reach(1.0)



# A batch of stones [param wide] metres across (or [param sides], when given).
func _batch(wide: float, sides: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var batch: MeshInstance3D = MeshInstance3D.new()
	auto_free(batch)
	var box: BoxMesh = BoxMesh.new()
	box.size = sides if sides != Vector3.ZERO else Vector3(wide, 0.2, 2.0)
	batch.mesh = box
	add_child(batch)
	return batch


func test_small_stones_go_before_big_ones_and_never_from_under_your_feet() -> void:
	var pebbles: MeshInstance3D = _batch(20.0)
	var slabs: MeshInstance3D = _batch(20.0)
	PictureDetail.draw_stones(pebbles, StoneMesh.size_of(StoneMesh.PEBBLE))
	PictureDetail.draw_stones(slabs, StoneMesh.size_of(StoneMesh.SLAB))
	for level: int in GameSettings.DRAW_DISTANCES.size():
		GameSettings.set_draw_distance(level)
		assert_float(pebbles.visibility_range_end).is_less(slabs.visibility_range_end)
		# Measured from the batch's middle, so it reaches past its far end.
		assert_float(pebbles.visibility_range_end).is_greater(10.0)


func test_a_nearer_draw_distance_draws_the_stones_nearer_at_once() -> void:
	var pebbles: MeshInstance3D = _batch(4.0)
	PictureDetail.draw_stones(pebbles, StoneMesh.size_of(StoneMesh.PEBBLE))
	var far: float = pebbles.visibility_range_end
	GameSettings.set_draw_distance(GameSettings.DRAW_DISTANCES.size() - 1)
	assert_float(pebbles.visibility_range_end).is_less(far)
	GameSettings.set_draw_distance(0)
	assert_float(pebbles.visibility_range_end).is_equal_approx(far, 0.01)


func test_a_long_climbing_path_is_drawn_fully_wherever_you_stand_on_it() -> void:
	# A path climbing a hill on the diagonal: its far corner is farther from the
	# batch's middle than any one side.
	var climb: Vector3 = Vector3(50.0, 40.0, 40.0)
	var path: MeshInstance3D = _batch(0.0, climb)
	PictureDetail.draw_stones(path, StoneMesh.size_of(StoneMesh.PEBBLE))
	for level: int in GameSettings.DRAW_DISTANCES.size():
		GameSettings.set_draw_distance(level)
		# Standing on its last stone, the whole batch is still drawn, unfaded.
		var fades_from: float = path.visibility_range_end - path.visibility_range_end_margin
		assert_float(fades_from).is_greater_equal(climb.length() * 0.5)
