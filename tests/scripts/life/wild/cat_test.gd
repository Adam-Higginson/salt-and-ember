extends GameTestSuite
## A cat (#1240): how near it lets you come, what changes that, and how it leads somebody home.
## And the two parts any animal can have: a day of its own, and a memory of who was kind to it.

const STEP: float = 0.1
const DAY: StringName = &"home_cat_fed_day"
const COUNT: StringName = &"home_cat_trust"


func test_a_day_has_one_place_for_every_hour() -> void:
	var day: DailyRound = DailyRound.new()
	auto_free(day)
	add_child(day)
	for hour: float in [9.0, 5.0, 21.5]:
		var stop: RoundStop = RoundStop.new()
		stop.from = hour
		day.add_child(stop)
	for quarter: int in 24 * 4:
		var hour: float = quarter * 0.25
		# Before the first of the morning it is still where it went last night.
		var from: float = 21.5 if hour < 5.0 or hour >= 21.5 else 9.0 if hour >= 9.0 else 5.0
		assert_float(day.at(hour).from).is_equal(from)


func test_places_in_turn_are_the_same_all_day_and_different_the_next() -> void:
	var day: DailyRound = DailyRound.new()
	auto_free(day)
	add_child(day)
	var stop: RoundStop = RoundStop.new()
	day.add_child(stop)
	for i: int in 3:
		var spot: Marker3D = Marker3D.new()
		stop.add_child(spot)
		spot.position.x = i
	assert_vector(day.place(stop, 4).origin).is_equal(day.place(stop, 4).origin)
	assert_vector(day.place(stop, 4).origin).is_not_equal(day.place(stop, 5).origin)


func test_trust_takes_different_days_and_is_never_lost() -> void:
	var trust: Trust = Trust.new(DAY, COUNT, 3)
	assert_bool(trust.be_kind(1)).is_true()
	assert_bool(trust.be_kind(1)).is_false()
	assert_int(trust.count()).is_equal(1)
	trust.be_kind(4)
	assert_bool(trust.is_won()).is_false()
	trust.be_kind(9)
	assert_bool(trust.is_won()).is_true()
	# It is the flags that remember, so another one made after loading knows too.
	assert_bool(Trust.new(DAY, COUNT, 3).is_won()).is_true()


func test_it_moves_off_from_somebody_with_nothing_for_it() -> void:
	var cat: Cat = _cat()
	_live(cat, 4.0, Vector3(0, 0, 10))
	var was: Vector3 = cat.global_position
	_live(cat, 3.0, Vector3(0, 0, 1))
	_live(cat, 8.0, Vector3(0, 0, 10))
	assert_float(cat.global_position.distance_to(was)).is_greater(cat.shy)
	assert_int(cat.mood).is_equal(Cat.Mood.SETTLED)


func test_it_stays_for_somebody_with_fish() -> void:
	var cat: Cat = _cat()
	cat.is_hopeful = true
	var was: Vector3 = cat.global_position
	_live(cat, 8.0, Vector3(0, 0, 0.8))
	assert_vector(cat.global_position).is_equal_approx(was, Vector3.ONE * 0.01)


func test_food_is_no_fright_but_a_knife_is() -> void:
	var cat: Cat = _cat()
	cat.alarmed(Commotion.Kind.NEAR_MISS, cat.global_position + Vector3.RIGHT, 7.0)
	cat.alarmed(Commotion.Kind.STRUCK, cat.global_position + Vector3.RIGHT, 7.0)
	assert_int(cat.mood).is_equal(Cat.Mood.SETTLED)
	cat.alarmed(Commotion.Kind.KNIFE, cat.global_position + Vector3.RIGHT, 7.0)
	assert_int(cat.mood).is_equal(Cat.Mood.MOVING_OFF)


func test_it_waits_for_whom_it_leads_and_goes_on_when_they_come() -> void:
	var cat: Cat = _cat()
	cat.lead(PackedVector3Array([Vector3(0, 0, 8)]), _at(Vector3(0, 0, 16)), Cat.SLEEPS)
	_live(cat, 9.0, Vector3(0, 0, -1))
	assert_bool(cat.is_waiting_up()).is_true()
	assert_float(cat.global_position.z).is_less(10.0)
	_live(cat, 1.0, cat.global_position + Vector3(1, 0, 0))
	assert_bool(cat.is_waiting_up()).is_false()


