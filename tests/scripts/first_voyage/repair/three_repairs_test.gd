extends GameTestSuite
const Repairs = preload("res://scripts/first_voyage/repair/three_repairs.gd")
const HULL := preload("res://scenes/prototype/first_voyage/repair/hull_repair.tscn")


func test_every_order_survives_a_reload_after_each_fit() -> void:
	for first: int in 3:
		for second: int in 3:
			if second == first:
				continue
			var hull: VoyageHullRepair = auto_free(HULL.instantiate())
			hull.repairs = Repairs.new()
			for name_of_part: StringName in Repairs.PARTS:
				assert_bool(hull.repairs.gather(name_of_part)).is_true()
			assert_bool(hull.repairs.fit(first)).is_false()
			hull.discover()
			assert_bool(hull.apply_patch("wax")).is_false()
			for index: int in [first, second, 3 - first - second]:
				assert_bool(hull.is_repaired()).is_false()
				assert_bool(hull.repairs.inspect(index)).is_true()
				assert_bool(hull.repairs.fit(index)).is_true()
				var saved: Dictionary = hull.snapshot()
				hull = auto_free(HULL.instantiate())
				hull.restore(saved)
				assert_dict(hull.snapshot()).is_equal(saved)
				assert_bool(hull.repairs.fit(index)).is_false()
				assert_bool(hull.repairs.gather(Repairs.PARTS[index])).is_false()
			assert_bool(hull.is_repaired()).is_true()
			assert_int(hull.repairs.loose).is_zero()


func test_survey_keeps_early_salvage_and_only_ticks_fitted_parts_after_reload() -> void:
	var kit := Repairs.new()
	assert_bool(kit.gather(&"wax")).is_true()
	kit.survey()
	var initial := kit.checklist()
	for step: QuestNote.Step in initial.steps:
		assert_bool(step.done).is_false()
	assert_bool(kit.fit(1)).is_true()
	var restored := Repairs.new()
	restored.restore(kit.snapshot())
	var progress := restored.checklist()
	assert_bool(initial.is_same(progress)).is_true()
	for i: int in Repairs.PARTS.size():
		assert_bool(progress.steps[i].done).is_equal(i == 1)
		if i != 1:
			assert_bool(restored.gather(Repairs.PARTS[i])).is_true()
			assert_bool(restored.fit(i)).is_true()
	assert_bool(restored.ready()).is_true()


func test_seen_does_not_spend_or_invent_a_part() -> void:
	var kit := Repairs.new()
	assert_bool(kit.inspect(1)).is_true()
	assert_bool(kit.fit(1)).is_false()
	assert_bool(kit.gather(&"resin")).is_false()
	assert_bool(kit.gather(&"wax")).is_true()
	assert_bool(kit.inspect(1)).is_false()
	assert_bool(kit.fit(1)).is_true()
	assert_bool(kit.ready()).is_false()


func test_fitting_wax_stops_running_water_without_reloading() -> void:
	var hull: VoyageHullRepair = auto_free(HULL.instantiate())
	var runner: GdUnitSceneRunner = scene_runner(hull)
	await physics_ticks(runner, 1)
	hull.repairs = Repairs.new()
	hull.discover()
	var water := hull.get_node("Split/Leak/Water") as CPUParticles3D
	assert_bool(water.emitting).is_true()
	assert_bool(hull.repairs.gather(&"wax")).is_true()
	assert_bool(hull.repairs.inspect(1)).is_true()
	assert_bool(hull.repairs.fit(1)).is_true()
	assert_bool(water.emitting).is_false()
	assert_bool(hull.is_repaired()).is_false()
