extends GameTestSuite
## How a place goes quiet for a noise, and fills back in (#1238).

const TICK: float = 1.0 / 60.0
const HERE: Vector3 = Vector3.ZERO


func test_a_walk_troubles_nothing_and_a_jog_only_thins() -> void:
	var hush: Hush = _hush()
	_listen(hush, 1.2, 5.0)
	assert_float(hush.amount).is_zero()
	_listen(hush, Hush.JOG, 10.0)
	assert_float(hush.amount).is_equal_approx(Hush.THIN, 0.01)
	assert_float(Hush.rate(hush.amount)).is_greater(0.0)


func test_a_sprint_silences_and_it_fills_back_in() -> void:
	var hush: Hush = _hush()
	_listen(hush, Sneaker.RUN, TICK)
	assert_float(hush.amount).is_equal(1.0)
	assert_float(Hush.rate(hush.amount)).is_zero()
	_listen(hush, 0.0, hush.settles_in + 0.1)
	assert_float(hush.amount).is_zero()


func test_it_settles_sooner_for_somebody_sitting() -> void:
	var hush: Hush = _hush()
	hush.snap(1.0)
	hush.is_sitting = true
	_listen(hush, 0.0, hush.settles_in_sitting + 0.1)
	assert_float(hush.amount).is_zero()


func test_a_noise_a_long_way_off_is_not_heard() -> void:
	var hush: Hush = _hush()
	hush.hear(Vector3(200, 0, 0), Sneaker.RUN)
	hush.step(TICK)
	assert_float(hush.amount).is_zero()
	assert_float(Hush.at(get_tree(), Vector3(200, 0, 0))).is_zero()


func test_the_knife_and_the_bell_reach_it_through_commotion() -> void:
	var hush: Hush = _hush()
	Commotion.swing(get_tree(), HERE)
	hush.step(TICK)
	assert_float(Hush.at(get_tree(), HERE)).is_equal(1.0)
	hush.snap(0.0)
	Commotion.tolled(get_tree(), Vector3(150, 20, 0), BellTower.CARRIES)
	hush.step(TICK)
	assert_float(hush.amount).is_equal(1.0)


func test_a_story_holds_it_silent_until_every_reason_is_let_go() -> void:
	var hush: Hush = _hush()
	hush.hold(&"storm")
	hush.hold(&"fog")
	hush.release(&"storm")
	_listen(hush, 0.0, 60.0)
	assert_float(hush.amount).is_equal(1.0)
	hush.release(&"fog")
	hush.step(TICK)
	assert_float(hush.amount).is_between(0.9, 1.0)


func test_hours_may_run_past_midnight() -> void:
	assert_bool(Hours.is_between(23.0, 19.67, 5.0)).is_true()
	assert_bool(Hours.is_between(3.0, 19.67, 5.0)).is_true()
	assert_bool(Hours.is_between(12.0, 19.67, 5.0)).is_false()
	assert_bool(Hours.is_between(12.0, 0.0, 24.0)).is_true()


# One in a place twenty metres across, stepped only by the test.
func _hush() -> Hush:
	var zone: AmbienceZone = auto_free(AmbienceZone.new())
	var hush: Hush = Hush.new()
	zone.add_child(hush)
	add_child(zone)
	hush.set_physics_process(false)
	return hush


# [param seconds] go by with steps that carry [param metres].
func _listen(hush: Hush, metres: float, seconds: float) -> void:
	for i: int in maxi(int(seconds / TICK), 1):
		hush.hear(HERE, metres)
		hush.step(TICK)
