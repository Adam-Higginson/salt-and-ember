extends GameTestSuite
## Tests for the grassy ledges that band the home island's steeper faces
## (#281): seen from the sea they make the terraces read as green bands over
## rock, but never by the paths or the cottages, where you'd see them close.

var _shape: HomeIslandShape = HomeIslandShape.new()
var _paint: HomeIslandPaint = null


func before() -> void:
	_paint = HomeIslandPaint.new(_shape)


func test_ledges_band_the_steep_faces_away_from_the_paths() -> void:
	var on_ledge: int = 0
	var steep: int = 0
	var wrong: PackedStringArray = []
	var x: float = -60.0
	while x <= 60.0:
		var z: float = 10.0
		while z <= 130.0:
			var h: float = _shape.height_at(x, z)
			var slope: float = _slope(x, z)
			var ledge: float = _paint.ledge_at(x, z, h, slope)
			if ledge < 0.0 or ledge > 1.0:
				wrong.append("%.2f out of range at (%.0f, %.0f)" % [ledge, x, z])
			if ledge > 0.0 and (_shape.path_at(x, z).x < HomeIslandPaint.LEDGE_PATH_CLEAR.x or h < 3.0):
				wrong.append("a ledge by the path or the sea at (%.0f, %.0f)" % [x, z])
			if slope > 1.0 and slope < HomeIslandPaint.LEDGE_STEEPEST - 0.5 and h > 6.0 \
					and _shape.path_at(x, z).x > HomeIslandPaint.LEDGE_PATH_CLEAR.y:
				steep += 1
				if ledge > 0.5:
					on_ledge += 1
			z += 1.5
		x += 1.5
	assert_array(wrong).is_empty()
	# About a third of those faces carry a ledge's grass: bands, not a blanket.
	assert_int(steep).is_greater(100)
	var share: float = float(on_ledge) / steep
	assert_float(share).is_between(0.15, 0.5)


func test_ledges_turn_steep_ground_to_grass_in_the_paint() -> void:
	# Somewhere steep enough to be rock, on a ledge: painted grass there.
	var found: bool = false
	var x: float = -60.0
	while x <= 60.0 and not found:
		var z: float = 10.0
		while z <= 130.0 and not found:
			var h: float = _shape.height_at(x, z)
			var slope: float = _slope(x, z)
			if slope > HomeIslandPaint.ROCK_TO + 0.2 and _paint.ledge_at(x, z, h, slope) > 0.95 \
					and _paint.coast_rock(x, z, h) < 0.01:
				var spot: HomeIslandPaint.Spot = _paint.spot_at(x, z, h, slope)
				assert_float(spot.share(HomeIslandPaint.GRASS)).is_greater(0.5)
				found = true
			z += 1.0
		x += 1.0
	assert_bool(found).is_true()


func _slope(x: float, z: float) -> float:
	var gx: float = _shape.height_at(x + 0.5, z) - _shape.height_at(x - 0.5, z)
	var gz: float = _shape.height_at(x, z + 0.5) - _shape.height_at(x, z - 0.5)
	return Vector2(gx, gz).length()
