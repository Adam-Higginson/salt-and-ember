extends GameTestSuite
## Tests for BoatWake: the rowboat's foam trail, which ages and fades, is
## longer the faster the boat goes, and its bow wave, which grows with speed.

const WAKE_SCENE: String = "res://scenes/prototype/weather/boat_wake.tscn"
const BOAT_SCENE: String = "res://scenes/prototype/intro/rowboat.tscn"
const TICK: float = 1.0 / 60.0


func test_relocating_the_boat_leaves_no_trail_to_its_previous_position() -> void:
	var wake: BoatWake = _new_wake()
	_row(wake, 2.0, 2.0)
	wake.clear_trail()
	wake.lay(Vector2(100, 100), 2.0, TICK)
	assert_int(wake.spot_count()).is_equal(1)
	assert_float(wake.trail_length()).is_zero()
	assert_float(wake.power_at(0)).is_greater(0.0)


func test_a_still_boat_leaves_no_wake() -> void:
	var wake: BoatWake = _new_wake()
	_row(wake, 0.1, 3.0)
	assert_int(wake.spot_count()).is_equal(0)


func test_the_wake_ages_and_is_gone_once_the_boat_stops() -> void:
	var wake: BoatWake = _new_wake()
	var stern: Vector2 = _row(wake, 2.0, 2.0)
	assert_int(wake.spot_count()).is_greater(5)
	# Oldest first: each spot is younger than the one before.
	for i: int in range(1, wake.spot_count()):
		assert_float(wake.age_of(i)).is_less_equal(wake.age_of(i - 1))
	assert_float(wake.age_of(0)).is_greater(0.4)
	assert_float(wake.age_of(wake.spot_count() - 1)).is_less(0.05)
	var before: float = wake.age_of(0)

	# Stopped: nothing new is laid, the old foam goes on ageing and goes.
	wake.lay(stern, 0.0, 0.5)
	assert_float(wake.age_of(0)).is_greater(before)
	for i: int in int(wake.seconds / TICK) + 2:
		wake.lay(stern, 0.0, TICK)
	assert_int(wake.spot_count()).is_equal(0)


func test_a_faster_boat_leaves_a_longer_wake() -> void:
	var slow: BoatWake = _new_wake()
	var fast: BoatWake = _new_wake()
	_row(slow, 1.0, 8.0)
	_row(fast, 2.5, 8.0)
	# About as long as the boat goes in the wake's lifetime.
	assert_float(slow.trail_length()).is_equal_approx(1.0 * slow.seconds, slow.spacing * 2.0)
	assert_float(fast.trail_length()).is_equal_approx(2.5 * fast.seconds, fast.spacing * 2.0)
	assert_float(fast.trail_length()).is_greater(slow.trail_length() * 2.0)


func test_the_wake_opens_into_a_v_behind_the_stern() -> void:
	var wake: BoatWake = _new_wake()
	var near: float = wake.half_width_at(0.0, 0.0, 1.0)
	var far: float = wake.half_width_at(6.0, 0.0, 1.0)
	# About as wide as a real boat's wake: a third of the way back, each side.
	assert_float(far - near).is_equal_approx(6.0 * wake.spread, 0.001)
	assert_float(far).is_greater(near * 3.0)
	# And it spreads a little more as it ages.
	assert_float(wake.half_width_at(6.0, 1.0, 1.0)).is_greater(far)


func test_foam_laid_faster_is_stronger() -> void:
	var wake: BoatWake = _new_wake()
	var stern: Vector2 = _row(wake, 0.8, 1.0)
	_row(wake, 3.0, 1.0, stern)
	assert_float(wake.power_at(0)).is_less(wake.power_at(wake.spot_count() - 1))
	assert_float(wake.power_at(wake.spot_count() - 1)).is_equal(1.0)
	assert_float(BoatWake.power_of(0.1, 0.25, 2.4)).is_equal(0.0)


func test_the_bow_wave_grows_with_speed_ahead() -> void:
	assert_float(BoatWake.bow_strength(0.0, 0.35, 2.4)).is_equal(0.0)
	assert_float(BoatWake.bow_strength(0.3, 0.35, 2.4)).is_equal(0.0)
	# Backing water throws no bow wave.
	assert_float(BoatWake.bow_strength(-2.0, 0.35, 2.4)).is_equal(0.0)
	assert_float(BoatWake.bow_strength(2.4, 0.35, 2.4)).is_equal(1.0)
	assert_float(BoatWake.bow_strength(5.0, 0.35, 2.4)).is_equal(1.0)
	var last: float = 0.0
	for i: int in 20:
		var strength: float = BoatWake.bow_strength(0.35 + i * 0.1, 0.35, 2.4)
		assert_float(strength).is_greater_equal(last)
		last = strength
	assert_float(BoatWake.bow_strength(1.4, 0.35, 2.4)).is_between(0.2, 0.8)


func test_it_follows_the_rowboat_it_sits_on() -> void:
	var boat: Rowboat = (load(BOAT_SCENE) as PackedScene).instantiate() as Rowboat
	boat.controls_enabled = false
	auto_free(boat)
	add_child(boat)
	var wake: BoatWake = (load(WAKE_SCENE) as PackedScene).instantiate() as BoatWake
	boat.add_child(wake)
	boat.velocity = Rowboat.forward_of(boat.heading) * 2.4
	for i: int in 30:
		boat.position += Vector3(boat.velocity.x, 0.0, boat.velocity.y) * TICK
		wake._process(TICK)
	assert_float(wake.bow_wave()).is_equal_approx(1.0, 0.001)
	assert_int(wake.spot_count()).is_greater(2)
	boat.velocity = Vector2.ZERO
	wake._process(TICK)
	assert_float(wake.bow_wave()).is_equal(0.0)


func test_the_bow_wave_mesh_has_two_sides() -> void:
	var mesh: ArrayMesh = BoatWake.bow_mesh(8)
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var port: int = 0
	var starboard: int = 0
	for point: Vector3 in points:
		if point.x < -0.01:
			port += 1
		elif point.x > 0.01:
			starboard += 1
	assert_int(port).is_equal(starboard)
	assert_int(port).is_greater(0)


func _new_wake() -> BoatWake:
	var wake: BoatWake = BoatWake.new()
	auto_free(wake)
	return wake


# Rows the stern along -Z at [param speed] for [param seconds], from
# [param from]; returns where it got to.
func _row(wake: BoatWake, speed: float, seconds: float, from: Vector2 = Vector2.ZERO) -> Vector2:
	var stern: Vector2 = from
	for i: int in int(seconds / TICK):
		stern += Vector2(0.0, -speed * TICK)
		wake.lay(stern, speed, TICK)
	return stern
