extends GameTestSuite
## The waves coming in to the reef's shore (#1143): they come from the sea, never stand taller
## than the water can hold, leave the open sea alone, and carry a swimmer towards the land.

const TALL: float = 0.85
## Down the beach by the falls, from out at sea to the sand.
const BEACH: Array[Vector2] = [Vector2(-14.0, -24.0), Vector2(-14.0, -14.0), Vector2(-14.0, -6.0),
		Vector2(-14.0, 0.0)]


func test_a_wave_gets_to_the_beach_after_it_passes_the_reef() -> void:
	var before: float = -INF
	for spot: Vector2 in BEACH:
		var when: float = _next_crest(spot, 100.0 if before == -INF else before)
		assert_float(when).is_greater(before)
		assert_float(when - before if before > 0.0 else 1.0).is_less(ReefSurf.EVERY * 1.5)
		before = when


func test_no_wave_stands_taller_than_the_water_can_hold() -> void:
	for spot: Vector2 in BEACH:
		var deep: float = maxf(-ReefBed.at(spot).x, 0.0)
		for tick: int in 200:
			var wave: ReefSurf = ReefSurf.at(spot, tick * 0.25, TALL)
			assert_float(wave.tall).is_less_equal(deep + 0.1)
			assert_bool(is_finite(wave.level)).is_true()


func test_waves_break_in_the_shallows_and_not_out_at_sea() -> void:
	assert_float(_most_broken(BEACH[0])).is_equal(0.0)
	assert_float(_most_broken(BEACH[3])).is_greater(0.9)


func test_far_out_and_with_the_surf_off_the_sea_is_only_the_sea() -> void:
	assert_float(ReefSurf.at(Vector2(0.0, -400.0), 30.0, TALL).level).is_equal(0.0)
	assert_float(ReefSurf.at(BEACH[2], 30.0, 0.0).level).is_equal(0.0)


func test_a_breaking_wave_carries_you_towards_the_beach() -> void:
	var spot: Vector2 = BEACH[3]
	var wave: ReefSurf = ReefSurf.at(spot, _next_crest(spot, 100.0) - 0.2, TALL)
	assert_float(wave.carries().y).is_greater(0.0)
	assert_float(wave.carries().length()).is_less(3.0)


func test_swimming_in_with_a_wave_is_quicker_than_swimming_alone() -> void:
	var alone: float = ReefFeel.new().paddle_speed
	var caught: int = 0
	for start: int in 13:
		var spot: Vector2 = Vector2(-14.0, -8.0)
		var speed: Vector2 = Vector2.ZERO
		var time: float = 100.0 + start * 0.5
		var began: float = time
		while spot.y < 0.0 and time - began < 10.0:
			var wave: ReefSurf = ReefSurf.at(spot, time, TALL)
			var swims: Vector2 = Vector2(0.0, alone)
			var grip: float = ReefSurf.HOLD if wave.catches(swims) else 3.4
			speed = speed.lerp(wave.ride(swims), 1.0 - exp(-grip / 60.0))
			spot += speed / 60.0
			time += 1.0 / 60.0
		if time - began < 8.0 / alone * 0.9:
			caught += 1
	# Not every time, or there would be nothing to it; but often enough to find.
	assert_int(caught).is_between(3, 10)


func test_anybody_can_paddle_out_through_the_waves() -> void:
	for start: int in 7:
		var spot: Vector2 = Vector2(-14.0, -1.0)
		var speed: Vector2 = Vector2.ZERO
		var time: float = 100.0 + start
		var began: float = time
		while spot.y > -14.0 and time - began < 60.0:
			var wave: ReefSurf = ReefSurf.at(spot, time, TALL)
			speed = speed.lerp(wave.ride(Vector2(0.0, -ReefFeel.new().paddle_speed)),
					1.0 - exp(-3.4 / 60.0))
			spot += speed / 60.0
			time += 1.0 / 60.0
		assert_float(time - began).is_less(20.0)


func _next_crest(spot: Vector2, from: float) -> float:
	var at: float = from + 0.05
	var was: float = ReefSurf.at(spot, at, TALL).behind
	for tick: int in 400:
		at += 0.05
		var now: float = ReefSurf.at(spot, at, TALL).behind
		if was < 0.0 and now >= 0.0:
			return at
		was = now
	return INF


func _most_broken(spot: Vector2) -> float:
	var most: float = 0.0
	for tick: int in 200:
		most = maxf(most, ReefSurf.at(spot, tick * 0.25, TALL).broken)
	return most
