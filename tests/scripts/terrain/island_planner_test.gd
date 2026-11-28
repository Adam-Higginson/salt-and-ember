extends GameTestSuite
## Tests for the home island's dressing (#260): where [IslandPlanner] puts the
## plants and rocks (counts, slopes, clear ground by the path and doors, all
## standing on the ground), and that [IslandDressing] draws them, with the art
## or, without it, as stand-ins. They use the island's terrain (committed) and
## never need the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"

var _plan: Array[IslandPlanner.Spot] = []
# The plants and loose rocks: the plan without the cliff pieces, the boulders and
# the plants on cliffs' tops.
var _plants: Array[IslandPlanner.Spot] = []
var _planner: IslandPlanner = null
var _terrain: Terrain3D = null
var _shape: HomeIslandShape = HomeIslandShape.new()


# The island and its plan are made once for the whole suite: none of the tests change them.
var _island: Node = null


func before() -> void:
	var island: Node = (load(ISLAND) as PackedScene).instantiate()
	add_child(island)
	_island = island
	_terrain = island.get_node("Terrain") as Terrain3D
	_planner = IslandPlanner.new(_height)
	_plan = _planner.plan()
	_plants = []
	for spot: IslandPlanner.Spot in _plan:
		if spot.kind != IslandPlanner.Kind.CLIFF and spot.kind != IslandPlanner.Kind.BOULDER \
				and not spot.on_cliff:
			_plants.append(spot)


func after() -> void:
	_island.free()


func test_the_amounts_are_within_budget() -> void:
	_assert_count(IslandPlanner.Kind.TREE, IslandPlanner.BIG_TREES)
	_assert_count(IslandPlanner.Kind.SAPLING, IslandPlanner.SMALL_TREES)
	_assert_count(IslandPlanner.Kind.SHRUB, IslandPlanner.BIG_SHRUBS)
	_assert_count(IslandPlanner.Kind.SCRUB, IslandPlanner.SMALL_SHRUBS)
	_assert_count(IslandPlanner.Kind.FLOWER, IslandPlanner.FLOWER_CLUSTERS)
	_assert_count(IslandPlanner.Kind.GRASS, IslandPlanner.GRASS_PATCHES)
	_assert_count(IslandPlanner.Kind.ROCK, IslandPlanner.ROCK_CLUSTERS)
	_assert_count(IslandPlanner.Kind.CLIFF, IslandPlanner.CLIFF_PIECES)
	_assert_count(IslandPlanner.Kind.BOULDER, IslandPlanner.BOULDERS)


func test_the_plan_is_the_same_every_time() -> void:
	var again: Array[IslandPlanner.Spot] = IslandPlanner.new(_height).plan()
	assert_int(again.size()).is_equal(_plan.size())
	for i: int in _plan.size():
		assert_vector(again[i].position).is_equal(_plan[i].position)
		assert_str(again[i].model).is_equal(_plan[i].model)


func test_nothing_is_on_ground_steeper_than_its_limit() -> void:
	for spot: IslandPlanner.Spot in _plants:
		var limit: float = _slope_limit(spot.kind)
		var slope: float = _planner.slope_deg(spot.position.x, spot.position.z)
		assert_float(slope).override_failure_message("%s at %s is on %.0f degrees (limit %.0f)" % [
				spot.model.get_file(), spot.position, slope, limit]).is_less_equal(limit)


func test_the_path_and_doors_are_kept_clear() -> void:
	for spot: IslandPlanner.Spot in _plants + _of(IslandPlanner.Kind.CLIFF) + _of(IslandPlanner.Kind.BOULDER):
		var at: Vector2 = Vector2(spot.position.x, spot.position.z)
		assert_float(_shape.path_at(at.x, at.y).x).override_failure_message(
				"%s at %s is on the path" % [spot.model.get_file(), at]
				).is_greater_equal(IslandPlanner.PATH_CLEAR)
		assert_float(_planner.door_distance(at.x, at.y)).override_failure_message(
				"%s at %s is in front of a door" % [spot.model.get_file(), at]
				).is_greater_equal(IslandPlanner.DOOR_CLEAR)
		assert_float(_planner.shelf_distance(at.x, at.y)).override_failure_message(
				"%s at %s is on a cottage" % [spot.model.get_file(), at]).is_greater(0.0)


func test_the_washing_line_is_left_clear() -> void:
	for spot: IslandPlanner.Spot in _plan:
		if spot.on_cliff:
			continue
		assert_float(_planner.washing_distance(spot.position.x, spot.position.z)).override_failure_message(
				"%s at %s is on the washing line" % [spot.model.get_file(), spot.position]
				).is_greater_equal(IslandPlanner.WASHING_CLEAR - 0.01)


