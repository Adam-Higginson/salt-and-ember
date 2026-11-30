extends GameTestSuite
## Tests for the home island's paths (#273, #306): a winding line you could
## walk, flights of stone steps with landings where it climbs, a level
## walkway, banks of rock and soil rather than grass walls beside it, lamps
## beside it all the way up, walls and lamps clear of the way, and worn earth
## that reads from the sea.

const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## How far from its pad a hand-placed lamp may stand, in metres.
const HAND_PLACED: float = 1.5
## Half the walkable width kept clear from the path's middle line.
const WALK: float = HomeIslandShape.PATH_HALF_WIDTH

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
	# The walked line runs from one end to the other through every turn.
	var line: PathLine = HomeIslandShape.lines()[0]
	assert_float(line.points[0].distance_to(foot)).is_less(0.01)
	assert_float(line.points[line.points.size() - 1].distance_to(top)).is_less(0.01)


func test_the_walked_line_winds_but_never_climbs_like_a_ladder() -> void:
	for line: PathLine in HomeIslandShape.lines():
		for i: int in line.points.size() - 1:
			var a: Vector3 = line.points[i]
			var b: Vector3 = line.points[i + 1]
			var run: float = Vector2(b.x - a.x, b.z - a.z).length()
			if run < 0.05:
				continue
			# Steps are 0.21 m on 0.34 m at the steepest (32 degrees); a landing
			# that has to make up a short stretch's climb, a little more.
			assert_float(rad_to_deg(atan2(absf(b.y - a.y), run))).override_failure_message(
					"The path climbs too steeply at %s" % a).is_less_equal(45.0)
	# The main path is longer than its straight legs: it swings and turns.
	var main: PackedVector3Array = HomeIslandShape.paths[0]
	var straight: float = 0.0
	for i: int in main.size() - 1:
		straight += Vector2(main[i + 1].x - main[i].x, main[i + 1].z - main[i].z).length()
	assert_float(HomeIslandShape.lines()[0].length()).is_greater(straight * 0.97)


func test_steps_come_in_flights_you_can_climb_with_landings_between() -> void:
	var main: PathLine = HomeIslandShape.lines()[0]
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
	# Flights of a few steps, then somewhere to stand; only where a short
	# stretch is steep does a flight run longer.
	assert_float(float(main.steps.size()) / flights).is_less(6.0)
	assert_int(longest).is_less_equal(14)
	for step: Transform3D in IslandDressing.step_transforms():
		var scale: Vector3 = step.basis.get_scale()
		assert_float(scale.z).is_greater(0.3)
		assert_float(scale.y - 0.45).is_less_equal(PathLine.TALLEST_RISE + 0.01)


func test_every_step_sits_in_the_ground_under_the_path() -> void:
	var island: Node3D = auto_free((load("res://scenes/props/home/home_island.tscn") as PackedScene).instantiate())
	add_child(island)
	var terrain: Terrain3D = island.get_node("Terrain") as Terrain3D
	for step: Transform3D in IslandDressing.step_transforms():
		var size: Vector3 = step.basis.get_scale()
		var ground: float = GroundSnap.height_at(terrain, (step.origin).x, (step.origin).z)
		if _near_a_turn(Vector2(step.origin.x, step.origin.z)):
			continue
		# Its foot is below the ground, its top above it: no gap, not buried
		# (give or take what a half-metre heightmap cell does across a steep
		# flight's ramp).
		assert_float(step.origin.y - size.y * 0.5).is_less(ground)
		assert_float(step.origin.y + size.y * 0.5).is_greater(ground - 0.12)


func test_the_walkway_is_level_from_side_to_side() -> void:
	for line: PathLine in HomeIslandShape.lines():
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
				var near: Vector2 = _shape.path_at(x, z)
				assert_float(_shape.height_at(x, z)).override_failure_message(
						"The walkway tilts at %s" % at).is_equal_approx(near.y, 0.08)


func test_steep_ground_beside_the_paths_is_rock_or_soil_not_grass() -> void:
	# The cut either side of the path was steep grass walls: now anything
	# steeper than 45 degrees near a path is rock or bare soil.
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var main: PathLine = HomeIslandShape.lines()[0]
	var checked: int = 0
	for i: int in range(0, main.points.size(), 4):
		var at: Vector3 = main.points[i]
		for out: Vector2 in [Vector2(1.6, 0.0), Vector2(-1.6, 0.0), Vector2(0.0, 1.6),
				Vector2(0.0, -1.6), Vector2(2.4, 2.4), Vector2(-2.4, -2.4)]:
			var x: float = at.x + out.x
			var z: float = at.z + out.y
			var e: float = 0.5
			var slope: float = Vector2(_shape.height_at(x + e, z) - _shape.height_at(x - e, z),
					_shape.height_at(x, z + e) - _shape.height_at(x, z - e)).length() / (2.0 * e)
			if slope < 1.0 or _shape.path_at(x, z).x < WALK + 0.2:
				continue
			checked += 1
			var spot: HomeIslandPaint.Spot = paint.spot_at(x, z, _shape.height_at(x, z), slope)
			assert_float(spot.share(HomeIslandPaint.GRASS)).override_failure_message(
					"Steep grass beside the path at (%.1f, %.1f)" % [x, z]).is_less(0.5)
	assert_int(checked).is_greater(10)


