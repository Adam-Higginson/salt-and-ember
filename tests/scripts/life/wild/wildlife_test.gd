extends GameTestSuite
## The island's own animals (#1238): an owl heard and not seen, a wren that learns, one fish with
## one owner, and everybody in out of the storm.

const STEP: float = 0.1
## A swoop is too quick for steps as long as that.
const FRAME: float = 1.0 / 30.0
const FAR: Vector3 = Vector3(90, 0, 0)
const CLOSE: Vector3 = Vector3(0.05, 0.05, 0.05)

var _before: Dictionary[StringName, int] = {}


func before_test() -> void:
	_before.clear()
	for flag: StringName in [&"tune.bell.learnt", &"tune.bell.ready"]:
		_before[flag] = Game.dialogue.value(flag)
		Game.dialogue.set_flag(flag, 0)


func after_test() -> void:
	for flag: StringName in _before:
		Game.dialogue.set_flag(flag, _before[flag])


func test_an_owl_far_off_calls_while_its_body_rests() -> void:
	var owl: Owl = _animal("owl") as Owl
	owl.show_hour(23.0)
	_live(owl, 30.0, FAR)
	assert_bool(owl.is_resting()).is_true()
	assert_int((owl.find_child("Toot") as WildVoice).calls).is_greater(0)


func test_an_animal_that_is_not_there_never_calls() -> void:
	var owl: Owl = _animal("owl") as Owl
	owl.show_hour(12.0)
	_live(owl, 30.0, FAR)
	assert_int(_calls(owl)).is_zero()

	owl.show_hour(23.0)
	owl.visible = false
	_live(owl, 30.0, FAR)
	assert_int(_calls(owl)).is_zero()


func test_a_startled_owl_stays_near_enough_to_follow() -> void:
	var owl: Owl = _animal("owl") as Owl
	owl.perches.assign([Transform3D.IDENTITY, Transform3D(Basis(), Vector3(0, 0, -60)),
			Transform3D(Basis(), Vector3(0, 0, -12)), Transform3D(Basis(), Vector3(0, 0, -3))])
	owl.on = 0
	# Nobody is looking at any of them.
	assert_int(owl.best_perch(Vector3(0, 0, 4), 8.0, 24.0)).is_equal(2)
	# With none at a good distance, one a little too near is better than one out of earshot.
	owl.perches.remove_at(2)
	assert_int(owl.best_perch(Vector3(0, 0, 4), 8.0, 24.0)).is_equal(2)


func test_an_owl_stays_if_you_stop_when_it_bobs() -> void:
	var owl: Owl = _animal("owl") as Owl
	owl.perches.assign([Transform3D.IDENTITY, Transform3D(Basis(), Vector3(0, 0, -12))])
	owl.on = 0
	owl.show_hour(23.0)
	var near: Vector3 = Vector3(0, 0, owl.nerve * 0.6)
	owl._sizing_up = Owl.BOBS
	for i: int in 30:
		owl._think(STEP, near, 0.0)
	assert_int(owl.state).is_equal(PerchingBird.State.PERCHED)

	# Carry on, and it goes, even with nobody looking.
	owl._sizing_up = Owl.BOBS
	for i: int in 30:
		owl._think(STEP, near, WildAnimal.RUNNING)
	assert_int(owl.on).is_equal(1)


func test_a_bird_flies_round_what_stands_between_its_perches() -> void:
	var owl: Owl = _animal("owl") as Owl
	owl.perches.assign([Transform3D(Basis(), Vector3(0, 300, 0)),
			Transform3D(Basis(), Vector3(0, 300, -16))])
	owl.on = 0
	owl._settle()
	var trunk := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tall := CylinderShape3D.new()
	tall.radius = 0.5
	tall.height = 30.0
	shape.shape = tall
	trunk.add_child(shape)
	add_child(trunk)
	auto_free(trunk)
	trunk.global_position = Vector3(0, 300, -8)
	for i: int in 2:
		await get_tree().physics_frame

	owl.fly_to(1)
	var nearest: float = INF
	for i: int in 200:
		owl._travel(0.05)
		if owl.state == PerchingBird.State.PERCHED:
			break
		var off: Vector3 = owl.global_position - trunk.global_position
		nearest = minf(nearest, Vector2(off.x, off.z).length())
	assert_int(owl.state).is_equal(PerchingBird.State.PERCHED)
	assert_float(nearest).is_greater(tall.radius)


