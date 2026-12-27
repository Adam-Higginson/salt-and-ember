extends GameTestSuite
## Tests for the small living movements of the creature folk ([CreatureDetail], #1146),
## for swinging parts that came with bones of their own, and for which surfaces a
## [FurredStyle] dresses in fur.


func test_ears_sink_in_sorrow_and_prick_in_surprise() -> void:
	var sad: Vector2 = CreatureDetail.carriage({&"sorrow": 1.0})
	var startled: Vector2 = CreatureDetail.carriage({&"surprised": 1.0})
	var calm: Vector2 = CreatureDetail.carriage({&"sorrow": 0.0, &"joy": 0.0})

	assert_float(sad.x).is_greater(0.0)
	assert_float(sad.y).is_greater(0.0)
	assert_float(startled.x).is_less(0.0)
	assert_vector(calm).is_equal(Vector2.ZERO)


func test_a_high_chin_is_levelled_and_a_look_at_the_sky_is_kept() -> void:
	assert_float(CreatureDetail.chin_drop(Vector3(0.0, sin(deg_to_rad(6.0)), cos(deg_to_rad(6.0))))) \
			.is_equal_approx(6.0 + CreatureDetail.CHIN_REST, 0.01)
	assert_float(CreatureDetail.chin_drop(Vector3(0.0, -0.4, 1.0))).is_equal(0.0)
	assert_float(CreatureDetail.chin_drop(Vector3(0.0, 1.0, 1.0))).is_equal(0.0)


func test_only_a_body_with_ear_bones_is_brought_to_life() -> void:
	assert_bool(CreatureDetail.suits(_skeleton(["Head"]))).is_false()
	assert_bool(CreatureDetail.suits(_skeleton(["Head", "LeftEar", "RightEar"]))).is_true()


## The face is made after the body is wired, so ears that looked for it too soon never
## followed a feeling. The body needs the real art, so without it this passes by.
func test_the_ears_follow_the_face_from_the_first_time_somebody_is_dressed() -> void:
	var parts: CharacterParts = load("res://data/characters/cast/nell_otter.tres")
	assert_object(parts).is_not_null()
	if not ResourceLoader.exists(parts.whole):
		return
	var had_packs: bool = CharacterModel.packs_enabled
	CharacterModel.packs_enabled = true
	var model: CharacterModel = auto_free(CharacterModel.new())
	model.parts_override = parts
	add_child(model)
	CharacterModel.packs_enabled = had_packs

	var details: Array[Node] = model.find_children("*", "CreatureDetail", true, false)
	assert_int(details.size()).is_equal(1)
	if details.is_empty():
		return
	var detail: CreatureDetail = details[0]
	assert_object(detail.face).is_not_null()
	assert_object(detail.face).is_same(model.get_node_or_null("Face"))


func test_fur_without_its_maps_still_loads() -> void:
	var style: FurredStyle = FurredStyle.new()
	style.layers = 1
	style.maps = {&"head_coat": "res://assets/third_party/nobody/head_coat.png"}

	var coat: ShaderMaterial = style.make_material(_called("Fur head"))

	assert_bool(FurredStyle.is_fur(coat)).is_true()
	assert_that(coat.get_shader_parameter(&"coat_map")).is_null()


func test_a_scarf_swings_on_the_bones_it_was_made_with() -> void:
	var skeleton: Skeleton3D = _skeleton(["Head", "Scarf_0_0", "Scarf_0_1", "Scarf_0_2"])
	var end: HairChain = HairChain.new()
	end.bones_called = "Scarf_0_"
	var missing: HairChain = HairChain.new()
	missing.bones_called = "Scarf_1_"

	var bones: Array[PackedInt32Array] = HairRig.own_bones(skeleton, [end, missing])

	assert_array(Array(bones[0])).is_equal([1, 2, 3])
	assert_int(bones[1].size()).is_equal(0)
	assert_int(skeleton.get_bone_count()).is_equal(4)


