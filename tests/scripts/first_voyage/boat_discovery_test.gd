extends GameTestSuite

const Discovery = preload("res://scripts/first_voyage/boat_discovery.gd")
const HULL: PackedScene = preload("res://scenes/prototype/first_voyage/repair/hull_repair.tscn")


func test_reload_between_scoops_keeps_the_first_and_does_not_spend_a_patch() -> void:
	var hull: VoyageHullRepair = HULL.instantiate() as VoyageHullRepair
	auto_free(hull)
	var discovery: Discovery = Discovery.new()
	hull.add_child(discovery)
	var runner: GdUnitSceneRunner = scene_runner(hull)
	await physics_ticks(runner, 1)
	assert_bool(discovery.use(false)).is_false()
	assert_bool(hull.apply_patch("wax")).is_false()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(discovery.snapshot()))
	discovery.restore({})
	discovery.restore(saved)
	assert_bool(discovery.use(false)).is_true()
	assert_bool(hull.discover()).is_true()
	assert_bool(discovery.use(true)).is_false()
	assert_bool(hull.apply_patch("wax")).is_true()
	await physics_ticks(runner, 65)


func test_underwater_discovery_needs_no_bailer_or_companion() -> void:
	var hull: VoyageHullRepair = HULL.instantiate() as VoyageHullRepair
	auto_free(hull)
	var discovery: Discovery = Discovery.new()
	hull.add_child(discovery)
	var runner: GdUnitSceneRunner = scene_runner(hull)
	await physics_ticks(runner, 1)
	discovery.restore({})
	assert_bool(discovery.use(true)).is_true()
	assert_bool(hull.discover()).is_true()
	assert_str(discovery.prompt(false)).is_empty()
	assert_bool(hull.apply_patch("resin")).is_true()
