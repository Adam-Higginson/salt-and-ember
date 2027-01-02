extends GameTestSuite
## The reef's shoals keep to the water, start and come home, and lead a calm follower; a shy
## thing hides and peeps (#1143). The swimmer is a [ReefWatcher] filled by hand.

const STEP: float = 1.0 / 60.0


func _school(plan: ReefSchoolPlan) -> ReefSchool:
	var school: ReefSchool = auto_free(ReefSchool.new())
	school.plan = plan
	school.watcher = ReefWatcher.new()
	school.runs_itself = false
	add_child(school)
	return school


func _plan(home: Vector3, count: int = 30) -> ReefSchoolPlan:
	var plan: ReefSchoolPlan = ReefSchoolPlan.new()
	plan.home = home
	plan.count = count
	plan.band = Vector2(home.y - 2.0, home.y + 1.0)
	return plan


func _run(school: ReefSchool, seconds: float) -> void:
	for i: int in int(seconds / STEP):
		school.tick(STEP, school.plan.home)


func _spread(school: ReefSchool, about: Vector3) -> float:
	var sum: float = 0.0
	for spot: Vector3 in school.places():
		sum += spot.distance_to(about)
	return sum / school.places().size()


func test_a_shoal_stays_out_of_the_bed_and_the_rocks() -> void:
	var home: Vector3 = Vector3(24.0, -2.0, -6.0)
	var plan: ReefSchoolPlan = _plan(home, 60)
	# A band that asks them to go under the bed.
	plan.band = Vector2(-9.0, -0.2)
	plan.roam = 6.0
	plan.obstacles = [Vector4(home.x, home.y, home.z, 0.9)]
	var school: ReefSchool = _school(plan)
	for i: int in 40:
		_run(school, 0.25)
		for spot: Vector3 in school.places():
			assert_float(spot.y).is_greater(ReefBed.at(Vector2(spot.x, spot.z)).x)
			assert_float(spot.y).is_less(0.0)
			assert_float(spot.distance_to(home)).is_greater_equal(0.9)


func test_a_fast_swimmer_scatters_them_and_they_come_back() -> void:
	var home: Vector3 = Vector3(12.0, -3.0, -28.0)
	var school: ReefSchool = _school(_plan(home))
	_run(school, 3.0)
	var at_ease: float = _spread(school, school.middle())
	var through: Vector3 = school.middle()
	school.watcher.see(STEP, through, Vector3(4.0, 0.0, 0.0), true, true)
	var heard: Array[bool] = [false]
	school.scattered.connect(func() -> void: heard[0] = true)
	_run(school, 1.0)
	assert_bool(heard[0]).is_true()
	assert_float(_spread(school, through)).is_greater(at_ease * 1.6)
	school.watcher.see(STEP, Vector3(100.0, -3.0, 0.0), Vector3.ZERO, false, false)
	_run(school, 12.0)
	assert_float(_spread(school, school.middle())).is_less(at_ease * 1.5)
	assert_float(school.middle().distance_to(school.centre)).is_less(2.0)


func test_a_followed_shoal_shows_the_way() -> void:
	var home: Vector3 = Vector3(20.0, -6.0, -27.0)
	var plan: ReefSchoolPlan = _plan(home, 12)
	plan.roam = 1.0
	plan.leads = true
	plan.leads_to = Vector3(6.0, -6.0, -38.0)
	var school: ReefSchool = _school(plan)
	for i: int in int(60.0 / STEP):
		# Just behind, and gently.
		school.watcher.see(STEP, school.centre + Vector3(2.0, 0.0, 2.0),
				Vector3(-0.8, 0.0, -0.6), true, true)
		school.tick(STEP, school.centre)
		if school.errand == ReefSchool.Errand.THERE:
			break
	assert_int(school.errand).is_equal(ReefSchool.Errand.THERE)
	assert_float(school.centre.distance_to(plan.leads_to)).is_less(1.0)
	assert_float(school.middle().distance_to(plan.leads_to)).is_less(4.0)


func _leading(home: Vector3) -> ReefSchool:
	var plan: ReefSchoolPlan = _plan(home, 12)
	plan.roam = 1.0
	plan.leads = true
	plan.leads_to = home + Vector3(-14.0, 0.0, -11.0)
	return _school(plan)


func test_whoever_keeps_still_among_them_is_shown_the_way_too() -> void:
	var school: ReefSchool = _leading(Vector3(20.0, -6.0, -27.0))
	for i: int in int(8.0 / STEP):
		school.watcher.see(STEP, school.plan.home + Vector3(2.0, 0.0, 0.0), Vector3.ZERO, true, true)
		school.tick(STEP, school.centre)
	assert_int(school.errand).is_equal(ReefSchool.Errand.LEADING)


func test_a_leading_shoal_waits_for_a_straggler() -> void:
	var home: Vector3 = Vector3(20.0, -6.0, -27.0)
	var school: ReefSchool = _leading(home)
	for i: int in int(12.0 / STEP):
		# They stop where they are and never follow.
		school.watcher.see(STEP, home, Vector3.ZERO, true, true)
		school.tick(STEP, school.centre)
		assert_float(school.centre.distance_to(home)).is_less(ReefSchool.FOLLOWS_WITHIN + 0.5)


