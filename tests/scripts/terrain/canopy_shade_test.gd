extends GameTestSuite
## Tests for the canopy shade (#655): crowns shade the ground under them, the
## near grass is thinner, shorter and darker there, out in the open and with no
## trees nothing changes, and a path under trees is still a path. They test the
## rules, not how the floor looks.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## A spot in the lower meadow where the grass is thick and no path is near.
const THICK: Vector3 = Vector3(44.0, 16.0, 27.6)

var _island: Node3D = null
var _grass: IslandGrass = null


func before_test() -> void:
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(_island)
	_grass = _island.get_node("Grass") as IslandGrass
	_grass.enabled = false


func after_test() -> void:
	_island.free()


func _wood(trees: Array[Dictionary]) -> TreePlanter:
	var planter: TreePlanter = (load("res://scenes/atmosphere/tree_planter.tscn")
			as PackedScene).instantiate() as TreePlanter
	planter.placements = trees
	planter.snap_to_ground = false
	_island.add_child(planter)
	return planter


func _one_tree_at(spot: Vector3) -> Array[Dictionary]:
	return [{"tree": "common_tree_1", "pos": Vector3(spot.x, 0.0, spot.z), "scale": 2.0}]


## What the square holding THICK grows: [count, summed height, summed green].
func _grown() -> Array[float]:
	var cell: Vector2i = Vector2i(floori(THICK.x / IslandGrass.CHUNK),
			floori(THICK.z / IslandGrass.CHUNK))
	var grown: IslandGrass.Growth = _grass.growth(cell)
	var tall: float = 0.0
	var green: float = 0.0
	for place: Transform3D in grown.blades:
		tall += place.basis.get_scale().y
	for tint: Color in grown.blade_tints:
		green += tint.g
	return [float(grown.blades.size()), tall, green]


func test_a_crown_shades_the_ground_under_it_and_not_far_from_it() -> void:
	var crowns: Array[Dictionary] = [{"at": Vector2(10.0, 10.0), "radius": 4.0, "strength": 0.9}]
	var map: CanopyShade = CanopyShade.build(crowns, 0.5)
	assert_float(map.shade_at(Vector2(10.0, 10.0))).is_greater(0.8)
	assert_float(map.shade_at(Vector2(10.0, 10.0))).is_less_equal(1.0)
	assert_float(map.shade_at(Vector2(10.0 + 6.0, 10.0))).is_equal(0.0)
	assert_float(map.shade_at(Vector2(-50.0, 3.0))).is_equal(0.0)
	# Shade eases out towards the edge of the crown.
	assert_float(map.shade_at(Vector2(10.0 + 3.0, 10.0))) \
			.is_less(map.shade_at(Vector2(10.0 + 1.0, 10.0)))


func test_overlapping_crowns_never_shade_beyond_one_and_a_deeper_one_wins() -> void:
	var crowns: Array[Dictionary] = [
			{"at": Vector2(0.0, 0.0), "radius": 4.0, "strength": 0.5},
			{"at": Vector2(1.0, 0.0), "radius": 4.0, "strength": 1.0}]
	var map: CanopyShade = CanopyShade.build(crowns, 0.5)
	assert_float(map.shade_at(Vector2(0.5, 0.0))).is_between(0.9, 1.0)


func test_no_trees_means_an_empty_map_and_nothing_published() -> void:
	assert_bool(CanopyShade.build([] as Array[Dictionary], 0.5).is_empty()).is_true()
	var planter: TreePlanter = _wood([] as Array[Dictionary])
	assert_bool(planter.is_in_group(CanopyShade.GROUP)).is_false()
	assert_float(planter.shade_at(Vector2(THICK.x, THICK.z))).is_equal(0.0)


func test_a_planted_tree_publishes_shade_under_it_that_can_be_turned_off() -> void:
	var planter: TreePlanter = _wood(_one_tree_at(THICK))
	assert_bool(planter.is_in_group(CanopyShade.GROUP)).is_true()
	assert_float(planter.shade_at(Vector2(THICK.x, THICK.z))).is_greater(0.3)
	assert_float(planter.shade_at(Vector2(THICK.x + 40.0, THICK.z))).is_equal(0.0)
	planter.shade = false
	planter.rebuild()
	assert_bool(planter.is_in_group(CanopyShade.GROUP)).is_false()
	assert_float(planter.shade_at(Vector2(THICK.x, THICK.z))).is_equal(0.0)


func test_grass_under_a_crown_is_thinner_shorter_and_darker_than_in_the_open() -> void:
	var open: Array[float] = _grown()
	assert_float(open[0]).override_failure_message("no grass to compare").is_greater(100.0)
	var planter: TreePlanter = _wood(_one_tree_at(THICK))
	_grass.regrow()
	var under: Array[float] = _grown()
	assert_float(under[0]).is_less(open[0])
	# Per blade, what is left is shorter and a deeper green.
	assert_float(under[1] / under[0]).is_less(open[1] / open[0])
	assert_float(under[2] / under[0]).is_less(open[2] / open[0])
	# And with the tree gone the meadow is exactly as it was.
	_island.remove_child(planter)
	planter.free()
	_grass.regrow()
	assert_array(_grown()).is_equal(open)


