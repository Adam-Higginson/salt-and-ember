extends GameTestSuite
## Tests for a single gull (#258): it sits on its perch, flies off when the
## boat comes within a few metres, and settles again later; and a gull that
## circles stays inside the island's bounds. Gulls are stepped by hand, so
## nothing here depends on a scene or the frame rate.

const STEP: float = 1.0 / 30.0
const FAR_BOAT: Vector3 = Vector3(500.0, 0.0, 500.0)
const CLOSE: Vector3 = Vector3(0.001, 0.001, 0.001)

var _wind: WindModel = null
var _perch_node: Node3D = null


func before_test() -> void:
	_wind = WindModel.new()
	_perch_node = auto_free(Node3D.new())
	add_child(_perch_node)
	_perch_node.global_position = Vector3(24.0, 0.0, 30.0)


func _perch() -> GullPerch:
	return GullPerch.make(GullPerch.Kind.JETTY, _perch_node, Vector3(1.0, 1.4, 0.0))


func _gull(seed_value: int = 1) -> Gull:
	var gull: Gull = auto_free(Gull.new())
	gull.seed_value = seed_value
	add_child(gull)
	return gull


func _run(gull: Gull, seconds: float, boat: Vector3) -> void:
	for i: int in int(seconds / STEP):
		gull.step(STEP, boat, _wind)


func test_a_gull_with_no_boat_near_sits_on_its_perch() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	gull.sit_on(perch, FAR_BOAT)
	assert_bool(gull.is_perched()).is_true()
	# Restless hops are 70 s or more away, so 30 s on it never leaves.
	_run(gull, 30.0, FAR_BOAT)
	assert_bool(gull.is_perched()).is_true()
	assert_vector(gull.position).is_equal_approx(perch.point(), CLOSE)


func test_a_gull_takes_off_when_the_boat_comes_within_range() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	gull.sit_on(perch, FAR_BOAT)
	var launched: Array[bool] = [false]
	gull.took_off.connect(func() -> void: launched[0] = true)
	# Just outside the longest nerve a gull has: it stays.
	_run(gull, 1.0, perch.point() + Vector3(Gull.FLEE_RANGE + 1.6, 0.0, 0.0))
	assert_bool(gull.is_perched()).is_true()
	# A few metres: it goes.
	_run(gull, 0.2, perch.point() + Vector3(2.0, -1.0, 0.0))
	assert_bool(launched[0]).is_true()
	assert_bool(gull.is_perched()).is_false()
	_run(gull, 4.0, perch.point() + Vector3(2.0, -1.0, 0.0))
	# Climbing away from it, well above the post.
	assert_float(gull.position.y).is_greater(perch.point().y + 3.0)


func test_a_gull_flies_away_from_the_boat_not_towards_it() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	gull.sit_on(perch, FAR_BOAT)
	var boat: Vector3 = perch.point() + Vector3(-3.0, 0.0, 0.0)
	_run(gull, 1.5, boat)
	assert_float(gull.position.distance_to(boat)).is_greater(perch.point().distance_to(boat))


func test_a_gull_settles_again_once_the_boat_has_gone() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	gull.sit_on(perch, FAR_BOAT)
	_run(gull, 0.5, perch.point() + Vector3(2.0, 0.0, 0.0))
	assert_bool(gull.is_perched()).is_false()
	var landed: Array[bool] = [false]
	gull.settled.connect(func() -> void: landed[0] = true)
	# The boat rows away; a couple of minutes later it's back on its post.
	_run(gull, 120.0, FAR_BOAT)
	assert_bool(landed[0]).is_true()
	assert_bool(gull.is_perched()).is_true()
	assert_vector(gull.position).is_equal_approx(perch.point(), CLOSE)


func test_a_gull_does_not_land_while_the_boat_is_still_close() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	gull.sit_on(perch, FAR_BOAT)
	# The boat lingers a few metres off; the gull keeps circling.
	_run(gull, 5.0, perch.point() + Vector3(0.0, 0.0, 2.0))
	_run(gull, 90.0, perch.point() + Vector3(0.0, -1.0, 8.0))
	assert_bool(gull.is_perched()).is_false()


func test_a_gull_already_in_range_when_it_is_set_up_starts_in_the_air() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	gull.sit_on(perch, perch.point() + Vector3(1.0, 0.0, 0.0))
	assert_bool(gull.is_perched()).is_false()


func test_a_perch_stays_on_its_fixed_point() -> void:
	var perch: GullPerch = _perch()
	var first: Vector3 = perch.point()
	assert_vector(first).is_equal(Vector3(25.0, 1.4, 30.0))
	var gull: Gull = _gull()
	gull.sit_on(perch, FAR_BOAT)
	_run(gull, 20.0, FAR_BOAT)
	assert_vector(perch.point()).is_equal(first)
	assert_vector(gull.position).is_equal_approx(first, CLOSE)


func test_a_circling_gull_stays_inside_the_islands_bounds_even_in_a_gale() -> void:
	var gull: Gull = _gull(7)
	gull.circle(HomeGulls.ISLAND_CENTRE, 34.0, 25.0, 0.8)
	_wind.strength = 3.0
	_wind.target_strength = 3.0
	for i: int in 3000:
		gull.step(STEP, FAR_BOAT, _wind)
		_wind.advance(STEP)
		assert_bool(HomeGulls.within_island(gull.position)).is_true()


