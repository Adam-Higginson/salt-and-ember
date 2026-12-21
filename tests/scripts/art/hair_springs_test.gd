extends GameTestSuite
## Tests for swinging the hair chains ([HairSprings], #710): one spring per
## lock that can bend, the skull to swing round, and the hair only feeling
## part of the character's travel, put back at rest after a jump instead of
## whipped across it.

const HEAD: int = 0


func test_every_lock_that_can_bend_gets_a_spring_and_the_skull_is_in_the_way() -> void:
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2, 3]),
			PackedInt32Array([4]), PackedInt32Array([5, 6])])

	# The one-joint lock has nothing to bend, so it's left out.
	assert_int(springs.setting_count).is_equal(2)
	assert_int(springs.get_root_bone(0)).is_equal(1)
	assert_int(springs.get_end_bone(0)).is_equal(3)
	assert_int(springs.get_root_bone(1)).is_equal(5)
	var skull: SpringBoneCollisionSphere3D = springs.get_node("Skull") as SpringBoneCollisionSphere3D
	assert_int(skull.bone).is_equal(HEAD)
	assert_float(skull.radius).is_equal_approx(0.08, 0.0001)


func test_the_hair_feels_only_part_of_the_characters_travel() -> void:
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])])
	var skeleton: Skeleton3D = springs.get_parent() as Skeleton3D
	var frame: Node3D = springs.get_node("Frame") as Node3D
	springs._process(1.0 / 60.0)

	skeleton.global_position = Vector3(0.1, 0.0, 0.0)
	springs._process(1.0 / 60.0)

	assert_float(frame.global_position.x).is_equal_approx(0.1 * (1.0 - springs.momentum), 0.0001)


func test_after_a_jump_the_hair_starts_again_where_the_character_now_is() -> void:
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])])
	var skeleton: Skeleton3D = springs.get_parent() as Skeleton3D
	var frame: Node3D = springs.get_node("Frame") as Node3D
	springs._process(1.0 / 60.0)

	skeleton.global_position = Vector3(5.0, 0.0, 2.0)
	springs._process(1.0 / 60.0)

	assert_vector(frame.global_position).is_equal_approx(Vector3(5.0, 0.0, 2.0), Vector3.ONE * 0.0001)


func test_settled_the_hair_starts_again_even_after_a_small_move() -> void:
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])])
	var skeleton: Skeleton3D = springs.get_parent() as Skeleton3D
	var frame: Node3D = springs.get_node("Frame") as Node3D
	springs._process(1.0 / 60.0)

	skeleton.global_position = Vector3(0.2, 0.0, 0.0)
	springs.settle()
	springs._process(1.0 / 60.0)

	assert_vector(frame.global_position).is_equal_approx(Vector3(0.2, 0.0, 0.0), Vector3.ONE * 0.0001)


# A skeleton in the tree, freed after the test, with a head and seven hair bones under it, and
# springs set up on the chains [param bones].
func _new_springs(bones: Array[PackedInt32Array]) -> HairSprings:
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.add_bone("Head")
	for b: int in 7:
		skeleton.add_bone("Hair_%d" % b)
		skeleton.set_bone_parent(b + 1, HEAD if b == 0 else b)
		skeleton.set_bone_rest(b + 1, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.03, 0.0)))
	skeleton.reset_bone_poses()
	auto_free(skeleton)
	add_child(skeleton)
	var springs: HairSprings = HairSprings.new()
	skeleton.add_child(springs)
	# The tests step it themselves, a frame at a time.
	springs.set_process(false)
	var chains: Array[HairChain] = []
	for chain_bones: PackedInt32Array in bones:
		var chain: HairChain = HairChain.new()
		chain.joints = chain_bones.size()
		chains.append(chain)
	springs.configure(chains, bones, HEAD, Vector3(0.0, 0.1, 0.0), 0.08)
	return springs