func test_the_wren_gets_the_bell_right_only_after_hearing_it_and_being_listened_to() -> void:
	var wren: EchoWren = _animal("echo_wren") as EchoWren
	wren.show_hour(12.0)
	var tune: Tune = wren.tunes[0]
	var got_it: Array[int] = [0]
	wren.learnt.connect(func(_tune: Tune) -> void: got_it[0] += 1)

	# However long you listen, it can't do what it hasn't been taught.
	_practise(wren, 4)
	assert_int(tune.learnt()).is_equal(Tune.START)
	wren.hear_tune(tune)
	wren.hear_tune(tune)
	_practise(wren, 4)
	assert_int(tune.learnt()).is_equal(Tune.WRONG)
	assert_int(got_it[0]).is_zero()
	wren.hear_tune(tune)
	_practise(wren, 4)
	assert_int(tune.learnt()).is_equal(Tune.WHOLE)
	assert_int(got_it[0]).is_equal(1)


func test_scaring_the_wren_once_it_has_sung_it_right_loses_nothing() -> void:
	var wren: EchoWren = _animal("echo_wren") as EchoWren
	wren.show_hour(12.0)
	var tune: Tune = wren.tunes[0]
	var got_it: Array[int] = [0]
	wren.learnt.connect(func(_tune: Tune) -> void: got_it[0] += 1)
	Game.dialogue.set_flag(&"tune.bell.learnt", Tune.WRONG)
	Game.dialogue.set_flag(&"tune.bell.ready", Tune.WHOLE)
	wren.practise(2.0, 9.0)
	for i: int in 600:
		wren._think(0.05, wren.global_position + Vector3.BACK * 2.0, 0.0)
		if wren.mood == EchoWren.Mood.KNOWING:
			break
	wren.startle(wren.global_position + Vector3.BACK * 2.0)
	assert_int(tune.learnt()).is_equal(Tune.WHOLE)
	assert_int(got_it[0]).is_equal(1)


func test_what_the_wren_has_learnt_is_in_the_save() -> void:
	var tune: Tune = load("res://data/tunes/bell.tres") as Tune
	tune.study()
	tune.perform(Tune.START)
	tune.study()
	var kept: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.set_flag(&"tune.bell.learnt", 0)
	Game.dialogue.set_flag(&"tune.bell.ready", 0)
	Game.dialogue.restore(kept)
	assert_int(tune.learnt()).is_equal(Tune.START)
	assert_int(tune.ready_for()).is_equal(Tune.WRONG)


func test_a_fish_ends_with_one_owner_or_in_the_sea() -> void:
	for turn: int in 12:
		var flock: FishingGulls = _fishers()
		flock.catches = 1.0
		flock.squabbles = 1.0
		flock.may_drop = turn % 3 == 0
		var ashore: Array[Smell] = []
		flock.dropped_ashore.connect(func(fish: Smell) -> void: ashore.append(fish))
		var wind: WindModel = WindModel.new()
		flock.send_one(Vector3(0, 2, 16))
		var most: int = 0
		for tick: int in 500:
			flock.step(STEP, Vector3(0, 2, 16))
			for gull: Gull in flock._flock:
				gull.step(STEP, Vector3(0, 2, 40), wind)
			most = maxi(most, _owners(flock))
		assert_int(most).is_equal(1)
		assert_int(ashore.size()).is_equal(1 if turn % 3 == 0 else 0)
		assert_bool(flock.may_drop).is_false()
		flock.free()


func test_a_fish_is_safe_while_you_stand_by_it_until_they_lose_patience() -> void:
	var flock: FishingGulls = _fishers()
	# Off in a corner of the world, so that only the distance to you can matter.
	var lies: Vector3 = Vector3(10, 0.3, 14)
	_lay(flock, lies)
	for tick: int in 240:
		_pass(flock, lies + Vector3(1, 0, 0))
	assert_bool(flock._ashore_still()).is_true()
	assert_bool(flock._flock.any(func(gull: Gull) -> bool:
		return (gull as FishingGull).is_busy())).is_false()

	_lay(flock, lies)
	for tick: int in 360:
		_pass(flock, lies + Vector3(9, 0, 0))
		if not flock._ashore_still():
			break
	assert_bool(flock._ashore_still()).is_false()
	flock.free()


