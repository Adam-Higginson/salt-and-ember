extends GameTestSuite
## Tests for giving a whole character's hair bones to swing on ([HairRig],
## #710): the bones sit where the head puts the hair, so nothing moves until
## the springs swing it; the hair is handed over smoothly, more the further it
## hangs from the scalp; and nothing but the head's hair is touched.
##
## The body is a made-up one (the real models aren't in the repo): a chest
## bind and a head bind, a skull ball, and points placed round them.

const CHEST: int = 0
const HEAD: int = 1
const SKULL_CENTRE: Vector3 = Vector3(0.0, 1.25, 0.0)
const SKULL_RADIUS: float = 0.08
## The head's bind: the head bone stands at 1.15 m, so its bind takes that off.
const HEAD_BIND: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, -1.15, 0.0))


func test_the_bones_hang_from_the_head_root_first_and_are_reused() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var chains: Array[HairChain] = [_side_lock()]

	var bones: Array[PackedInt32Array] = HairRig.add_bones(skeleton, HEAD, HEAD_BIND, chains)
	var count: int = skeleton.get_bone_count()
	var again: Array[PackedInt32Array] = HairRig.add_bones(skeleton, HEAD, HEAD_BIND, chains)

	assert_int(bones[0].size()).is_equal(chains[0].joints)
	assert_int(skeleton.get_bone_parent(bones[0][0])).is_equal(HEAD)
	for j: int in range(1, bones[0].size()):
		assert_int(skeleton.get_bone_parent(bones[0][j])).is_equal(bones[0][j - 1])
	assert_int(skeleton.get_bone_count()).is_equal(count)
	assert_array(Array(again[0])).is_equal(Array(bones[0]))
	skeleton.free()


func test_at_rest_a_handed_over_point_sits_where_the_head_put_it() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var chains: Array[HairChain] = [_side_lock()]
	var bones: Array[PackedInt32Array] = HairRig.add_bones(skeleton, HEAD, HEAD_BIND, chains)
	var skin: Skin = HairRig.extend_skin(_skin(), HEAD_BIND, chains)
	var point: Vector3 = Vector3(0.11, 1.17, 0.01)
	var by_head: Vector3 = skeleton.get_bone_global_rest(HEAD) * HEAD_BIND * point

	for j: int in bones[0].size():
		var bind: int = HairRig.find_bind(skin, HairRig.bone_name(0, j))
		var by_hair: Vector3 = skeleton.get_bone_global_rest(bones[0][j]) \
				* skin.get_bind_pose(bind) * point
		assert_vector(by_hair).is_equal_approx(by_head, Vector3.ONE * 0.0001)
	skeleton.free()


func test_every_point_still_has_all_its_weight_on_bones_the_skin_has() -> void:
	var chains: Array[HairChain] = [_side_lock(), _side_lock(0.01)]
	var skin: Skin = HairRig.extend_skin(_skin(), HEAD_BIND, chains)

	var made: ArrayMesh = HairRig.reweight(_body(), 2, chains, HEAD, SKULL_CENTRE, SKULL_RADIUS)

	var arrays: Array = made.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for v: int in bones.size() / HairRig.WEIGHTS_PER_POINT:
		var total: float = 0.0
		for k: int in HairRig.WEIGHTS_PER_POINT:
			var w: float = weights[v * HairRig.WEIGHTS_PER_POINT + k]
			assert_float(w).is_greater_equal(0.0)
			if w > 0.0:
				assert_int(bones[v * HairRig.WEIGHTS_PER_POINT + k]).is_less(skin.get_bind_count())
			total += w
		assert_float(total).is_equal_approx(1.0, 0.0001)


func test_only_hanging_hair_in_a_locks_reach_is_handed_over() -> void:
	var chains: Array[HairChain] = [_side_lock()]

	var made: ArrayMesh = HairRig.reweight(_body(), 2, chains, HEAD, SKULL_CENTRE, SKULL_RADIUS)

	# The points of _body(), in order: hanging in the lock, on the scalp
	# inside it, on the head far from it, and on the chest inside it.
	assert_float(_on_hair(made, 0)).is_greater(0.9)
	assert_float(_on_hair(made, 1)).is_equal(0.0)
	assert_float(_on_hair(made, 2)).is_equal(0.0)
	assert_float(_on_hair(made, 3)).is_equal(0.0)


