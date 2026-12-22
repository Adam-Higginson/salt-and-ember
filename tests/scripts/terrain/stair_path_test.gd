extends GameTestSuite
## Tests for the home island's paths (#273, #306, #330) as they are in the
## island scene: a winding line you could walk, flights of stone steps with
## landings where it climbs, a level walkway of worn earth, and lamps beside
## it and out of the way. The scene is loaded once for all of them.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## The steepest a stretch between two control points may climb, in degrees.
const STEEPEST: float = 34.0
## Half the walkable width kept clear from the path's middle line.
const WALK: float = 0.85

var _island: Node3D = null
var _terrain: Terrain3D = null


func before() -> void:
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	(_island.get_node("Grass") as IslandGrass).enabled = false
	(_island.get_node("FarGrass") as IslandGrass).enabled = false
	add_child(_island)
	_terrain = _island.get_node("Terrain") as Terrain3D


func after() -> void:
	_island.free()


func _paths() -> Array[IslandPath]:
	var found: Array[IslandPath] = []
	for node: Node in get_tree().get_nodes_in_group(IslandPath.GROUP):
		found.append(node as IslandPath)
	return found


func _main() -> IslandPath:
	return _island.get_node("Lines/Paths/JettyToSummit") as IslandPath


func _steps(path: IslandPath) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	var line: PathLine = path.line()
	for i: int in line.steps.size():
		var step: Vector4 = line.steps[i]
		var size: Vector2 = line.step_sizes[i]
		var depth: float = size.x + 0.45
		var basis: Basis = Basis(Vector3.UP, step.w) * Basis.from_scale(
				Vector3(PathStones.STEP_WIDTH, depth, size.y + 0.04))
		found.append(Transform3D(basis, Vector3(step.x, step.y + PathStones.STEP_PROUD - depth * 0.5,
				step.z)))
	return found


func test_no_path_is_steeper_than_stairs() -> void:
	assert_int(_paths().size()).is_equal(13)
	for path: IslandPath in _paths():
		var points: PackedVector3Array = path.world_points()
		for i: int in points.size() - 1:
			var run: float = Vector2(points[i + 1].x - points[i].x,
					points[i + 1].z - points[i].z).length()
			var degrees: float = rad_to_deg(atan2(absf(points[i + 1].y - points[i].y), run))
			assert_float(degrees).override_failure_message(
					"%s climbs at %.0f degrees at %s" % [path.name, degrees, points[i]]) \
					.is_less_equal(STEEPEST)


func test_household_walks_branch_from_the_lane_and_reach_the_beds_and_supper() -> void:
	var lane: IslandPath = _island.get_node(^"Lines/Paths/Cottage2ToCottage4") as IslandPath
	var herbs: IslandPath = _island.get_node(^"Lines/Paths/HerbWalk") as IslandPath
	var supper: IslandPath = _island.get_node(^"Lines/Paths/SupperWalk") as IslandPath
	assert_float(herbs.world_points()[0].distance_to(lane.world_points()[0])).is_less(0.01)
	assert_float(supper.world_points()[0].distance_to(lane.world_points()[-1])).is_less(0.01)
	assert_int(herbs.line().steps.size()).is_zero()
	var bed_edge: Vector3 = Vector3(26.15, 9.83, 37.0)
	var chair: Node3D = _island.get_node(^"Cottage4/SupperSetting") as Node3D
	assert_float(herbs.world_points()[-1].distance_to(bed_edge)).is_less(1.7)
	assert_float(supper.world_points()[-1].distance_to(chair.global_position)).is_less(1.0)


func test_the_main_path_runs_from_the_jetty_to_the_summit() -> void:
	var points: PackedVector3Array = _main().world_points()
	var foot: Vector3 = points[0]
	var top: Vector3 = points[points.size() - 1]
	assert_float(Vector2(foot.x, foot.z).distance_to(Vector2(37.8, 9.5))).is_less(8.0)
	assert_float(foot.y).is_less(2.0)
	assert_float(Vector2(top.x, top.z).distance_to(Vector2(0.0, 70.0))).is_less(7.0)
	assert_float(top.y).is_greater(35.0)
	# The walked line runs from one end to the other through every turn.
	var line: PathLine = _main().line()
	assert_float(line.points[0].distance_to(foot)).is_less(0.01)
	assert_float(line.points[line.points.size() - 1].distance_to(top)).is_less(0.01)


func test_the_walked_line_winds_but_never_climbs_like_a_ladder() -> void:
	for line: PathLine in IslandPaths.lines(get_tree()):
		for i: int in line.points.size() - 1:
			var a: Vector3 = line.points[i]
			var b: Vector3 = line.points[i + 1]
			var run: float = Vector2(b.x - a.x, b.z - a.z).length()
			if run < 0.05:
				continue
			assert_float(rad_to_deg(atan2(absf(b.y - a.y), run))).override_failure_message(
					"The path climbs too steeply at %s" % a).is_less_equal(45.0)
	# The main path is longer than its straight legs: it swings and turns.
	var points: PackedVector3Array = _main().world_points()
	var straight: float = 0.0
	for i: int in points.size() - 1:
		straight += Vector2(points[i + 1].x - points[i].x, points[i + 1].z - points[i].z).length()
	assert_float(_main().line().length()).is_greater(straight * 0.97)


