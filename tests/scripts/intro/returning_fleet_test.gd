extends GameTestSuite
## Use the real horizon and an isolated story state. Unrelated story changes
## must not make the ships jump or race on to the next approach point.

const WATERS: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")


func test_the_fleet_waits_at_each_reef_and_rewinds_with_the_story() -> void:
	var water: HomeWaters = WATERS.instantiate() as HomeWaters
	auto_free(water)
	var fleet: ReturningFleet = water.get_node(^"Islanders/ReturningFleet") as ReturningFleet
	var story: DialogueState = DialogueState.new()
	fleet.dialogue = story
	var lead: FarShip = water.get_node(^"FarWorld/Ships/ShipRight") as FarShip
	var berth: Vector3 = ReturningFleet.ANCHORAGES[lead.name]
	var original: Vector3 = lead.position
	var drift: float = lead.speed
	scene_runner(water)
	assert_float(lead.speed).is_equal(drift)
	assert_bool(fleet.is_processing()).is_false()
	story.set_flag(&"quest.home_errand.started")
	assert_vector(lead.position).is_equal(original)
	fleet.advance(1.0)
	assert_float(lead.position.distance_to(original)).is_between(0.1, 10.0)
	fleet.advance(200.0)
	assert_vector(-lead.basis.z).is_equal_approx(original.direction_to(berth), Vector3.ONE * 0.001)
	var previous: float = lead.position.distance_to(berth)
	for flag: StringName in [&"find_hideout_spyglass", &"home_notice", &"home_helped",
			&"home_welcome", &"home_reported"]:
		var before: Vector3 = lead.position
		story.set_flag(flag)
		assert_vector(lead.position).is_equal(before)
		fleet.advance(200.0)
		var remaining: float = lead.position.distance_to(berth)
		assert_float(remaining).is_less(previous)
		previous = remaining
		var waiting: Vector3 = lead.position
		story.set_flag(&"home_fish")
		fleet.advance(300.0)
		lead.advance(300.0)
		assert_vector(lead.position).is_equal(waiting)
		assert_bool(fleet.is_processing()).is_false()
	for ship_name: StringName in ReturningFleet.ANCHORAGES:
		var ship: FarShip = water.get_node("FarWorld/Ships/" + String(ship_name)) as FarShip
		assert_vector(ship.position).is_equal_approx(
				ReturningFleet.ANCHORAGES[ship_name], Vector3.ONE * 0.01)
		assert_float(ship.position.distance_to(water.home_centre.position)).is_greater(
				water.far_radius + ship.hull_length)
	story.reset()
	assert_vector(lead.position).is_equal(original)
	assert_float(lead.speed).is_equal(drift)
	story.restore({&"home_reported": 1})
	assert_vector(lead.position).is_equal_approx(berth, Vector3.ONE * 0.01)
	assert_bool(fleet.is_processing()).is_false()
	assert_vector(-lead.basis.z).is_equal_approx(original.direction_to(berth), Vector3.ONE * 0.001)


func test_break_keeps_the_fleet_at_the_reef() -> void:
	var scene: PackedScene = preload("res://scenes/prototype/intro/the_break.tscn")
	var storm: Node = scene.instantiate()
	auto_free(storm)
	var fleet: ReturningFleet = storm.get_node(^"ReturningFleet") as ReturningFleet
	var story: DialogueState = DialogueState.new()
	story.set_flag(&"home_reported")
	fleet.dialogue = story
	scene_runner(storm)
	for ship_name: StringName in ReturningFleet.ANCHORAGES:
		var ship: FarShip = storm.get_node("FarWorld/Ships/" + String(ship_name)) as FarShip
		assert_vector(ship.position).is_equal_approx(
				ReturningFleet.ANCHORAGES[ship_name], Vector3.ONE * 0.01)
		assert_float(ship.speed).is_zero()
		var mast: Node = ship.get_node(^"Body/Pennant")
		var cloth: MeshInstance3D = mast as MeshInstance3D
		if cloth == null:
			cloth = mast.get_node(^"Cloth") as MeshInstance3D
		var paint: ShaderMaterial = cloth.material_override as ShaderMaterial
		assert_object(paint.shader).is_equal(preload("res://shaders/returner_flag.gdshader"))
		assert_bool(ship.flag_color == Color("19518c")).is_true()