## Whether [param at] is within 2 m of a bend in a path.
func _near_a_turn(at: Vector2) -> bool:
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in range(1, path.size() - 1):
			if Vector2(path[i].x, path[i].z).distance_to(at) < 2.0:
				return true
	return false


func _near_a_lamp(at: Vector2, reach: float) -> bool:
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		if Vector2(lamp.x, lamp.z).distance_to(at) < reach:
			return true
	return false


func test_lamps_stand_beside_the_path_all_the_way_up() -> void:
	# Beside it, not on it: out of the way, close enough to light it.
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		var off: float = _shape.path_at(lamp.x, lamp.z).x
		assert_float(off).override_failure_message("A lamp at %s is %.2f m from the path" % [lamp, off]
				).is_between(WALK + 0.4, 2.5)
		# At the path's height beside it, so its pad doesn't step the walkway.
		assert_float(lamp.y).is_equal_approx(_shape.path_at(lamp.x, lamp.z).y, 0.06)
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
	# Read from the island's file (without building the whole scene). The lamps
	# are placed by hand now (#317), so a lamp may stand a little off its pad.
	var post: Node3D = auto_free((load("res://scenes/props/home/lamp_post.tscn") as PackedScene).instantiate())
	var hook: Vector3 = (post.get_node("LanternHook") as Node3D).position
	var state: SceneState = (load(ISLAND) as PackedScene).get_state()
	var on_land: int = 0
	for node: int in state.get_node_count():
		if not String(state.get_node_path(node)).contains("Lamps/Lamp"):
			continue
		var position: Vector3 = Vector3.ZERO
		var rotation: Vector3 = Vector3.ZERO
		for property: int in state.get_node_property_count(node):
			match state.get_node_property_name(node, property):
				&"position":
					position = state.get_node_property_value(node, property)
				&"rotation":
					rotation = state.get_node_property_value(node, property)
				&"transform":
					# Saved from the editor as a whole transform.
					var placed: Transform3D = state.get_node_property_value(node, property)
					position = placed.origin
					rotation = placed.basis.get_euler()
		if position.y < 1.3:
			continue  # On the jetty's deck.
		on_land += 1
		var known: bool = false
		for spot: Vector3 in HomeIslandShape.LAMPS:
			if spot.distance_to(position) < HAND_PLACED:
				known = true
		assert_bool(known).override_failure_message("%s has no pad in HomeIslandShape.LAMPS" % [
				state.get_node_name(node)]).is_true()
		# Its lantern hangs out over the path, to light it.
		var over: Vector3 = position + Basis.from_euler(rotation) * hook
		assert_float(_shape.path_at(over.x, over.z).x).is_less(_shape.path_at(position.x, position.z).x)
	assert_int(on_land).is_equal(HomeIslandShape.LAMPS.size())


func test_the_path_keeps_climbing_past_the_lamps() -> void:
	# A lamp's flat pad never flattens the walkway beside it.
	for line: PathLine in HomeIslandShape.lines():
		for i: int in range(0, line.points.size(), 3):
			var at: Vector3 = line.points[i]
			if _near_a_lamp(Vector2(at.x, at.z), 3.0):
				assert_float(_shape.height_at(at.x, at.z)).is_equal_approx(_shape.path_at(at.x, at.z).y, 0.05)


func test_no_walls_are_built_and_lamps_stay_out_of_the_way() -> void:
	var island: Node3D = auto_free((load("res://scenes/props/home/home_island.tscn") as PackedScene).instantiate())
	add_child(island)
	# The box retaining walls are gone (#316): they looked wrong up close.
	# The walls there are now are stonework ([DrystoneWalls]).
	for child: Node in island.get_node("Dressing").get_children():
		var box: MeshInstance3D = child as MeshInstance3D
		assert_bool(box != null and box.mesh is BoxMesh).override_failure_message(
				"%s is a box wall" % child.name).is_false()
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		assert_float(_shape.path_at(lamp.x, lamp.z).x).is_greater(WALK + 0.3)


func test_the_path_is_worn_earth() -> void:
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var line: PathLine = HomeIslandShape.lines()[0]
	var at: Vector3 = line.points[line.points.size() / 3]
	var spot: HomeIslandPaint.Spot = paint.spot_at(at.x, at.z, at.y, 0.3)
	assert_int(spot.overlay).is_equal(HomeIslandPaint.EARTH)
	assert_float(spot.blend).is_greater(0.9)
	# Its own warm colour, barely tinted.
	assert_float(spot.tint.r).is_greater_equal(spot.tint.g)
	assert_float(spot.tint.g).is_greater_equal(spot.tint.b)