func test_everything_stands_on_the_ground() -> void:
	for spot: IslandPlanner.Spot in _plants:
		var ground: float = _height(spot.position.x, spot.position.z)
		# On the lowest ground under it: never above the ground at its middle,
		# and not far below it.
		assert_float(ground - spot.position.y).override_failure_message(
				"%s at %s floats or is buried" % [spot.model.get_file(), spot.position]
				).is_between(-0.8, 2.0)


func test_nothing_stands_in_the_sea_or_on_the_shingle() -> void:
	for spot: IslandPlanner.Spot in _plants:
		assert_float(spot.position.y).is_greater(0.5)
		assert_float(_shape.shingle_at(spot.position.x, spot.position.z)).is_less(0.25)


func test_things_come_in_clusters_with_open_meadow_between() -> void:
	# Trees grow in groups: most mature trees have another within 5 m.
	var trees: Array[IslandPlanner.Spot] = _of(IslandPlanner.Kind.TREE)
	var grouped: int = 0
	for tree: IslandPlanner.Spot in trees:
		for other: IslandPlanner.Spot in trees:
			if other != tree and other.position.distance_to(tree.position) < 5.5:
				grouped += 1
				break
	assert_int(grouped).is_greater_equal(trees.size() / 2)
	# And the plants don't blanket the island: less than 60% of its
	# land, by a coarse grid, has a tree, a shrub or a rock within 3 m.
	var covered: int = 0
	var land: int = 0
	for x: int in range(-40, 41, 4):
		for z: int in range(30, 111, 4):
			if _height(x, z) < 2.0:
				continue
			land += 1
			for spot: IslandPlanner.Spot in _plants:
				if spot.kind in [IslandPlanner.Kind.GRASS, IslandPlanner.Kind.FLOWER]:
					continue
				if Vector2(spot.position.x, spot.position.z).distance_to(Vector2(x, z)) < 3.0:
					covered += 1
					break
	assert_float(float(covered) / land).is_less(0.6)


func test_every_model_is_one_the_kits_have() -> void:
	for spot: IslandPlanner.Spot in _plan:
		if spot.kind == IslandPlanner.Kind.CLIFF or spot.kind == IslandPlanner.Kind.BOULDER:
			assert_str(spot.model).starts_with("res://assets/third_party/meshy/")
			assert_str(spot.model).ends_with(".glb")
		else:
			assert_str(spot.model).starts_with(
					"res://assets/third_party/quaternius_stylized_nature/glTF/")
			assert_str(spot.model).ends_with(".gltf")
		# Every model has the sizes it is fitted to, if it is one that is.
		if spot.kind == IslandPlanner.Kind.CLIFF or spot.kind == IslandPlanner.Kind.BOULDER:
			assert_bool(IslandModels.FIT.has(spot.model)).is_true()


func test_the_island_draws_its_plants_in_few_draw_calls() -> void:
	var island: Node3D = _dressed_island()
	var plants: IslandPlants = (island.get_node("Dressing") as IslandDressing).plants
	assert_object(plants).is_not_null()
	var nodes: int = 0
	var instances: int = 0
	for child: Node in plants.get_children():
		var multi: MultiMeshInstance3D = child as MultiMeshInstance3D
		assert_object(multi).is_not_null()
		nodes += 1
		instances += multi.multimesh.instance_count
	# A handful of draws for hundreds of plants, never one each.
	assert_int(nodes).is_between(1, 70)
	assert_int(instances).is_greater(100)


func test_without_the_art_the_plants_are_plain_stand_ins() -> void:
	var plants: IslandPlants = IslandPlants.new()
	plants.use_art = false
	add_child(plants)
	auto_free(plants)
	plants.populate(_plan)
	assert_int(plants.get_child_count()).is_between(3, 14)
	var drawn: int = 0
	for child: Node in plants.get_children():
		drawn += (child as MultiMeshInstance3D).multimesh.instance_count
	# Trees (a trunk and a crown each), shrubs and rocks; no flowers or grass.
	var wanted: int = 0
	for spot: IslandPlanner.Spot in _plan:
		match spot.kind:
			IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING:
				wanted += 2
			IslandPlanner.Kind.SHRUB, IslandPlanner.Kind.SCRUB, IslandPlanner.Kind.ROCK, \
					IslandPlanner.Kind.CLIFF, IslandPlanner.Kind.BOULDER:
				wanted += 1
	assert_int(drawn).is_equal(wanted)


