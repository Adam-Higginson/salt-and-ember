extends GameTestSuite
## Tests for GraveSwim: kicking is faster than sinking, the swim can't be
## failed or left, you stay in the lane, he stays ahead of you, and swimming
## well brings you closer to him.

const TICK: float = 1.0 / 60.0


func test_kicking_gets_you_there_sooner_than_sinking() -> void:
	assert_float(_seconds_to_the_end(Vector2(0.0, -1.0))) \
			.is_less(_seconds_to_the_end(Vector2.ZERO) * 0.6)


func test_left_alone_you_still_get_there() -> void:
	assert_float(_seconds_to_the_end(Vector2.ZERO)).is_less(120.0)


func test_pushing_any_way_keeps_you_in_the_lane_and_him_ahead() -> void:
	for wish: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(0, 1),
			Vector2(-1, 1)]:
		var swim: GraveSwim = _new_swim()
		while swim.swimming:
			swim.swim(wish, TICK)
			assert_float(swim.across.length()).is_less_equal(swim.room + 0.001)
			assert_float(swim.gap).is_greater_equal(swim.gap_to - 0.001)
			assert_float(swim.gap).is_less_equal(swim.gap_from + 0.001)


func test_following_him_brings_you_nearer_than_wandering_off() -> void:
	var after_him: GraveSwim = _new_swim()
	var wandering: GraveSwim = _new_swim()
	var nearest: float = INF
	var nearest_wandering: float = INF
	while after_him.swimming:
		var his: float = GraveSwim.his_line(after_him.along + after_him.gap).x
		after_him.swim(Vector2(clampf(his - after_him.across.x, -1.0, 1.0), -1.0), TICK)
		nearest = minf(nearest, after_him.gap)
	while wandering.swimming:
		var away: float = -signf(GraveSwim.his_line(wandering.along + wandering.gap).x)
		wandering.swim(Vector2(away, -1.0), TICK)
		nearest_wandering = minf(nearest_wandering, wandering.gap)
	assert_float(nearest).is_less(nearest_wandering)


func test_he_slips_away_once() -> void:
	var swim: GraveSwim = _new_swim()
	var times: Array[bool] = []
	swim.slipped_away.connect(func() -> void: times.append(true))
	for tick: int in 60 * 60:
		swim.swim(Vector2(0.0, -1.0), TICK)
	assert_array(times).is_equal([true])
	assert_bool(swim.swimming).is_false()


func test_nothing_hangs_in_the_lane_you_swim_down() -> void:
	var deep: DeepSea = DeepSea.new()
	auto_free(deep)
	add_child(deep)
	var swim: GraveSwim = _new_swim()
	var hung: int = 0
	for many: Node in deep.find_children("*", "MultiMeshInstance3D", true, false):
		# Headless keeps no transforms for a crowd, so its embers stand for it.
		hung += (many as MultiMeshInstance3D).multimesh.instance_count
	assert_int(hung).is_greater(100)
	for metres: int in range(int(swim.from), int(swim.to)):
		var ember: float = deep.ember_near(GraveSwim.in_the_deep(Vector2.ZERO, metres)) \
				.distance_to(GraveSwim.in_the_deep(Vector2.ZERO, metres))
		assert_float(ember).is_greater(swim.room)


func _seconds_to_the_end(wish: Vector2) -> float:
	var swim: GraveSwim = _new_swim()
	var seconds: float = 0.0
	while swim.swimming and seconds < 600.0:
		swim.swim(wish, TICK)
		seconds += TICK
	return seconds


func _new_swim() -> GraveSwim:
	var swim: GraveSwim = GraveSwim.new()
	auto_free(swim)
	swim.start()
	return swim
