extends GameTestSuite
## Tests for where boots land on a staircase: on the treads, staying put while
## they're down, never through a step, and never left behind, whatever the size
## of the steps and however somebody goes over them.

const Gait = preload("res://scripts/player/stair_gait.gd")
const BACK_LANDING: PackedScene = preload("res://scenes/props/home/back_landing.tscn")
const TICK: float = 1.0 / 60.0

## A cottage's stairs, a ship's steep ones and long shallow garden steps.
var _sizes: Array[Vector2] = [Vector2(0.18, 0.26), Vector2(0.25, 0.375), Vector2(0.17, 0.46),
		Vector2(0.2, 0.22)]


func test_boots_land_on_treads_and_keep_up_whatever_the_stairs() -> void:
	for size: Vector2 in _sizes:
		var flight: StairFlight = _flight(size)
		for speed: float in [0.5, 1.2, 2.7, 4.5]:
			for slant: float in [0.0, 0.5]:
				_go_over(flight, speed, slant, false)
				_go_over(flight, speed, slant, true)


func test_stopping_halfway_brings_both_boots_down_beside_the_body() -> void:
	var flight: StairFlight = _flight(_sizes[0])
	for speed: float in [0.8, 2.7]:
		var gait: Gait = Gait.new()
		var body: Vector3 = Vector3(0.0, 0.0, 0.3)
		gait.begin(flight, body, body, body, -1.0)
		body = _walk(gait, flight, body, Vector3(0.0, 0.0, -speed), 1.7 / speed)
		body = _walk(gait, flight, body, Vector3.ZERO, 1.0)
		for foot: Gait.Foot in gait.feet:
			assert_bool(foot.down).is_true()
			assert_float(_flat(foot.to - body)).is_less(0.3)
		# And then they carry on, rather than leaving their feet behind.
		body = _walk(gait, flight, body, Vector3(0.0, 0.0, -speed), 1.2 / speed)
		_check_with(gait, flight, body)


func test_turning_about_leaves_no_boot_behind() -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 5
	for size: Vector2 in _sizes:
		var flight: StairFlight = _flight(size)
		for go: int in 20:
			var gait: Gait = Gait.new()
			var body: Vector3 = Vector3(0.0, 0.0, -flight.run() * 0.5)
			body.y = flight.line_at(body)
			gait.begin(flight, body, body, body, -1.0)
			for turn: int in 16:
				var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, dice.randf() * TAU)
				for i: int in 15:
					body += way * 2.7 * TICK
					body.y = flight.line_at(body)
					gait.advance(TICK, body, way, way * 2.7)
					_check_with(gait, flight, body)


func test_walking_onto_the_stairs_carries_on_with_the_same_step() -> void:
	var flight: StairFlight = _flight(_sizes[0])
	for cycle: float in [0.1, 0.4, 0.6, 0.9]:
		var gait: Gait = Gait.new()
		var body: Vector3 = Vector3(0.0, 0.0, 0.5)
		gait.begin(flight, body, body, body, cycle)
		gait.advance(TICK, body + Vector3(0.0, 0.0, -0.045), Vector3.FORWARD,
				Vector3(0.0, 0.0, -2.7))
		# Snapping to a tread moves it a little; a different foot would be half.
		assert_float(absf(wrapf(gait.phase - cycle, -0.5, 0.5))).is_less(0.3)


func test_a_sprint_takes_two_treads_however_slow_the_flight_makes_it() -> void:
	# Nell's flight, at the speed a sprint up it really is: under the gait's
	# own running speed.
	var flight: StairFlight = _flight(Vector2(0.1815, 0.26))
	var gait: Gait = Gait.new()
	var body: Vector3 = Vector3(0.0, 0.0, 0.3)
	gait.begin(flight, body, body, body, -1.0)
	var motion: Vector3 = Vector3(0.0, 0.0, -1.65)
	var treads: Array[int] = []
	for i: int in 110:
		var was_down: Array[bool] = [gait.feet[0].down, gait.feet[1].down]
		body += motion * TICK
		body.y = flight.line_at(body)
		gait.advance(TICK, body, Vector3.FORWARD, motion, true)
		for side: int in 2:
			if gait.feet[side].down and not was_down[side]:
				treads.append(floori(-gait.feet[side].to.z / flight.step_depth))
	assert_int(treads.size()).is_greater(3)
	# The first step or two are setting off.
	for i: int in range(3, treads.size()):
		assert_int(treads[i] - treads[i - 1]).override_failure_message(
				"Boots landed on treads %s" % [treads]).is_equal(2)


