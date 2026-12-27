extends GameTestSuite

const Supplies = preload("res://scripts/first_voyage/supplies.gd")
const IslandRun = preload("res://scripts/first_voyage/island.gd")


func test_patch_then_resume_aboard_and_land() -> void:
	var run: IslandRun = IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = "user://first_voyage_test_%d" % OS.get_process_id()
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 6)
	assert_bool(run.hull.is_discovered()).is_false()
	# Finishing a stir must not turn the held direction into a step.
	run.player.global_position = Supplies.POT + Vector3.UP
	run._use()
	for action: String in ["move_left", "move_right", "move_left", "move_right"]:
		var stroke: InputEventAction = InputEventAction.new()
		stroke.action = action
		stroke.pressed = true
		run.supplies.stir(stroke)
	Input.action_press("move_right")
	await physics_ticks(runner, 4)
	assert_bool(run.book.stores.has("pitch")).is_true()
	assert_bool(run.player.controls_enabled).is_false()
	Input.action_release("move_right")
	await physics_ticks(runner, 2)
	assert_bool(run.player.controls_enabled).is_true()
	run.book.stores.clear()
	assert_bool(run.book.collect("wax")).is_true()
	run.player.global_position = DayRowing.BERTH + Vector3.BACK * 2.4
	run.player.reset_motion()
	await physics_ticks(runner, 20)
	assert_bool(run.rowing.can_board()).is_true()
	run._use()
	assert_bool(run.hull.is_discovered()).is_true()
	assert_bool(run.hull.is_repaired()).is_false()
	assert_bool(run.book.unread).is_true()
	run.book.stores.clear()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.stores.has("wax")).is_true()
	assert_bool(run.rowing.can_board()).is_true()
	run._use()
	assert_bool(run.hull.is_repaired()).is_true()
	assert_bool(run.book.stores.is_empty()).is_true()
	run.book.unread = false
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run.book.unread).is_true()
	run.rowing.recover()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run.hull.is_repaired()).is_true()
	assert_bool(run.book.stores.is_empty()).is_true()
	assert_bool(run.rowing.land()).is_true()
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run.clem.visible).is_true()
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [run.book.prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)
