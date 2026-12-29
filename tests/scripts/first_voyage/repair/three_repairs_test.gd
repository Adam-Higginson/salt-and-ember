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
				hull.repairs = Repairs.new()
				hull.restore(saved)
				assert_bool(hull.repairs.fit(index)).is_false()
				assert_bool(hull.repairs.gather(Repairs.PARTS[index])).is_false()
			assert_bool(hull.is_repaired()).is_true()
			assert_int(hull.repairs.loose).is_zero()


func test_seen_does_not_spend_or_invent_a_part() -> void:
	var kit := Repairs.new()
	assert_bool(kit.inspect(1)).is_true()
	assert_bool(kit.fit(1)).is_false()
	assert_bool(kit.gather(&"resin")).is_false()
	assert_bool(kit.gather(&"wax")).is_true()
	assert_bool(kit.inspect(1)).is_false()
	assert_bool(kit.fit(1)).is_true()
	assert_bool(kit.ready()).is_false()
