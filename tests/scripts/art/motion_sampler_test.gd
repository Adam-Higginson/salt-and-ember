extends GameTestSuite
## Tests for what the motion tool (#1006) is given to judge: the bones as [MotionSampler]
## writes them, and the moments [MotionFilm] photographs.


func test_a_pose_is_seven_numbers_a_bone_in_the_order_they_are_listed() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	add_child(rig)
	for bone: String in ["Hips", "Head"]:
		rig.add_bone(bone)
	rig.set_bone_parent(1, 0)
	rig.set_bone_pose_position(0, Vector3(0.0, 1.0, 0.0))
	rig.set_bone_pose_position(1, Vector3(0.0, 0.5, 0.0))
	rig.set_bone_pose_rotation(1, Quaternion(Vector3.UP, PI))

	var bones: Array[Dictionary] = MotionSampler.bones_of(rig)
	var pose: PackedFloat32Array = MotionSampler.pose_of(rig)

	assert_int(pose.size()).is_equal(bones.size() * 7)
	assert_str(str(bones[1]["name"])).is_equal("Head")
	assert_int(int(str(bones[1]["parent"]))).is_equal(0)
	# Where it is counts its parents; how it is turned is its own.
	assert_float(pose[8]).is_equal_approx(1.5, 0.001)
	assert_float(absf(pose[11])).is_equal_approx(1.0, 0.001)


func test_a_clip_made_for_other_bones_is_told_from_one_that_fits() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	rig.add_bone("Wing")
	var clip: String = "res://assets/placeholder/anims/hook/Hook_Hang.glb"
	assert_bool(MotionSampler.is_for(rig, clip)).is_false()
	rig.add_bone("Hips")
	assert_bool(MotionSampler.is_for(rig, clip)).is_true()


func test_a_sheet_goes_from_the_start_of_the_clip_to_its_end() -> void:
	var when: PackedFloat32Array = MotionFilm.moments(2.0)

	assert_float(when[0]).is_equal(0.0)
	assert_float(when[when.size() - 1]).is_between(1.99, 2.0)


func test_a_strip_is_one_frame_apart_and_stays_in_the_clip() -> void:
	var when: PackedFloat32Array = MotionFilm.moments(2.0, 1.0)

	assert_float(when[1] - when[0]).is_equal_approx(1.0 / MotionSampler.FPS, 0.001)
	assert_float(when[0]).is_less(1.0)
	assert_float(when[when.size() - 1]).is_greater(1.0)
	for at: float in MotionFilm.moments(2.0, 2.0):
		assert_float(at).is_between(0.0, 2.0)


func test_a_pose_is_read_after_the_rig_has_been_finished_not_as_the_clip_left_it() -> void:
	var rig: Skeleton3D = auto_free(Skeleton3D.new())
	add_child(rig)
	for bone: String in ["hand_l", "index_01_l"]:
		rig.add_bone(bone)
	rig.set_bone_parent(1, 0)
	var arm: ArmReach = ArmReach.new()
	arm.relaxed_grip = 1.0
	rig.add_child(arm)
	rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var seen: Array[PackedFloat32Array] = []
	rig.skeleton_updated.connect(func() -> void: seen.append(MotionSampler.pose_of(rig)))

	MotionSampler.finish(rig, 1.0 / MotionSampler.FPS)

	# At once, before the loop goes on to another frame, and with the finger curled.
	assert_int(seen.size()).is_equal(1)
	if not seen.is_empty():
		var turn: PackedFloat32Array = seen[0].slice(10, 14)
		assert_float(rad_to_deg(Quaternion(turn[0], turn[1], turn[2], turn[3]).get_angle())) \
				.is_equal_approx(ArmReach.RESTING_CURL["index"].x, 0.5)