# Long shallow garden steps, where two treads are longer than a stride used to
# be allowed: the sprint took two, then one, then two.
func test_a_sprint_takes_even_strides_on_deep_treads() -> void:
	for size: Vector2 in [Vector2(0.1722, 0.4613), Vector2(0.1677, 0.4325), Vector2(0.18, 0.6)]:
		var flight: StairFlight = _flight(size)
		var gait: Gait = Gait.new()
		var body: Vector3 = Vector3(0.0, 0.0, 0.3)
		gait.begin(flight, body, body, body, -1.0)
		var motion: Vector3 = Vector3(0.0, 0.0, -4.2)
		var treads: Array[int] = []
		# No further than the top, where the treads run out.
		while -body.z < flight.run() - 0.5:
			var was_down: Array[bool] = [gait.feet[0].down, gait.feet[1].down]
			body += motion * TICK
			body.y = flight.line_at(body)
			gait.advance(TICK, body, Vector3.FORWARD, motion, true)
			for side: int in 2:
				if gait.feet[side].down and not was_down[side]:
					treads.append(floori(-gait.feet[side].to.z / flight.step_depth))
		assert_int(treads.size()).is_greater(4)
		var usual: int = roundi(Gait.stride_for(flight, true) / flight.step_depth)
		# The first step or two are setting off.
		for i: int in range(3, treads.size()):
			assert_int(treads[i] - treads[i - 1]).override_failure_message(
					"Treads %.2f deep: boots landed on %s" % [size.y, treads]).is_equal(usual)


# Long flights are let off a little, so they don't drag.
func test_only_a_long_flight_is_taken_in_a_quicker_patter_than_a_cottage_stair() -> void:
	var cottage: StairFlight = _flight(Vector2(0.1815, 0.26))
	for running: bool in [false, true]:
		var most: float = Gait.pace_limit(cottage, running) / Gait.stride_for(cottage, running)
		for size: Vector2 in _sizes + [Vector2(0.1722, 0.4613)]:
			var flight: StairFlight = _flight(size)
			var stride: float = Gait.stride_for(flight, running)
			assert_float(Gait.pace_limit(flight, running) / stride).is_less_equal(most + 0.001)
			# A whole number of treads.
			assert_float(stride / size.y).is_equal_approx(roundf(stride / size.y), 0.001)
			var usual: float = Gait.pace_limit(flight, running)
			flight.steps = 50
			assert_float(Gait.pace_limit(flight, running)).is_greater(usual)
			assert_float(Gait.pace_limit(flight, running) / stride).is_less_equal(most * 1.2 + 0.001)


func test_a_change_of_pace_does_not_move_a_boot_that_is_mid_step() -> void:
	# Garden steps, the gentlest, taken downwards.
	var flight: StairFlight = _flight(_sizes[2])
	var motion: Vector3 = Vector3(0.0, 0.0, 1.5)
	for sprinting: bool in [false, true]:
		var checked: int = 0
		for ticks: int in range(20, 80):
			var kept: Gait = Gait.new()
			var changed: Gait = Gait.new()
			var body: Vector3 = Vector3(0.0, 0.0, -flight.run() * 0.8)
			body.y = flight.line_at(body)
			for gait: Gait in [kept, changed]:
				gait.begin(flight, body, body, body, -1.0)
			for i: int in ticks + 1:
				body += motion * TICK
				body.y = flight.line_at(body)
				kept.advance(TICK, body, Vector3.BACK, motion, sprinting)
				changed.advance(TICK, body, Vector3.BACK, motion, sprinting != (i == ticks))
			for side: int in 2:
				# One that has only just lifted may go either way.
				if kept.feet[side].down or kept.feet[side].through < 0.2:
					continue
				checked += 1
				assert_vector(changed.spot(side)).override_failure_message(
						"Sprint %s changed at tick %d: the boot went from %s to %s" % [sprinting,
						ticks, kept.spot(side), changed.spot(side)]) \
						.is_equal_approx(kept.spot(side), Vector3.ONE * 0.001)
		assert_int(checked).is_greater(0)