func test_a_wood_with_no_trees_leaves_the_meadow_alone() -> void:
	var open: Array[float] = _grown()
	_wood([] as Array[Dictionary])
	_grass.regrow()
	assert_array(_grown()).is_equal(open)


func test_the_grass_knobs_decide_how_much_shade_changes_it() -> void:
	_wood(_one_tree_at(THICK))
	_grass.shade_thins = 0.0
	_grass.shade_shortens = 0.0
	_grass.shade_darkens = 0.0
	_grass.regrow()
	var unchanged: Array[float] = _grown()
	_grass.shade_thins = 0.9
	_grass.regrow()
	assert_float(_grown()[0]).is_less(unchanged[0])


func test_a_path_under_the_trees_is_still_a_shorter_ribbon() -> void:
	_wood(_one_tree_at(THICK))
	var path: GrassPath = GrassPath.new()
	path.points = PackedVector3Array([Vector3(THICK.x, 0.0, THICK.z - 4.0),
			Vector3(THICK.x, 0.0, THICK.z + 4.0)])
	path.width = 1.2
	path.tuft_chance = 0.0
	path.ragged = 0.0
	_island.add_child(path)
	_grass.regrow()
	var cell: Vector2i = Vector2i(floori(THICK.x / IslandGrass.CHUNK),
			floori(THICK.z / IslandGrass.CHUNK))
	var grown: IslandGrass.Growth = _grass.growth(cell)
	var on_sum: float = 0.0
	var on_count: int = 0
	var off_sum: float = 0.0
	var off_count: int = 0
	for place: Transform3D in grown.blades:
		var across: float = absf(place.origin.x - THICK.x)
		var along: float = absf(place.origin.z - THICK.z)
		if along > 2.0:
			continue
		if across < 0.4:
			on_sum += place.basis.get_scale().y
			on_count += 1
		elif across > 1.5 and across < 3.0:
			off_sum += place.basis.get_scale().y
			off_count += 1
	assert_int(on_count).is_greater(0)
	assert_int(off_count).is_greater(0)
	assert_float(on_sum / float(on_count)).is_less(off_sum / float(off_count))


func test_the_soil_tint_is_a_decal_over_the_wood_and_never_saved() -> void:
	var planter: TreePlanter = _wood(_one_tree_at(THICK))
	var decals: int = 0
	for child: Node in planter.get_children(true):
		if child is Decal and child.has_meta(Unsaved.DRAWN):
			decals += 1
	assert_int(decals).is_equal(1)
	planter.soil_tint = 0.0
	planter.rebuild()
	for child: Node in planter.get_children(true):
		assert_bool(child is Decal).is_false()


func test_the_maps_rectangle_is_whole_pixels_so_picture_and_world_agree() -> void:
	var crowns: Array[Dictionary] = [
			{"at": Vector2(0.0, 0.0), "radius": 4.0, "strength": 1.0},
			{"at": Vector2(20.0, 0.0), "radius": 4.0, "strength": 1.0}]
	var map: CanopyShade = CanopyShade.build(crowns, 4.0)
	var image: Image = map.image()
	assert_float(map.rect.size.x).is_equal_approx(float(image.get_width()) * map.cell, 0.001)
	assert_float(map.rect.size.y).is_equal_approx(float(image.get_height()) * map.cell, 0.001)


func test_moving_or_scaling_the_planter_moves_and_sizes_its_shade_with_the_trees() -> void:
	var planter: TreePlanter = _wood(_one_tree_at(THICK))
	var here: Vector2 = Vector2(THICK.x, THICK.z)
	assert_float(planter.shade_at(here)).is_greater(0.3)
	# Moved 30 m along x: the shade follows once it rebuilds.
	planter.position += Vector3(30.0, 0.0, 0.0)
	planter.rebuild()
	assert_float(planter.shade_at(here)).is_equal(0.0)
	assert_float(planter.shade_at(here + Vector2(30.0, 0.0))).is_greater(0.3)


func _reach(planter: TreePlanter, from: Vector2) -> float:
	var out: float = 0.0
	while out < 60.0 and planter.shade_at(from + Vector2(out, 0.0)) > 0.0:
		out += 0.25
	return out


func test_a_scaled_planter_shades_a_patch_as_wide_as_its_trees() -> void:
	var one: TreePlanter = _wood([{"tree": "common_tree_1", "pos": Vector3.ZERO,
			"scale": 1.0}] as Array[Dictionary])
	var reach_one: float = _reach(one, Vector2.ZERO)
	_island.remove_child(one)
	one.free()
	var two: TreePlanter = _wood([{"tree": "common_tree_1", "pos": Vector3.ZERO,
			"scale": 1.0}] as Array[Dictionary])
	two.scale = Vector3.ONE * 2.0
	two.rebuild()
	assert_float(reach_one).is_greater(1.0)
	assert_float(_reach(two, Vector2.ZERO)).is_greater(reach_one * 1.6)
