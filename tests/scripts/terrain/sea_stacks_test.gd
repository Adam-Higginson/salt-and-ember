extends GameTestSuite
## Tests for SeaStacks (#275): the rocks standing in the sea off the home
## island, built from the island's cliff pieces. Each stands as tall as asked
## with its foot hidden under the sea, the boat can't row through one, and
## none stands in the way of the row from the jetty to the buoy.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## How far each stack's wall must keep from the straight row from the jetty
## to the buoy, in metres: room to row past without steering round it.
const ROUTE_ROOM: float = 10.0


func test_a_stack_is_built_from_the_islands_cliff_pieces() -> void:
	var spots: Array[IslandPlanner.Spot] = SeaStacks.plan(Vector2(10.0, -20.0), 8.0, 11.0, 275)
	var cliffs: int = 0
	for spot: IslandPlanner.Spot in spots:
		if spot.kind == IslandPlanner.Kind.CLIFF:
			assert_bool(IslandModels.CLIFFS.has(spot.model)).is_true()
			cliffs += 1
		else:
			assert_int(spot.kind).is_equal(IslandPlanner.Kind.BOULDER)
			assert_str(spot.model).is_equal(IslandModels.BOULDER_MODEL)
	# A core and its shoulders.
	assert_int(cliffs).is_greater_equal(3)


func test_a_stack_stands_as_tall_as_asked_with_its_foot_under_the_sea() -> void:
	for height: float in PackedFloat32Array([4.0, 8.0, 14.0]):
		var spots: Array[IslandPlanner.Spot] = SeaStacks.plan(Vector2.ZERO, 6.0, height, 31)
		var top: float = -INF
		for spot: IslandPlanner.Spot in spots:
			var low: float = INF
			for corner: Vector3 in IslandPlanner.piece_corners(spot):
				top = maxf(top, corner.y)
				low = minf(low, corner.y)
			# No piece's foot shows above the water.
			assert_float(low).is_less(-1.5)
		assert_float(top).is_equal_approx(height, 0.01)


func test_its_pieces_dip_one_way_and_stretch_no_more_than_the_islands() -> void:
	var spots: Array[IslandPlanner.Spot] = SeaStacks.plan(Vector2(-6.0, -16.0), 9.0, 14.0, 275)
	for spot: IslandPlanner.Spot in spots:
		if spot.kind != IslandPlanner.Kind.CLIFF:
			continue
		assert_float(spot.scale3.y / spot.scale3.x).is_less_equal(IslandPlanner.MAX_STRETCH + 0.001)
		assert_float(absf(spot.dip)).is_between(IslandPlanner.DIP.x - 0.06, IslandPlanner.DIP.y + 0.06)
		# Each tilts the same way across the world as the island's rock beds.
		var facing: Vector2 = Vector2(sin(spot.yaw), cos(spot.yaw))
		var across: Vector2 = Vector2(facing.y, -facing.x)
		assert_float(signf(spot.dip)).is_equal(1.0 if across.dot(IslandPlanner.STRATA) >= 0.0 else -1.0)


func test_the_same_seed_builds_the_same_stack() -> void:
	var first: Array[IslandPlanner.Spot] = SeaStacks.plan(Vector2(3.0, 4.0), 6.0, 8.0, 9)
	var again: Array[IslandPlanner.Spot] = SeaStacks.plan(Vector2(3.0, 4.0), 6.0, 8.0, 9)
	var other: Array[IslandPlanner.Spot] = SeaStacks.plan(Vector2(3.0, 4.0), 6.0, 8.0, 10)
	assert_int(again.size()).is_equal(first.size())
	for i: int in first.size():
		assert_vector(again[i].position).is_equal(first[i].position)
		assert_float(again[i].yaw).is_equal(first[i].yaw)
	assert_bool(other[0].yaw == first[0].yaw).is_false()


func test_in_home_waters_each_stack_is_a_wall_round_its_rock() -> void:
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	var beat: HomeWaters = runner.scene() as HomeWaters
	var stacks: SeaStacks = beat.get_node(^"SeaStacks") as SeaStacks
	assert_int(stacks.stacks().size()).is_between(2, 4)
	var shape: HomeIslandShape = HomeIslandShape.new()
	for stack: SeaStack in stacks.stacks():
		assert_bool(beat.walls.has(stack)).override_failure_message("%s isn't a wall" % stack.name).is_true()
		var rock: Array[IslandPlanner.Spot] = SeaStacks.plan(stack.centre(), stack.width, stack.height,
				stack.seed_value)
		assert_float(stack.radius).override_failure_message("%s's wall is inside its rock" % stack.name) \
				.is_greater_equal(SeaStacks.reach(rock, stack.centre()) + SeaStacks.BOAT_ROOM)
		# It stands in the sea, off the island's shore.
		assert_float(shape.height_at(stack.centre().x, stack.centre().y)).is_less(-2.0)
	# The splashes are told where they are.
	var splashes: SeaSplashes = beat.get_node(^"SeaSpray/Splashes") as SeaSplashes
	assert_int(splashes.rocks.size()).is_equal(stacks.stacks().size())


func test_in_home_waters_the_stacks_keep_clear_of_the_row_to_the_buoy() -> void:
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	var beat: HomeWaters = runner.scene() as HomeWaters
	var start: Vector2 = _flat(beat.boat.global_position)
	var buoy: Vector2 = _flat(beat.buoy.global_position)
	for stack: SeaStack in (beat.get_node(^"SeaStacks") as SeaStacks).stacks():
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(stack.centre(), start, buoy)
		assert_float(stack.centre().distance_to(nearest)) \
				.override_failure_message("%s is in the way of the row to the buoy" % stack.name) \
				.is_greater_equal(stack.radius + ROUTE_ROOM)


func test_the_boat_cant_row_through_a_stack() -> void:
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	var beat: HomeWaters = runner.scene() as HomeWaters
	beat.sibling.hush()
	var stack: SeaStack = beat.get_node(^"SeaStacks/Stack1") as SeaStack
	# Just off its wall, on the side away from the island, bow towards it.
	var start: Vector2 = stack.centre() + Vector2(0.0, -(stack.radius + 3.0))
	beat.boat.global_position = Vector3(start.x, beat.boat.global_position.y, start.y)
	beat.boat.velocity = Vector2.ZERO
	beat.boat.heading = PI
	await walk(runner, "move_up", 300)

	var boat: Vector2 = _flat(beat.boat.global_position)
	assert_float(boat.distance_to(stack.centre())).is_greater_equal(stack.radius - 0.01)


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
