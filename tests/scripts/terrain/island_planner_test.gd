extends GameTestSuite
## Tests for the home island's dressing (#260): where [IslandPlanner] puts the
## rock formations, trees, plants and rocks (counts, sizes, slopes, clear
## ground by the path and doors, all standing on the ground), that
## [IslandDressing] draws them, with the art or, without it, as stand-ins,
## and the home waters light. They use the island's terrain (committed) and
## never need the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## The clutter's kinds (#281).
const CLUTTER: Array[int] = [IslandPlanner.Kind.PEBBLE, IslandPlanner.Kind.TUFT, IslandPlanner.Kind.PROP]

var _plan: Array[IslandPlanner.Spot] = []
# The plants and loose rocks: the plan without the cliff pieces, the boulders,
# the plants on cliffs' tops and the clutter (#281, tested on its own rules).
var _plants: Array[IslandPlanner.Spot] = []
# The clutter (#281): pebbles, tufts and props.
var _clutter: Array[IslandPlanner.Spot] = []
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
	_clutter = []
	for spot: IslandPlanner.Spot in _plan:
		if spot.kind in CLUTTER:
			_clutter.append(spot)
		elif spot.kind != IslandPlanner.Kind.CLIFF and spot.kind != IslandPlanner.Kind.BOULDER \
				and not spot.on_cliff:
			_plants.append(spot)


func after() -> void:
	_island.free()


func test_the_amounts_are_within_budget() -> void:
	_assert_count(IslandPlanner.Kind.LANDMARK, IslandPlanner.LANDMARKS)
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


func test_the_baked_plan_matches_a_fresh_one() -> void:
	# The terrain's build tool bakes the plan (#270): it must be what the
	# planner makes from the terrain today, or the island draws a stale one.
	var baked: IslandPlan = IslandPlan.load_baked()
	assert_object(baked).override_failure_message(
			"No baked plan: run tools/terrain/build_home_island.gd").is_not_null()
	if baked == null:
		return
	var spots: Array[IslandPlanner.Spot] = baked.spots()
	assert_int(spots.size()).override_failure_message(
			"The baked plan is stale: run tools/terrain/build_home_island.gd").is_equal(_plan.size())
	if spots.size() != _plan.size():
		return
	var differ: int = 0
	for i: int in _plan.size():
		if spots[i].model != _plan[i].model or spots[i].kind != _plan[i].kind \
				or spots[i].position.distance_to(_plan[i].position) > 0.001 \
				or absf(spots[i].yaw - _plan[i].yaw) > 0.0001 \
				or spots[i].scale3.distance_to(_plan[i].scale3) > 0.0001:
			differ += 1
	assert_int(differ).override_failure_message(
			"%d spots differ from a fresh plan: run tools/terrain/build_home_island.gd" % differ).is_equal(0)


func test_a_plan_keeps_every_spot_through_the_file() -> void:
	var again: Array[IslandPlanner.Spot] = IslandPlan.from_spots(_plan).spots()
	assert_int(again.size()).is_equal(_plan.size())
	for i: int in _plan.size():
		var a: IslandPlanner.Spot = _plan[i]
		var b: IslandPlanner.Spot = again[i]
		assert_bool(a.kind == b.kind and a.model == b.model and a.position == b.position \
				and a.yaw == b.yaw and a.size == b.size and a.lean == b.lean and a.scale3 == b.scale3 \
				and a.roll == b.roll and a.dip == b.dip and a.formation == b.formation \
				and a.ground == b.ground and a.ledge == b.ledge and a.on_cliff == b.on_cliff).is_true()


func test_nothing_is_on_ground_steeper_than_its_limit() -> void:
	for spot: IslandPlanner.Spot in _plants:
		var limit: float = _slope_limit(spot.kind)
		var slope: float = _planner.slope_deg(spot.position.x, spot.position.z)
		assert_float(slope).override_failure_message("%s at %s is on %.0f degrees (limit %.0f)" % [
				spot.model.get_file(), spot.position, slope, limit]).is_less_equal(limit)