func test_a_patient_shoal_keeps_ahead_of_a_quick_swimmer_and_stays_with_them() -> void:
	var home: Vector3 = Vector3(24.0, -3.0, -20.0)
	var plan: ReefSchoolPlan = _plan(home)
	plan.leads = true
	plan.patient = true
	plan.calm = 4.2
	plan.leads_to = Vector3(6.0, -4.0, -38.0)
	var school: ReefSchool = _school(plan)
	var here: Vector3 = home + Vector3(3.0, 0.0, 3.0)
	school.watcher.see(STEP, here, Vector3(0.3, 0.0, 0.0), true, true)
	_run(school, ReefSchool.TRUST_AFTER + 0.5)
	assert_int(school.errand).is_equal(ReefSchool.Errand.LEADING)
	# Faster than they go of their own accord.
	var speed: float = 3.0
	for i: int in int(12.0 / STEP):
		var to: Vector3 = school.centre - here
		var moving: Vector3 = to.normalized() * speed if to.length() > 2.0 else Vector3.ZERO
		here += moving * STEP
		school.watcher.see(STEP, here, moving, true, true)
		school.tick(STEP, here)
		if school.errand == ReefSchool.Errand.LEADING:
			# The fish themselves, not only the point they gather about.
			assert_float(school.middle().distance_to(school.centre)).is_less(3.0)
	assert_int(school.errand).is_equal(ReefSchool.Errand.THERE)
	# However long they look.
	school.watcher.see(STEP, here, Vector3.ZERO, true, true)
	_run(school, 30.0)
	assert_int(school.errand).is_equal(ReefSchool.Errand.THERE)
	school.watcher.see(STEP, here + Vector3(30.0, 0.0, 0.0), Vector3.ZERO, true, true)
	_run(school, 22.0)
	assert_int(school.errand).is_not_equal(ReefSchool.Errand.THERE)


func test_a_patient_shoal_leads_at_the_height_of_whoever_follows() -> void:
	var home: Vector3 = Vector3(24.0, -4.0, -20.0)
	var plan: ReefSchoolPlan = _plan(home)
	plan.leads = true
	plan.patient = true
	plan.calm = 4.2
	plan.leads_to = Vector3(0.0, -4.5, -44.0)
	var school: ReefSchool = _school(plan)
	var here: Vector3 = home + Vector3(2.0, 3.0, 2.0)
	school.watcher.see(STEP, here, Vector3(0.3, 0.0, 0.0), true, false)
	_run(school, ReefSchool.TRUST_AFTER + 6.0)
	assert_int(school.errand).is_equal(ReefSchool.Errand.LEADING)
	# Up from where they live, to somebody swimming along the top.
	assert_float(school.middle().y).is_greater(home.y + 1.0)


func test_swimming_gently_among_friends_brings_them_along() -> void:
	var plan: ReefSchoolPlan = _plan(Vector3(12.0, -3.0, -28.0))
	plan.befriends = true
	var school: ReefSchool = _school(plan)
	_run(school, 1.0)
	var spot: Vector3 = school.centre
	var moving: Vector3 = Vector3(1.0, 0.0, 0.0)
	for i: int in int(5.0 / STEP):
		if school.is_friends:
			spot += moving * STEP
		else:
			spot = school.centre
		school.watcher.see(STEP, spot, moving, true, true)
		school.tick(STEP, spot)
	assert_bool(school.is_friends).is_true()
	assert_float(school.middle().distance_to(spot)).is_less(2.0)
	school.watcher.see(STEP, spot, moving * 6.0, true, true)
	school.tick(STEP, spot)
	assert_bool(school.is_friends).is_false()


func test_a_shy_thing_hides_and_peeps() -> void:
	var shy: ReefShy = auto_free(ReefShy.new())
	var body: Node3D = Node3D.new()
	shy.add_child(body)
	add_child(shy)
	shy.set_process(false)
	shy.watcher = ReefWatcher.new()
	var peeps: Array[bool] = [false]
	shy.peeped.connect(func() -> void: peeps[0] = true)
	for i: int in 60:
		shy.watcher.see(STEP, Vector3(0.5, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), true, true)
		shy.tick(STEP)
	assert_bool(shy.is_hiding()).is_true()
	assert_float(body.scale.x).is_less(0.4)
	# Keeping still close by, it comes out all the same.
	for i: int in 420:
		shy.watcher.see(STEP, Vector3(0.9, 0.0, 0.0), Vector3.ZERO, true, true)
		shy.tick(STEP)
	assert_bool(peeps[0]).is_true()
	# Right out and at rest, and no less quick to hide for it.
	assert_float(shy.out).is_equal(1.0)
	assert_float(body.scale.x).is_equal(1.0)
	for i: int in 30:
		shy.watcher.see(STEP, Vector3(0.3, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), true, true)
		shy.tick(STEP)
	assert_float(body.scale.x).is_less(0.5)


func test_the_reef_never_stays_muffled() -> void:
	var sound: ReefSound = auto_free(ReefSound.new())
	add_child(sound)
	sound.set_process(false)
	var bus: int = AudioServer.get_bus_index(Ambience.BUS)
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0) \
			as AudioEffectLowPassFilter
	var open: float = filter.cutoff_hz
	for i: int in 30:
		sound.update(STEP, 3.0, true, 0.0)
	assert_float(filter.cutoff_hz).is_less(1000.0)
	for i: int in 30:
		sound.update(STEP, 3.0, false, 0.0)
	assert_float(filter.cutoff_hz).is_equal_approx(open, 1.0)
	for i: int in 30:
		sound.update(STEP, 3.0, true, 0.0)
	remove_child(sound)
	assert_float(filter.cutoff_hz).is_equal_approx(open, 1.0)
