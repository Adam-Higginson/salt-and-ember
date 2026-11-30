extends GameTestSuite
## Tests for the home island's terrain: the shape's numbers, the island
## scene loading, and every prop in home waters standing on the ground rather
## than floating above it or buried in it. They need Terrain3D (committed, in
## addons/) and the saved region files, never the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
## How far a building may be from the ground's height at its middle: its shelf
## is flat, but the heightmap is a vertex every half metre.
const TOLERANCE: float = 0.6
## How far above the ground a cottage's origin may stand, hand-raised (#317).
const COTTAGE_RAISE: float = 2.5
## The pieces that never move: the ground is shaped to meet them.
const FIXED: PackedStringArray = ["Island/JettyCottage", "Island/Cottage2",
		"Island/Cottage3", "Island/Cottage4", "Island/Cottage5", "Island/Cottage6",
		"Island/Mooring", "Island/Lamps/Lamp3", "Island/Lamps/Lamp4", "Island/Lamps/Lamp5", "Island/Lamps/Lamp6", "Island/Lamps/Lamp7", "Island/Lamps/Lamp8", "Island/Lamps/Lamp9", "Island/Lamps/Lamp10", "Island/Lamps/Lamp11", "Island/Lamps/Lamp12", "Island/Lamps/Lamp13"]
## How far a fixed piece's lowest point may be above the lowest ground under
## it before you'd see a gap (the heightmap is a vertex every half metre).
const HOVER: float = 0.1

var _shape: HomeIslandShape = HomeIslandShape.new()


func test_the_shared_shape_is_made_once_and_matches_a_new_one() -> void:
	# Everyone reading the island shares one shape (#333): the same one each
	# time, with the same ground as a freshly made one.
	assert_object(HomeIslandShape.shared()).is_same(HomeIslandShape.shared())
	for at: Vector2 in [Vector2(0, 0), Vector2(12, -8), Vector2(-30, 25), Vector2(90, 90)]:
		assert_float(HomeIslandShape.shared().height_at(at.x, at.y)).is_equal_approx(
				_shape.height_at(at.x, at.y), 0.0001)
		assert_vector(HomeIslandShape.shared().path_at(at.x, at.y)).is_equal_approx(
				_shape.path_at(at.x, at.y), Vector2(0.0001, 0.0001))


func test_the_shapes_shelves_are_at_their_buildings_heights() -> void:
	for shelf: Dictionary in HomeIslandShape.SHELVES:
		var pos: Vector3 = shelf["pos"]
		assert_float(_shape.height_at(pos.x, pos.z)).override_failure_message(
				"%s's shelf isn't level with it" % shelf["name"]).is_equal_approx(pos.y, 0.3)


func test_the_summit_is_flat_under_the_mooring() -> void:
	assert_float(_shape.height_at(0.0, 70.0)).is_equal_approx(HomeIslandShape.SUMMIT, 0.3)
	# Flat out to the edge of the mooring's stone ring, all the way round.
	for i: int in 12:
		var at: Vector2 = HomeIslandShape.CENTRE + Vector2.from_angle(TAU * i / 12.0) * 6.5
		# Where a path comes onto it, the walkway cuts through its rim (#306).
		if _shape.path_at(at.x, at.y).x < HomeIslandShape.PATH_HALF_WIDTH + 1.0:
			continue
		assert_float(_shape.height_at(at.x, at.y)).override_failure_message(
				"The summit at %s" % at).is_equal_approx(HomeIslandShape.SUMMIT, 0.3)


func test_each_lamp_stands_on_a_level_pad() -> void:
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		for i: int in 8:
			var at: Vector2 = Vector2(lamp.x, lamp.z) + Vector2.from_angle(TAU * i / 8.0) * 0.8
			# Beside the stair path (#273), which keeps climbing past the pad.
			if _shape.path_at(at.x, at.y).x < HomeIslandShape.LAMP_CLEAR + 0.35:
				continue
			assert_float(_shape.height_at(at.x, at.y)).override_failure_message(
					"The lamp at %s" % lamp).is_equal_approx(lamp.y, 0.15)


func test_the_path_follows_the_heights_it_was_given() -> void:
	# Along the walked line (#306), which rounds the control points' corners.
	for path: PackedVector3Array in HomeIslandShape.walked(1.0):
		for point: Vector3 in path:
			assert_float(_shape.height_at(point.x, point.z)).override_failure_message(
					"The path at %s" % point).is_equal_approx(point.y, 0.3)


func test_the_island_has_broad_gentle_shoulders() -> void:
	# Shoulders overlap and the cottages, path and coves cut into some, but at
	# least six of them (the crown, and several down the slopes) are mostly
	# gentle ground, under about 35 degrees, across their inner part.
	var broad: int = 0
	for shoulder: Dictionary in HomeIslandShape.SHOULDERS:
		if _gentle_share(shoulder) >= 0.6:
			broad += 1
	assert_int(broad).is_greater_equal(6)


