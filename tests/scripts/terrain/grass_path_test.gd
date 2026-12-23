extends GameTestSuite
## Tests for the pressed-grass path and the cleared footprint (#643): the grass
## inside a ribbon is shorter and sparser than its surroundings, a cleared
## footprint has none, the edge fades, and the same square always grows the
## same grass. They test the rules, not how it looks.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## A spot in the middle meadow with grass round it.
const SPOT: Vector3 = Vector3(1.0, 16.0, 30.6)
## A spot beside it where the grass is thick (the point under SPOT itself is not).
const THICK: Vector3 = Vector3(1.0, 16.0, 27.6)

var _island: Node3D = null
var _grass: IslandGrass = null


func before_test() -> void:
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(_island)
	_grass = _island.get_node("Grass") as IslandGrass
	_grass.enabled = false


func after_test() -> void:
	_island.free()


func _path(from: Vector2, to: Vector2) -> GrassPath:
	var path: GrassPath = GrassPath.new()
	path.points = PackedVector3Array([Vector3(from.x, 0.0, from.y), Vector3(to.x, 0.0, to.y)])
	path.width = 1.0
	path.tuft_chance = 0.0
	path.ragged = 0.0
	_island.add_child(path)
	return path


## The blades in the squares round SPOT: [count, summed height] of those within
## [param inside] of the line x = SPOT.x, and the same for those in the band
## [param outside_low] to [param outside_high] away.
func _measure(inside: float, outside_low: float, outside_high: float) -> Array[float]:
	var found: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var middle: Vector2i = Vector2i(floori(SPOT.x / IslandGrass.CHUNK), floori(SPOT.z / IslandGrass.CHUNK))
	for j: int in range(-1, 2):
		for i: int in range(-1, 2):
			var grown: IslandGrass.Growth = _grass.growth(middle + Vector2i(i, j))
			for place: Transform3D in grown.blades:
				var off: float = absf(place.origin.x - SPOT.x)
				if absf(place.origin.z - SPOT.z) > 6.0:
					continue
				if off < inside:
					found[0] += 1.0
					found[1] += place.basis.y.length()
				elif off > outside_low and off < outside_high:
					found[2] += 1.0
					found[3] += place.basis.y.length()
	return found


func test_grass_in_the_ribbon_is_shorter_and_sparser() -> void:
	var before: Array[float] = _measure(0.3, 1.2, 2.2)
	assert_float(before[0]).override_failure_message("no grass to compare").is_greater(20.0)
	_path(Vector2(SPOT.x, SPOT.z - 8.0), Vector2(SPOT.x, SPOT.z + 8.0))
	_grass.regrow()
	var after: Array[float] = _measure(0.3, 1.2, 2.2)
	# Fewer tufts inside the ribbon than the same strip had, and shorter ones.
	assert_float(after[0]).is_less(before[0])
	assert_float(after[1] / after[0]).is_less(before[1] / before[0])
	# Beside the ribbon nothing changed.
	assert_float(after[2]).is_equal(before[2])
	assert_float(after[3]).is_equal_approx(before[3], 0.001)


func test_a_cleared_footprint_has_no_grass() -> void:
	var clearing: GrassClearing = GrassClearing.new()
	clearing.half_extents = Vector2(2.0, 2.0)
	clearing.position = Vector3(THICK.x, 0.0, THICK.z)
	assert_float(_grass.density(THICK.x, THICK.z)).override_failure_message("no grass to clear").is_greater(0.5)
	_island.add_child(clearing)
	_grass.regrow()
	assert_float(_grass.density(THICK.x, THICK.z)).is_equal(0.0)
	assert_float(_grass.density(THICK.x + 1.9, THICK.z - 1.9)).is_equal(0.0)
	var middle: Vector2i = Vector2i(floori(SPOT.x / IslandGrass.CHUNK), floori(SPOT.z / IslandGrass.CHUNK))
	for j: int in range(-1, 2):
		for i: int in range(-1, 2):
			var grown: IslandGrass.Growth = _grass.growth(middle + Vector2i(i, j))
			for place: Transform3D in grown.blades + grown.flowers:
				var flat: Vector2 = Vector2(place.origin.x - THICK.x, place.origin.z - THICK.z)
				assert_bool(absf(flat.x) < 2.0 and absf(flat.y) < 2.0).is_false()


func test_a_clearing_can_be_a_polygon() -> void:
	var clearing: GrassClearing = GrassClearing.new()
	clearing.outline = PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(0, 4)])
	clearing.margin = 0.5
	_island.add_child(clearing)
	assert_float(clearing.weight_at(Vector2(1.0, 1.0))).is_equal(1.0)
	assert_float(clearing.weight_at(Vector2(4.0, 4.0))).is_equal(0.0)
	var near: float = clearing.weight_at(Vector2(2.2, 2.2))
	assert_float(near).is_between(0.0, 1.0)


func test_the_ribbon_fades_from_its_middle_out_through_the_edge() -> void:
	var path: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 10.0))
	path.edge_fade = 0.5
	var last: float = 2.0
	for step: int in 12:
		var weight: float = path.weight_at(Vector2(0.15 * float(step), 5.0))
		assert_float(weight).is_less_equal(last + 0.0001)
		last = weight
	assert_float(path.weight_at(Vector2(0.0, 5.0))).is_equal(1.0)
	assert_float(path.weight_at(Vector2(2.0, 5.0))).is_equal(0.0)


