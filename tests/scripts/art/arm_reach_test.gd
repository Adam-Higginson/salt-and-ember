extends GameTestSuite
## Tests for lifting one arm towards a point: the upper arm and then the
## forearm turn so the hand lies on the line to the target, part-way if
## asked, and nothing else in the body moves. And the hand closing: each
## finger and thumb joint bends, as far as the grip asks.
##
## The skeleton here is a small made-up one with the characters' arm bones,
## hanging straight down at rest.

const NEAR: Vector3 = Vector3(0.01, 0.01, 0.01)


func test_coat_clearance_follows_the_turning_chest_without_stretching_the_arm() -> void:
	var rig: Skeleton3D = _new_skeleton()
	var reach: ArmReach = ArmReach.new()
	reach.sleeve_clearance = 30.0
	reach.chest_bone = &"spine_03"
	rig.add_child(reach)
	for angle: float in [0.0, 1.5, -2.8]:
		var turn: Basis = Basis(Vector3.UP, angle)
		rig.reset_bone_poses()
		rig.set_bone_pose_rotation(0, turn.get_rotation_quaternion())
		reach._process_modification()
		var arm: Vector3 = _joint(rig, "lowerarm_l") - _joint(rig, "upperarm_l")
		assert_float(arm.length()).is_equal_approx(0.3, 0.001)
		assert_float(arm.dot(-turn.x)).is_equal_approx(0.15, 0.001)


func test_the_arm_swings_to_point_at_the_target() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var target: Vector3 = Vector3(-2.0, 1.5, 0.0)

	ArmReach.aim(skeleton, &"upperarm_l", &"lowerarm_l", target, 1.0)
	ArmReach.aim(skeleton, &"lowerarm_l", &"hand_l", target, 1.0)

	# Shoulder, elbow and wrist now lie along the line to the target.
	var shoulder: Vector3 = _joint(skeleton, "upperarm_l")
	var towards: Vector3 = (target - shoulder).normalized()
	assert_vector((_joint(skeleton, "lowerarm_l") - shoulder).normalized()) \
			.is_equal_approx(towards, NEAR)
	assert_vector((_joint(skeleton, "hand_l") - shoulder).normalized()) \
			.is_equal_approx(towards, NEAR)
	# And it's still the same arm: nothing has stretched.
	assert_float(_joint(skeleton, "hand_l").distance_to(shoulder)).is_equal_approx(0.55, 0.001)


func test_asked_for_half_it_goes_half_way() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var shoulder: Vector3 = _joint(skeleton, "upperarm_l")
	# Straight out to the side: a quarter turn from hanging straight down.
	var target: Vector3 = shoulder + Vector3(-1.0, 0.0, 0.0)

	ArmReach.aim(skeleton, &"upperarm_l", &"lowerarm_l", target, 0.5)

	var arm: Vector3 = (_joint(skeleton, "lowerarm_l") - shoulder).normalized()
	assert_float(arm.angle_to(Vector3.DOWN)).is_equal_approx(PI * 0.25, 0.01)


func test_asked_for_nothing_the_arm_stays_where_the_animation_put_it() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var before: Vector3 = _joint(skeleton, "hand_l")

	ArmReach.aim(skeleton, &"upperarm_l", &"lowerarm_l", Vector3(-2, 2, 1), 0.0)

	assert_vector(_joint(skeleton, "hand_l")).is_equal_approx(before, NEAR)


func test_only_the_arm_moves() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var chest: Vector3 = _joint(skeleton, "spine_03")
	var other_hand: Vector3 = _joint(skeleton, "hand_r")

	ArmReach.aim(skeleton, &"upperarm_l", &"lowerarm_l", Vector3(-2, 2, 1), 1.0)
	ArmReach.aim(skeleton, &"lowerarm_l", &"hand_l", Vector3(-2, 2, 1), 1.0)

	assert_vector(_joint(skeleton, "spine_03")).is_equal_approx(chest, NEAR)
	assert_vector(_joint(skeleton, "hand_r")).is_equal_approx(other_hand, NEAR)
	assert_vector(_joint(skeleton, "upperarm_l")).is_equal_approx(Vector3(-0.2, 1.4, 0), NEAR)


