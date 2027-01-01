extends GameTestSuite

const Water = preload("res://tests/scripts/first_voyage/rowing/rowing_water.gd")


func test_chalk_channel_stays_open_and_old_rock_saves_can_land() -> void:
	var world: Water = Water.new()
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	var day: DayRowing = world.rowing
	day.protect_chalk_shore()
	var berth := DayRowing.ISLAND_BERTH
	for bank: KeepClear in day._chalk:
		var at := bank.global_position
		day.restore({"aboard": true, "x": at.x, "z": at.z})
		assert_bool(day.can_land()).is_true()
		assert_float(day.boat.global_position.distance_to(at)).is_greater_equal(bank.radius)
	day.restore({"aboard": true, "x": berth.x, "z": berth.z + 4.0})
	await walk(runner, "move_up", 94)
	assert_float(day.boat.global_position.z).is_less(berth.z + 3.0)
	assert_bool(day.land()).is_true()
	assert_bool(day.can_board()).is_true()


func test_row_out_between_the_stacks_save_and_come_home() -> void:
	var world: Water = Water.new()
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	var day: DayRowing = world.rowing
	var boat: Rowboat = day.boat
	var walker: Player3D = world.player
	var wall: KeepClear = world.get_node("Island/Wall") as KeepClear
	var stacks: SeaStacks = world.get_node("SeaStacks") as SeaStacks
	var cove: FishingCove = world.get_node("FishingCove") as FishingCove
	var berth: Vector3 = boat.global_position
	assert_bool(day.board()).is_false()
	walker.global_position = berth + Vector3(1.0, 0.4, 1.6)
	await physics_ticks(runner, 30)
	assert_bool(walker.is_on_floor()).is_true()
	# Nobody in the boat is kept breathing until there's somebody to see.
	for twin: NodePath in [^"Rower", ^"Clem"]:
		assert_bool(boat.get_node(twin).can_process()).is_false()
	assert_bool(day.board()).is_true()
	assert_bool(walker.visible).is_false()
	assert_bool((boat.get_node("Clem") as Node3D).is_visible_in_tree()).is_true()
	for twin: NodePath in [^"Rower", ^"Clem"]:
		assert_bool(boat.get_node(twin).can_process()).is_true()
	await walk(runner, "move_up", 300)
	assert_float(boat.global_position.z).is_less(berth.z - 6.0)
	assert_bool(day.land()).is_false()
	var at_sea: Dictionary = day.snapshot()
	var position: Vector3 = boat.global_position
	day.recover()
	assert_bool(boat.get_node(^"Rower").can_process()).is_false()
	await physics_ticks(runner, 24)
	assert_bool(walker.controls_enabled and walker.visible and walker.is_on_floor()).is_true()
	assert_float(cove.depth(walker.global_position)).is_less_equal(0.0)
	day.restore(at_sea)
	assert_bool(day.aboard).is_true()
	# Height follows the live swell, only the chart position is saved.
	assert_float(boat.global_position.x).is_equal(position.x)
	assert_float(boat.global_position.z).is_equal(position.z)
	assert_vector(boat.velocity).is_equal(Vector2.ZERO)
	await walk(runner, "move_up", 300)
	assert_bool(stacks.stacks().is_empty()).is_false()
	for rock: SeaStack in stacks.stacks():
		assert_float(_distance(boat, rock)).is_greater_equal(rock.radius - 0.01)
	assert_float(_distance(boat, wall)).is_greater(wall.radius)
	await walk(runner, "move_right", 50)
	assert_float(absf(boat.heading)).is_greater(0.1)
	# Row back into the shallows, then hand control back on dry ground.
	day.restore({"aboard": true, "x": berth.x, "z": berth.z - 6.0, "heading": PI})
	await walk(runner, "move_up", 240)
	assert_bool(day.land()).is_true()
	assert_bool(day.aboard).is_false()
	assert_bool(walker.controls_enabled and walker.visible).is_true()
	assert_float(boat.global_position.distance_to(berth)).is_less(0.5)
	# A stale location on land cannot bypass the island wall.
	day.restore({"aboard": true, "x": wall.position.x, "z": wall.position.z})
	assert_bool(day.can_land()).is_true()
	day.recover()


func test_land_from_either_side_reboard_and_call_the_boat_after_swimming() -> void:
	var world: Water = Water.new()
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	var day: DayRowing = world.rowing
	var walker: Player3D = world.player
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var approach: Vector3 = DayRowing.ISLAND + side * 15.0
		day.restore({"aboard": true, "x": approach.x, "z": approach.z})
		assert_bool(day.near_island()).is_true()
		assert_bool(day.land()).is_true()
		assert_bool(day.at_island()).is_true()
		assert_vector(walker.global_position).is_equal(DayRowing.JETTY)
		assert_bool(day.can_board()).is_true()
		assert_bool(day.can_recall()).is_false()
	var ashore: Dictionary = day.snapshot()
	assert_bool(day.board()).is_true()
	assert_bool(day.at_island()).is_false()
	await walk(runner, "move_up", 120)
	assert_float(day.boat.global_position.distance_to(DayRowing.ISLAND)).is_greater(15.0)
	day.recover()
	assert_bool(day.at_island()).is_false()
	# The berth and the walker's position can be on different shores.
	day.restore(ashore)
	assert_bool(day.at_island()).is_true()
	assert_bool(day.can_board()).is_false()
	assert_bool(day.can_recall()).is_true()
	day.recall()
	walker.global_position = DayRowing.BERTH
	assert_bool(day.can_board()).is_true()
	walker.global_position = DayRowing.JETTY
	assert_bool(day.can_recall()).is_true()
	day.recall()
	assert_bool(day.board()).is_true()
	day.restore({"aboard": false})
	assert_bool(day.at_island()).is_false()
	assert_bool(day.aboard).is_false()
	walker.global_position = DayRowing.BERTH
	assert_bool(day.can_board()).is_true()


func _distance(boat: Rowboat, marker: KeepClear) -> float:
	var diff: Vector3 = boat.global_position - marker.global_position
	return Vector2(diff.x, diff.z).length()
