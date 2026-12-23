extends GameTestSuite
## Tests for GraveSwim: you always rise, whatever you do; it ends by itself
## when your time's up, once, short of the surface; swimming hard gets you
## nearer than hanging there; and you stay in the lane.

const TICK: float = 1.0 / 60.0


func test_it_ends_by_itself_after_its_time_whatever_you_do() -> void:
	for wish: Vector2 in [Vector2.ZERO, Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]:
		var swim: GraveSwim = _new_swim()
		var times: Array[bool] = []
		swim.time_up.connect(func() -> void: times.append(true))
		var taken: float = 0.0
		for tick: int in int(swim.seconds * 2.0 / TICK):
			if swim.swimming:
				taken += TICK
			swim.swim(wish, TICK)
		assert_float(taken).is_equal_approx(swim.seconds, 0.1)
		assert_array(times).is_equal([true])


func test_you_always_go_up_even_left_alone() -> void:
	for wish: Vector2 in [Vector2.ZERO, Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		var swim: GraveSwim = _new_swim()
		var was: float = GraveSwim.in_the_deep(Vector2.ZERO, swim.along).y
		while swim.swimming:
			swim.swim(wish, 0.5)
			var now: float = GraveSwim.in_the_deep(Vector2.ZERO, swim.along).y
			assert_float(now).is_greater_equal(was)
			was = now
		assert_float(swim.along).is_less(swim.from - 1.0)


func test_swimming_hard_nearly_gets_you_there_and_never_quite() -> void:
	var hard: GraveSwim = _new_swim()
	var idle: GraveSwim = _new_swim()
	while hard.swimming:
		hard.swim(Vector2(0.0, -1.0), TICK)
		idle.swim(Vector2.ZERO, TICK)
	assert_bool(hard.is_near()).is_true()
	assert_float(hard.along).is_greater_equal(hard.nearest)
	assert_float(hard.along).is_less(idle.along * 0.6)
	# The surface is still over your head.
	assert_float(GraveSwim.in_the_deep(hard.across, hard.along).y).is_less(-1.5)


func test_pushing_any_way_keeps_you_in_the_lane() -> void:
	for wish: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 1)]:
		var swim: GraveSwim = _new_swim()
		while swim.swimming:
			swim.swim(wish, TICK)
			assert_float(swim.across.length()).is_less_equal(swim.room + 0.001)


func test_nothing_hangs_in_the_lane_you_swim() -> void:
	var deep: DeepSea = DeepSea.new()
	auto_free(deep)
	add_child(deep)
	var swim: GraveSwim = _new_swim()
	var hung: int = 0
	for many: Node in deep.find_children("*", "MultiMeshInstance3D", true, false):
		# Headless keeps no transforms for a crowd, so its embers stand for it.
		hung += (many as MultiMeshInstance3D).multimesh.instance_count
	assert_int(hung).is_greater(100)
	for metres: int in range(int(swim.nearest), int(swim.from)):
		var ember: float = deep.ember_near(GraveSwim.in_the_deep(Vector2.ZERO, metres)) \
				.distance_to(GraveSwim.in_the_deep(Vector2.ZERO, metres))
		assert_float(ember).is_greater(swim.room)


func _new_swim() -> GraveSwim:
	var swim: GraveSwim = GraveSwim.new()
	auto_free(swim)
	swim.start()
	return swim