func test_width_and_edge_are_the_builders() -> void:
	var path: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 10.0))
	path.width = 2.0
	path.edge_fade = 0.1
	assert_float(path.weight_at(Vector2(0.9, 5.0))).is_equal(1.0)
	assert_float(path.weight_at(Vector2(1.3, 5.0))).is_equal(0.0)


func test_flowers_thin_in_the_middle_and_gather_at_the_edges() -> void:
	var path: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 10.0))
	path.edge_fade = 0.6
	var middle: Vector4 = path.change_at(Vector2(0.0, 5.0), 0.9)
	var edge: Vector4 = path.change_at(Vector2(0.95, 5.0), 0.9)
	assert_float(middle.z).is_less(1.0)
	assert_float(edge.z).is_greater(1.0)


func test_some_tufts_stay_tall() -> void:
	var path: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 10.0))
	path.tuft_chance = 0.5
	var tall: Vector4 = path.change_at(Vector2(0.0, 5.0), 0.1)
	var pressed: Vector4 = path.change_at(Vector2(0.0, 5.0), 0.9)
	assert_float(tall.y).is_equal(1.0)
	assert_float(pressed.y).is_less(1.0)


func test_the_same_square_grows_the_same_grass_with_a_path() -> void:
	_path(Vector2(SPOT.x, SPOT.z - 8.0), Vector2(SPOT.x, SPOT.z + 8.0))
	_grass.regrow()
	var cell: Vector2i = Vector2i(floori(SPOT.x / IslandGrass.CHUNK), floori(SPOT.z / IslandGrass.CHUNK))
	var first: IslandGrass.Growth = _grass.growth(cell)
	var second: IslandGrass.Growth = _grass.growth(cell)
	assert_int(first.blades.size()).is_equal(second.blades.size())
	assert_array(first.blade_ranks).is_equal(second.blade_ranks)


func test_a_path_set_up_by_a_builder_needs_nothing_else() -> void:
	var path: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 3.0))
	assert_bool(path.is_in_group(GrassPath.GROUP)).is_true()


func test_a_raised_and_tilted_clearing_covers_the_ground_under_it() -> void:
	var clearing: GrassClearing = GrassClearing.new()
	clearing.half_extents = Vector2(2.0, 2.0)
	clearing.margin = 0.0
	_island.add_child(clearing)
	clearing.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(40.0)), Vector3(10.0, 8.0, 10.0))
	# Tilted 40 degrees about X, the box's depth shrinks on the ground; its middle
	# is still straight below it, whatever the height.
	assert_float(clearing.weight_at(Vector2(10.0, 10.0))).is_equal(1.0)
	assert_float(clearing.weight_at(Vector2(11.9, 10.0))).is_equal(1.0)
	assert_float(clearing.weight_at(Vector2(10.0, 13.0))).is_equal(0.0)


func test_paths_that_do_not_overlap_do_not_cancel_each_others_flowers() -> void:
	var first: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 10.0))
	first.edge_fade = 0.6
	var second: GrassPath = _path(Vector2(50.0, 0.0), Vector2(50.0, 10.0))
	second.edge_fade = 0.6
	var edge: Vector2 = Vector2(0.95, 5.0)
	var grass: IslandGrass = _grass
	grass.regrow()
	var kept: Vector4 = grass._plot_over(Rect2(edge, Vector2.ZERO)).pressed(edge, 0.9)
	assert_float(kept.z).is_greater(1.0)


func test_removing_a_modifier_makes_the_grass_grow_again() -> void:
	var clearing: GrassClearing = GrassClearing.new()
	clearing.half_extents = Vector2(2.0, 2.0)
	clearing.position = Vector3(THICK.x, 0.0, THICK.z)
	_island.add_child(clearing)
	_grass.regrow()
	assert_float(_grass.density(THICK.x, THICK.z)).is_equal(0.0)
	_island.remove_child(clearing)
	clearing.free()
	assert_float(_grass.density(THICK.x, THICK.z)).is_greater(0.0)


func test_a_path_or_clearing_says_truly_where_it_cannot_reach() -> void:
	# #669: the grass asks only the modifiers that reach a square, so one that
	# says it can't reach must change nothing anywhere in that square.
	var path: GrassPath = _path(Vector2(0.0, 0.0), Vector2(0.0, 10.0))
	path.ragged = 0.4
	path.edge_fade = 0.6
	var clearing: GrassClearing = GrassClearing.new()
	clearing.half_extents = Vector2(1.0, 1.5)
	clearing.margin = 0.5
	clearing.position = Vector3(20.0, 0.0, 5.0)
	clearing.rotation.y = 0.6
	_island.add_child(clearing)
	assert_bool(path.reaches(Rect2(-1.0, 4.0, 2.0, 2.0))).is_true()
	assert_bool(clearing.reaches(Rect2(19.0, 4.0, 2.0, 2.0))).is_true()
	for corner: Vector2 in [Vector2(-6.0, -6.0), Vector2(3.0, 2.0), Vector2(-4.0, 12.0),
			Vector2(14.0, 0.0), Vector2(22.0, 2.0), Vector2(17.0, 8.0)]:
		var square: Rect2 = Rect2(corner, Vector2(1.5, 1.5))
		for j: int in 7:
			for i: int in 7:
				var at: Vector2 = corner + Vector2(i, j) * 0.25
				if not path.reaches(square):
					assert_float(path.weight_at(at)).is_equal(0.0)
				if not clearing.reaches(square):
					assert_float(clearing.weight_at(at)).is_equal(0.0)