func test_the_hand_over_fades_so_a_strand_bends_rather_than_tears() -> void:
	var chain: HairChain = _side_lock()
	# Walk out from the skull's centre through the lock, and across its edge.
	var steps: int = 400
	var largest: float = 0.0
	var starts: Array[Vector3] = [SKULL_CENTRE, Vector3(0.11, 1.17, -0.08)]
	var ends: Array[Vector3] = [Vector3(0.11, 1.12, 0.0), Vector3(0.11, 1.17, 0.08)]
	for line: int in starts.size():
		var last: float = HairRig.share_of(chain, starts[line], SKULL_CENTRE, SKULL_RADIUS).x
		for s: int in range(1, steps + 1):
			var at: Vector3 = starts[line].lerp(ends[line], float(s) / float(steps))
			var share: float = HairRig.share_of(chain, at, SKULL_CENTRE, SKULL_RADIUS).x
			largest = maxf(largest, absf(share - last))
			last = share
	# A sudden edge would jump by up to 1 in one step.
	assert_float(largest).is_less(0.05)


func test_the_moving_face_keeps_its_shapes() -> void:
	var body: ArrayMesh = _body(true)

	var made: ArrayMesh = HairRig.reweight(body, 2, [_side_lock()], HEAD, SKULL_CENTRE, SKULL_RADIUS)

	assert_int(made.get_blend_shape_count()).is_equal(1)
	assert_str(String(made.get_blend_shape_name(0))).is_equal("Smile")


func test_every_cast_files_hair_chains_can_swing() -> void:
	var folder: String = "res://data/characters/cast/"
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".tres"):
			continue
		var parts: CharacterParts = load(folder + file) as CharacterParts
		if parts == null:
			continue
		for chain: HairChain in parts.hair_chains:
			# What was made with bones of its own has no line to put any along.
			if not chain.bones_called.is_empty():
				continue
			assert_int(chain.joints).override_failure_message(
					"%s: a lock needs two joints to swing" % file).is_greater_equal(2)
			assert_float(chain.from.distance_to(chain.to)).override_failure_message(
					"%s: a lock with no length" % file).is_greater(0.01)
			assert_float(chain.reach).is_greater(0.0)


# A lock hanging from the side of the head, from above the ear down past the
# jaw; [param shift] moves it forwards.
func _side_lock(shift: float = 0.0) -> HairChain:
	var chain: HairChain = HairChain.new()
	chain.from = Vector3(0.09, 1.28, shift)
	chain.to = Vector3(0.11, 1.12, shift)
	chain.joints = 3
	chain.reach = 0.05
	chain.hang = 0.03
	return chain


func _new_skeleton() -> Skeleton3D:
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.add_bone("Chest")
	skeleton.set_bone_rest(CHEST, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)))
	skeleton.add_bone("Head")
	skeleton.set_bone_parent(HEAD, CHEST)
	skeleton.set_bone_rest(HEAD, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)))
	skeleton.reset_bone_poses()
	return skeleton


func _skin() -> Skin:
	var skin: Skin = Skin.new()
	skin.add_named_bind("Chest", Transform3D(Basis.IDENTITY, Vector3(0.0, -0.9, 0.0)))
	skin.add_named_bind("Head", HEAD_BIND)
	return skin


# Four points: hanging in the lock's reach well clear of the scalp, on the
# scalp inside the reach, on the head far from the lock, and on the chest in
# the lock's reach (a scarf). With [param shaped], a face shape too.
func _body(shaped: bool = false) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array([Vector3(0.11, 1.14, 0.0),
			Vector3(0.075, 1.25, 0.0), Vector3(-0.1, 1.2, 0.0), Vector3(0.11, 1.13, 0.0)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	for v: int in points.size():
		bones.append_array([CHEST if v == 3 else HEAD, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 2, 3])
	var body: ArrayMesh = ArrayMesh.new()
	var shapes: Array = []
	if shaped:
		body.add_blend_shape("Smile")
		var shape: Array = []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = points
		shapes.append(shape)
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return body


# How much of point [param index] the hair bones (binds from 2 on) move.
func _on_hair(mesh: ArrayMesh, index: int) -> float:
	var arrays: Array = mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var on: float = 0.0
	for k: int in HairRig.WEIGHTS_PER_POINT:
		if bones[index * HairRig.WEIGHTS_PER_POINT + k] >= 2:
			on += weights[index * HairRig.WEIGHTS_PER_POINT + k]
	return on


func test_characters_of_one_model_share_its_hair_only_while_somebody_wears_it() -> void:
	var made: Array[int] = [0]
	var make: Callable = func() -> ArrayMesh:
		made[0] += 1
		return ArrayMesh.new()
	var first: ArrayMesh = CharacterModel._shared_hair([-1, "test"], make)
	# Compared here, not by the assertion, which would keep hold of the mesh.
	assert_bool(CharacterModel._shared_hair([-1, "test"], make) == first).is_true()
	assert_bool(CharacterModel._shared_hair([-2, "test"], make) == first).is_false()
	assert_int(made[0]).is_equal(2)
	first = null
	CharacterModel._shared_hair([-1, "test"], make)
	assert_int(made[0]).is_equal(3)
