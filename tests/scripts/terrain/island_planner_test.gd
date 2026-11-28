extends GameTestSuite
## Tests for the home island's dressing (#260): where [IslandPlanner] puts the
## plants and rocks (counts, slopes, clear ground by the path and doors, all
## standing on the ground), and that [IslandDressing] draws them, with the art
## or, without it, as stand-ins. They use the island's terrain (committed) and
## never need the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"

var _plan: Array[IslandPlanner.Spot] = []
var _planner: IslandPlanner = null
var _terrain: Terrain3D = null
var _shape: HomeIslandShape = HomeIslandShape.new()


func before_test() -> void:
	var island: Node = (load(ISLAND) as PackedScene).instantiate()
	add_child(island)
	auto_free(island)
	_terrain = island.get_node("Terrain") as Terrain3D
	_planner = IslandPlanner.new(_height)
	_plan = _planner.plan()


func test_the_amounts_are_within_budget() -> void:
	_assert_count(IslandPlanner.Kind.TREE, IslandPlanner.BIG_TREES)
	_assert_count(IslandPlanner.Kind.SAPLING, IslandPlanner.SMALL_TREES)
	_assert_count(IslandPlanner.Kind.SHRUB, IslandPlanner.BIG_SHRUBS)
	_assert_count(IslandPlanner.Kind.SCRUB, IslandPlanner.SMALL_SHRUBS)
	_assert_count(IslandPlanner.Kind.FLOWER, IslandPlanner.FLOWER_CLUSTERS)
	_assert_count(IslandPlanner.Kind.GRASS, IslandPlanner.GRASS_PATCHES)
	_assert_count(IslandPlanner.Kind.ROCK, IslandPlanner.ROCK_CLUSTERS)


func test_the_plan_is_the_same_every_time() -> void:
	var again: Array[IslandPlanner.Spot] = IslandPlanner.new(_height).plan()
	assert_int(again.size()).is_equal(_plan.size())
	for i: int in _plan.size():
		assert_vector(again[i].position).is_equal(_plan[i].position)
		assert_str(again[i].model).is_equal(_plan[i].model)


func test_nothing_is_on_ground_steeper_than_its_limit() -> void:
	for spot: IslandPlanner.Spot in _plan:
		var limit: float = _slope_limit(spot.kind)
		var slope: float = _planner.slope_deg(spot.position.x, spot.position.z)
		assert_float(slope).override_failure_message("%s at %s is on %.0f degrees (limit %.0f)" % [
				spot.model.get_file(), spot.position, slope, limit]).is_less_equal(limit)


func test_the_path_and_doors_are_kept_clear() -> void:
	for spot: IslandPlanner.Spot in _plan:
		var at: Vector2 = Vector2(spot.position.x, spot.position.z)
		assert_float(_shape.path_at(at.x, at.y).x).override_failure_message(
				"%s at %s is on the path" % [spot.model.get_file(), at]
				).is_greater_equal(IslandPlanner.PATH_CLEAR)
		assert_float(_planner.door_distance(at.x, at.y)).override_failure_message(
				"%s at %s is in front of a door" % [spot.model.get_file(), at]
				).is_greater_equal(IslandPlanner.DOOR_CLEAR)
		assert_float(_planner.shelf_distance(at.x, at.y)).override_failure_message(
				"%s at %s is on a cottage" % [spot.model.get_file(), at]).is_greater(0.0)


func test_everything_stands_on_the_ground() -> void:
	for spot: IslandPlanner.Spot in _plan:
		var ground: float = _height(spot.position.x, spot.position.z)
		# On the lowest ground under it: never above the ground at its middle,
		# and not far below it.
		assert_float(ground - spot.position.y).override_failure_message(
				"%s at %s floats or is buried" % [spot.model.get_file(), spot.position]
				).is_between(-0.001, 1.2)


func test_nothing_stands_in_the_sea_or_on_the_shingle() -> void:
	for spot: IslandPlanner.Spot in _plan:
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
			for spot: IslandPlanner.Spot in _plan:
				if spot.kind in [IslandPlanner.Kind.GRASS, IslandPlanner.Kind.FLOWER]:
					continue
				if Vector2(spot.position.x, spot.position.z).distance_to(Vector2(x, z)) < 3.0:
					covered += 1
					break
	assert_float(float(covered) / land).is_less(0.6)


func test_every_model_is_one_the_kit_has() -> void:
	for spot: IslandPlanner.Spot in _plan:
		assert_str(spot.model).starts_with("res://assets/third_party/quaternius_stylized_nature/glTF/")
		assert_str(spot.model).ends_with(".gltf")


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
	assert_int(plants.get_child_count()).is_between(3, 12)
	var drawn: int = 0
	for child: Node in plants.get_children():
		drawn += (child as MultiMeshInstance3D).multimesh.instance_count
	# Trees (a trunk and a crown each), shrubs and rocks; no flowers or grass.
	var wanted: int = 0
	for spot: IslandPlanner.Spot in _plan:
		match spot.kind:
			IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING:
				wanted += 2
			IslandPlanner.Kind.SHRUB, IslandPlanner.Kind.SCRUB, IslandPlanner.Kind.ROCK:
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


func _dressed_island() -> Node3D:
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(island)
	auto_free(island)
	return island


func _of(kind: int) -> Array[IslandPlanner.Spot]:
	var found: Array[IslandPlanner.Spot] = []
	for spot: IslandPlanner.Spot in _plan:
		if spot.kind == kind:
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