func test_the_same_seed_gives_the_same_flight() -> void:
	var one: Gull = _gull(5)
	var two: Gull = _gull(5)
	one.sit_on(_perch(), FAR_BOAT)
	two.sit_on(_perch(), FAR_BOAT)
	var boat: Vector3 = _perch().point() + Vector3(1.0, 0.0, 1.0)
	_run(one, 40.0, boat)
	_run(two, 40.0, boat)
	assert_vector(one.position).is_equal(two.position)
	assert_int(one.state).is_equal(two.state)


func test_circling_loops_stay_well_above_the_terrain() -> void:
	var terrain: Terrain3D = new_test_terrain(14.0)
	# Every loop a gull can fly: the circlers' and a flushed gull's from each
	# kind of fixed spot, sampled all the way round with the bob added.
	var loops: Array[Gull] = []
	for seed_value: int in 6:
		var gull: Gull = _gull(seed_value)
		gull.circle(HomeGulls.ISLAND_CENTRE, 24.0 + 2.0 * float(seed_value), 26.0, float(seed_value))
		loops.append(gull)
	# A jetty post, two lamps and two roofs where home waters has them (#270).
	for spot: Vector3 in [Vector3(36.4, 0.8, 4.5), Vector3(39.6, 4.4, 5.0), Vector3(28.3, 8.5, 26.7),
			Vector3(-5.0, 25.5, 40.0), Vector3(23.3, 16.3, 30.0), Vector3(16.7, 37.6, 80.0)]:
		var gull: Gull = _gull(3)
		gull.sit_on(GullPerch.make(GullPerch.Kind.ROOF, null, spot), spot + Vector3(1.0, 0.0, 0.0))
		loops.append(gull)
	for gull: Gull in loops:
		for i: int in 64:
			var at: Vector2 = gull.circuit_centre + Vector2.from_angle(TAU * float(i) / 64.0) \
					* gull.circuit_radius
			assert_float(gull.circuit_height - 1.2 - GroundSnap.height_or_sea(terrain, at.x, at.y)) \
					.is_greater(Gull.GROUND_MARGIN - 1.7)


func test_a_flushed_gull_never_flies_into_the_ground() -> void:
	var terrain: Terrain3D = new_test_terrain(6.0)
	for spot: Vector3 in [Vector3(28.3, 8.5, 26.7), Vector3(-5.0, 25.5, 40.0),
			Vector3(23.3, 16.3, 30.0)]:
		var gull: Gull = _gull(4)
		gull.sit_on(GullPerch.make(GullPerch.Kind.ROOF, null, spot), FAR_BOAT)
		for i: int in 120:
			gull.step(STEP, spot + Vector3(2.0, -4.0, 2.0), _wind)
		for i: int in 4000:
			gull.step(STEP, FAR_BOAT, _wind)
			if not gull.is_perched():
				var ground: float = GroundSnap.height_or_sea(terrain, gull.position.x, gull.position.z)
				assert_float(gull.position.y).is_greater(ground - 0.3)


func test_a_flushed_gull_loops_well_above_its_perch_and_away_from_the_boat() -> void:
	var gull: Gull = _gull(4)
	var perch: GullPerch = _perch()
	gull.sit_on(perch, FAR_BOAT)
	var boat: Vector3 = perch.point() + Vector3(2.0, -1.0, 0.0)
	_run(gull, 0.2, boat)
	assert_float(gull.circuit_height).is_greater(perch.point().y + Gull.FLUSHED_HEIGHT.x - 0.1)
	# Once it has settled into its loop it stays well clear of where the boat is.
	_run(gull, 6.0, boat)
	for i: int in 600:
		gull.step(STEP, boat, _wind)
		assert_float(gull.position.distance_to(boat)).is_greater(8.0)


func test_a_returning_boat_interrupts_the_flare_without_moving_the_perch() -> void:
	var gull: Gull = _gull()
	var perch: GullPerch = _perch()
	var start: Vector3 = perch.point()
	gull.sit_on(perch, start + Vector3.RIGHT)
	var landed: Array[int] = [0]
	gull.settled.connect(func() -> void: landed[0] += 1)
	for i: int in 2400:
		gull.step(STEP, FAR_BOAT, _wind)
		if gull.state == Gull.State.LANDING and gull.position.distance_to(start) < 0.27:
			break
	assert_int(gull.state).is_equal(Gull.State.LANDING)
	assert_float(gull.position.distance_to(start)).is_less(0.27)
	gull.step(STEP, start + Vector3.RIGHT, _wind)
	assert_int(gull.state).is_equal(Gull.State.CIRCLING)
	assert_int(landed[0]).is_equal(0)
	_run(gull, 35.0, FAR_BOAT)
	assert_bool(gull.is_perched()).is_true()
	assert_int(landed[0]).is_equal(1)
	assert_vector(gull.position).is_equal_approx(start, CLOSE)
	assert_vector(perch.point()).is_equal_approx(start, CLOSE)
