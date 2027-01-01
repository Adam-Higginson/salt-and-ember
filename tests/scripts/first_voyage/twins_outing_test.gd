extends GameTestSuite

const IslandRun = preload("res://scripts/first_voyage/island.gd")


func test_errand_can_resume_ahead_of_you_and_releases_the_day() -> void:
	var run: IslandRun = IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = "user://twins_errand_%d" % OS.get_process_id()
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 5)
	run.days.go_to(17 * 60)
	run.days.village.lend(RowingMate.WHO, run)
	run.days.clock.pause(run)
	run.clem.global_position = IslandRun.LOOKOUT + Vector3(-6.2, 0, -0.5)
	var walker: GroundWalker = run.clem.get_node(^"Walker") as GroundWalker
	var ordinary: float = walker.speed
	run.begin_walk()
	assert_bool(run.days.clock.is_paused()).is_true()
	assert_bool(run.days.rest.can_rest.call()).is_true()
	assert_bool(run.outing.guiding).is_true()
	var start: Vector3 = run.clem.global_position
	await physics_ticks(runner, 20)
	# The walker settles vertically onto the path on its first tick.
	assert_float((run.clem.global_position - start).slide(Vector3.UP).length()).is_less(0.5)
	# Turning at the glass doesn't count as leaving. A reload keeps the invitation open.
	assert_bool(walker.is_waiting).is_true()
	run.outing.restore(run.outing.snapshot())
	await physics_ticks(runner, 4)
	assert_bool(walker.is_waiting).is_true()
	start = run.clem.global_position
	run._place(start + Vector3.RIGHT * 2.0)
	await physics_ticks(runner, 15)
	assert_float(run.clem.global_position.distance_to(start)).is_greater(0.1)
	# A child stopping in the middle of the path cannot hold up the errand.
	var from: Vector3 = run.clem.global_position
	var ahead: Vector3 = (walker.remaining()[0] - from).slide(Vector3.UP).normalized()
	run._place(from + ahead * 0.9)
	await physics_ticks(runner, 28)
	assert_float((run.clem.global_position - from).dot(ahead)).is_greater(0.9)
	# Walk, sprint, slow down again without changing the walker's moving state.
	var model: CharacterModel = run.clem.get_node(^"Model/Character") as CharacterModel
	run._place(run.clem.global_position + Vector3.RIGHT * 5.0)
	for speed: float in [0.0, walker.lead_run_speed, 0.0]:
		run.player.velocity = Vector3.LEFT * speed
		run.outing._guide.tick(1.0)
		assert_float(model.walking_speed).is_equal(walker.speed)
		assert_bool(walker.speed >= model.run_from).is_equal(speed > 0.0)
	run._place(IslandRun.LOOKOUT)
	var saved: Vector3 = run.clem.global_position
	run._save()
	run.outing.discovered()
	assert_bool(run.days.village.is_lent(RowingMate.WHO)).is_false()
	assert_bool(run.days.clock.is_paused()).is_false()
	assert_float(walker.speed).is_equal(ordinary)
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.outing.active).is_true()
	assert_float(run.clem.global_position.distance_to(saved)).is_less(0.01)
	assert_bool(walker.is_walking).is_true()
	assert_bool(run.days.clock.is_paused()).is_true()
	# A detour cannot make you miss the reunion at home.
	run.outing._physics_process(30.0)
	walker._physics_process(1.0)
	walker._physics_process(100.0)
	await physics_ticks(runner, 2)
	assert_bool(run.home.clem.at_home).is_true()
	assert_float(run.home.shelf.points.to_local(run.clem.global_position).y).is_greater(-0.1)
	run.outing._physics_process(100.0)
	assert_bool(run.outing.guiding).is_true()
	assert_bool(run.home.clem.at_home).is_true()
	run._place(IslandRun.Hut.Den.CENTRE + Vector3.UP * 0.1)
	await physics_ticks(runner, 3)
	assert_bool(run.outing.visited_hut).is_true()
	assert_bool(run.outing.guiding).is_false()
	assert_bool(run.days.pages.written.has(DayPages.HIDEOUT)).is_true()
	# The staged arrival skipped the walk which normally updates the last safe ground.
	run.safe = run.player.global_position
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.outing.visited_hut).is_true()
	assert_bool(run.home.clem.at_home).is_true()
	# Reading freezes the bailer pickup as well as Clem's movement.
	var journal: InputEventAction = InputEventAction.new()
	journal.action = &"journal"
	journal.pressed = true
	run._input(journal)
	assert_bool(run.notes.page.visible).is_true()
	var at_hut: Dictionary = run.outing.snapshot()
	await physics_ticks(runner, 5)
	assert_dict(run.outing.snapshot()).is_equal(at_hut)
	run._input(journal)
	assert_bool(run.notes.page.visible).is_false()
	await physics_ticks(runner, 2)
	assert_bool(run.outing.snapshot() == at_hut).is_false()
	# The veranda invitation survives loading with the bailer already picked up.
	var calls: Array[int] = []
	run.outing.veranda_reached.connect(func() -> void: calls.append(1))
	run.outing._physics_process(7.0)
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	run.outing._physics_process(2.0)
	walker._physics_process(3.0)
	run.outing._physics_process(2.0)
	assert_int(calls.size()).is_equal(1)
	run.outing.restore(run.outing.snapshot())
	run.outing._physics_process(2.0)
	assert_int(calls.size()).is_equal(1)
	run.outing._physics_process(100.0)
	walker._physics_process(100.0)
	await physics_ticks(runner, 2)
	assert_bool(run.home.clem.at_home).is_false()
	assert_float(run.clem.global_position.distance_to(RowingMate.AT_WEST)).is_less(1.0)
	run.days.clock.wait_until(VoyageClock.MORNING)
	assert_bool(run.days.village.is_lent(RowingMate.WHO)).is_false()
	assert_bool(run.days.clock.is_paused()).is_false()
	assert_bool(run.outing.active).is_false()
	assert_float(walker.speed).is_equal(ordinary)
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [run.book.prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)
