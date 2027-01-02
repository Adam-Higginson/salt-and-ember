extends GameTestSuite
## The harbour cat on the home island (#1240): three fish on three mornings, none of them for
## nothing, a walk home that always gets there, and every bit of it kept.

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const IslandRun = preload("res://scripts/first_voyage/island.gd")
const HomeCat = preload("res://scripts/first_voyage/days/home_cat.gd")
const FISH: StringName = &"bait_pinch"

var _prefix: String = "user://first_voyage_cat_%d" % OS.get_process_id()


func after() -> void:
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [_prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)
	Game.dialogue.restore({})
	Game.pockets.reset()


func test_it_chooses_them_and_sees_them_home() -> void:
	var run: IslandRun = IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = _prefix
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 6)
	var home: HomeCat = run.days.life.cat
	var me: Player3D = run.player

	_check_its_day(home)
	await _check_what_tom_says(runner, run)

	# Three mornings, and a fish goes only when the day is counted.
	for morning: int in HomeCat.NEEDED:
		run.days.go_to(9 * 60)
		home.place()
		Belongings.give(me, FISH)
		await _go_beside(runner, run)
		assert_str(run._action()).is_equal(home.offering.prompt())
		run._use()
		assert_bool(home.offering.is_busy).is_true()
		assert_str(run.why_not()).is_not_empty()
		if morning == 0:
			# Changing your mind keeps the fish, and the day.
			home.offering._get_up()
			assert_int(Belongings.carried(me, FISH)).is_equal(1)
			assert_int(home.trust.count()).is_zero()
			home.place()
			await _go_beside(runner, run)
			run._use()
		if morning == 0:
			# Left to itself it comes, and takes it.
			await _until(runner, func() -> bool: return Belongings.carried(me, FISH) == 0)
		else:
			home.offering._it_takes_it()
		assert_int(Belongings.carried(me, FISH)).is_zero()
		assert_int(home.trust.count()).is_equal(morning + 1)
		assert_bool(me.controls_enabled).is_true()
		home._process(0.0)
		assert_bool(run.days.pages.written.has(DayPages.CAT)).is_false()
		run._save()
		run._load_checkpoint()
		assert_int(Belongings.carried(me, FISH)).is_zero()
		assert_int(home.trust.count()).is_equal(morning + 1)
		assert_bool(home.is_fed()).is_true()
		if morning < HomeCat.NEEDED - 1:
			assert_bool(home.trust.is_won()).is_false()
		if morning == 0:
			# Up all night, and it is hungry again all the same.
			assert_bool(home.cat.is_full).is_true()
			run.days.clock.restore({"total": run.days.clock.total + VoyageClock.DAY})
			home._process(0.0)
			assert_bool(home.cat.is_full).is_false()
		elif morning < HomeCat.NEEDED - 1:
			_sleep(run)
	# What they write of it waits until it has eaten, or until a voyage left first is taken up.
	home._process(0.0)
	assert_bool(run.days.pages.written.has(DayPages.CAT)).is_true()
	assert_bool(ResourceLoader.exists(run.days.pages.spread(DayPages.CAT))).is_true()

	# When it has eaten the third it goes round them, and then shows them the step.
	me.global_position = home.cat.global_position + Vector3(0.0, 0.05, 1.0)
	home.thank()
	await _until(runner, home.is_shown)
	assert_int(home.cat.mood).is_not_equal(Cat.Mood.HELD)

	# Stroked by day, it still waits for them that evening.
	home.greeted(false)
	assert_bool(home.is_longed_for()).is_true()
	run.days.go_to(19 * 60)
	home.place()
	assert_bool(home.is_waiting()).is_true()
	# Not met, it goes on waiting however late it is, and the evening after.
	run.days.go_to(23 * 60 + 30)
	assert_str(home._wanted()).is_equal(HomeCat.AT_THE_STEP)
	_sleep(run)
	run.days.go_to(19 * 60)
	home.place()
	await _go_beside(runner, run)
	assert_str(run._action()).is_equal("Stroke the cat")
	# It purrs under their hand, and stops when they get up.
	run._use()
	home.offering._stroke(home.offering._turn)
	assert_bool(home.cat._is_purring).is_true()
	home.offering._get_up()
	assert_bool(home.cat._is_purring).is_false()

	# Left behind on the way, it still gets there. Quitting on the way puts it there.
	var hut: Vector3 = home._hut.global_position
	assert_bool(home.is_longed_for()).is_false()
	run._save()
	run._load_checkpoint()
	home.place()
	assert_str(home._where).is_equal(HomeCat.AT_THE_HUT)
	assert_float(home.cat.global_position.distance_to(hut)).is_less(0.5)
	# It is there when they wake, until they are up and out.
	_sleep(run)
	home.place()
	assert_str(home._where).is_equal(HomeCat.AT_THE_HUT)
	me.global_position = hut + Vector3(HomeCat.OUT + 1.0, 0.0, 0.0)
	home._process(0.0)
	assert_str(home._where).is_not_equal(HomeCat.AT_THE_HUT)


