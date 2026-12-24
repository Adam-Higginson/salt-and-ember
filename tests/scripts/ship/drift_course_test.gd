extends GameTestSuite
## Tests for kicking the boat to the bell (#939): however it's played, it gets there.

const TICK: float = 1.0 / 60.0
const FROM: Vector2 = Vector2(-50.0, -8.0)
const TO: Vector2 = Vector2.ZERO


func test_kicking_towards_the_bell_gets_there_well_before_the_water_would() -> void:
	var course: DriftCourse = _course(0.7)
	var seconds: float = _run(course, func() -> Vector2: return (TO - course.at).normalized())
	assert_float(seconds).is_less(DriftCourse.LONGEST)


func test_it_gets_there_whichever_way_they_go_and_if_they_never_kick() -> void:
	for push: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var course: DriftCourse = _course(0.7)
		assert_float(_run(course, func() -> Vector2: return push)) \
				.override_failure_message("Pushing %s never got there" % push) \
				.is_less(DriftCourse.LONGEST * 2.0)


func test_the_water_has_whoever_does_nothing_until_they_kick() -> void:
	var course: DriftCourse = _course(0.7)
	assert_float(_run(course, func() -> Vector2: return Vector2.ZERO)) \
			.is_less(DriftCourse.LONGEST)
	assert_bool(course.carried).is_true()
	course.step(Vector2.RIGHT, TICK)
	assert_bool(course.carried).is_false()


# Holding forward and nothing else: the view comes round with the bow, as it does in play.
func test_holding_forward_alone_is_as_good_as_steering() -> void:
	var course: DriftCourse = _course(0.7)
	var steered: float = _run(_course(0.7), func() -> Vector2: return Vector2.RIGHT)
	var view: Array[float] = [course.heading]
	var alone: float = _run(course, func() -> Vector2:
		var turn: float = angle_difference(view[0], course.heading)
		view[0] += clampf(turn * Adrift.VIEW_COMES, -1.6, 1.6) * TICK
		return Rowboat.forward_of(view[0]))
	assert_float(alone).is_less(steered * 1.5)


func test_nobody_gets_far_away() -> void:
	var course: DriftCourse = _course(PI)
	var furthest: float = 0.0
	var start: float = course.to_go()
	for tick: int in 60 * 60:
		course.step(Vector2.LEFT, TICK)
		furthest = maxf(furthest, course.to_go())
	assert_float(furthest).is_less(start + DriftCourse.WIDE)


func test_letting_go_of_the_stick_finishes_the_kick_and_then_rests() -> void:
	var course: DriftCourse = _course(0.0)
	for tick: int in 20:
		course.step(Vector2.RIGHT, TICK)
	assert_bool(course.kicking).is_true()
	for tick: int in int(DriftCourse.KICK_SECONDS / TICK) + 2:
		course.step(Vector2.ZERO, TICK)
	assert_bool(course.kicking).is_false()


func _course(off: float) -> DriftCourse:
	return DriftCourse.new(FROM, DriftCourse.bearing(TO - FROM) + off, TO)


# How many seconds it takes, pushed as [param push] says, or INF if it never does.
func _run(course: DriftCourse, push: Callable) -> float:
	for tick: int in int(DriftCourse.LONGEST * 3.0 / TICK):
		if course.has_arrived():
			return tick * TICK
		var way: Vector2 = push.call()
		course.step(way, TICK)
	return INF