func test_the_kits_leaf_colour_masks_are_drawn_olive() -> void:
	var red: StandardMaterial3D = StandardMaterial3D.new()
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.resource_path = "res://assets/third_party/quaternius_stylized_nature/Textures/Leaves_TwistedTree_C.png"
	red.albedo_texture = texture
	var material: ShaderMaterial = IslandLeaves.material_for(red, 6.0)
	var flat: bool = material.get_shader_parameter(&"flat_leaf")
	assert_bool(flat).is_true()
	# The same texture and height share one material.
	assert_object(IslandLeaves.material_for(red, 6.0)).is_same(material)
	assert_object(IslandLeaves.tint_for("Bark_TwistedTree.png")).is_equal(Color.WHITE)
	assert_object(IslandLeaves.tint_for("Grass.png")).is_equal(IslandLeaves.GREEN_TINT)


func test_the_walls_add_up_to_fifty_to_eighty_metres() -> void:
	var island: Node3D = _dressed_island()
	var length: float = 0.0
	for child: Node in island.get_node("Dressing").get_children():
		var wall: MeshInstance3D = child as MeshInstance3D
		if wall != null and wall.mesh is BoxMesh:
			length += (wall.mesh as BoxMesh).size.x
			assert_bool(wall.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()
	assert_float(length).is_between(50.0, 80.0)


func test_cliff_pieces_are_embedded_in_the_ground_not_floating() -> void:
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		var size: Vector3 = IslandPlanner.spot_size(cliff)
		var forward: Vector2 = Vector2(sin(cliff.yaw), cos(cliff.yaw))
		var right: Vector2 = Vector2(cos(cliff.yaw), -sin(cliff.yaw))
		var centre: Vector2 = Vector2(cliff.position.x, cliff.position.z)
		var lowest: float = INF
		for i: int in 3:
			for j: int in 3:
				var at: Vector2 = centre + right * (i - 1) * size.x * 0.45 + forward * (j - 1) * size.z * 0.45
				lowest = minf(lowest, _height(at.x, at.y))
		assert_float(cliff.position.y).override_failure_message(
				"A cliff piece at %s floats (base %.2f, ground %.2f)" % [cliff.position, cliff.position.y, lowest]
				).is_less_equal(lowest + 0.4)
		# And not buried far deeper than the sink (on near-vertical faces the
		# terrain's triangles differ from the planner's heights by up to a metre).
		assert_float(cliff.position.y).is_greater(lowest - IslandPlanner.CLIFF_SINK - 2.5)


func test_each_boulder_sits_on_the_ground_under_its_own_footprint() -> void:
	for boulder: IslandPlanner.Spot in _of(IslandPlanner.Kind.BOULDER):
		var size: Vector3 = IslandModels.FIT[boulder.model] * boulder.scale3
		# Sampled with the boulder's own turn, not its cliff's.
		var right: Vector2 = Vector2(cos(boulder.yaw), -sin(boulder.yaw))
		var forward: Vector2 = Vector2(sin(boulder.yaw), cos(boulder.yaw))
		var centre: Vector2 = Vector2(boulder.position.x, boulder.position.z)
		var lowest: float = INF
		for i: int in 3:
			for j: int in 3:
				var at: Vector2 = centre + right * (i - 1) * size.x * 0.45 + forward * (j - 1) * size.z * 0.45
				lowest = minf(lowest, _height(at.x, at.y))
		assert_float(boulder.position.y).override_failure_message(
				"A boulder at %s floats or is buried (base %.2f, ground %.2f)" % [
				boulder.position, boulder.position.y, lowest]).is_between(lowest - 2.0, lowest + 0.4)


func test_cliff_faces_look_downhill() -> void:
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		var forward: Vector2 = Vector2(sin(cliff.yaw), cos(cliff.yaw))
		var here: Vector2 = Vector2(cliff.position.x, cliff.position.z)
		var ahead: float = _height(here.x + forward.x * 3.0, here.y + forward.y * 3.0)
		var behind: float = _height(here.x - forward.x * 3.0, here.y - forward.y * 3.0)
		assert_float(ahead).override_failure_message(
				"A cliff piece at %s faces uphill" % cliff.position).is_less(behind + 0.5)


func test_cliff_pieces_keep_off_the_lamps_and_the_jetty() -> void:
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		var at: Vector2 = Vector2(cliff.position.x, cliff.position.z)
		assert_float(at.distance_to(HomeIslandShape.JETTY)).is_greater(6.0)
		for lamp: Vector3 in HomeIslandShape.LAMPS:
			assert_float(at.distance_to(Vector2(lamp.x, lamp.z))).is_greater(2.5)


func test_cliff_pieces_vary_so_none_repeat() -> void:
	var shapes: Dictionary[String, bool] = {}
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		shapes["%s %.2f %.2f %.2f" % [cliff.model.get_file(), cliff.yaw, cliff.scale3.x, cliff.scale3.y]] = true
	assert_int(shapes.size()).is_equal(_of(IslandPlanner.Kind.CLIFF).size())
	# Both pieces are used, and the corner is the rarer.
	var corners: int = 0
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if cliff.model == IslandModels.CLIFFS[1]:
			corners += 1
	assert_int(corners).is_between(5, _of(IslandPlanner.Kind.CLIFF).size() / 2)


func test_cliff_pieces_are_wide_shelves_that_do_not_tower() -> void:
	var wide: int = 0
	var cliffs: Array[IslandPlanner.Spot] = _of(IslandPlanner.Kind.CLIFF)
	for cliff: IslandPlanner.Spot in cliffs:
		var size: Vector3 = IslandPlanner.spot_size(cliff)
		if size.x > size.y:
			wide += 1
		# Its top is no more than a few metres above the ground behind it.
		var up: Vector2 = -Vector2(sin(cliff.yaw), cos(cliff.yaw))
		var behind: float = _height(cliff.position.x + up.x * size.z * 0.5, cliff.position.z + up.y * size.z * 0.5)
		assert_float(cliff.position.y + size.y).override_failure_message(
				"A cliff piece at %s towers" % cliff.position).is_less_equal(
				behind + IslandPlanner.CLIFF_TOP_ABOVE_BACK + 1.2)
	assert_int(wide).is_greater_equal(int(cliffs.size() * 0.7))


func test_several_windswept_trees_break_the_skyline_from_the_sea() -> void:
	var against_the_sky: int = 0
	for tree: IslandPlanner.Spot in _of(IslandPlanner.Kind.TREE):
		if IslandModels.TWISTED.has(tree.model) \
				and _planner.on_skyline(Vector2(tree.position.x, tree.position.z)):
			against_the_sky += 1
	assert_int(against_the_sky).is_greater_equal(5)


func test_pots_stand_against_the_cottages_walls() -> void:
	var island: Node3D = _dressed_island()
	var pots: int = 0
	for child: Node in island.get_node("Dressing").get_children():
		if child.name.begins_with("Pots"):
			pots += 1
			assert_bool(child.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()
	# Both sides of the doors (and the jetty cottage's other side), wherever the
	# ground is level with the step.
	assert_int(pots).is_between(6, 11)


func test_some_plants_stand_on_the_cliffs_tops() -> void:
	var ledge: int = 0
	for spot: IslandPlanner.Spot in _plan:
		if spot.on_cliff:
			ledge += 1
	assert_int(ledge).is_greater_equal(15)


func test_the_home_waters_light_is_low_and_side_on_with_a_cool_fill() -> void:
	var world: Node = (load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene).instantiate()
	add_child(world)
	auto_free(world)
	var sun: DirectionalLight3D = world.get_node("Sun") as DirectionalLight3D
	# A low sun (a few degrees up), turned so it grazes the island's faces.
	assert_float(sun.rotation.x).is_between(-0.12, 0.0)
	assert_float(sun.rotation.y).is_between(-2.7, -2.2)
	assert_bool(sun.shadow_enabled).is_true()
	# The fill: cool, weaker than the key, no shadows of its own.
	var fill: DirectionalLight3D = world.get_node("Fill") as DirectionalLight3D
	assert_float(fill.light_energy).is_less(sun.light_energy * 0.5)
	assert_float(fill.light_color.b).is_greater(fill.light_color.r)
	assert_bool(fill.shadow_enabled).is_false()
	# The sky still follows the first directional light, which stays the sun.
	assert_bool(sun.get_index() < fill.get_index()).is_true()


func _dressed_island() -> Node3D:
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(island)
	auto_free(island)
	return island


func _of(kind: int) -> Array[IslandPlanner.Spot]:
	var found: Array[IslandPlanner.Spot] = []
	for spot: IslandPlanner.Spot in _plan:
		if spot.kind == kind and not spot.on_cliff:
			found.append(spot)
	return found


func _assert_count(kind: int, budget: Vector2i) -> void:
	var count: int = _of(kind).size()
	assert_int(count).override_failure_message("kind %d: %d (budget %d to %d)" % [
			kind, count, budget.x, budget.y]).is_between(budget.x, budget.y)


func _slope_limit(kind: int) -> float:
	match kind:
		IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING:
			return IslandPlanner.TREE_SLOPE
		IslandPlanner.Kind.SHRUB, IslandPlanner.Kind.SCRUB:
			return IslandPlanner.SHRUB_SLOPE
		IslandPlanner.Kind.FLOWER:
			return IslandPlanner.FLOWER_SLOPE
		IslandPlanner.Kind.GRASS:
			return IslandPlanner.GRASS_SLOPE
	return IslandPlanner.ROCK_SLOPE


func _height(x: float, z: float) -> float:
	return _terrain.data.get_height(Vector3(x, 0.0, z))
