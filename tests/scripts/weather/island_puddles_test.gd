extends GameTestSuite
## Tests for the home island's puddles (#747): they fill towards the rain and
## drain slowly after it, never past it, the lanes' earth wet before them; and
## they're only put where water would stand and be seen: on a path, near a
## lamp, on gentle ground, apart from one another, and as many as asked for at
## most.

var _puddles: IslandPuddles = null


func before_test() -> void:
	_puddles = IslandPuddles.new()


func after_test() -> void:
	_puddles.free()


func test_puddles_fill_in_the_rain_and_drain_more_slowly_after() -> void:
	var filling: float = IslandPuddles.next_fill(0.0, 1.0, 1.0, 10.0, 100.0)
	assert_float(filling).is_greater(0.0)
	var draining: float = IslandPuddles.next_fill(1.0, 0.0, 1.0, 10.0, 100.0)
	assert_float(draining).is_less(1.0)
	assert_float(1.0 - draining).is_less(filling)


func test_puddles_never_fill_past_the_rain_or_drain_past_it() -> void:
	assert_float(IslandPuddles.next_fill(0.45, 0.5, 60.0, 10.0, 100.0)).is_equal(0.5)
	assert_float(IslandPuddles.next_fill(0.55, 0.5, 600.0, 10.0, 100.0)).is_equal(0.5)
	assert_float(IslandPuddles.next_fill(0.0, 3.0, 600.0, 10.0, 100.0)).is_equal(1.0)
	assert_float(IslandPuddles.next_fill(0.2, 0.0, 600.0, 10.0, 100.0)).is_equal(0.0)


func test_the_lanes_are_wet_before_the_puddles_fill_and_dry_with_them() -> void:
	assert_float(IslandPuddles.lanes_wet(0.0)).is_zero()
	assert_float(IslandPuddles.lanes_wet(0.5)).is_equal(1.0)
	assert_float(IslandPuddles.lanes_wet(0.1)).is_greater(0.1)
	assert_float(IslandPuddles.lanes_wet(0.1)).is_less(1.0)


func test_puddles_lie_on_the_path_near_a_lamp() -> void:
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(0.0, 3.0, 0.0)])
	var spots: PackedVector3Array = _puddles.choose([_straight_path(60.0)], lamps, _flat, null)
	assert_bool(spots.is_empty()).is_false()
	for spot: Vector3 in spots:
		assert_float(absf(spot.z)).is_less(1.0)
		assert_float(Vector2(spot.x, spot.z).length()).is_less_equal(_puddles.reach + 0.5)


func test_no_puddles_far_from_every_lamp() -> void:
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(500.0, 3.0, 0.0)])
	var spots: PackedVector3Array = _puddles.choose([_straight_path(60.0)], lamps, _flat, null)
	assert_bool(spots.is_empty()).is_true()


func test_no_puddles_on_steep_ground() -> void:
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(0.0, 3.0, 0.0)])
	var steep: Callable = func(x: float, _z: float) -> float: return 5.0 + x * 0.6
	var spots: PackedVector3Array = _puddles.choose([_straight_path(60.0)], lamps, steep, null)
	assert_bool(spots.is_empty()).is_true()


func test_puddles_keep_apart_and_to_the_count() -> void:
	_puddles.count = 4
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(0.0, 3.0, 0.0)])
	var spots: PackedVector3Array = _puddles.choose([_straight_path(60.0)], lamps, _flat, null)
	assert_int(spots.size()).is_greater(1)
	assert_int(spots.size()).is_less_equal(4)
	for i: int in spots.size():
		for j: int in range(i + 1, spots.size()):
			var apart: float = Vector2(spots[i].x - spots[j].x, spots[i].z - spots[j].z).length()
			assert_float(apart).is_greater_equal(_puddles.spacing)


func test_puddles_are_put_in_the_same_places_every_time() -> void:
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(0.0, 3.0, 0.0)])
	var first: PackedVector3Array = _puddles.choose([_straight_path(60.0)], lamps, _flat, null)
	var again: PackedVector3Array = _puddles.choose([_straight_path(60.0)], lamps, _flat, null)
	assert_array(Array(again)).is_equal(Array(first))


# A path along the x axis, through the lamp's foot, a point every half metre.
func _straight_path(length: float) -> PathLine:
	var line: PathLine = PathLine.new()
	var points: PackedVector3Array = PackedVector3Array()
	var x: float = -length * 0.5
	while x <= length * 0.5:
		points.append(Vector3(x, 1.0, 0.0))
		x += 0.5
	line.points = points
	return line


# Level ground a metre up, with a gentle wave so some spots sit lower.
func _flat(x: float, z: float) -> float:
	return 1.0 + sin(x * 0.7) * 0.03 + cos(z * 0.9) * 0.02
