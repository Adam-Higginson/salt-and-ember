extends GameTestSuite
## The island owns inventory and range. Only a successful patch costs a supply.

const BENCH: PackedScene = preload("res://scenes/prototype/first_voyage/repair/repair_bench.tscn")


func test_early_supply_survives_discovery_and_reload() -> void:
	var bench: Node3D = BENCH.instantiate() as Node3D
	auto_free(bench)
	var runner: GdUnitSceneRunner = scene_runner(bench)
	await physics_ticks(runner, 1)
	var hull: VoyageHullRepair = bench.get_node("Rowboat/HullRepair") as VoyageHullRepair
	var supply: String = "resin"
	assert_bool(hull.apply_patch(supply)).is_false()
	assert_bool(hull.discover()).is_true()
	assert_bool(hull.discover()).is_false()
	var found: Dictionary = hull.snapshot()
	assert_bool(hull.apply_patch("sand")).is_false()
	assert_bool(hull.is_repaired()).is_false()
	assert_bool(hull.apply_patch(supply)).is_true()
	hull.restore(found)
	assert_bool(hull.is_discovered()).is_true()
	assert_bool(hull.is_repaired()).is_false()
	assert_bool(hull.apply_patch(supply)).is_true()


func test_seal_survives_load_without_spending_again() -> void:
	var bench: Node3D = BENCH.instantiate() as Node3D
	auto_free(bench)
	var runner: GdUnitSceneRunner = scene_runner(bench)
	await physics_ticks(runner, 1)
	var hull: VoyageHullRepair = bench.get_node("Rowboat/HullRepair") as VoyageHullRepair
	for supply: String in ["wax", "pitch", "resin"]:
		hull.restore({})
		assert_bool(hull.discover()).is_true()
		assert_bool(hull.apply_patch(supply)).is_true()
		assert_bool(hull.apply_patch(supply)).is_false()
		var saved: Dictionary = JSON.parse_string(JSON.stringify(hull.snapshot()))
		hull.restore({})
		assert_bool(hull.is_discovered()).is_false()
		hull.restore(saved)
		assert_bool(hull.is_repaired()).is_true()
		assert_bool(hull.discover()).is_false()
		assert_bool(hull.apply_patch("wax")).is_false()
		assert_str(hull.patch_material()).is_equal(supply)


func test_bench_interaction_patches_the_boat() -> void:
	var bench: Node3D = BENCH.instantiate() as Node3D
	auto_free(bench)
	var runner: GdUnitSceneRunner = scene_runner(bench)
	await physics_ticks(runner, 1)
	var hull: VoyageHullRepair = bench.get_node("Rowboat/HullRepair") as VoyageHullRepair
	assert_bool(hull.is_repaired()).is_false()
	runner.simulate_action_pressed("interact")
	await physics_ticks(runner, 1)
	assert_bool(hull.is_repaired()).is_true()
