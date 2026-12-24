extends GameTestSuite
## [PoseCarry]: someone put down facing another way as a clip starts doesn't snap round.


func test_lets_go_of_the_pose_before_and_never_takes_it_back() -> void:
	var last: float = PoseCarry.left_after(0.0)
	assert_float(last).is_equal(1.0)
	for step: int in 10:
		var left: float = PoseCarry.left_after(PoseCarry.LETS_GO * (step + 1) / 10.0)
		assert_float(left).is_less(last)
		last = left
	assert_float(last).is_equal(0.0)
	assert_float(PoseCarry.left_after(INF)).is_equal(0.0)


func test_the_hips_stay_put_in_the_world_when_the_body_is_turned() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	rig.add_bone("Hips")
	rig.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.1)))
	rig.reset_bone_poses()
	var carry: PoseCarry = PoseCarry.new()
	carry.hips = 0
	rig.add_child(carry)
	add_child(rig)
	carry._process_modification_with_delta(0.016)
	var before: Transform3D = rig.global_transform * rig.get_bone_global_pose(0)
	carry.start()
	rig.global_rotation.y = PI * 0.9
	carry._process_modification_with_delta(0.016)
	var after: Transform3D = rig.global_transform * rig.get_bone_global_pose(0)
	assert_vector(after.origin).is_equal_approx(before.origin, Vector3.ONE * 0.001)
	assert_vector(after.basis.z).is_equal_approx(before.basis.z, Vector3.ONE * 0.001)
