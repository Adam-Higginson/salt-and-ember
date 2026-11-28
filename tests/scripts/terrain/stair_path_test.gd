extends GameTestSuite
## Tests for the home island's stair path (#273): stairs you could climb,
## stone steps where it climbs, lamps beside it all the way up, walls and
## lamps clear of the way, and the ochre that makes it read from the sea.

const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
## Half the walkable width kept clear from the path's middle line.
const WALK: float = 1.0

var _shape: HomeIslandShape = HomeIslandShape.new()


func test_no_stretch_is_steeper_than_stairs() -> void:
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			var run: float = Vector2(b.x - a.x, b.z - a.z).length()
			var degrees: float = rad_to_deg(atan2(absf(b.y - a.y), run))
			assert_float(degrees).override_failure_message("The path from %s to %s climbs at %.0f degrees" % [
					a, b, degrees]).is_less_equal(HomeIslandShape.PATH_STEEPEST)


func test_the_main_path_runs_from_the_jetty_to_the_summit() -> void:
	var main: PackedVector3Array = HomeIslandShape.paths[0]
	var foot: Vector3 = main[0]
	var top: Vector3 = main[main.size() - 1]
	assert_float(Vector2(foot.x, foot.z).distance_to(HomeIslandShape.JETTY)).is_less(8.0)
	assert_float(foot.y).is_less(2.0)
	assert_float(Vector2(top.x, top.z).distance_to(HomeIslandShape.CENTRE)).is_less(HomeIslandShape.PLATEAU_RADIUS)
	assert_float(top.y).is_equal_approx(HomeIslandShape.SUMMIT, 0.1)


func test_climbing_stretches_are_laid_as_steps_you_can_climb() -> void:
	var steps: Array[Transform3D] = IslandDressing.step_transforms()
	assert_int(steps.size()).is_greater(100)
	for step: Transform3D in steps:
		var size: Vector3 = step.basis.get_scale()
		# A tread at least 0.3 m deep, a riser no more than 0.27 m.
		assert_float(size.z).is_greater(0.3)
		assert_float(size.y - 0.45).is_less_equal(0.27)
	# Every stretch steeper than a ramp has steps on it, and the top step of
	# each is level with the path where the stretch ends.
	var steepest: float = tan(deg_to_rad(IslandDressing.STEP_FROM))
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			var run: float = Vector2(b.x - a.x, b.z - a.z).length()
			if absf(b.y - a.y) / run < steepest:
				continue
			var high: Vector3 = b if b.y > a.y else a
			var nearest: float = INF
			for step: Transform3D in steps:
				var top: float = step.origin.y + step.basis.get_scale().y * 0.5
				if Vector2(step.origin.x, step.origin.z).distance_to(Vector2(high.x, high.z)) < 0.6:
					nearest = minf(nearest, absf(top - high.y))
			assert_float(nearest).override_failure_message("No top step at %s" % high).is_less(
					IslandDressing.STEP_PROUD + 0.05)


func test_every_step_sits_in_the_ground_under_the_path() -> void:
	var island: Node3D = auto_free((load("res://scenes/props/home/home_island.tscn") as PackedScene).instantiate())
	add_child(island)
	var terrain: Terrain3D = island.get_node("Terrain") as Terrain3D
	for step: Transform3D in IslandDressing.step_transforms():
		var size: Vector3 = step.basis.get_scale()
		var ground: float = terrain.data.get_height(step.origin)
		# Round a hairpin the two flights' cuts meet within a heightmap cell
		# (half a metre), so the ground there is a blend of both: skip it.
		if _near_a_turn(Vector2(step.origin.x, step.origin.z)):
			continue
		# Its foot is below the ground, its top above it: no gap, not buried.
		assert_float(step.origin.y - size.y * 0.5).is_less(ground)
		assert_float(step.origin.y + size.y * 0.5).is_greater(ground - 0.06)


## Whether [param at] is within 2 m of a bend in a path.
func _near_a_turn(at: Vector2) -> bool:
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in range(1, path.size() - 1):
			if Vector2(path[i].x, path[i].z).distance_to(at) < 2.0:
				return true
	return false