func test_it_leads_to_one_side_so_that_you_do_not_hide_it() -> void:
	var cat: Cat = _cat()
	cat.lead(PackedVector3Array([Vector3(0, 0, 4), Vector3(0, 0, 8), Vector3(0, 0, 12)]),
			_at(Vector3(0, 0, 16)), Cat.SLEEPS)
	for tick: int in 300:
		var behind: Vector3 = Vector3(0, 0, cat.global_position.z - 4.0)
		cat.step(STEP, behind, 0.0)
		if cat.global_position.z > 6.0 and cat.global_position.z < 10.0:
			assert_float(absf(cat.global_position.x)).is_greater(0.5)
	assert_vector(cat.global_position).is_equal_approx(Vector3(0, 0, 16), Vector3.ONE * 0.3)


func test_it_does_not_wait_for_somebody_in_front_of_it() -> void:
	var cat: Cat = _cat()
	cat.lead(PackedVector3Array([Vector3(0, 0, 4), Vector3(0, 0, 8), Vector3(0, 0, 12)]),
			_at(Vector3(0, 0, 16)), Cat.SLEEPS)
	_live(cat, 2.0, Vector3(0, 0, -1))
	for tick: int in 600:
		cat.step(STEP, Vector3(0, 0, 13), 0.0)
		assert_bool(cat.is_waiting_up()).is_false()
	assert_vector(cat.global_position).is_equal_approx(Vector3(0, 0, 16), Vector3.ONE * 0.3)


func test_it_greets_you_again_each_time_you_come() -> void:
	var cat: Cat = _cat()
	cat.wait_for()
	for time: int in 2:
		_live(cat, 4.0, Vector3(0, 0, Cat.FORGETS + 1.0))
		assert_bool(cat._knows_you).is_false()
		_live(cat, 4.0, Vector3(0, 0, Cat.KNOWS_YOU - 1.0))
		assert_bool(cat._knows_you).is_true()


func test_it_leaves_your_legs_when_you_walk_off() -> void:
	var cat: Cat = _cat()
	var done: Array[int] = [0]
	cat.go_round(Vector3(0, 0, 1), func() -> void: done[0] += 1)
	_live(cat, 1.0, Vector3(0, 0, 1))
	assert_int(done[0]).is_zero()
	_live(cat, 0.1, Vector3(0, 0, 4))
	_live(cat, 8.0, Vector3(0, 0, 4))
	assert_int(done[0]).is_equal(1)


func test_left_behind_it_still_gets_there() -> void:
	var cat: Cat = _cat()
	var there: Array[int] = [0]
	cat.led.connect(func() -> void: there[0] += 1)
	cat.lead(PackedVector3Array([Vector3(0, 0, 8)]), _at(Vector3(0, 0, 16)), Cat.SLEEPS)
	_live(cat, 60.0, Vector3(0, 0, -30))
	assert_int(there[0]).is_equal(1)
	assert_float(cat.global_position.z).is_equal_approx(16.0, 0.3)


func test_a_fright_does_not_make_it_forget_where_it_was_leading() -> void:
	var cat: Cat = _cat()
	var there: Array[int] = [0]
	cat.led.connect(func() -> void: there[0] += 1)
	cat.lead(PackedVector3Array([Vector3(0, 0, 8)]), _at(Vector3(0, 0, 16)), Cat.SLEEPS)
	_live(cat, 3.0, Vector3(0, 0, -1))
	cat.startle(cat.global_position + Vector3.RIGHT)
	_live(cat, 70.0, Vector3(0, 0, -30))
	assert_int(there[0]).is_equal(1)


func test_a_fright_on_the_way_does_not_make_it_forget_what_it_was_going_to_do() -> void:
	var cat: Cat = _cat()
	cat.go_and(Cat.SITS, _at(Vector3(0, 0, 12)), [Vector3(0, 0, 6)], cat.wait_for)
	for fright: int in 3:
		_live(cat, 1.5, Vector3(0, 0, -30))
		cat.startle(cat.global_position + Vector3.RIGHT)
	_live(cat, 50.0, Vector3(0, 0, -30))
	assert_int(cat.mood).is_equal(Cat.Mood.WAITING)
	assert_float(cat.global_position.z).is_equal_approx(12.0, 0.3)