func test_the_path_and_doors_are_kept_clear() -> void:
	for spot: IslandPlanner.Spot in _plants + _formation_rock() + _of(IslandPlanner.Kind.BOULDER):
		var at: Vector2 = Vector2(spot.position.x, spot.position.z)
		assert_float(_shape.path_at(at.x, at.y).x).override_failure_message(
				"%s at %s is on the path" % [spot.model.get_file(), at]
				).is_greater_equal(IslandPlanner.PATH_CLEAR)
		assert_float(_planner.door_distance(at.x, at.y)).override_failure_message(
				"%s at %s is in front of a door" % [spot.model.get_file(), at]
				).is_greater_equal(IslandPlanner.DOOR_CLEAR)
		assert_float(_planner.shelf_distance(at.x, at.y)).override_failure_message(
				"%s at %s is on a cottage" % [spot.model.get_file(), at]).is_greater(0.0)


func test_no_corner_of_a_cliff_piece_reaches_the_path_a_door_or_a_cottage() -> void:
	for cliff: IslandPlanner.Spot in _formation_rock():
		for corner: Vector3 in IslandPlanner.piece_corners(cliff):
			assert_float(_shape.path_at(corner.x, corner.z).x).override_failure_message(
					"A cliff piece at %s reaches the path" % cliff.position).is_greater(IslandPlanner.PATH_CLEAR)
			assert_float(_planner.door_distance(corner.x, corner.z)).is_greater(IslandPlanner.DOOR_CLEAR)
			assert_float(_planner.shelf_distance(corner.x, corner.z)).is_greater(0.5)


func test_the_washing_line_is_left_clear() -> void:
	for spot: IslandPlanner.Spot in _plan:
		if spot.on_cliff:
			continue
		var clear: float = IslandPlanner.CLUTTER_WASHING_CLEAR if spot.kind in CLUTTER \
				else IslandPlanner.WASHING_CLEAR
		assert_float(_planner.washing_distance(spot.position.x, spot.position.z)).override_failure_message(
				"%s at %s is on the washing line" % [spot.model.get_file(), spot.position]
				).is_greater_equal(clear - 0.01)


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
		assert_float(spot.position.y).is_greater(0.3)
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


func test_shrubs_grow_in_colonies_a_third_of_a_metre_to_a_metre_and_a_half_tall() -> void:
	var shrubs: Array[IslandPlanner.Spot] = _of(IslandPlanner.Kind.SHRUB) + _of(IslandPlanner.Kind.SCRUB)
	var in_colony: int = 0
	for shrub: IslandPlanner.Spot in shrubs:
		assert_float(shrub.size).is_between(0.3, 1.5)
		var near: int = 0
		for other: IslandPlanner.Spot in shrubs:
			if other != shrub and other.position.distance_to(shrub.position) < 2.5:
				near += 1
		if near >= 2:
			in_colony += 1
	# Irregular colonies, not evenly spaced balls: most have two neighbours close by.
	assert_int(in_colony).is_greater(int(shrubs.size() * 0.7))


func test_every_model_is_one_the_kits_have() -> void:
	for spot: IslandPlanner.Spot in _plan:
		if spot.kind == IslandPlanner.Kind.PROP:
			# A prop is one of our own scenes (its Meshy model and a stand-in).
			assert_bool(IslandModels.PROP_SCENES.has(spot.model)).override_failure_message(
					"%s isn't a prop scene" % spot.model).is_true()
			assert_bool(ResourceLoader.exists(spot.model)).is_true()
		elif spot.kind in [IslandPlanner.Kind.CLIFF, IslandPlanner.Kind.BOULDER, IslandPlanner.Kind.LANDMARK]:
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
			IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING, IslandPlanner.Kind.LANDMARK:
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
	# The wind-bent tree's leaves are picked out of its one texture.
	var leaves: bool = IslandLeaves.landmark_material_for(red, 6.0).get_shader_parameter(&"green_leaves")
	assert_bool(leaves).is_true()


func test_the_mesh_rock_and_the_terrain_rock_share_one_palette() -> void:
	var rock: ShaderMaterial = IslandLeaves.rock_material_for(StandardMaterial3D.new())
	var shade: Color = rock.get_shader_parameter(&"shade_rock")
	var lit: Color = rock.get_shader_parameter(&"lit_rock")
	assert_object(shade).is_equal(IslandLeaves.ROCK_SHADE)
	assert_object(lit).is_equal(IslandLeaves.ROCK_LIT)
	# A warm neutral grey: no purple in the rock itself (the light makes that).
	for colour: Color in [IslandLeaves.ROCK_SHADE, IslandLeaves.ROCK_MID, IslandLeaves.ROCK_LIT]:
		assert_float(colour.r).is_greater_equal(colour.b)
		assert_float(colour.s).is_less(0.2)


