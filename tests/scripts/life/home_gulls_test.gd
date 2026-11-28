extends GameTestSuite
## Tests for the flock (#258): how many gulls there are, that each perched one
## sits on a distinct fixed spot, that the same seed seats the same gulls, and
## that the gulls on the jetty fly off when the boat comes near.

const STEP: float = 1.0 / 30.0
const FAR_BOAT: Vector3 = Vector3(500.0, 0.0, 500.0)
const CLOSE: Vector3 = Vector3(0.001, 0.001, 0.001)

var _jetty: Node3D = null
var _buoy: Node3D = null
var _cottages: Array[Node3D] = []
var _lamps: Array[Node3D] = []


func before_test() -> void:
	_jetty = _node(Vector3(24.0, 0.0, 31.5))
	for i: int in 4:
		var post: Node3D = Node3D.new()
		post.name = "PilePort%d" % i
		post.position = Vector3(-1.4, -0.6, -5.0 + 3.5 * float(i))
		_jetty.add_child(post)
	_buoy = _node(Vector3(-10.0, 0.0, -120.0))
	_cottages = [_node(Vector3(14.0, 8.5, 46.0)), _node(Vector3(-14.0, 12.3, 50.0)),
			_node(Vector3(22.0, 14.1, 64.0))]
	_lamps = [_node(Vector3(25.8, 1.3, 27.0)), _node(Vector3(21.5, 1.6, 38.5))]


func _node(at: Vector3) -> Node3D:
	var node: Node3D = auto_free(Node3D.new())
	add_child(node)
	node.global_position = at
	return node


func _flock(seed_value: int = 258) -> HomeGulls:
	var flock: HomeGulls = auto_free(HomeGulls.new())
	flock.seed_value = seed_value
	add_child(flock)
	var perches: Array[GullPerch] = HomeGulls.jetty_perches(_jetty)
	perches.append_array(HomeGulls.buoy_perches(_buoy))
	for cottage: Node3D in _cottages:
		perches.append_array(HomeGulls.roof_perches(cottage))
	for lamp: Node3D in _lamps:
		perches.append_array(HomeGulls.lamp_perches(lamp))
	flock.candidates = perches
	flock.populate(FAR_BOAT)
	return flock


func test_the_flock_is_a_handful_not_a_crowd() -> void:
	var flock: HomeGulls = _flock()
	assert_int(flock.gulls.size()).is_between(6, 10)
	assert_int(flock.perched_count()).is_equal(6)


func test_each_perched_gull_sits_on_its_own_fixed_spot() -> void:
	var flock: HomeGulls = _flock()
	var taken: Array[Vector3] = []
	flock.step(1.0, FAR_BOAT, WindModel.new())
	for gull: Gull in flock.gulls:
		if gull.perch == null:
			continue
		var spot: Vector3 = gull.perch.point()
		assert_bool(taken.has(spot)).is_false()
		taken.append(spot)
		assert_vector(gull.position).is_equal_approx(spot, CLOSE)


func test_perches_are_on_the_jetty_buoy_roofs_and_lamps_only() -> void:
	var flock: HomeGulls = _flock()
	var kinds: Array[int] = []
	for gull: Gull in flock.gulls:
		if gull.perch != null:
			kinds.append(gull.perch.kind)
	assert_int(kinds.count(GullPerch.Kind.JETTY)).is_equal(2)
	assert_int(kinds.count(GullPerch.Kind.BUOY)).is_equal(1)
	assert_int(kinds.count(GullPerch.Kind.ROOF)).is_equal(2)
	assert_int(kinds.count(GullPerch.Kind.LAMP)).is_equal(1)


func test_every_circler_spawns_inside_the_island_bounds() -> void:
	for seed_value: int in [1, 2, 3, 258, 9999]:
		var flock: HomeGulls = _flock(seed_value)
		for gull: Gull in flock.gulls:
			if gull.perch == null:
				assert_bool(HomeGulls.within_island(gull.position)).is_true()


func test_the_island_gulls_sit_inside_the_island_bounds() -> void:
	var flock: HomeGulls = _flock()
	for gull: Gull in flock.gulls:
		if gull.perch != null and gull.perch.kind != GullPerch.Kind.BUOY:
			assert_bool(HomeGulls.within_island(gull.position)).is_true()


func test_the_same_seed_seats_the_same_gulls() -> void:
	var one: HomeGulls = _flock(31)
	var two: HomeGulls = _flock(31)
	for i: int in one.gulls.size():
		assert_vector(one.gulls[i].position).is_equal(two.gulls[i].position)
	var other: HomeGulls = _flock(32)
	var same: bool = true
	for i: int in one.gulls.size():
		same = same and one.gulls[i].position.is_equal_approx(other.gulls[i].position)
	assert_bool(same).is_false()


func test_a_jetty_gull_flies_off_when_the_boat_comes_near_and_lands_again() -> void:
	var flock: HomeGulls = _flock()
	var wind: WindModel = WindModel.new()
	var scared: Gull = null
	for gull: Gull in flock.gulls:
		if gull.perch != null and gull.perch.kind == GullPerch.Kind.JETTY:
			scared = gull
			break
	var landed: Array[bool] = [false]
	scared.settled.connect(func() -> void: landed[0] = true)
	var boat: Vector3 = scared.perch.point() + Vector3(2.0, -1.0, 0.0)
	for i: int in 30:
		flock.step(STEP, boat, wind)
	assert_bool(scared.is_perched()).is_false()
	# The roof, lamp and buoy gulls were nowhere near it.
	for gull: Gull in flock.gulls:
		if gull.perch != null and gull.perch.kind in [GullPerch.Kind.ROOF, GullPerch.Kind.BUOY]:
			assert_bool(gull.is_perched()).is_true()
	# Within the minute it's circled and settled on the very same post.
	var spot: Vector3 = scared.perch.point()
	for i: int in 1800:
		flock.step(STEP, FAR_BOAT, wind)
		if landed[0]:
			break
	assert_bool(landed[0]).is_true()
	assert_vector(scared.position).is_equal_approx(spot, CLOSE)
