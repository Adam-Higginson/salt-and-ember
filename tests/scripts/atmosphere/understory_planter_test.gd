extends GameTestSuite
## Tests for the understory planter (#656): nothing lands on a path or in a
## clearing, the same seed gives the same wood, kinds that like shade land where
## the canopy is dense, solid pieces block, and it copes without the art. They
## test the rules, not the choices a wood is dressed with.

const FERN: Dictionary = {"model": "res://assets/not_there/fern.gltf",
		"stand_in": "standin_shrub", "density": 40.0, "cluster": Vector2i(2, 4),
		"radius": 1.0, "height": Vector2(0.4, 0.7)}


func _planter(rules: Array[Dictionary]) -> UnderstoryPlanter:
	var planter: UnderstoryPlanter = auto_free((load(
			"res://scenes/atmosphere/understory_planter.tscn") as PackedScene).instantiate()
			as UnderstoryPlanter)
	planter.area = Vector2(30.0, 30.0)
	planter.rules = rules
	add_child(planter)
	planter.rebuild()
	return planter


func _rule(changes: Dictionary) -> Dictionary:
	var rule: Dictionary = FERN.duplicate()
	rule.merge(changes, true)
	return rule


func _one(rule: Dictionary) -> Array[Dictionary]:
	return [rule]


func _xz(piece: Dictionary) -> Vector2:
	var pos: Vector3 = piece["pos"]
	return Vector2(pos.x, pos.z)


func test_it_scatters_a_wood_without_the_art_and_without_problems() -> void:
	var planter: UnderstoryPlanter = _planter(_one(FERN))
	assert_int(planter.placed().size()).is_greater(50)
	assert_array(planter.problems()).is_empty()
	assert_int(planter.draw_count()).is_greater(0)
	assert_int(planter.draw_count()).is_less(planter.placed().size() / 4)


func test_nothing_lands_on_a_path_or_in_a_clearing_or_exclusion() -> void:
	var path: GrassPath = GrassPath.new()
	path.points = PackedVector3Array([Vector3(-15.0, 0.0, 0.0), Vector3(15.0, 0.0, 0.0)])
	path.width = 3.0
	add_child(path)
	var clearing: GrassClearing = GrassClearing.new()
	clearing.half_extents = Vector2(3.0, 3.0)
	clearing.position = Vector3(8.0, 0.0, 8.0)
	add_child(clearing)
	var planter: UnderstoryPlanter = auto_free(UnderstoryPlanter.new())
	planter.area = Vector2(30.0, 30.0)
	planter.rules = _one(_rule({"density": 80.0}))
	planter.exclusions = [Rect2(-12.0, -12.0, 5.0, 5.0)]
	add_child(planter)
	planter.rebuild()
	assert_int(planter.placed().size()).is_greater(100)
	for piece: Dictionary in planter.placed():
		var at: Vector2 = _xz(piece)
		assert_float(path.weight_at(at)).is_less_equal(UnderstoryPlanter.KEEP_OFF)
		assert_float(clearing.weight_at(at)).is_less_equal(UnderstoryPlanter.KEEP_OFF)
		assert_bool(Rect2(-12.0, -12.0, 5.0, 5.0).has_point(at)).is_false()


func test_the_same_seed_gives_the_same_wood_and_another_a_different_one() -> void:
	var a: UnderstoryPlanter = _planter(_one(FERN))
	var b: UnderstoryPlanter = _planter(_one(FERN))
	assert_array(a.placed()).is_equal(b.placed())
	b.seed_value = 12
	b.rebuild()
	assert_bool(a.placed() == b.placed()).is_false()


func _shaded_wood() -> TreePlanter:
	# A clump of trees on the left half, none on the right.
	var trees: Array[Dictionary] = []
	for i: int in 14:
		trees.append({"tree": "common_tree_1", "pos": Vector3(-12.0 + (i % 4) * 3.0, 0.0,
				-6.0 + (i / 4) * 4.0), "scale": 2.0})
	var wood: TreePlanter = auto_free((load("res://scenes/atmosphere/tree_planter.tscn")
			as PackedScene).instantiate() as TreePlanter)
	wood.placements = trees
	wood.snap_to_ground = false
	add_child(wood)
	return wood


func test_shade_lovers_land_where_it_is_deeper_and_open_lovers_where_it_is_not() -> void:
	var wood: TreePlanter = _shaded_wood()
	var planter: UnderstoryPlanter = _planter([
			_rule({"likes": "shade", "density": 30.0}),
			_rule({"likes": "open", "density": 30.0})] as Array[Dictionary])
	var shady: float = 0.0
	var shady_count: int = 0
	var open: float = 0.0
	var open_count: int = 0
	for piece: Dictionary in planter.placed():
		var here: float = wood.shade_at(_xz(piece))
		var which: int = piece["rule"]
		if which == 0:
			shady += here
			shady_count += 1
		else:
			open += here
			open_count += 1
	assert_int(shady_count).is_greater(10)
	assert_int(open_count).is_greater(10)
	assert_float(shady / float(shady_count)).is_greater(open / float(open_count) + 0.2)