func test_fur_grows_only_on_what_is_called_fur() -> void:
	var style: FurredStyle = FurredStyle.new()
	style.layers = 3

	var coat: ShaderMaterial = style.make_material(_called("Fur head"))
	var linen: ShaderMaterial = style.make_material(_called("Cloth scarf"))
	var plain: ShaderMaterial = style.make_material(_called("nell_cardigan"))

	var whisker: ShaderMaterial = style.make_material(_called("Whisker white"))

	assert_bool(FurredStyle.is_fur(coat)).is_true()
	# Drawn after the last layer of fur, or the fur would hide it.
	assert_int(whisker.render_priority).is_greater(style.layers)
	assert_int(_layers_on(coat)).is_equal(3)
	assert_bool(FurredStyle.is_fur(linen)).is_false()
	assert_int(_layers_on(linen)).is_equal(0)
	assert_object(plain.shader).is_same(CharacterStyle.SHADER)


func test_a_coat_thins_far_away_and_grows_back() -> void:
	var style: FurredStyle = FurredStyle.new()
	style.layers = 6
	var coat: ShaderMaterial = style.make_material(_called("Fur head"))
	var grown: Array[ShaderMaterial] = FurredStyle.layers_of(coat)

	FurredStyle.thin(coat, grown, 2)
	assert_int(_layers_on(coat)).is_equal(2)
	# The fur is as deep as it was, on fewer layers.
	var outermost: float = grown[1].get_shader_parameter(&"height")
	assert_float(outermost).is_equal_approx(1.0, 0.001)
	FurredStyle.thin(coat, grown, 0)
	assert_int(_layers_on(coat)).is_equal(0)
	FurredStyle.thin(coat, grown, 6)
	assert_int(_layers_on(coat)).is_equal(6)


func test_a_coat_is_whole_close_up_and_does_not_flicker_on_the_line() -> void:
	var line: Vector2 = CreatureDetail.COAT_SHARES[0]
	assert_float(CreatureDetail.coat_share(0.5, 0.0)).is_equal(line.y)
	assert_float(CreatureDetail.coat_share(1000.0, 1.0)).is_equal(0.0)
	var just_past: float = line.x * 1.05
	assert_float(CreatureDetail.coat_share(just_past, line.y)).is_equal(line.y)
	assert_float(CreatureDetail.coat_share(just_past, 0.0)).is_less(line.y)


func _layers_on(material: ShaderMaterial) -> int:
	var count: int = 0
	var next: Material = material.next_pass
	while next != null:
		count += 1
		next = next.next_pass
	return count


func _called(named: String) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = named
	return material


func _skeleton(names: Array[String]) -> Skeleton3D:
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	add_child(skeleton)
	for i: int in names.size():
		skeleton.add_bone(names[i])
		if i > 0:
			skeleton.set_bone_parent(i, 0)
	return skeleton


## Two settings in one slot are read as each other, with no error: a sleeve's end once
## became the light limit, and pressed all her fur flat.
func test_every_setting_of_a_creatures_surfaces_has_a_slot_of_its_own() -> void:
	var setting: RegEx = RegEx.create_from_string(
			"instance uniform \\w+ (\\w+)([^=;]*)")
	var slot: RegEx = RegEx.create_from_string("instance_index\\((\\d+)\\)")
	var taken: Dictionary[int, String] = {}
	for file: String in ["soft_paint.gdshaderinc", "fur_coat.gdshaderinc",
			"fur_shell.gdshader", "fur_coat.gdshader", "sewn_cloth.gdshader",
			"kind_eye.gdshader", "whisker.gdshader", "old_brass.gdshader"]:
		var code: String = FileAccess.get_file_as_string("res://shaders/" + file)
		assert_str(code).override_failure_message(file + " is missing").is_not_empty()
		for found: RegExMatch in setting.search_all(code):
			var given: RegExMatch = slot.search(found.get_string(2))
			assert_object(given).override_failure_message(
					"%s in %s needs an instance_index" % [found.get_string(1), file]).is_not_null()
			if given == null:
				continue
			var number: int = given.get_string(1).to_int()
			var called: String = found.get_string(1)
			if taken.has(number):
				assert_str(called).override_failure_message(
						"%s shares slot %d" % [called, number]).is_equal(taken[number])
			taken[number] = called
	assert_int(taken.size()).is_greater(1)