func _go_over(flight: StairFlight, speed: float, slant: float, down: bool) -> void:
	var way: Vector3 = Vector3(slant, 0.0, 1.0 if down else -1.0).normalized()
	var body: Vector3 = Vector3(-1.5 * slant, 0.0, -flight.run() - 0.4 if down else 0.4)
	body.y = flight.top_at(body)
	var gait: Gait = Gait.new()
	gait.begin(flight, body, body, body, -1.0)
	_walk(gait, flight, body, way * speed, (flight.run() + 0.8) / absf(way.z) / speed)


# Walks on for a while, checking the feet at every tick. Returns where they are.
func _walk(gait: Gait, flight: StairFlight, body: Vector3, motion: Vector3,
		seconds: float) -> Vector3:
	var facing: Vector3 = motion.normalized() if motion != Vector3.ZERO else Vector3.FORWARD
	var landings: Array[int] = [0, 0]
	for i: int in int(seconds / TICK):
		var before: Array[Vector3] = [gait.spot(0), gait.spot(1)]
		var was_down: Array[bool] = [gait.feet[0].down, gait.feet[1].down]
		body += motion * TICK
		body.y = flight.line_at(body)
		gait.advance(TICK, body, facing, motion)
		for side: int in 2:
			var foot: Gait.Foot = gait.feet[side]
			var spot: Vector3 = gait.spot(side)
			if was_down[side] and foot.down and not spot.is_equal_approx(before[side]):
				fail("A boot that was down slid from %s to %s" % [before[side], spot])
			if foot.down and not was_down[side]:
				landings[side] += 1
				if absf(spot.y - flight.top_at(spot)) > 0.001:
					fail("A boot landed off its tread, at %s" % spot)
			if spot.y < flight.top_at(spot) - 0.001:
				fail("A boot went through a step at %s" % spot)
		_check_with(gait, flight, body)
	# They take turns, though a foot may shuffle in once more to stand still.
	if motion != Vector3.ZERO:
		assert_int(absi(landings[0] - landings[1])).is_less_equal(1)
		if seconds * motion.length() > 1.5:
			assert_int(mini(landings[0], landings[1])).is_greater(0)
	return body


# Within a leg's reach of the body: a boot further off has been left behind.
func _check_with(gait: Gait, flight: StairFlight, body: Vector3) -> void:
	for side: int in 2:
		var off: float = _flat(gait.spot(side) - body)
		if off > 0.75:
			fail("Steps %.2f by %.2f: a boot is %.2f m from the body at %s" % [flight.step_height,
					flight.step_depth, off, body])


func _flat(off: Vector3) -> float:
	return Vector2(off.x, off.z).length()


func _flight(size: Vector2) -> StairFlight:
	var flight: StairFlight = StairFlight.new()
	auto_free(flight)
	flight.steps = 14
	flight.step_height = size.x
	flight.step_depth = size.y
	flight.first_height = size.x
	flight.landing_height = size.x * 15.0
	flight.width = 4.0
	return flight


# The long climb behind the house was a hair too steep to be one of these, and the
# knees snapped straight on every step down it.
func test_every_outdoor_flight_is_a_gentle_one() -> void:
	var landing: Node = auto_free(BACK_LANDING.instantiate())
	var flights: Array[Node] = landing.find_children("*", "StairFlight", true, false)
	assert_array(flights).is_not_empty()
	for found: Node in flights:
		var flight: StairFlight = found as StairFlight
		assert_float(flight.steepness()).override_failure_message(
				"%s is %.1f degrees" % [flight.name, flight.steepness()]).is_less(Gait.GENTLE)