func test_picking_up_the_fish_sends_the_gull_coming_for_it_away() -> void:
	var flock: FishingGulls = _fishers()
	var fish: Smell = _lay(flock, Vector3(10, 0.3, 14))
	var away: Vector3 = Vector3(30, 0, 14)
	var thief: FishingGull = null
	for tick: int in 300:
		_pass(flock, away)
		for gull: Gull in flock._flock:
			if (gull as FishingGull).is_after(fish) and gull.state == Gull.State.LANDING:
				thief = gull as FishingGull
		if thief != null:
			break
	assert_object(thief).is_not_null()
	# In hand it is nobody else's, even before it is gone from the sand.
	var pickup: Pickup3D = fish.get_parent() as Pickup3D
	pickup.picked_up.emit(pickup.item)
	assert_bool(fish.is_in_group(Smell.GROUP)).is_false()
	pickup.free()
	for tick: int in 90:
		_pass(flock, away)
	assert_int(thief.state).is_not_equal(Gull.State.LANDING)
	assert_bool(thief.is_busy()).is_false()
	assert_object(thief.prize).is_null()
	assert_object(thief.appetite).is_null()
	flock.free()


func test_a_storm_sends_them_in_and_silences_the_wood() -> void:
	var zone: AmbienceZone = AmbienceZone.new()
	auto_free(zone)
	var hush: Hush = Hush.new()
	zone.add_child(hush)
	add_child(zone)
	var shelter: StormShelter = StormShelter.new()
	auto_free(shelter)
	var owl: Owl = (load("res://scenes/wildlife/owl.tscn") as PackedScene).instantiate() as Owl
	shelter.add_child(owl)
	# A herd has a place of its own, so its animals are further down.
	var herd: Node3D = Node3D.new()
	shelter.add_child(herd)
	var hen: Hen = (load("res://scenes/wildlife/hen.tscn") as PackedScene).instantiate() as Hen
	herd.add_child(hen)
	add_child(shelter)

	shelter.shelter(true)
	assert_bool(owl.is_present()).is_false()
	assert_bool(hen.is_present()).is_false()
	assert_bool(hen.can_process()).is_false()
	assert_float(hush.amount).is_equal(1.0)
	shelter.shelter(false)
	assert_bool(owl.is_present()).is_true()
	assert_bool(hen.is_present()).is_true()
	# It doesn't all start again at once.
	assert_float(hush.amount).is_equal(1.0)
	for tick: int in int((hush.settles_in + 1.0) / STEP):
		hush.step(STEP)
	assert_float(hush.amount).is_zero()


# A fish on the sand that has lain long enough to be dared for.
func _lay(flock: FishingGulls, at: Vector3) -> Smell:
	if flock._ashore_still():
		flock._ashore.get_parent().free()
	flock._ashore = Smell.lay(flock, at, ItemInstance.new(flock.fish))
	flock._ashore.age = FishingGulls.SHY.waits_seconds + 0.1
	return flock._ashore


# One frame as the game lives it, with you at [param you].
func _pass(flock: FishingGulls, you: Vector3) -> void:
	flock._process(FRAME)
	flock.step(FRAME, you)


func _owners(flock: FishingGulls) -> int:
	var found: int = 1 if flock._falling != null or flock._ashore_still() else 0
	for gull: Gull in flock._flock:
		found += 1 if (gull as FishingGull).prize != null else 0
	return found


func _fishers() -> FishingGulls:
	var flock: FishingGulls = (load("res://scenes/wildlife/fishing_gulls.tscn") as PackedScene) \
			.instantiate() as FishingGulls
	for spot: Vector3 in [Vector3(0, 0, 0), Vector3(6, 0, 2)]:
		var water: Marker3D = Marker3D.new()
		water.position = spot
		flock.get_node(^"Waters").add_child(water)
	var sand: Marker3D = Marker3D.new()
	sand.position = Vector3(10, 0.3, 14)
	flock.get_node(^"Landings").add_child(sand)
	add_child(flock)
	flock.set_process(false)
	return flock


func _animal(which: String) -> WildAnimal:
	var animal: WildAnimal = (load("res://scenes/wildlife/%s.tscn" % which) as PackedScene) \
			.instantiate() as WildAnimal
	auto_free(animal)
	add_child(animal)
	animal.set_physics_process(false)
	for voice: Node in animal.find_children("*", "WildVoice", true, false):
		voice.set_physics_process(false)
	return animal


func _live(animal: WildAnimal, seconds: float, you: Vector3) -> void:
	for tick: int in int(seconds / STEP):
		animal.step(STEP, animal.global_position + you, 0.0)
		for voice: Node in animal.find_children("*", "WildVoice", true, false):
			(voice as WildVoice)._physics_process(STEP)


func _practise(wren: EchoWren, times: int) -> void:
	for turn: int in times:
		wren.practise(3.0, 9.0)
		_live(wren, 12.0, Vector3(3, 0, 0))


func _calls(animal: WildAnimal) -> int:
	var made: int = 0
	for voice: Node in animal.find_children("*", "WildVoice", true, false):
		made += (voice as WildVoice).calls
	return made