func test_a_bone_that_isnt_there_is_left_alone() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var before: Vector3 = _joint(skeleton, "hand_l")

	ArmReach.aim(skeleton, &"tail", &"hand_l", Vector3(-2, 2, 1), 1.0)
	ArmReach.aim(skeleton, &"upperarm_l", &"wing", Vector3(-2, 2, 1), 1.0)

	assert_vector(_joint(skeleton, "hand_l")).is_equal_approx(before, NEAR)


func test_it_knows_how_far_the_arm_can_reach() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var reach: ArmReach = ArmReach.new()
	skeleton.add_child(reach)

	assert_float(reach.arm_length(skeleton)).is_equal_approx(0.55, 0.001)


func test_as_part_of_a_skeleton_it_lifts_the_arm_each_frame() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var reach: ArmReach = ArmReach.new()
	skeleton.add_child(reach)
	var shoulder: Vector3 = _joint(skeleton, "upperarm_l")
	reach.target = skeleton.to_global(shoulder + Vector3(-1.0, 1.0, 0.0))
	reach.amount = 1.0
	# The skeleton says when it has finished posing itself for the frame,
	# modifiers and all: that's the moment to look.
	var seen: Array[Vector3] = []
	skeleton.skeleton_updated.connect(func() -> void:
		seen.append((_joint(skeleton, "hand_l") - shoulder).normalized()))

	# Anything that moves a bone makes the skeleton pose itself again.
	skeleton.set_bone_pose_position(0, Vector3(0, 1.4, 0.0001))
	await get_tree().process_frame
	await get_tree().process_frame

	assert_bool(seen.is_empty()).is_false()
	assert_vector(seen[0]).is_equal_approx(Vector3(-1.0, 1.0, 0.0).normalized(),
			Vector3(0.02, 0.02, 0.02))


func test_the_wrist_straightens_in_line_with_the_arm() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton)
	# The animation has the hand hanging limp at the wrist.
	var wrist: int = skeleton.find_bone("hand_l")
	skeleton.set_bone_pose_rotation(wrist, Quaternion(Vector3.RIGHT, 1.2))
	var target: Vector3 = Vector3(-2.0, 1.5, 0.0)

	ArmReach.aim(skeleton, &"upperarm_l", &"lowerarm_l", target, 1.0)
	ArmReach.aim(skeleton, &"lowerarm_l", &"hand_l", target, 1.0)
	ArmReach.aim(skeleton, &"hand_l", &"middle_01_l", target, 1.0)

	var forearm: Vector3 = (_joint(skeleton, "hand_l") - _joint(skeleton, "lowerarm_l")).normalized()
	var hand: Vector3 = (_joint(skeleton, "middle_01_l") - _joint(skeleton, "hand_l")).normalized()
	assert_float(hand.angle_to(forearm)).is_less(0.02)


func test_a_grip_bends_every_finger_and_thumb_joint() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton)
	var open: Dictionary = {}
	for bone: String in ["index_01_l", "middle_02_l", "pinky_03_l", "thumb_02_l"]:
		open[bone] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))

	ArmReach.close_hand(skeleton, "_l", 0.6, 0.4)

	for bone: String in open:
		var now: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
		var expected: float = 0.4 if bone.begins_with("thumb") else 0.6
		var before: Quaternion = open[bone]
		assert_float(before.angle_to(now)).override_failure_message(bone).is_equal_approx(expected, 0.001)
	# The other hand is left as it was.
	var other: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone("index_01_r"))
	assert_float(other.angle_to(Quaternion.IDENTITY)).is_equal_approx(0.0, 0.001)


func test_with_no_grip_the_fingers_stay_as_the_animation_has_them() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton)

	ArmReach.close_hand(skeleton, "_l", 0.0, 0.0)

	var index: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone("index_01_l"))
	assert_float(index.angle_to(Quaternion.IDENTITY)).is_equal_approx(0.0, 0.001)


func test_a_grip_finds_fingers_by_the_names_the_skeleton_gives_them() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton, CharacterModel.PROFILE_FINGERS)

	ArmReach.close_hand(skeleton, "_l", 0.6, 0.4, Vector3.RIGHT, Vector3.RIGHT,
			CharacterModel.PROFILE_FINGERS)

	for bone: String in ["LeftIndexProximal", "LeftMiddleIntermediate", "LeftLittleDistal"]:
		var turned: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
		assert_float(turned.angle_to(Quaternion.IDENTITY)).override_failure_message(bone) \
				.is_equal_approx(0.6, 0.001)
		# About the axis it was given.
		assert_vector(turned.get_axis()).is_equal_approx(Vector3.RIGHT, NEAR)
	var thumb: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone("LeftThumbProximal"))
	assert_float(thumb.angle_to(Quaternion.IDENTITY)).is_equal_approx(0.4, 0.001)
	var other: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone("RightIndexProximal"))
	assert_float(other.angle_to(Quaternion.IDENTITY)).is_equal_approx(0.0, 0.001)