func test_rings_round_trunks_stay_near_a_trunk() -> void:
	var wood: TreePlanter = _shaded_wood()
	var feet: PackedVector3Array = wood.trunk_spots()
	assert_int(feet.size()).is_equal(14)
	var planter: UnderstoryPlanter = _planter(_one(_rule({"likes": "trunks",
			"cluster": Vector2i(1, 1), "radius": 0.2})))
	assert_int(planter.placed().size()).is_greater(5)
	for piece: Dictionary in planter.placed():
		var nearest: float = INF
		for foot: Vector3 in feet:
			nearest = minf(nearest, _xz(piece).distance_to(Vector2(foot.x, foot.z)))
		assert_float(nearest).is_less(3.2)


func test_a_solid_kind_blocks_and_a_soft_one_does_not() -> void:
	var heroes: Array[Dictionary] = [
			{"model": "standin_rock", "stand_in": "standin_rock", "pos": Vector3(2.0, 0.0, 0.0),
					"height": 1.0, "solid": true},
			{"model": "standin_shrub", "stand_in": "standin_shrub", "pos": Vector3(-2.0, 0.0, 0.0),
					"height": 1.0, "solid": false}]
	var planter: UnderstoryPlanter = auto_free(UnderstoryPlanter.new())
	planter.heroes = heroes
	add_child(planter)
	planter.rebuild()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = planter.get_world_3d().direct_space_state
	var hits: Array[bool] = []
	for x: float in [2.0, -2.0]:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				Vector3(x, 5.0, 0.0), Vector3(x, -1.0, 0.0), IslandPiece.SOLID_LAYER)
		hits.append(not space.intersect_ray(query).is_empty())
	assert_bool(hits[0]).is_true()
	assert_bool(hits[1]).is_false()


func test_heroes_are_placed_where_they_are_asked_and_a_ruleless_one_is_reported() -> void:
	var planter: UnderstoryPlanter = auto_free(UnderstoryPlanter.new())
	planter.heroes = [{"model": "standin_rock", "pos": Vector3(3.0, 0.0, -4.0), "height": 0.8}]
	planter.rules = [{"density": 5.0}] as Array[Dictionary]
	add_child(planter)
	planter.rebuild()
	assert_int(planter.placed().size()).is_equal(1)
	var hero: Dictionary = planter.placed()[0]
	var hero_at: Vector3 = hero["pos"]
	assert_vector(hero_at).is_equal_approx(
			Vector3(3.0, 0.0, -4.0), Vector3.ONE * 0.001)
	assert_int(planter.problems().size()).is_equal(1)


func test_nothing_is_drawn_or_kept_when_there_are_no_rules() -> void:
	var planter: UnderstoryPlanter = _planter([] as Array[Dictionary])
	assert_int(planter.placed().size()).is_equal(0)
	assert_int(planter.draw_count()).is_equal(0)


func test_a_trunk_rule_with_no_trees_places_nothing_and_a_shadeless_wood_still_has_trunks() -> void:
	var rule: Dictionary = _rule({"likes": "trunks"})
	assert_int(_planter(_one(rule)).placed().size()).is_equal(0)
	var wood: TreePlanter = _shaded_wood()
	wood.shade = false
	wood.rebuild()
	var planter: UnderstoryPlanter = _planter(_one(_rule({"likes": "trunks",
			"cluster": Vector2i(1, 1), "radius": 0.2})))
	assert_int(planter.placed().size()).is_greater(5)


func test_a_hero_keeps_its_height_when_not_snapped_to_the_ground() -> void:
	var planter: UnderstoryPlanter = auto_free(UnderstoryPlanter.new())
	planter.heroes = [{"model": "standin_rock", "pos": Vector3(1.0, 2.5, 1.0), "height": 0.8}]
	add_child(planter)
	planter.rebuild()
	var hero: Dictionary = planter.placed()[0]
	var at: Vector3 = hero["pos"]
	assert_float(at.y).is_equal_approx(2.5, 0.001)


func test_a_moved_planter_places_everything_again_at_its_new_place() -> void:
	var planter: UnderstoryPlanter = _planter(_one(FERN))
	var first: Dictionary = planter.placed()[0]
	var was: Vector3 = first["pos"]
	planter.position = Vector3(100.0, 0.0, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var moved: Dictionary = planter.placed()[0]
	var now: Vector3 = moved["pos"]
	assert_float(now.x - was.x).is_greater(50.0)


func test_a_hero_on_a_hillside_lies_along_it_with_its_stems_upright() -> void:
	var slope: Vector2 = Vector2(0.5, -0.8)
	var planter: UnderstoryPlanter = auto_free(UnderstoryPlanter.new())
	planter.heroes = [{"model": "standin_shrub", "pos": Vector3(1.0, 2.0, 1.0), "height": 1.0,
			"yaw": 40.0, "slope": slope, "sink": 0.25}]
	add_child(planter)
	planter.rebuild()
	var hero: Dictionary = planter.placed()[0]
	var at: Vector3 = hero["pos"]
	assert_float(at.y).is_equal_approx(1.75, 0.001)
	var lean: Vector2 = hero["slope"]
	assert_vector(lean).is_equal(slope)
	var lies: Basis = UnderstoryPlanter.laid_along(slope) * Basis(Vector3.UP, 0.7)
	assert_vector(lies.y).is_equal_approx(Vector3.UP, Vector3.ONE * 0.001)
	for side: Vector3 in [lies.x, lies.z]:
		assert_float(side.y).is_equal_approx(slope.dot(Vector2(side.x, side.z)), 0.001)
