extends GameTestSuite
## The ring on Nell's front door goes where their fingers are, about its staple (#1060).

const DoorPull = preload("res://scripts/night/door_pull.gd")
const RingGrip = preload("res://scripts/night/ring_grip.gd")
const RIGHT_ROUND: float = 0.0005


func test_a_hand_within_its_reach_has_the_ring_through_it() -> void:
	var rest: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.86, 1.02, -0.128))
	var hang: Vector3 = rest.origin + DoorPull.HANG
	for reach: Vector3 in [Vector3(0, -0.11, 0), Vector3(0.02, -0.09, -0.04),
			Vector3(-0.03, -0.07, -0.02)]:
		var ring: Node3D = auto_free(Node3D.new())
		DoorPull.turn_ring(ring, rest, DoorPull.LATCH_AT + 0.5, hang + reach)
		# The ring's middle is half its width from the staple, and the hand is on its rim.
		assert_float(ring.position.distance_to(hang)).is_equal_approx(DoorPull.HANG.y,
				RIGHT_ROUND)
		assert_float(ring.position.distance_to(hang + reach)).is_equal_approx(DoorPull.HANG.y,
				RIGHT_ROUND)


func test_a_hand_out_of_reach_is_pointed_at_without_stretching() -> void:
	var rest: Transform3D = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var ring: Node3D = auto_free(Node3D.new())
	var reach: Vector3 = Vector3(0.1, -0.2, -0.1)
	DoorPull.turn_ring(ring, rest, DoorPull.LATCH_AT + 0.5, DoorPull.HANG + reach)
	var hangs: Vector3 = ring.position - DoorPull.HANG
	assert_float(hangs.length()).is_equal_approx(DoorPull.HANG.y, RIGHT_ROUND)
	assert_float(hangs.normalized().dot(reach.normalized())).is_equal_approx(1.0, RIGHT_ROUND)
	assert_vector(ring.scale).is_equal_approx(Vector3.ONE, Vector3.ONE * RIGHT_ROUND)


func test_before_they_take_it_and_after_they_let_go_it_hangs() -> void:
	var rest: Transform3D = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var ring: Node3D = auto_free(Node3D.new())
	for t: float in [0.0, DoorPull.TAKE_FROM, DoorPull.FALLEN, 3.5]:
		DoorPull.turn_ring(ring, rest, t, Vector3(0.1, -0.05, -0.1))
		assert_bool(ring.transform.is_equal_approx(rest)).is_true()


func test_the_ring_goes_on_following_as_the_clip_plays_and_hangs_again_after() -> void:
	var frame: Node3D = auto_free(Node3D.new())
	var ring: Node3D = Node3D.new()
	frame.add_child(ring)
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.add_bone(DoorPull.HAND)
	# A hand a little below the staple.
	skeleton.position = DoorPull.HANG - DoorPull.HOOK_IN_HAND + Vector3(0.0, -0.09, -0.02)
	frame.add_child(skeleton)
	add_child(frame)
	var clip: Array[float] = [0.0]
	var grip: RingGrip = RingGrip.new(ring, skeleton,
			func() -> float: return clip[0])
	frame.add_child(grip)
	skeleton.skeleton_updated.emit()
	assert_bool(ring.transform.is_equal_approx(Transform3D.IDENTITY)).is_true()
	# The time moves on after the grip was made: it must be asked for afresh.
	clip[0] = DoorPull.LATCH_AT + 0.5
	skeleton.skeleton_updated.emit()
	assert_bool(ring.transform.is_equal_approx(Transform3D.IDENTITY)).is_false()
	grip.free()
	assert_bool(ring.transform.is_equal_approx(Transform3D.IDENTITY)).is_true()
	assert_array(skeleton.skeleton_updated.get_connections()).is_empty()