func test_frights_one_after_the_other_do_not_stop_it_waiting() -> void:
	var cat: Cat = _cat()
	cat.wait_for()
	for fright: int in 3:
		cat.startle(cat.global_position + Vector3.RIGHT)
		_live(cat, 2.5, Vector3(0, 0, -30))
	_live(cat, 30.0, Vector3(0, 0, -30))
	assert_int(cat.mood).is_equal(Cat.Mood.WAITING)
	assert_float(cat.global_position.length()).is_less(0.3)


func test_a_fright_as_it_gets_up_to_lead_still_gets_it_there() -> void:
	var cat: Cat = _cat()
	var there: Array[int] = [0]
	cat.led.connect(func() -> void: there[0] += 1)
	cat.lead(PackedVector3Array([Vector3(0, 0, 8)]), _at(Vector3(0, 0, 16)), Cat.SLEEPS)
	_live(cat, 0.1, Vector3(0, 0, -1))
	cat.startle(cat.global_position + Vector3.RIGHT)
	_live(cat, 70.0, Vector3(0, 0, -30))
	assert_int(there[0]).is_equal(1)


func test_it_eats_the_one_it_chose_though_that_made_it_full_and_it_had_a_fright() -> void:
	var cat: Cat = _cat()
	var eaten: Array[int] = [0]
	cat.chose.connect(func(_what: ItemInstance) -> void: cat.is_full = true)
	cat.ate.connect(func(_what: ItemInstance) -> void: eaten[0] += 1)
	_food_for(cat)
	cat._go_to_eat()
	_live(cat, 0.3, Vector3(0, 0, -30))
	cat.startle(cat.global_position + Vector3.RIGHT)
	_live(cat, 20.0, Vector3(0, 0, -30))
	assert_int(eaten[0]).is_equal(1)


func test_food_it_chose_is_never_left_where_nobody_can_have_it() -> void:
	var cat: Cat = _cat()
	var smell: Smell = _food_for(cat)
	var gone: Array[int] = [0]
	smell.taken.connect(func() -> void: gone[0] += 1)
	cat._go_to_eat()
	cat.startle(cat.global_position + Vector3.RIGHT)
	assert_int(gone[0]).is_equal(0)
	cat.be_at(Cat.SITS, _at(Vector3.ZERO))
	assert_int(gone[0]).is_equal(1)


func test_hungry_again_it_wants_what_it_left() -> void:
	var cat: Cat = _cat()
	var smell: Smell = _food_for(cat)
	cat.is_full = true
	cat._eat()
	assert_array(cat._turned_down).contains([smell.get_instance_id()])
	cat.is_full = false
	assert_array(cat._turned_down).is_empty()


func test_woken_it_goes_back_to_its_bed() -> void:
	var cat: Cat = _cat()
	cat.be_at(Cat.SLEEPS, _at(Vector3.ZERO))
	cat.come_to(_at(Vector3(0, 0, 3)), cat.let_go)
	_live(cat, 25.0, Vector3(0, 0, -30))
	assert_int(cat.mood).is_equal(Cat.Mood.SETTLED)
	assert_float(cat.global_position.length()).is_less(0.3)


func _food_for(cat: Cat) -> Smell:
	var smell: Smell = Smell.new()
	auto_free(smell)
	add_child(smell)
	smell.item = ItemInstance.new(load("res://data/items/herring.tres") as Item)
	smell.global_position = Vector3(0, 0, 3)
	cat._meal = smell
	return smell


func _cat() -> Cat:
	var cat: Cat = (load("res://scenes/wildlife/cat.tscn") as PackedScene).instantiate() as Cat
	auto_free(cat)
	add_child(cat)
	cat.set_physics_process(false)
	cat.be_at(Cat.SITS, _at(Vector3.ZERO))
	return cat


func _at(where: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, where)


func _live(animal: WildAnimal, seconds: float, you: Vector3) -> void:
	for tick: int in int(seconds / STEP):
		animal.step(STEP, you, 0.0)
