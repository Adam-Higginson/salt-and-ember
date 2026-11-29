extends GameTestSuite
## The home island's crop plots, stream bed and drystone walls (#316): the
## plots lie level in the built terrain, the stream's bed falls all the way
## from its spring to the sea and leaves the path it crosses alone, nothing
## is planted on either, and the walls are stonework that stands on the
## ground, off the walkways.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"

var _island: Node3D = null
var _terrain: Terrain3D = null
var _shape: HomeIslandShape = HomeIslandShape.new()


func before() -> void:
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(_island)
	_terrain = _island.get_node("Terrain") as Terrain3D


func after() -> void:
	_island.free()


func test_each_plot_lies_level() -> void:
	assert_int(HomeIslandShape.PLOTS.size()).is_greater_equal(2)
	for plot: Dictionary in HomeIslandShape.PLOTS:
		var centre: Vector2 = plot["centre"]
		var half: Vector2 = plot["half"]
		var level: float = _ground(centre.x, centre.y)
		for corner: Vector2 in DrystoneWalls.corners(plot):
			# A little in from each corner, clear of the wall's bank.
			var at: Vector2 = centre.lerp(corner, 0.8)
			assert_float(_ground(at.x, at.y)).override_failure_message(
					"%s isn't level at %s" % [plot["name"], at]).is_equal_approx(level, 0.12)
		# Big enough to grow something on.
		assert_float(half.x * half.y * 4.0).is_greater(30.0)


func test_plots_keep_clear_of_the_paths_the_cottages_and_the_stream() -> void:
	for plot: Dictionary in HomeIslandShape.PLOTS:
		for corner: Vector2 in DrystoneWalls.corners(plot):
			assert_float(_shape.path_at(corner.x, corner.y).x).override_failure_message(
					"%s is on a path" % plot["name"]).is_greater(2.0)
			assert_float(_shape.stream_at(corner.x, corner.y).x).override_failure_message(
					"%s is in the stream" % plot["name"]).is_greater(2.0)
			for i: int in HomeIslandShape.SHELVES.size():
				assert_float(_shape.outside_shelf(i, corner.x, corner.y)).override_failure_message(
						"%s is in a cottage's garden" % plot["name"]).is_greater(2.0)


func test_the_stream_bed_falls_from_its_spring_to_the_sea() -> void:
	var course: PackedVector2Array = HomeIslandShape.STREAM
	var spring: float = _ground(course[0].x, course[0].y)
	assert_float(spring).is_greater(20.0)
	var last: float = spring
	for i: int in course.size() - 1:
		var steps: int = ceili(course[i].distance_to(course[i + 1]))
		for k: int in steps:
			var at: Vector2 = course[i].lerp(course[i + 1], float(k) / steps)
			# Where it crosses a path the walkway is kept (stepping stones).
			if _shape.path_at(at.x, at.y).x < HomeIslandShape.PATH_HALF_WIDTH + 1.0:
				continue
			var bed: float = _ground(at.x, at.y)
			if bed < 0.5:
				return
			assert_float(bed).override_failure_message(
					"The stream climbs at %s (%.2f after %.2f)" % [at, bed, last]).is_less(last + 0.25)
			last = minf(last, bed)
	# It reached the shore.
	assert_float(last).is_less(3.0)


func test_the_stream_lies_in_a_bed_below_its_banks() -> void:
	var course: PackedVector2Array = HomeIslandShape.STREAM
	var sunk: int = 0
	var checked: int = 0
	for i: int in course.size() - 1:
		var at: Vector2 = course[i].lerp(course[i + 1], 0.5)
		if _shape.path_at(at.x, at.y).x < 3.0 or _ground(at.x, at.y) < 1.0:
			continue
		var across: Vector2 = (course[i + 1] - course[i]).normalized().orthogonal()
		var reach: float = HomeIslandShape.STREAM_BED + HomeIslandShape.STREAM_BANK
		var banks: float = maxf(_ground(at.x + across.x * reach, at.y + across.y * reach),
				_ground(at.x - across.x * reach, at.y - across.y * reach))
		checked += 1
		if banks - _ground(at.x, at.y) > 0.25:
			sunk += 1
	assert_int(checked).is_greater(8)
	# Nearly everywhere (on a steep face a bank can fall away below the bed).
	assert_int(sunk).is_greater_equal(checked - 3)


func test_the_walkway_is_kept_where_the_stream_crosses_a_path() -> void:
	var crossed: int = 0
	for path: PackedVector3Array in HomeIslandShape.walked(0.5):
		for point: Vector3 in path:
			if _shape.stream_at(point.x, point.z).x < 1.0:
				crossed += 1
				assert_float(_ground(point.x, point.z)).is_equal_approx(point.y, 0.3)
	assert_int(crossed).is_greater(0)


func test_nothing_is_planted_on_a_plot_or_in_the_stream() -> void:
	var planner: IslandPlanner = IslandPlanner.new(_ground)
	for spot: IslandPlanner.Spot in planner.plan():
		# Rock formations stand where the ground is, whatever is near.
		if spot.kind == IslandPlanner.Kind.CLIFF or spot.kind == IslandPlanner.Kind.BOULDER \
				or spot.on_cliff:
			continue
		var what: String = "%s at %s" % [spot.model.get_file(), spot.position]
		assert_float(_shape.plot_distance(spot.position.x, spot.position.z, true)
				).override_failure_message("%s is on a crop plot" % what).is_greater(0.3)
		assert_float(_shape.stream_at(spot.position.x, spot.position.z).x
				).override_failure_message("%s is in the stream" % what).is_greater(
				HomeIslandShape.STREAM_BED)


func test_the_walls_are_stonework_that_stands_on_the_ground() -> void:
	var walls: DrystoneWalls = _island.get_node("Dressing/DrystoneWalls") as DrystoneWalls
	assert_object(walls).is_not_null()
	# A few hundred stones, some tens of metres of wall.
	assert_int(walls.stones).is_between(300, 6000)
	assert_float(walls.length).is_between(20.0, 160.0)
	var laid: int = 0
	for child: Node in walls.get_children():
		var instance: MultiMeshInstance3D = child as MultiMeshInstance3D
		assert_object(instance).is_not_null()
		laid += instance.multimesh.instance_count
	for stone: Transform3D in walls.spots:
		# Off the walkways.
		assert_float(_shape.path_at(stone.origin.x, stone.origin.z).x).override_failure_message(
				"A wall stone at %s is on a path" % stone.origin).is_greater(
				HomeIslandShape.PATH_HALF_WIDTH)
		# Never hung in the air: its top is no higher than a wall's height
		# above the ground under it, and it isn't buried deep either.
		var over: float = stone.origin.y - _ground(stone.origin.x, stone.origin.z)
		assert_float(over).override_failure_message(
				"A wall stone at %s is %.2f m over the ground" % [stone.origin, over]
				).is_between(-1.2, DrystoneWalls.TALLEST + 1.0)
	assert_int(laid).is_equal(walls.stones)


func test_the_walls_are_the_same_every_time() -> void:
	var first: DrystoneWalls = _built()
	var again: DrystoneWalls = _built()
	assert_int(first.stones).is_equal(again.stones)
	assert_float(first.length).is_equal_approx(again.length, 0.001)


func _built() -> DrystoneWalls:
	var walls: DrystoneWalls = auto_free(DrystoneWalls.new())
	walls.ground = _ground
	add_child(walls)
	walls.build(null)
	return walls


func _ground(x: float, z: float) -> float:
	return _terrain.data.get_height(Vector3(x, 0.0, z))