func test_a_handle_grip_does_not_stack_on_partly_closed_fingers() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton, CharacterModel.PROFILE_FINGERS)
	var arm: ArmReach = ArmReach.new()
	skeleton.add_child(arm)
	var middle: int = skeleton.find_bone("LeftMiddleIntermediate")
	var tip: int = skeleton.find_bone("LeftMiddleDistal")
	var other: int = skeleton.find_bone("RightMiddleIntermediate")
	skeleton.set_bone_pose_rotation(middle, Quaternion(Vector3.RIGHT, 1.2))
	arm.shape_hand(skeleton, &"pan", 0.016)
	arm._process_modification()
	var first: Quaternion = skeleton.get_bone_pose_rotation(middle)
	arm.shape_hand(skeleton, &"pan", 0.016)
	arm._process_modification()
	assert_float(first.angle_to(skeleton.get_bone_pose_rotation(middle))).is_less(0.001)
	assert_float(first.angle_to(Quaternion.IDENTITY)).is_less(PI / 2.0)
	assert_float(skeleton.get_bone_pose_rotation(tip).angle_to(Quaternion.IDENTITY)) \
			.is_less(first.angle_to(Quaternion.IDENTITY))
	assert_float(skeleton.get_bone_pose_rotation(other).angle_to(Quaternion.IDENTITY)) \
			.is_less(0.001)


func test_tool_switch_blends_then_releases_for_an_authored_gesture() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton, CharacterModel.PROFILE_FINGERS)
	var arm: ArmReach = ArmReach.new()
	skeleton.add_child(arm)
	var joint: int = skeleton.find_bone("RightIndexProximal")
	arm.shape_hand(skeleton, &"rest_Right", 0.016)
	arm._process_modification()
	var start: Quaternion = skeleton.get_bone_pose_rotation(joint)
	arm.shape_hand(skeleton, &"knife", 0.016)
	arm._process_modification()
	var partial: float = start.angle_to(skeleton.get_bone_pose_rotation(joint))
	arm.shape_hand(skeleton, &"knife", 0.5)
	arm._process_modification()
	assert_float(partial).is_greater(0.01)
	assert_float(partial).is_less(start.angle_to(skeleton.get_bone_pose_rotation(joint)))
	arm.shape_hand(skeleton, &"", 0.016)
	skeleton.reset_bone_poses()
	arm._process_modification()
	assert_float(skeleton.get_bone_pose_rotation(joint).angle_to(Quaternion.IDENTITY)).is_less(0.001)


func test_a_relaxed_hand_leaves_fingers_the_animation_has_moved() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton)
	var moved: int = skeleton.find_bone("middle_02_l")
	skeleton.set_bone_pose_rotation(moved, Quaternion(Vector3.FORWARD, 1.0))

	ArmReach.close_hand(skeleton, "_l", 0.1, 0.1, Vector3.FORWARD, Vector3.FORWARD, {}, true)

	var index: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone("index_01_l"))
	assert_float(index.angle_to(Quaternion.IDENTITY)).is_equal_approx(0.1, 0.001)
	assert_float(skeleton.get_bone_pose_rotation(moved).angle_to(Quaternion.IDENTITY)) \
			.is_equal_approx(1.0, 0.001)


func test_a_finger_eased_from_behind_closes_without_a_jump() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	_add_fingers(skeleton)
	var joint: int = skeleton.find_bone("index_01_l")
	var eased: Dictionary[int, bool] = {joint: true}
	var shown: Array[Quaternion] = []
	# Bent back past rest, coming home a little at a time.
	for step: int in 41:
		skeleton.set_bone_pose_rotation(joint, Quaternion(Vector3.RIGHT, -0.4 + step * 0.01))
		ArmReach.bend(skeleton, &"index_01_l", 0.3, Vector3.RIGHT, true, eased)
		shown.append(skeleton.get_bone_pose_rotation(joint))
	for step: int in range(1, shown.size()):
		assert_float(shown[step - 1].angle_to(shown[step])).is_less(0.05)
	var last: Quaternion = shown[-1]
	assert_float(last.angle_to(Quaternion(Vector3.RIGHT, 0.3))).is_less(0.001)


