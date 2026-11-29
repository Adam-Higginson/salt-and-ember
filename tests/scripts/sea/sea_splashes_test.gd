extends GameTestSuite
## Tests for SeaSplashes: shaped splashes thrown up by sharp crests and round
## the posts, each with a puff of mist and a few big drops, that wear away.

const DUSK_SWELL: WaveSettings = preload("res://data/sea/dusk_swell.tres")
const POSTS: PackedVector2Array = [Vector2(22.6, 26.5), Vector2(25.4, 30.0)]

## Where each splash since the last clear was thrown up, and its shape.
var _at: Array[Vector3] = []
var _shapes: Array[int] = []


func before_test() -> void:
	_clear()


func test_a_crest_throws_a_splash_only_when_it_is_sharp_enough() -> void:
	var sharp: int = 0
	var flat: int = 0
	for i: int in 200:
		var still: Vector2 = Vector2(i * 1.37, i * -0.91)
		var time: float = i * 0.173
		var crest: float = Waves.crest_at(DUSK_SWELL, still, time)
		var splashes: bool = SeaSplashes.crest_splashes(DUSK_SWELL, still, time, 0.5)
		assert_bool(splashes).is_equal(crest >= 0.5)
		if splashes:
			sharp += 1
		else:
			flat += 1
	# The dusk swell has some crests that sharp, but most of the sea isn't.
	assert_int(sharp).is_greater(0)
	assert_int(flat).is_greater(sharp)


func test_crest_matches_the_water_shaders_sum() -> void:
	# v_crest in water.gdshaderinc: each layer's sideways push times its wave
	# number and amplitude, times sin(phase).
	var still: Vector2 = Vector2(3.0, -8.0)
	var time: float = 2.5
	var expected: float = 0.0
	for layer: WaveLayer in DUSK_SWELL.used_layers():
		var dir: Vector2 = layer.direction()
		var k: float = layer.wave_number()
		var phase: float = k * (dir.dot(still) - layer.speed() * time * DUSK_SWELL.time_scale)
		expected += layer.sideways() * k * layer.amplitude * sin(phase)
	assert_float(Waves.crest_at(DUSK_SWELL, still, time)).is_equal_approx(expected, 0.0001)


func test_crest_splashes_land_on_sharp_crests_round_the_boat() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.crest_tries = 6
	for i: int in 80:
		splashes.try_splashes(DUSK_SWELL, i * 0.31)
		for n: int in _at.size():
			var at: Vector3 = _at[n]
			# Search back for the still-water point it was thrown from.
			var still: Vector2 = Waves.still_point(DUSK_SWELL, Vector2(at.x, at.z), i * 0.31)
			assert_float(Waves.crest_at(DUSK_SWELL, still, i * 0.31)).is_greater(splashes.crest_from - 0.02)
			assert_float(Vector2(at.x, at.z).length()).is_less(splashes.radius + 2.0)
			assert_int(_shapes[n]).is_not_equal(SeaSplashes.Shape.CROWN)
		_clear()
		splashes.advance(splashes.piece_seconds)
	assert_int(splashes.pieces_up()).is_equal(0)


func test_nothing_splashes_when_no_crest_is_that_sharp() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.crest_from = 1.5
	for i: int in 40:
		splashes.try_splashes(DUSK_SWELL, i * 0.31)
	assert_int(_at.size()).is_equal(0)


func test_posts_throw_crowns_only_as_the_water_climbs_them() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.crest_from = 1.5
	splashes.posts = POSTS
	splashes.post_tries = 2
	splashes.post_rest = 0.0
	var crowns: int = 0
	for i: int in 300:
		var time: float = i * 0.13
		splashes.try_splashes(DUSK_SWELL, time)
		for n: int in _at.size():
			assert_int(_shapes[n]).is_equal(SeaSplashes.Shape.CROWN)
			var at: Vector3 = _at[n]
			var post: Vector2 = Vector2(at.x, at.z)
			assert_bool(POSTS.has(post)).is_true()
			assert_bool(SeaSplashes.post_splashes(DUSK_SWELL, post, splashes.post_radius,
					time, splashes.post_from)).is_true()
			crowns += 1
		_clear()
		splashes.advance(splashes.piece_seconds)
	assert_int(crowns).is_greater(0)


func test_the_water_must_be_rising_round_a_post() -> void:
	var post: Vector2 = POSTS[0]
	var spot: Vector2 = post + Vector2(0.35, 0.0)
	for i: int in 200:
		var time: float = i * 0.07
		var now: float = Waves.height_at(DUSK_SWELL, spot, time)
		var before: float = Waves.height_at(DUSK_SWELL, spot, time - 0.1)
		var expected: bool = now >= 0.12 and now > before
		assert_bool(SeaSplashes.post_splashes(DUSK_SWELL, post, 0.3, time, 0.12)).is_equal(expected)


func test_a_post_rests_after_a_crown() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.crest_from = 1.5
	splashes.posts = PackedVector2Array([POSTS[0]])
	splashes.post_rest = 100.0
	for i: int in 300:
		splashes.try_splashes(DUSK_SWELL, i * 0.13)
	assert_int(_at.size()).is_equal(1)