# Tom mentions the bucket once, and a loaded voyage doesn't hear it again.
func _check_what_tom_says(runner: GdUnitSceneRunner, run: IslandRun) -> void:
	run.days.go_to(9 * 60)
	var tom: Crewmate = run.days.village.residents[&"Tom"].body
	run.player.global_position = tom.global_position + Vector3(1.2, 0.05, 0.0)
	await _until(runner, func() -> bool: return Game.dialogue.is_set(&"home_cat_tom_bucket"))
	assert_bool(tom.head.is_busy()).is_true()
	tom.head.hush()
	run._save()
	run._load_checkpoint()
	run.player.global_position = tom.global_position + Vector3(1.2, 0.05, 0.0)
	await physics_ticks(runner, 90)
	assert_bool(tom.head.is_busy()).is_false()


# Everywhere it goes in a day can be walked to from the last place, with time to spare.
func _check_its_day(home: HomeCat) -> void:
	var stops: Array[RoundStop] = []
	for child: Node in home._round.get_children():
		if child is RoundStop:
			stops.append(child as RoundStop)
	assert_int(stops.size()).is_greater(1)
	stops.sort_custom(func(a: RoundStop, b: RoundStop) -> bool: return a.from < b.from)
	for i: int in stops.size():
		var from: RoundStop = stops[i]
		var to: RoundStop = stops[(i + 1) % stops.size()]
		var after_that: RoundStop = stops[(i + 2) % stops.size()]
		for day: int in range(1, 4):
			var at: Vector3 = home._round.place(from, day).origin
			var goal: Vector3 = home._round.place(to, day).origin
			var length: float = 0.0
			for point: Vector3 in home._way(at, goal, from.name) + PackedVector3Array([goal]):
				length += at.distance_to(point)
				at = point
			var spare: float = fposmod(after_that.from - to.from, 24.0) / 24.0 \
					* home._village.clock.real_minutes_per_day * 60.0
			assert_float(length / home.cat.hurry_pace).override_failure_message(
					"%s to %s is %.0f m, too far for the time." % [from.name, to.name, length]) \
					.is_less(spare)


func _go_beside(runner: GdUnitSceneRunner, run: IslandRun) -> void:
	var cat: Cat = run.days.life.cat.cat
	run.player.global_position = cat.global_position + cat.global_basis.z * 1.2 + Vector3.UP * 0.05
	run.player.reset_motion()
	await physics_ticks(runner, 12)
	run.days.life.cat.place()
	run.player.face_towards(cat.global_position)
	await physics_ticks(runner, 1)


func _sleep(run: IslandRun) -> void:
	var goal: int = run.home.days.morning_day() + 1
	while run.home.days.morning_day() < goal:
		run.home.days.rest()


func _until(runner: GdUnitSceneRunner, done: Callable) -> void:
	for i: int in 200:
		if done.call():
			return
		await physics_ticks(runner, 3)
	assert_bool(false).override_failure_message("It never came to an end.").is_true()