func test_the_walls_add_up_to_fifty_to_a_hundred_and_forty_metres() -> void:
	var island: Node3D = _dressed_island()
	var length: float = 0.0
	for child: Node in island.get_node("Dressing").get_children():
		var wall: MeshInstance3D = child as MeshInstance3D
		if wall != null and wall.mesh is BoxMesh:
			length += (wall.mesh as BoxMesh).size.x
			assert_bool(wall.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()
	# The island grew (#270), and so did its paths; the paths' walls stand
	# only where there's a reason for one since #306, not as a kerb all the way.
	assert_float(length).is_between(25.0, 140.0)


func test_cliff_pieces_are_sunk_into_the_ground_not_floating() -> void:
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if cliff.ledge:
			continue
		var corners: PackedVector3Array = IslandPlanner.piece_corners(cliff)
		var lowest: float = INF
		for corner: Vector3 in corners:
			lowest = minf(lowest, _height(corner.x, corner.z))
		lowest = minf(lowest, _height(cliff.position.x, cliff.position.z))
		assert_float(cliff.position.y).override_failure_message(
				"A cliff piece at %s floats (base %.2f, ground %.2f)" % [cliff.position, cliff.position.y, lowest]
				).is_less_equal(lowest + 0.4)
		# Sunk 25 to 40% of its height, so not buried far deeper than that.
		var tall: float = IslandPlanner.spot_size(cliff).y
		assert_float(cliff.position.y).is_greater(lowest - IslandPlanner.SINK.y * tall - 2.0)


func test_every_ledge_is_held_by_its_formations_face() -> void:
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if not cliff.ledge:
			continue
		var box: AABB = _box(cliff)
		var held: bool = false
		for other: IslandPlanner.Spot in _planner.formations[cliff.formation].pieces:
			if other != cliff and not other.ledge and _box(other).intersects(box):
				held = true
		assert_bool(held).override_failure_message("A ledge at %s hangs in the air" % cliff.position).is_true()
		var size: Vector3 = IslandPlanner.spot_size(cliff)
		assert_float(size.x).is_between(IslandPlanner.LEDGE_MIN.x - 0.01, IslandPlanner.LEDGE_MAX.x + 0.01)
		assert_float(size.y).is_between(IslandPlanner.LEDGE_MIN.y - 0.01, IslandPlanner.LEDGE_MAX.y + 0.01)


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


func test_rock_stands_in_the_paths_steep_banks_but_off_the_walkways() -> void:
	var banks: Array[IslandPlanner.Spot] = []
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if cliff.bank:
			banks.append(cliff)
	# The cuts up the hill are lined with rock, not smooth slopes.
	assert_int(banks.size()).is_greater(10)
	for bank: IslandPlanner.Spot in banks:
		for corner: Vector3 in IslandPlanner.piece_corners(bank):
			assert_float(_shape.path_at(corner.x, corner.z).x).override_failure_message(
					"Bank rock at %s reaches a walkway" % bank.position
					).is_greater(HomeIslandShape.PATH_HALF_WIDTH)
			assert_float(_planner.door_distance(corner.x, corner.z)).is_greater(IslandPlanner.DOOR_CLEAR)
		# Its face towards the path beside it.
		var forward: Vector2 = Vector2(sin(bank.yaw), cos(bank.yaw))
		var here: Vector2 = Vector2(bank.position.x, bank.position.z)
		assert_float(_shape.path_at(here.x + forward.x * 1.5, here.y + forward.y * 1.5).x
				).is_less(_shape.path_at(here.x, here.y).x)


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
		shapes["%s %.3f %.3f %.3f" % [cliff.model.get_file(), cliff.yaw, cliff.scale3.x, cliff.scale3.y]] = true
	assert_int(shapes.size()).is_equal(_of(IslandPlanner.Kind.CLIFF).size())
	# Both pieces are used, and the corner is the rarer.
	var corners: int = 0
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if cliff.model == IslandModels.CLIFFS[1]:
			corners += 1
	assert_int(corners).is_between(5, _of(IslandPlanner.Kind.CLIFF).size() / 2)


func test_the_cliff_pieces_make_ten_to_fifteen_major_formations() -> void:
	var majors: int = 0
	var seconds: int = 0
	for formation: IslandPlanner.Formation in _planner.formations:
		var size: Vector2 = IslandPlanner.formation_size(formation)
		var smallest: Vector2 = IslandPlanner.MAJOR_MIN if formation.major else IslandPlanner.SECONDARY_MIN
		var largest: Vector2 = IslandPlanner.MAJOR_MAX if formation.major else IslandPlanner.SECONDARY_MAX
		assert_float(size.x).override_failure_message("A formation at %s is %.1f m wide" % [
				formation.centre, size.x]).is_between(smallest.x, largest.x)
		assert_float(size.y).override_failure_message("A formation at %s is %.1f m tall" % [
				formation.centre, size.y]).is_between(smallest.y, largest.y)
		var faces: int = 0
		for piece: IslandPlanner.Spot in formation.pieces:
			if not piece.ledge:
				faces += 1
		assert_int(faces).is_greater_equal(3 if formation.major else 2)
		if formation.major:
			majors += 1
		else:
			seconds += 1
	assert_int(majors).is_between(IslandPlanner.MAJOR_FORMATIONS.x, IslandPlanner.MAJOR_FORMATIONS.y)
	assert_int(seconds).is_between(IslandPlanner.SECONDARY_FORMATIONS.x, IslandPlanner.SECONDARY_FORMATIONS.y)
	# Every cliff piece but the paths' bank rock belongs to one, and the
	# formation knows it.
	for cliff: IslandPlanner.Spot in _formation_rock():
		assert_int(cliff.formation).is_between(0, _planner.formations.size() - 1)
		assert_bool(_planner.formations[cliff.formation].pieces.has(cliff)).is_true()


func test_a_formations_pieces_tilt_the_same_way() -> void:
	for formation: IslandPlanner.Formation in _planner.formations:
		assert_float(absf(formation.dip)).is_between(IslandPlanner.DIP.x, IslandPlanner.DIP.y)
		# The island's beds dip one way: so does every formation, as seen from its front.
		var across: Vector2 = Vector2(formation.facing.y, -formation.facing.x)
		assert_float(signf(formation.dip)).is_equal(1.0 if across.dot(IslandPlanner.STRATA) >= 0.0 else -1.0)
		for piece: IslandPlanner.Spot in formation.pieces:
			if piece.ledge:
				# Ledges run nearly level across the face.
				assert_float(absf(piece.dip)).is_less(0.1)
			else:
				assert_float(signf(piece.dip)).is_equal(signf(formation.dip))
				assert_float(absf(piece.dip - formation.dip)).is_less(0.06)


func test_pieces_are_tall_and_some_are_stretched_up() -> void:
	var stretched: int = 0
	var faces: int = 0
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if cliff.ledge:
			continue
		faces += 1
		var up: float = cliff.scale3.y / cliff.scale3.x
		assert_float(up).is_between(0.99, IslandPlanner.MAX_STRETCH + 0.01)
		if up >= 1.5:
			stretched += 1
	assert_int(stretched).is_greater(faces / 4)


func test_no_slab_stands_alone_on_the_grass() -> void:
	for formation: IslandPlanner.Formation in _planner.formations:
		# It stands against a steep face: the ground just behind its foot is steep.
		var behind: Vector2 = formation.centre - formation.facing * 1.5
		assert_float(_planner.slope_around(behind.x, behind.y, 1.0)).override_failure_message(
				"A formation at %s stands on gentle ground" % formation.centre).is_greater(40.0)
		# Its faces overlap side by side into one mass, no gaps between.
		var across: Vector2 = Vector2(formation.facing.y, -formation.facing.x)
		var spans: Array[Vector2] = []
		for piece: IslandPlanner.Spot in formation.pieces:
			if piece.ledge:
				continue
			var span: Vector2 = Vector2(INF, -INF)
			for corner: Vector3 in IslandPlanner.piece_corners(piece):
				var along: float = (Vector2(corner.x, corner.z) - formation.centre).dot(across)
				span = Vector2(minf(span.x, along), maxf(span.y, along))
			spans.append(span)
		spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		for i: int in range(1, spans.size()):
			assert_float(spans[i].x).override_failure_message(
					"A formation at %s has a gap between its pieces" % formation.centre).is_less(spans[i - 1].y)


func test_the_coast_is_a_rocky_base_all_round() -> void:
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var rocky: int = 0
	var counted: int = 0
	for i: int in 90:
		var direction: Vector2 = Vector2.from_angle(TAU * i / 90.0)
		# Out from the middle to where the land meets the sea.
		var radius: float = 15.0
		while radius < HomeIslandShape.WALL_RADIUS + 4.0 \
				and _shape.height_at(HomeIslandShape.CENTRE.x + direction.x * radius,
						HomeIslandShape.CENTRE.y + direction.y * radius) > 0.4:
			radius += 0.25
		var shore: Vector2 = HomeIslandShape.CENTRE + direction * (radius - 1.0)
		# The coves, the beach and the jetty are meant to be shingle and planks.
		if _shape.shingle_at(shore.x, shore.y) > 0.05 or shore.distance_to(HomeIslandShape.JETTY) < 12.0:
			continue
		counted += 1
		var h: float = _shape.height_at(shore.x, shore.y)
		var gx: float = _shape.height_at(shore.x + 0.5, shore.y) - _shape.height_at(shore.x - 0.5, shore.y)
		var gz: float = _shape.height_at(shore.x, shore.y + 0.5) - _shape.height_at(shore.x, shore.y - 0.5)
		var spot: HomeIslandPaint.Spot = paint.spot_at(shore.x, shore.y, h, Vector2(gx, gz).length())
		var rock: float = spot.share(HomeIslandPaint.ROCK) + spot.share(HomeIslandPaint.WET_ROCK)
		if rock >= 0.5 or _cliff_near(shore, 3.0):
			rocky += 1
	assert_int(counted).is_greater(50)
	assert_float(float(rocky) / counted).override_failure_message(
			"Only %d of %d points round the waterline are rock" % [rocky, counted]).is_greater(0.85)


func test_the_landmark_trees_are_wide_windswept_and_break_the_outline_from_the_sea() -> void:
	var trees: Array[IslandPlanner.Spot] = _of(IslandPlanner.Kind.LANDMARK)
	assert_int(trees.size()).is_between(IslandPlanner.LANDMARKS.x, IslandPlanner.LANDMARKS.y)
	var aspect: float = IslandModels.LANDMARK_FIT.x / IslandModels.LANDMARK_FIT.y
	# The landmark first: on the upper-left ridge seen from the sea.
	var landmark: IslandPlanner.Spot = trees[0]
	assert_str(landmark.model).is_equal(IslandModels.LANDMARK)
	# Its canopy is the biggest on the skyline and spreads wide (#281), so it
	# still reads in a thumbnail: 9 to 10 m tall and 17 to 21 m across.
	assert_float(landmark.size).is_between(9.0, 10.0)
	assert_float(landmark.size * aspect * landmark.scale3.x).is_between(17.0, 21.0)
	for tree: IslandPlanner.Spot in trees:
		assert_float(tree.size).is_less_equal(landmark.size)
	var look: Vector3 = (IslandPlanner.SEA_LOOK - IslandPlanner.SEA_CAMERA).normalized()
	var to: Vector3 = (landmark.position - IslandPlanner.SEA_CAMERA).normalized()
	assert_float(Vector3.UP.cross(look).dot(to)).override_failure_message(
			"The landmark isn't on the left seen from the sea").is_greater(0.0)
	assert_float(landmark.position.y).is_greater(15.0)
	# Its crown is seen against the sky from the boat's approach.
	var crown: Vector3 = landmark.position + Vector3(0.0, landmark.size * 0.85, 0.0)
	assert_bool(_planner.seen_from_sea(crown)).is_true()
	assert_bool(_planner.sky_behind(crown)).is_true()
	# Every one wider than tall, and big enough to read from the sea: at least
	# 4.5 m tall and 7 m across.
	for tree: IslandPlanner.Spot in trees:
		var across: float = tree.size * aspect * tree.scale3.x
		assert_float(across).is_greater(tree.size)
		assert_float(tree.size).is_greater_equal(4.5)
		assert_float(across).is_greater_equal(7.0)
	# All lean the same way: downwind.
	for tree: IslandPlanner.Spot in trees:
		var crown_way: Vector3 = Basis(Vector3.UP, tree.yaw) * Vector3(-1.0, 0.0, 0.0)
		assert_float(Vector2(crown_way.x, crown_way.z).dot(IslandPlanner.DOWNWIND.normalized())).is_greater(0.9)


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


func test_the_home_waters_light_follows_the_art_direction() -> void:
	var world: Node = (load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene).instantiate()
	add_child(world)
	auto_free(world)
	var sun: DirectionalLight3D = world.get_node("Sun") as DirectionalLight3D
	# A light shines along its -Z: towards it is +Z.
	var towards: Vector3 = sun.global_transform.basis.z.normalized()
	# 8 to 15 degrees up.
	assert_float(rad_to_deg(asin(towards.y))).is_between(8.0, 15.0)
	# 35 to 60 degrees off the view from the sea.
	var axis: Vector2 = Vector2(IslandPlanner.SEA_LOOK.x - IslandPlanner.SEA_CAMERA.x,
			IslandPlanner.SEA_LOOK.z - IslandPlanner.SEA_CAMERA.z).normalized()
	var shining: Vector2 = Vector2(-towards.x, -towards.z).normalized()
	assert_float(rad_to_deg(absf(axis.angle_to(shining)))).is_between(35.0, 60.0)
	# Pale gold, less red than the sky's sun (#FFD1A0), with shadows; not in the sky.
	assert_bool(sun.light_color.is_equal_approx(Color("#FFD1A0")) \
			or Vector3(sun.light_color.r - 1.0, sun.light_color.g - 0.82, sun.light_color.b - 0.63).length() < 0.02).is_true()
	assert_bool(sun.shadow_enabled).is_true()
	assert_int(sun.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_LIGHT_ONLY)
	# The sky's sun stays where #247 put it, matching the sun path the sea paints,
	# and lights nothing.
	var sky_sun: DirectionalLight3D = world.get_node("SkySun") as DirectionalLight3D
	assert_int(sky_sun.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_SKY_ONLY)
	var towards_sky_sun: Vector3 = sky_sun.global_transform.basis.z.normalized()
	for painted: Vector3 in _painted_sun_directions():
		assert_float(towards_sky_sun.dot(painted.normalized())).override_failure_message(
				"A painted sun direction %s isn't the sky's sun %s" % [painted, towards_sky_sun]
				).is_greater(0.999)
	# The cool fill (#A6B3D1): weaker than the key, no shadows, not in the sky.
	var fill: DirectionalLight3D = world.get_node("Fill") as DirectionalLight3D
	assert_float(fill.light_energy).is_less(sun.light_energy * 0.5)
	assert_float(fill.light_color.b).is_greater(fill.light_color.r)
	assert_bool(fill.shadow_enabled).is_false()
	assert_int(fill.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_LIGHT_ONLY)
	# The lamps are warmer than the sun: less blue and green for their red.
	for light: Node in world.get_node("Island/Lamps").find_children("*", "OmniLight3D", true, false):
		var lamp: Color = (light as OmniLight3D).light_color
		assert_float(lamp.b / lamp.r).is_less(sun.light_color.b / sun.light_color.r)
		assert_float(lamp.g / lamp.r).is_less(sun.light_color.g / sun.light_color.r)


## Every sun direction the sea, the spray and the wake paint with, read from
## their files: the water shader's default (water_dusk leaves it alone unless
## it sets its own), and every material in the spray's and the wake's scenes.
## They must all be the sky's sun (SkySun), or the sun path on the water
## drifts off the sun's disc.
func _painted_sun_directions() -> Array[Vector3]:
	var found: Array[Vector3] = []
	var vector: String = "vec3\\(([-0-9.]+), ([-0-9.]+), ([-0-9.]+)\\)"
	var files: Dictionary[String, String] = {
		"res://shaders/water.gdshaderinc": "uniform vec3 sky_sun_direction = " + vector,
		"res://assets/placeholder/materials/water_dusk.tres":
				"shader_parameter/sky_sun_direction = " + vector.replace("vec3", "Vector3"),
		"res://scenes/prototype/weather/sea_spray.tscn":
				"shader_parameter/sun_direction = " + vector.replace("vec3", "Vector3"),
		"res://scenes/prototype/weather/boat_wake.tscn":
				"shader_parameter/sun_direction = " + vector.replace("vec3", "Vector3"),
	}
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		for hit: RegExMatch in RegEx.create_from_string(files[path]).search_all(text):
			found.append(Vector3(hit.get_string(1).to_float(), hit.get_string(2).to_float(),
					hit.get_string(3).to_float()))
	# The shader's default, the spray's four materials and the wake's.
	assert_int(found.size()).is_greater_equal(6)
	return found


func test_the_clutter_is_within_budget() -> void:
	# #281: pebbles along the paths, at the cliffs' feet and on the coves;
	# tufts along the paths; a few dozen props.
	var most_pebbles: int = IslandPlanner.PATH_PEBBLES.y + IslandPlanner.FOOT_PEBBLES.y \
			+ IslandPlanner.COVE_PEBBLES.y
	_assert_count(IslandPlanner.Kind.PEBBLE, Vector2i(IslandPlanner.PATH_PEBBLES.x, most_pebbles))
	_assert_count(IslandPlanner.Kind.TUFT, IslandPlanner.PATH_TUFTS)
	_assert_count(IslandPlanner.Kind.PROP, IslandPlanner.PROPS)


func test_pebbles_and_tufts_line_the_paths() -> void:
	# Every 8 m of the main stair path has a pebble or a tuft beside it.
	var main: PackedVector3Array = HomeIslandShape.paths[0]
	for i: int in main.size() - 1:
		var a: Vector2 = Vector2(main[i].x, main[i].z)
		var b: Vector2 = Vector2(main[i + 1].x, main[i + 1].z)
		var stretches: int = maxi(floori(a.distance_to(b) / 8.0), 1)
		for k: int in stretches:
			var middle: Vector2 = a.lerp(b, (k + 0.5) / stretches)
			var found: bool = false
			for spot: IslandPlanner.Spot in _clutter:
				if spot.kind != IslandPlanner.Kind.PROP \
						and Vector2(spot.position.x, spot.position.z).distance_to(middle) < 5.0:
					found = true
					break
			assert_bool(found).override_failure_message(
					"Nothing lines the path near %s" % middle).is_true()


func test_the_clutter_keeps_off_the_stones_doorsteps_lamps_and_cottages() -> void:
	for spot: IslandPlanner.Spot in _clutter:
		var at: Vector2 = Vector2(spot.position.x, spot.position.z)
		var what: String = "%s at %s" % [spot.model.get_file(), at]
		assert_float(_shape.path_at(at.x, at.y).x).override_failure_message(
				"%s is on the path's stones" % what).is_greater_equal(IslandPlanner.PATH_EDGE.x - 0.01)
		assert_float(_planner.door_distance(at.x, at.y)).override_failure_message(
				"%s is on a doorstep" % what).is_greater_equal(IslandPlanner.CLUTTER_DOOR_CLEAR)
		assert_float(_planner.shelf_distance(at.x, at.y)).override_failure_message(
				"%s is in a cottage" % what).is_greater(0.29)
		for lamp: Vector3 in HomeIslandShape.LAMPS:
			assert_float(Vector2(lamp.x, lamp.z).distance_to(at)).override_failure_message(
					"%s is at a lamp's foot" % what).is_greater_equal(IslandPlanner.CLUTTER_LAMP_CLEAR)
		# Props stand clear of the path's worn edge too.
		if spot.kind == IslandPlanner.Kind.PROP:
			assert_float(_shape.path_at(at.x, at.y).x).is_greater_equal(IslandPlanner.PATH_EDGE.y - 0.01)


func test_the_clutter_stands_on_gentle_dry_ground() -> void:
	for spot: IslandPlanner.Spot in _clutter:
		var at: Vector2 = Vector2(spot.position.x, spot.position.z)
		var ground: float = _height(at.x, at.y)
		# On the lowest ground under it: never above the ground at its middle.
		assert_float(ground - spot.position.y).override_failure_message(
				"%s at %s floats or is buried" % [spot.model.get_file(), spot.position]).is_between(-0.05, 0.6)
		assert_float(ground).is_greater(0.2)
		var limit: float = IslandPlanner.PROP_SLOPE + 4.0 if spot.kind == IslandPlanner.Kind.PROP \
				and spot.model in IslandModels.UPRIGHT_PROPS else IslandPlanner.PEBBLE_SLOPE
		if spot.model == IslandModels.DRIFTWOOD:
			limit = IslandPlanner.DRIFTWOOD_SLOPE
		assert_float(_planner.slope_deg(at.x, at.y)).override_failure_message(
				"%s at %s is on too steep a slope" % [spot.model.get_file(), at]).is_less_equal(limit + 0.01)


func test_props_stand_by_the_doors_the_jetty_and_on_the_coves() -> void:
	var props: Array[IslandPlanner.Spot] = _of(IslandPlanner.Kind.PROP)
	# Most cottages have something by their door.
	var dressed: int = 0
	for door: Vector2 in IslandPlanner.doors():
		for prop: IslandPlanner.Spot in props:
			if Vector2(prop.position.x, prop.position.z).distance_to(door) < 6.0:
				dressed += 1
				break
	assert_int(dressed).is_greater_equal(4)
	# Gear by the jetty's land end.
	var by_jetty: int = 0
	var driftwood: int = 0
	var jetty_end: Vector2 = HomeIslandShape.JETTY + Vector2(0.0, 6.5)
	for prop: IslandPlanner.Spot in props:
		if Vector2(prop.position.x, prop.position.z).distance_to(jetty_end) < 8.0:
			by_jetty += 1
		if prop.model == IslandModels.DRIFTWOOD:
			driftwood += 1
			# Thrown up on a cove or the beach.
			assert_float(_shape.shingle_at(prop.position.x, prop.position.z)).is_greater(0.09)
	assert_int(by_jetty).is_greater_equal(2)
	assert_int(driftwood).is_greater_equal(2)


func test_the_props_are_dropped_onto_the_ground() -> void:
	var island: Node3D = _dressed_island()
	var props: int = 0
	for child: Node in island.get_node("Dressing").get_children():
		if not child.name.begins_with("Prop"):
			continue
		props += 1
		var prop: Node3D = child as Node3D
		assert_bool(prop.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()
		var meets: Vector2 = GroundSnap.measure(prop, _terrain)
		assert_float(meets.x).override_failure_message("%s floats" % prop.name).is_between(-0.6, 0.02)
		assert_float(meets.y).override_failure_message("%s is buried" % prop.name).is_greater(0.05)
	assert_int(props).is_equal(_of(IslandPlanner.Kind.PROP).size())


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
		IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING, IslandPlanner.Kind.LANDMARK:
			return IslandPlanner.TREE_SLOPE
		IslandPlanner.Kind.SHRUB, IslandPlanner.Kind.SCRUB:
			return IslandPlanner.SHRUB_SLOPE
		IslandPlanner.Kind.FLOWER:
			return IslandPlanner.FLOWER_SLOPE
		IslandPlanner.Kind.GRASS:
			return IslandPlanner.GRASS_SLOPE
	return IslandPlanner.ROCK_SLOPE


func _box(piece: IslandPlanner.Spot) -> AABB:
	var corners: PackedVector3Array = IslandPlanner.piece_corners(piece)
	var box: AABB = AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		box = box.expand(corner)
	return box


func _cliff_near(at: Vector2, reach: float) -> bool:
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF) + _of(IslandPlanner.Kind.BOULDER):
		if Vector2(cliff.position.x, cliff.position.z).distance_to(at) < reach + 2.0:
			return true
	return false


func _height(x: float, z: float) -> float:
	return _terrain.data.get_height(Vector3(x, 0.0, z))


## The cliff pieces of the formations seen from the sea (not the rock in the
## paths' banks, which stands at the walkway's edge on purpose, #306).
func _formation_rock() -> Array[IslandPlanner.Spot]:
	var found: Array[IslandPlanner.Spot] = []
	for cliff: IslandPlanner.Spot in _of(IslandPlanner.Kind.CLIFF):
		if not cliff.bank:
			found.append(cliff)
	return found