func test_lamps_stand_beside_the_path_all_the_way_up() -> void:
	# Beside it, not on it: out of the way, close enough to light it.
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		var off: float = _shape.path_at(lamp.x, lamp.z).x
		assert_float(off).override_failure_message("A lamp at %s is %.2f m from the path" % [lamp, off]
				).is_between(WALK + 0.4, 2.5)
	# From the jetty to the summit, never more than 16 m of the main path
	# without one: a lit thread from the sea.
	var main: PackedVector3Array = HomeIslandShape.paths[0]
	var since: float = 0.0
	for i: int in main.size() - 1:
		var a: Vector3 = main[i]
		var b: Vector3 = main[i + 1]
		var run: float = Vector2(b.x - a.x, b.z - a.z).length()
		var walked: float = 0.0
		while walked < run:
			var at: Vector2 = Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), walked / run)
			since += 0.5
			walked += 0.5
			for lamp: Vector3 in HomeIslandShape.LAMPS:
				if Vector2(lamp.x, lamp.z).distance_to(at) < 2.5:
					since = 0.0
			assert_float(since).override_failure_message("No lamp for 16 m before %s" % at).is_less(16.0)


func test_every_lamp_on_the_island_is_one_the_shape_knows() -> void:
	# Read from home waters' file (without building the whole scene).
	var post: Node3D = auto_free((load("res://scenes/props/home/lamp_post.tscn") as PackedScene).instantiate())
	var hook: Vector3 = (post.get_node("LanternHook") as Node3D).position
	var state: SceneState = (load(HOME_WATERS) as PackedScene).get_state()
	var on_land: int = 0
	for node: int in state.get_node_count():
		if not String(state.get_node_path(node)).begins_with("./Island/Lamps/Lamp"):
			continue
		var position: Vector3 = Vector3.ZERO
		var rotation: Vector3 = Vector3.ZERO
		for property: int in state.get_node_property_count(node):
			match state.get_node_property_name(node, property):
				&"position":
					position = state.get_node_property_value(node, property)
				&"rotation":
					rotation = state.get_node_property_value(node, property)
		if position.y < 1.5:
			continue  # On the jetty's deck.
		on_land += 1
		var known: bool = false
		for spot: Vector3 in HomeIslandShape.LAMPS:
			if spot.distance_to(position) < 0.05:
				known = true
		assert_bool(known).override_failure_message("%s has no pad in HomeIslandShape.LAMPS" % [
				state.get_node_name(node)]).is_true()
		# Its lantern hangs out over the path, to light it.
		var over: Vector3 = position + Basis.from_euler(rotation) * hook
		assert_float(_shape.path_at(over.x, over.z).x).is_less(_shape.path_at(position.x, position.z).x)
	assert_int(on_land).is_equal(HomeIslandShape.LAMPS.size())


func test_the_stairs_keep_climbing_past_the_lamps() -> void:
	# A lamp's flat pad never flattens the path beside it.
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			for t: float in [0.25, 0.5, 0.75]:
				var at: Vector3 = a.lerp(b, t)
				var near_lamp: bool = false
				for lamp: Vector3 in HomeIslandShape.LAMPS:
					near_lamp = near_lamp or Vector2(lamp.x, lamp.z).distance_to(Vector2(at.x, at.z)) < 3.0
				if near_lamp:
					assert_float(_shape.height_at(at.x, at.z)).is_equal_approx(_shape.path_at(at.x, at.z).y, 0.05)


func test_walls_and_lamps_stay_out_of_the_way() -> void:
	var island: Node3D = auto_free((load("res://scenes/props/home/home_island.tscn") as PackedScene).instantiate())
	add_child(island)
	var walls: int = 0
	for child: Node in island.get_node("Dressing").get_children():
		var wall: MeshInstance3D = child as MeshInstance3D
		if wall == null or not String(wall.name).begins_with("PathWall"):
			continue
		walls += 1
		var size: Vector3 = (wall.mesh as BoxMesh).size
		# Its inner face, half its thickness in from its middle.
		var middle: Vector3 = wall.global_position
		assert_float(_shape.path_at(middle.x, middle.z).x - size.z * 0.5).is_greater(WALK)
	assert_int(walls).is_greater(10)
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		assert_float(_shape.path_at(lamp.x, lamp.z).x).is_greater(WALK + 0.3)


func test_the_path_is_painted_ochre_stone() -> void:
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var main: PackedVector3Array = HomeIslandShape.paths[0]
	var at: Vector3 = main[5].lerp(main[6], 0.5)
	var spot: HomeIslandPaint.Spot = paint.spot_at(at.x, at.z, at.y, 0.3)
	assert_int(spot.overlay).is_equal(HomeIslandPaint.FLAGSTONE)
	assert_float(spot.blend).is_greater(0.9)
	# Warm: more red than green, more green than blue.
	assert_float(spot.tint.r).is_greater(spot.tint.g)
	assert_float(spot.tint.g).is_greater(spot.tint.b)