func test_waves_break_on_the_side_of_a_rock_they_come_from() -> void:
	var rolling: Vector2 = Vector2(0.6, -0.8)
	var centre: Vector2 = Vector2(5.0, -3.0)
	assert_vector(SeaSplashes.rock_spot(centre, 4.0, rolling, 0.0)) \
			.is_equal_approx(centre - rolling * 4.0, Vector2(0.001, 0.001))
	for spread: float in PackedFloat32Array([-1.0, -0.4, 0.3, 1.0]):
		var spot: Vector2 = SeaSplashes.rock_spot(centre, 4.0, rolling, spread)
		# On its waterline, facing into the waves.
		assert_float(spot.distance_to(centre)).is_equal_approx(4.0, 0.001)
		assert_float((spot - centre).dot(rolling)).is_less(0.0)


func test_rocks_throw_big_sheets_where_the_water_climbs_them() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.crest_from = 1.5
	splashes.rocks = PackedVector3Array([Vector3(5.0, -3.0, 4.0)])
	splashes.rock_rest = 0.0
	var rolling: Vector2 = SeaSplashes.rolling_direction(DUSK_SWELL)
	var sheets: int = 0
	for i: int in 300:
		var time: float = i * 0.13
		splashes.try_splashes(DUSK_SWELL, time)
		for n: int in _at.size():
			assert_int(_shapes[n]).is_equal(SeaSplashes.Shape.SHEET)
			var spot: Vector2 = Vector2(_at[n].x, _at[n].z)
			assert_float(spot.distance_to(Vector2(5.0, -3.0))).is_equal_approx(4.0, 0.001)
			assert_float((spot - Vector2(5.0, -3.0)).dot(rolling)).is_less(0.0)
			assert_bool(SeaSplashes.climbing(DUSK_SWELL, spot, time, splashes.post_from)).is_true()
			sheets += 1
		_clear()
		splashes.advance(splashes.piece_seconds)
	assert_int(sheets).is_greater(0)


func test_a_rock_rests_after_a_splash() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.crest_from = 1.5
	splashes.rocks = PackedVector3Array([Vector3(5.0, -3.0, 4.0)])
	splashes.rock_rest = 100.0
	for i: int in 300:
		splashes.try_splashes(DUSK_SWELL, i * 0.13)
	assert_int(_at.size()).is_equal(1)


func test_a_splash_is_a_shape_a_mist_and_a_few_drops_that_wear_away() -> void:
	var splashes: SeaSplashes = _new_splashes()
	splashes.drops_per_splash = 5
	splashes.splash(Vector3(1.0, 0.0, 2.0), SeaSplashes.Shape.LIP, Vector2(0.0, -1.0))
	assert_int(splashes.shapes_up(SeaSplashes.Shape.LIP)).is_equal(1)
	assert_int(splashes.mists_up()).is_equal(1)
	assert_int(splashes.drops_up()).is_equal(5)

	splashes.advance(splashes.piece_seconds * 0.5)
	assert_int(splashes.pieces_up()).is_equal(1)
	splashes.advance(splashes.piece_seconds * 0.6)
	assert_int(splashes.pieces_up()).is_equal(0)
	# The drops have fallen back in by the time they're done.
	splashes.advance(splashes.drop_seconds)
	assert_int(splashes.drops_up()).is_equal(0)
	splashes.advance(splashes.mist_seconds)
	assert_int(splashes.mists_up()).is_equal(0)


func test_only_so_many_of_a_shape_are_up_at_once() -> void:
	var splashes: SeaSplashes = _new_splashes()
	for i: int in SeaSplashes.MAX_PIECES + 3:
		splashes.splash(Vector3(i, 0.0, 0.0), SeaSplashes.Shape.SHEET, Vector2(1.0, 0.0))
	assert_int(splashes.shapes_up(SeaSplashes.Shape.SHEET)).is_equal(SeaSplashes.MAX_PIECES)
	assert_int(_at.size()).is_equal(SeaSplashes.MAX_PIECES)
	assert_int(splashes.drops_up()).is_less_equal(SeaSplashes.MAX_DROPS)


func test_splashes_are_thrown_the_way_the_sharpest_waves_roll() -> void:
	var sharpest: WaveLayer = null
	for layer: WaveLayer in DUSK_SWELL.used_layers():
		if sharpest == null or layer.sharpness() > sharpest.sharpness():
			sharpest = layer
	assert_vector(SeaSplashes.rolling_direction(DUSK_SWELL)).is_equal(sharpest.direction())


func _new_splashes() -> SeaSplashes:
	var splashes: SeaSplashes = SeaSplashes.new()
	auto_free(splashes)
	add_child(splashes)
	splashes.reseed(259)
	splashes.splashed.connect(_on_splashed)
	return splashes


func _on_splashed(at: Vector3, shape: int) -> void:
	_at.append(at)
	_shapes.append(shape)


func _clear() -> void:
	_at.clear()
	_shapes.clear()