func test_the_coast_stays_inside_the_islands_wall() -> void:
	# Out past the wall (where the boat is kept) it's all sea, all the way
	# round, but for the odd sea stack and boulder, and the jetty's beach,
	# which runs out to the jetty past the wall.
	for i: int in 72:
		var at: Vector2 = HomeIslandShape.CENTRE \
				+ Vector2.from_angle(TAU * i / 72.0) * (HomeIslandShape.WALL_RADIUS + 1.0)
		if _on_a_rock(at) or _shape.shingle_at(at.x, at.y) > 0.0 or _shape.beach_at(at.x, at.y) > 0.0:
			continue
		assert_float(_shape.height_at(at.x, at.y)).override_failure_message(
				"Land at %s" % at).is_less(0.0)


func test_the_sea_facing_side_is_rock_with_grass_on_top() -> void:
	# Seen from out at sea (looking north, +z): an island of rock with grass
	# growing over it (#270, pass 4), so the rock's faces and the grass's
	# terraces both read, and neither swallows the other.
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var shares: PackedFloat32Array = paint.seen_shares(Vector2(0.0, 1.0), 1.5)
	var rock: float = shares[HomeIslandPaint.ROCK] + shares[HomeIslandPaint.WET_ROCK]
	assert_float(rock).is_between(0.35, 0.75)
	# A little less grass since turf keeps off the banks you walk past (#316).
	assert_float(shares[HomeIslandPaint.GRASS]).is_greater(0.2)
	assert_float(shares[HomeIslandPaint.FLAGSTONE]).is_less(0.08)


func test_steep_cliffs_are_rock_and_gentle_slopes_grass() -> void:
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	for x: float in [-20.0, 0.0, 20.0]:
		assert_float(paint.rock_at(x, 60.0, 0.3)).is_less(0.05)
		assert_float(paint.rock_at(x, 60.0, 4.0)).is_equal(1.0)


func test_the_shape_is_the_same_every_time() -> void:
	var other: HomeIslandShape = HomeIslandShape.new()
	assert_float(other.height_at(-17.3, 41.9)).is_equal(_shape.height_at(-17.3, 41.9))
	assert_int(other.rocks().size()).is_equal(_shape.rocks().size())


func test_the_sea_floor_is_under_water_far_from_the_island() -> void:
	assert_float(_shape.height_at(-100.0, 10.0)).is_less(-5.0)
	assert_float(_shape.height_at(100.0, 120.0)).is_less(-5.0)


func test_the_island_scene_loads_with_its_regions() -> void:
	var island: Node3D = _new_scene(ISLAND) as Node3D
	var terrain: Terrain3D = island.get_node("Terrain") as Terrain3D
	# Six 128 m regions: the island grew past z 0 and z 128 (#270).
	assert_int(terrain.data.get_region_count()).is_equal(6)
	assert_float(GroundSnap.height_at(terrain, 0.0, 70.0)).is_equal_approx(
			HomeIslandShape.SUMMIT, 0.5)
	assert_bool(island.has_node("Dressing")).is_true()
	assert_bool(terrain.is_in_group(GroundSnap.GROUND_GROUP)).is_true()


func test_every_dressing_piece_is_grounded() -> void:
	var island: Node3D = _new_scene(ISLAND) as Node3D
	var dressing: Node3D = island.get_node("Dressing") as Node3D
	assert_int(dressing.get_child_count()).is_greater(0)
	for piece: Node in dressing.get_children():
		# The plants are drawn through MultiMeshes and checked by the planner's
		# tests; the paths' stones likewise, by the stair path's (#306), and the
		# drystone walls by their own (#316).
		# The stream's water follows the ground itself (#316).
		if piece is IslandPlants or piece is PathStones or piece is DrystoneWalls \
				or piece is StreamWater:
			continue
		assert_bool(piece.is_in_group(GroundSnap.GROUNDED_GROUP)).override_failure_message(
				"%s wasn't dropped onto the ground" % piece.name).is_true()


func test_grounded_props_meet_the_ground() -> void:
	# Every prop dropped onto the ground, wherever it is in home waters (the
	# dressing, anything with a GroundSnap): no gap under any edge, not sunk
	# deeper than it needs, and not swallowed.
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	await get_tree().process_frame
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var grounded: Array[Node] = get_tree().get_nodes_in_group(GroundSnap.GROUNDED_GROUP)
	assert_int(grounded.size()).is_greater(10)
	for node: Node in grounded:
		var prop: Node3D = node as Node3D
		var meets: Vector2 = GroundSnap.measure(prop, terrain)
		assert_float(meets.x).override_failure_message("%s is %.2f m off the ground" % [
				world.get_path_to(prop), meets.x]).is_between(-0.6, 0.02)
		assert_float(meets.y).override_failure_message(
				"%s is buried" % world.get_path_to(prop)).is_greater(0.0)


