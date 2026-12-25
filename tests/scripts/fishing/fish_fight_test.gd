extends GameTestSuite
## Tests the rules of the tug of war (#873): leaning tires the fish, yanks land it, yanking
## too soon loses it, and it always ends.

const TICK: float = 1.0 / 60.0


func test_leaning_against_it_tires_it_sooner() -> void:
	assert_float(_until_tired(1.0)).is_less(_until_tired(0.0) * 0.6)


func test_giving_it_its_head_never_tires_it() -> void:
	var fight: FishFight = FishFight.new()
	for i: int in 600:
		fight.step(TICK, -1.0)
	assert_int(fight.state).is_equal(FishFight.State.RUNNING)


func test_enough_good_yanks_land_it_and_it_turns_each_time() -> void:
	var fight: FishFight = FishFight.new()
	for i: int in FishFight.PULLS:
		assert_bool(fight.is_over()).is_false()
		var side: float = fight.side
		_tire(fight)
		assert_bool(fight.yank()).is_true()
		assert_float(fight.side).is_equal(-side)
	assert_int(fight.state).is_equal(FishFight.State.LANDED)


func test_yanking_while_it_runs_slips_the_hook() -> void:
	var fight: FishFight = FishFight.new()
	assert_bool(fight.yank()).is_false()
	assert_int(fight.state).is_equal(FishFight.State.RUNNING)
	while fight.state == FishFight.State.RUNNING and fight._in_state <= FishFight.GRACE:
		fight.step(TICK, 0.0)
	fight.yank()
	assert_int(fight.state).is_equal(FishFight.State.LOST)


func test_missing_the_moment_only_costs_time() -> void:
	var fight: FishFight = FishFight.new()
	_tire(fight)
	while fight.state == FishFight.State.TIRED:
		fight.step(TICK, 0.0)
	assert_int(fight.state).is_equal(FishFight.State.RUNNING)
	assert_float(fight.tired).is_greater(0.0)


func test_it_always_ends() -> void:
	for lean: float in [-1.0, 0.0, 1.0]:
		var fight: FishFight = FishFight.new()
		for i: int in int(FishFight.LONGEST / TICK) + 5:
			fight.step(TICK, lean)
		assert_bool(fight.is_over()).is_true()


func test_a_forgiving_catch_is_never_lost_and_one_yank_can_land_it() -> void:
	var fight: FishFight = FishFight.new()
	fight.forgiving = true
	fight.needed = 1
	for i: int in int(FishFight.LONGEST / TICK) + 60:
		fight.step(TICK, 0.0)
		if fight.state == FishFight.State.RUNNING:
			fight.yank()
	assert_bool(fight.is_over()).is_false()
	_tire(fight)
	assert_bool(fight.yank()).is_true()
	assert_int(fight.state).is_equal(FishFight.State.LANDED)


func _tire(fight: FishFight) -> void:
	while fight.state == FishFight.State.RUNNING:
		fight.step(TICK, 1.0)


func _until_tired(lean: float) -> float:
	var fight: FishFight = FishFight.new()
	var seconds: float = 0.0
	while fight.state == FishFight.State.RUNNING:
		fight.step(TICK, lean)
		seconds += TICK
	return seconds
