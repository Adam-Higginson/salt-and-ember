extends GameTestSuite

const Water = preload("res://tests/scripts/first_voyage/rowing/rowing_water.gd")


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
	assert_bool(day.board()).is_true()
	assert_bool(walker.visible).is_false()
	assert_bool((boat.get_node("Clem") as Node3D).is_visible_in_tree()).is_true()
	await walk(runner, "move_up", 300)
	assert_float(boat.global_position.z).is_less(berth.z - 6.0)
	assert_bool(day.land()).is_false()
	var at_sea: Dictionary = day.snapshot()
	var position: Vector3 = boat.global_position
	day.recover()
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


func _distance(boat: Rowboat, marker: KeepClear) -> float:
	var diff: Vector3 = boat.global_position - marker.global_position
	return Vector2(diff.x, diff.z).length()