func test_the_islanders_and_their_spots_stand_on_the_ground() -> void:
	# The islanders' marks were once typed by hand and left some of them in a
	# hillside or hovering: each mark and each person (settled) is on the ground.
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	for i: int in 3:
		await get_tree().physics_frame
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var islanders: Node3D = world.get_node("Islanders") as Node3D
	var spots: Array[Node] = islanders.get_node("Spots").get_children()
	assert_int(spots.size()).is_greater(5)
	var standing: Array[Node3D] = []
	for spot: Node in spots:
		standing.append(spot as Node3D)
	for name: String in ["Fisherman", "Gardener", "BellRinger", "Twin"]:
		standing.append(islanders.get_node(name) as Node3D)
	for node: Node3D in standing:
		var ground: float = GroundSnap.height_at(terrain, (node.global_position).x, (node.global_position).z)
		assert_float(node.global_position.y - ground).override_failure_message(
				"%s is %.2f m off the ground" % [node.name, node.global_position.y - ground]
				).is_between(-0.05, 0.05)


func test_the_flower_pots_are_grounded() -> void:
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	await get_tree().process_frame
	var pots: Node3D = world.get_node("Island/JettyCottage/HydrangeaPots") as Node3D
	assert_bool(pots.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()


func test_home_waters_props_sit_on_the_terrain() -> void:
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	for path: String in FIXED:
		var prop: Node3D = world.get_node(path) as Node3D
		var ground: float = GroundSnap.height_at(terrain, (prop.global_position).x, (prop.global_position).z)
		# The cottages were raised by hand (#317) so their doors clear the
		# ground: their foundations go deep, so their origins stand above it.
		var up: float = COTTAGE_RAISE if path.contains("Cottage") else TOLERANCE
		assert_float(prop.global_position.y - ground).override_failure_message(
				"%s is %.2f m off the ground" % [path, prop.global_position.y - ground]
				).is_between(-TOLERANCE, up)


func test_no_fixed_piece_hangs_over_the_ground() -> void:
	# The ground comes up to meet every edge of a fixed piece's footprint, so
	# no corner of a cottage, the mooring's ring or a lamp's foot hovers.
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	for path: String in FIXED:
		var prop: Node3D = world.get_node(path) as Node3D
		var gap: float = GroundSnap.measure(prop, terrain).x
		if path.contains("Lamp"):
			# A lamp post's model takes in its arm, which reaches out over the
			# stair path below (#273): only the post's own foot must meet the
			# ground.
			var foot: PackedVector3Array = PackedVector3Array()
			for corner: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
				foot.append(prop.global_position + Vector3(corner.x, 0.0, corner.y))
			gap = GroundSnap.bottom(prop) - GroundSnap.ground_under(terrain, foot).x
		assert_float(gap).override_failure_message("%s hangs %.2f m over the ground" % [
				path, gap]).is_less(HOVER)


func test_the_jetty_stands_in_water_beside_the_beach() -> void:
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var jetty: Node3D = world.get_node("Island/Jetty") as Node3D
	# Its sea end is in deep enough water for the boat, its land end is dry.
	var sea_end: Vector3 = jetty.global_position + Vector3(0.0, 0.0, -4.0)
	var land_end: Vector3 = jetty.global_position + Vector3(0.0, 0.0, 5.0)
	assert_float(GroundSnap.height_at(terrain, (sea_end).x, (sea_end).z)).is_less(-0.5)
	assert_float(GroundSnap.height_at(terrain, (land_end).x, (land_end).z)).is_greater_equal(-0.5)
	# The sea floor comes up to its piles' feet, so they don't stop short.
	for z: float in [-6.0, -3.0, 0.0]:
		var under: float = GroundSnap.height_at(terrain, (jetty.global_position + Vector3(0.0, 0.0, z)).x, (jetty.global_position + Vector3(0.0, 0.0, z)).z)
		assert_float(under).is_equal_approx(HomeIslandShape.JETTY_BED, 0.3)


## How much of a shoulder's inner part (within 70% of its edge) slopes less
## than 0.7 (about 35 degrees), sampled on a grid.
func _gentle_share(shoulder: Dictionary) -> float:
	var centre: Vector2 = shoulder["centre"]
	var half: Vector2 = shoulder["half"]
	var yaw: float = shoulder["yaw"]
	var gentle: int = 0
	var total: int = 0
	for i: int in 9:
		for j: int in 9:
			var local: Vector2 = Vector2((i - 4) / 4.0, (j - 4) / 4.0) * 0.7
			if local.length() > 0.7:
				continue
			var at: Vector2 = centre + (local * half).rotated(-yaw)
			var dx: float = _shape.height_at(at.x + 1.0, at.y) - _shape.height_at(at.x - 1.0, at.y)
			var dz: float = _shape.height_at(at.x, at.y + 1.0) - _shape.height_at(at.x, at.y - 1.0)
			total += 1
			if Vector2(dx, dz).length() * 0.5 < 0.7:
				gentle += 1
	return float(gentle) / float(total)


func _on_a_rock(at: Vector2) -> bool:
	for rock: Vector4 in _shape.rocks():
		if at.distance_to(Vector2(rock.x, rock.y)) < rock.z + 1.0:
			return true
	return false


func _new_scene(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child(node)
	auto_free(node)
	return node