func test_steps_come_in_flights_you_can_climb_with_landings_between() -> void:
	var main: PathLine = _main().line()
	assert_int(main.steps.size()).is_greater(60)
	var in_a_row: int = 0
	var longest: int = 0
	var flights: int = 0
	for i: int in main.steps.size():
		var size: Vector2 = main.step_sizes[i]
		assert_float(size.x).is_between(0.13, PathLine.TALLEST_RISE + 0.001)
		assert_float(size.y).is_between(0.32, 0.48)
		if i > 0:
			var gap: float = Vector2(main.steps[i].x - main.steps[i - 1].x,
					main.steps[i].z - main.steps[i - 1].z).length()
			in_a_row = in_a_row + 1 if gap < size.y * 1.6 else 1
		else:
			in_a_row = 1
		if in_a_row == 1:
			flights += 1
		longest = maxi(longest, in_a_row)
	assert_float(float(main.steps.size()) / flights).is_less(6.0)
	assert_int(longest).is_less_equal(14)
	for step: Transform3D in _steps(_main()):
		var scale: Vector3 = step.basis.get_scale()
		assert_float(scale.z).is_greater(0.3)
		assert_float(scale.y - 0.45).is_less_equal(PathLine.TALLEST_RISE + 0.01)


func test_every_step_sits_in_the_ground_under_the_path() -> void:
	for path: IslandPath in _paths():
		for step: Transform3D in _steps(path):
			var size: Vector3 = step.basis.get_scale()
			var ground: float = GroundSnap.height_at(_terrain, step.origin.x, step.origin.z)
			if _near_a_turn(Vector2(step.origin.x, step.origin.z)):
				continue
			assert_float(step.origin.y - size.y * 0.5).is_less(ground)
			assert_float(step.origin.y + size.y * 0.5).is_greater(ground - 0.12)


func test_the_walkway_is_level_from_side_to_side() -> void:
	for line: PathLine in IslandPaths.lines(get_tree()):
		for i: int in range(2, line.points.size() - 2, 6):
			var a: Vector3 = line.points[i - 1]
			var b: Vector3 = line.points[i + 1]
			var across: Vector2 = Vector2(b.x - a.x, b.z - a.z).normalized().orthogonal()
			var at: Vector3 = line.points[i]
			if _near_a_turn(Vector2(at.x, at.z)) or _near_a_lamp(Vector2(at.x, at.z), 2.5):
				continue
			for side: float in [-0.5, 0.5]:
				var x: float = at.x + across.x * side
				var z: float = at.z + across.y * side
				var near: Vector2 = IslandPaths.nearest(get_tree(), x, z)
				assert_float(GroundSnap.height_at(_terrain, x, z)).override_failure_message(
						"The walkway tilts at %s" % at).is_equal_approx(near.y, 0.3)


func test_the_path_is_painted_worn_earth() -> void:
	var line: PathLine = _main().line()
	var earth: int = 0
	var total: int = 0
	for i: int in range(0, line.points.size(), 4):
		var at: Vector3 = line.points[i]
		total += 1
		if _terrain.data.get_control_base_id(Vector3(at.x, 0.0, at.z)) in [4, 5] \
				or _terrain.data.get_control_overlay_id(Vector3(at.x, 0.0, at.z)) in [4, 5]:
			earth += 1
	assert_float(float(earth) / total).is_greater(0.8)


func test_lamps_stand_beside_the_paths_and_clear_of_the_way() -> void:
	var lamps: Array[Node] = get_tree().get_nodes_in_group(IslandGrass.LAMP_GROUP)
	assert_int(lamps.size()).is_greater(10)
	for node: Node in lamps:
		var lamp: Node3D = node as Node3D
		var near: Vector2 = IslandPaths.nearest(get_tree(), lamp.global_position.x,
				lamp.global_position.z)
		assert_float(near.x).override_failure_message("%s is on the walkway" % lamp.name) \
				.is_greater(WALK + 0.2)


func test_the_pads_never_flatten_the_walkway_beside_a_lamp() -> void:
	for line: PathLine in IslandPaths.lines(get_tree()):
		for i: int in range(0, line.points.size(), 3):
			var at: Vector3 = line.points[i]
			if _near_a_lamp(Vector2(at.x, at.z), 3.0):
				assert_float(GroundSnap.height_at(_terrain, at.x, at.z)).is_equal_approx(
						IslandPaths.nearest(get_tree(), at.x, at.z).y, 0.12)


func _near_a_turn(at: Vector2) -> bool:
	for path: IslandPath in _paths():
		var points: PackedVector3Array = path.world_points()
		for i: int in range(1, points.size() - 1):
			if Vector2(points[i].x, points[i].z).distance_to(at) < 2.0:
				return true
	return false


func _near_a_lamp(at: Vector2, reach: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group(IslandGrass.LAMP_GROUP):
		var lamp: Node3D = node as Node3D
		if Vector2(lamp.global_position.x, lamp.global_position.z).distance_to(at) < reach:
			return true
	return false
