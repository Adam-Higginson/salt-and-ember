extends GameTestSuite
## Tests for the home island's low fog (#747): its cards stand along the paths
## and across the island's ground, on the sea only where the open grid reaches
## past the shore and never where a path runs out over the water, each on
## whatever is under it, and in the same places every time.

var _cards: IslandFogCards = null


func before_test() -> void:
	_cards = IslandFogCards.new()


func after_test() -> void:
	_cards.free()


func test_cards_stand_along_a_path_on_the_ground() -> void:
	var places: PackedVector3Array = _cards.choose([_straight_path(60.0)], Rect2(), _land, null)
	assert_bool(places.is_empty()).is_false()
	for place: Vector3 in places:
		assert_float(absf(place.z)).is_less(0.5)
		assert_float(place.y).is_equal_approx(_land(place.x, place.z), 0.001)


func test_a_path_running_out_over_the_water_has_no_cards_there() -> void:
	var places: PackedVector3Array = _cards.choose([_straight_path(60.0)], Rect2(), _sea, null)
	assert_bool(places.is_empty()).is_true()


func test_the_open_grid_covers_the_ground_and_lays_mist_on_the_water() -> void:
	var area: Rect2 = Rect2(-60.0, -60.0, 120.0, 120.0)
	var places: PackedVector3Array = _cards.choose([], area, _half_land, null)
	var on_land: int = 0
	var on_water: int = 0
	for place: Vector3 in places:
		assert_bool(area.grow(IslandFogCards.GROUND_STEP).has_point(Vector2(place.x, place.z))).is_true()
		if _half_land(place.x, place.z) >= 1.0:
			on_land += 1
			assert_float(place.y).is_equal_approx(_half_land(place.x, place.z), 0.001)
		else:
			on_water += 1
			assert_float(place.y).is_zero()
	assert_int(on_land).is_greater(0)
	assert_int(on_water).is_greater(0)


func test_cards_are_put_in_the_same_places_every_time() -> void:
	var area: Rect2 = Rect2(-60.0, -60.0, 120.0, 120.0)
	var first: PackedVector3Array = _cards.choose([_straight_path(60.0)], area, _half_land, null)
	var again: PackedVector3Array = _cards.choose([_straight_path(60.0)], area, _half_land, null)
	assert_array(Array(again)).is_equal(Array(first))


# A path along the x axis, a point every half metre.
func _straight_path(length: float) -> PathLine:
	var line: PathLine = PathLine.new()
	var points: PackedVector3Array = PackedVector3Array()
	var x: float = -length * 0.5
	while x <= length * 0.5:
		points.append(Vector3(x, 2.0, 0.0))
		x += 0.5
	line.points = points
	return line


# Gentle ground a few metres up.
func _land(x: float, z: float) -> float:
	return 3.0 + sin(x * 0.3) * 0.5 + cos(z * 0.2) * 0.4


# Nothing but sea.
func _sea(_x: float, _z: float) -> float:
	return NAN


# Land to the east of x = 0, sea to the west.
func _half_land(x: float, z: float) -> float:
	return _land(x, z) if x > 0.0 else NAN
