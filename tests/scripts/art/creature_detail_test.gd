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


func test_only_a_body_with_ear_bones_is_brought_to_life() -> void:
	assert_bool(CreatureDetail.suits(_skeleton(["Head"]))).is_false()
	assert_bool(CreatureDetail.suits(_skeleton(["Head", "LeftEar", "RightEar"]))).is_true()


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

	assert_bool(FurredStyle.is_fur(coat)).is_true()
	assert_int(_layers_on(coat)).is_equal(3)
	assert_bool(FurredStyle.is_fur(linen)).is_false()
	assert_int(_layers_on(linen)).is_equal(0)
	assert_object(plain.shader).is_same(CharacterStyle.SHADER)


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
