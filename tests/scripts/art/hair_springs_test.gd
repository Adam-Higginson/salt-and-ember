extends GameTestSuite
## Tests for swinging the hair chains ([HairSprings], #710): one spring per
## lock that can bend, the skull to swing round, and the hair only feeling
## part of the character's travel, put back at rest after a jump instead of
## whipped across it; and each lock blowing in the wind in gusts of its own,
## and out of it under a roof.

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


func after_test() -> void:
	WindModel.reset_shared()


func test_each_lock_leans_downwind_and_still_droops() -> void:
	WindModel.shared = WindModel.new()
	WindModel.shared.base_angle = 0.0
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2]), PackedInt32Array([3, 4])], 0.1)
	springs._process(1.0 / 60.0)

	# The wind goes in lock by lock, not as one shared push.
	assert_vector(springs.external_force).is_equal(Vector3.ZERO)
	var downwind: Vector3 = WindModel.shared.direction3()
	for s: int in springs.setting_count:
		var lean: Vector3 = springs.get_gravity_direction(s)
		assert_float(lean.dot(downwind)).is_greater(0.0)
		assert_float(lean.y).is_less(0.0)


func test_neighbouring_locks_gust_out_of_step() -> void:
	var amount: float = 0.9
	var widest: float = 0.0
	var totals: Array[float] = [0.0, 0.0]
	var samples: int = 6000
	for i: int in samples:
		var at: float = float(i) / 60.0
		var first: float = HairSprings.gust(at, 0, amount)
		var second: float = HairSprings.gust(at, 1, amount)
		widest = maxf(widest, absf(first - second))
		totals[0] += first
		totals[1] += second
		for gust: float in [first, second]:
			assert_float(gust).is_between(1.0 - amount, 1.0 + amount)

	# Neighbours aren't in step, but each feels the wind's own push on average.
	assert_float(widest).is_greater(amount * 0.5)
	assert_float(totals[0] / samples).is_equal_approx(1.0, 0.05)
	assert_float(totals[1] / samples).is_equal_approx(1.0, 0.05)


func test_with_no_weather_the_hair_only_droops() -> void:
	WindModel.shared = null
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])], 0.1)
	springs._process(1.0 / 60.0)

	assert_vector(springs.get_gravity_direction(0)).is_equal_approx(Vector3.DOWN, Vector3.ONE * 0.0001)
	assert_float(springs.get_gravity(0)).is_equal_approx(0.1, 0.0001)


func test_a_gale_tosses_the_hair_less_than_it_blows() -> void:
	var usual: float = WindModel.DEFAULT_STRENGTH

	assert_float(HairSprings.felt(usual * 0.5)).is_equal_approx(usual * 0.5, 0.0001)
	assert_float(HairSprings.felt(usual)).is_equal_approx(usual, 0.0001)
	# Stronger still blows harder, just not as much harder.
	assert_float(HairSprings.felt(usual * 2.0)).is_between(usual, usual * 2.0)
	assert_float(HairSprings.felt(usual * 3.0)).is_greater(HairSprings.felt(usual * 2.0))
	assert_float(HairSprings.felt(usual * 3.0)).is_less(usual * 3.0)


func test_under_a_roof_the_wind_eases_away_and_comes_back_outside() -> void:
	WindModel.shared = WindModel.new()
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])])
	var skeleton: Skeleton3D = springs.get_parent() as Skeleton3D
	_new_roof(Vector3(0.5, 0.0, 0.0))
	springs._process(1.0 / 60.0)
	assert_float(springs.get_gravity(0)).is_greater(0.0)

	# A step in under the roof: the wind goes, but not all at once.
	skeleton.global_position = Vector3(0.5, 0.0, 0.0)
	springs._process(1.0 / 60.0)
	assert_float(springs.get_gravity(0)).is_greater(0.0)
	for i: int in ceili(HairSprings.SHELTER_SECONDS * 60.0):
		springs._process(1.0 / 60.0)
	assert_float(springs.get_gravity(0)).is_equal_approx(0.0, 0.0001)

	skeleton.global_position = Vector3(0.0, 0.0, 0.0)
	for i: int in 10:
		springs._process(1.0 / 60.0)
	assert_float(springs.get_gravity(0)).is_greater(0.0)


func test_put_straight_into_a_room_the_hair_is_out_of_the_wind_at_once() -> void:
	WindModel.shared = WindModel.new()
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])])
	var skeleton: Skeleton3D = springs.get_parent() as Skeleton3D
	_new_roof(Vector3(0.0, 300.0, 0.0))
	springs._process(1.0 / 60.0)

	skeleton.global_position = Vector3(0.0, 300.0, 0.0)
	springs._process(1.0 / 60.0)

	assert_bool(springs.sheltered()).is_true()
	assert_float(springs.get_gravity(0)).is_equal_approx(0.0, 0.0001)


func test_under_a_roof_the_shaders_own_breeze_is_stilled_too() -> void:
	WindModel.shared = WindModel.new()
	var springs: HairSprings = _new_springs([PackedInt32Array([1, 2])])
	var skeleton: Skeleton3D = springs.get_parent() as Skeleton3D
	var mesh: MeshInstance3D = MeshInstance3D.new()
	skeleton.add_child(mesh)
	mesh.set_instance_shader_parameter(&"surface", Vector4(0.2, 0.5, 0.0, 0.0))
	_new_roof(Vector3(0.0, 300.0, 0.0))
	springs._process(1.0 / 60.0)

	skeleton.global_position = Vector3(0.0, 300.0, 0.0)
	springs._process(1.0 / 60.0)

	# The third number is how far the hair is out of the wind; the others are left.
	var surface: Vector4 = mesh.get_instance_shader_parameter(&"surface")
	assert_vector(surface).is_equal_approx(Vector4(0.2, 0.5, 1.0, 0.0), Vector4.ONE * 0.001)


# A roof in the tree, freed after the test, a little over a metre across at
# [param at], round where a skull at a skeleton standing there would be.
func _new_roof(at: Vector3) -> ShelterZone:
	var zone: ShelterZone = ShelterZone.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.6, 1.0, 0.6)
	shape.shape = box
	zone.add_child(shape)
	auto_free(zone)
	add_child(zone)
	zone.global_position = at
	return zone


# A skeleton in the tree, freed after the test, with a head and seven hair bones under it, and
# springs set up on the chains [param bones], each drooping by [param droop].
func _new_springs(bones: Array[PackedInt32Array], droop: float = 0.0) -> HairSprings:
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
		chain.gravity = droop
		chains.append(chain)
	springs.configure(chains, bones, HEAD, Vector3(0.0, 0.1, 0.0), 0.08)
	return springs
