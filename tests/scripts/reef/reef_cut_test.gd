extends GameTestSuite
## The Dark Cut (#1143) can be got into and out of, is dark where it should be and nowhere else, and
## the sea leaves whoever is in there alone.


func _down_the_hall(share: float) -> Vector3:
	return ReefCut.MOUTH.lerp(ReefCut.DARKEST, share)


func _middle(height: float) -> Vector3:
	var room: Vector2 = ReefCut.ROOM.get_center()
	return Vector3(room.x, height, room.y)


func test_there_is_room_to_swim_all_the_way_in() -> void:
	for i: int in 11:
		var spot: Vector3 = _down_the_hall(i / 10.0)
		assert_float(ReefBed.at(Vector2(spot.x, spot.z)).x).is_less(spot.y - 0.5)
	assert_float(ReefBed.at(ReefCut.ROOM.get_center()).x).is_less(ReefCut.DARKEST.y - 2.0)


func test_the_room_has_walls_all_round() -> void:
	# Swum out of by the hall or the roof, never through a gap to the drop.
	for i: int in 48:
		var way: Vector2 = Vector2.from_angle(TAU * i / 48.0)
		# The highest there is that way: the hall comes in from the west.
		if way.x < -0.5:
			continue
		var top: float = -INF
		for out: int in range(8, 24):
			top = maxf(top, ReefBed.at(ReefCut.ROOM.get_center() + way * out).x)
		assert_float(top).is_greater(ReefCut.ROOF.y)


func test_it_darkens_as_you_go_in_and_nowhere_else() -> void:
	var before: float = -1.0
	for i: int in 11:
		var now: float = ReefCut.dark_at(_down_the_hall(i / 10.0))
		assert_float(now).is_greater_equal(before)
		before = now
	assert_float(ReefCut.dark_at(ReefCut.MOUTH)).is_equal(0.0)
	assert_float(before).is_equal_approx(1.0, 0.01)
	assert_float(ReefCut.dark_at(_middle(-24.0))).is_equal_approx(1.0, 0.01)
	# The way up out of it, the ravine outside and the garden all keep the day.
	for spot: Vector3 in [_middle(-10.0), Vector3(-6.0, -17.0, -60.0), Vector3(16.0, -3.0, -16.0)]:
		assert_float(ReefCut.dark_at(spot)).is_equal(0.0)


func test_the_sea_does_not_push_a_diver_about_in_there() -> void:
	var spot: Vector3 = _middle(-24.0)
	assert_float(ReefCurrents.boundary_at(spot, true).length()).is_less(0.05)
	assert_float(ReefEdge.closeness(spot, true)).is_equal(0.0)


func test_her_specks_keep_time_with_her_breath() -> void:
	var heard: AudioStream = load(ReefSleeper.SOUNDS + "asleep.ogg") as AudioStream
	assert_float(heard.get_length()).is_equal_approx(ReefCut.BREATH, 0.1)
	# In and out once, and the same at both ends, so that it never jumps.
	assert_float(ReefCut.breath_at(0.0)).is_equal_approx(ReefCut.breath_at(ReefCut.BREATH - 0.001), 0.01)
	assert_float(ReefCut.breath_at(ReefCut.BREATH * 0.4)).is_greater(0.95)


func test_nightfall_starts_at_one_look_and_ends_at_the_other() -> void:
	var day: ReefLook = ReefLook.new()
	var night: ReefLook = ReefLook.new()
	day.daylight = 1.0
	night.daylight = 0.2
	assert_float(day.towards(night, 0.0).daylight).is_equal_approx(1.0, 0.001)
	assert_float(day.towards(night, 0.5).daylight).is_equal_approx(0.6, 0.001)
	assert_float(day.towards(night, 1.0).daylight).is_equal_approx(0.2, 0.001)
	assert_float(night.daylight).is_equal_approx(0.2, 0.001)