func test_with_an_elbow_pole_the_palm_lands_on_a_near_target() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var arm: ArmReach = ArmReach.new()
	auto_free(arm)
	arm.palm_share = 0.2
	var shoulder: Vector3 = _joint(skeleton, "upperarm_l")
	# Nearer than the arm is long (0.3 + 0.25 * 1.2): the elbow must bend.
	var target: Vector3 = shoulder + Vector3(0.0, -0.2, 0.25)

	var elbow: Vector3 = arm.elbow_for(skeleton, target, Vector3(0, -1, -1))
	ArmReach.aim(skeleton, &"upperarm_l", &"lowerarm_l", elbow, 1.0)
	ArmReach.aim(skeleton, &"lowerarm_l", &"hand_l", target, 1.0)

	assert_vector(arm.palm(skeleton)).is_equal_approx(target, Vector3(0.003, 0.003, 0.003))
	# Bent the way it was asked: back (towards -Z) and down from the line.
	var bent: Vector3 = _joint(skeleton, "lowerarm_l") - (shoulder + target) * 0.5
	assert_float(bent.z).is_less(0.0)
	# And still the same arm: nothing has stretched.
	assert_float(_joint(skeleton, "lowerarm_l").distance_to(shoulder)).is_equal_approx(0.3, 0.001)


func test_out_of_reach_the_bent_arm_goes_straight_towards_it() -> void:
	var skeleton: Skeleton3D = _new_skeleton()
	var arm: ArmReach = ArmReach.new()
	auto_free(arm)
	var shoulder: Vector3 = _joint(skeleton, "upperarm_l")
	var target: Vector3 = shoulder + Vector3(0.0, 0.0, 2.0)

	var elbow: Vector3 = arm.elbow_for(skeleton, target, Vector3.DOWN)

	assert_vector((elbow - shoulder).normalized()).is_equal_approx(Vector3.BACK,
			Vector3(0.03, 0.03, 0.03))


# Gives each hand of [param skeleton] the characters' finger bones: four
# fingers and a thumb, three joints each, along +Y from the hand.
# [param names] says what to call each, by its pack name.
func _add_fingers(skeleton: Skeleton3D, names: Dictionary[String, String] = {}) -> void:
	for side: String in ["_l", "_r"]:
		for finger: String in ["index", "middle", "ring", "pinky", "thumb"]:
			var parent: String = "hand" + side
			for joint: int in [1, 2, 3]:
				var bone_name: String = "%s_0%d%s" % [finger, joint, side]
				bone_name = names[bone_name] if names.has(bone_name) else bone_name
				var bone: int = skeleton.add_bone(bone_name)
				skeleton.set_bone_parent(bone, skeleton.find_bone(parent))
				skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)))
				parent = bone_name
	skeleton.reset_bone_poses()


# Where [param bone]'s joint is, in the skeleton's own space.
func _joint(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


# A chest with two arms hanging straight down: each upper arm 0.3 long and
# each forearm 0.25.
func _new_skeleton() -> Skeleton3D:
	var skeleton: Skeleton3D = Skeleton3D.new()
	auto_free(skeleton)
	add_child(skeleton)
	var chain: Array[Array] = [["spine_03", "", Vector3(0, 1.4, 0)]]
	for side: String in ["l", "r"]:
		var out: float = -1.0 if side == "l" else 1.0
		chain.append(["upperarm_" + side, "spine_03", Vector3(0.2 * out, 0, 0)])
		chain.append(["lowerarm_" + side, "upperarm_" + side, Vector3(0, -0.3, 0)])
		chain.append(["hand_" + side, "lowerarm_" + side, Vector3(0, -0.25, 0)])
	for entry: Array in chain:
		var bone_name: String = entry[0]
		var parent_name: String = entry[1]
		var offset: Vector3 = entry[2]
		var bone: int = skeleton.add_bone(bone_name)
		if not parent_name.is_empty():
			skeleton.set_bone_parent(bone, skeleton.find_bone(parent_name))
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, offset))
	skeleton.reset_bone_poses()
	return skeleton
