extends GameTestSuite
## The woodland bay's wild creatures (#1154): when they take fright, and that they come back.

const TICK: float = 1.0 / 60.0
const FAR: Vector3 = Vector3(40, 0, 0)


func test_a_walk_can_come_nearer_than_a_run() -> void:
	assert_bool(BayCreature.minds(3.0, 6.0, 4.0)).is_true()
	assert_bool(BayCreature.minds(3.0, 0.0, 4.0)).is_false()
	assert_bool(BayCreature.minds(5.0, 6.0, 4.0)).is_false()


func test_a_bolter_takes_the_way_that_leads_from_you() -> void:
	var left: PackedVector3Array = [Vector3.ZERO, Vector3(-4, 0, 0)]
	var right: PackedVector3Array = [Vector3.ZERO, Vector3(4, 0, 0)]
	var ways: Array[PackedVector3Array] = [left, right]
	assert_array(BayBolter.way_out(ways, Vector3(-3, 0, 0))).is_equal(right)
	assert_array(BayBolter.way_out(ways, Vector3(3, 0, 0))).is_equal(left)


func test_a_bolter_hides_while_you_stay_and_comes_home_when_you_go() -> void:
	var rabbit: BayBolter = auto_free(BayBolter.new())
	add_child(rabbit)
	rabbit.become("rabbit", 1.0, 1)
	rabbit.pastimes = [&"graze"]
	rabbit.looks_up = &"alert"
	rabbit.bounds = &"hop"
	rabbit.ways = [[Vector3.ZERO, Vector3(-5, 0, 0)] as PackedVector3Array]
	rabbit.settle(Vector3.ZERO, Vector3.RIGHT)
	_live(rabbit, Vector3(2, 0, 0), 20.0)
	assert_int(rabbit.state).is_equal(BayBolter.State.HIDDEN)
	assert_bool(rabbit.visible).is_false()
	_live(rabbit, FAR, 20.0)
	assert_int(rabbit.state).is_equal(BayBolter.State.AT_HOME)
	assert_bool(rabbit.visible).is_true()
	assert_float(rabbit.position.length()).is_less(0.01)


func test_a_frog_leaps_in_and_climbs_out_again() -> void:
	var frog: BayFrog = auto_free(BayFrog.new())
	add_child(frog)
	frog.become("frog", 1.0, 1)
	frog.settle(Vector3(0, 0.5, 0), Vector3(2, 0, 0))
	_live(frog, Vector3(-1, 0, 0), 3.0)
	assert_int(frog.state).is_equal(BayFrog.State.UNDER)
	_live(frog, FAR, 8.0)
	assert_int(frog.state).is_equal(BayFrog.State.SITTING)
	assert_bool(frog.visible).is_true()


func test_a_kingfisher_goes_to_another_post() -> void:
	var bird: BayKingfisher = auto_free(BayKingfisher.new())
	add_child(bird)
	bird.become("kingfisher", 1.0, 1)
	var posts: Array[Vector3] = [Vector3.ZERO, Vector3(8, 0, 0)]
	bird.settle(posts, Vector3(4, -1.5, 6))
	bird.startle(Vector3(-1, 0, 0))
	assert_int(bird.state).is_equal(BayKingfisher.State.FLYING)
	_live(bird, FAR, 8.0)
	assert_int(bird.state).is_equal(BayKingfisher.State.PERCHED)
	assert_vector(bird.position).is_equal_approx(posts[1], Vector3.ONE * 0.01)


func test_a_crab_stays_shut_until_you_leave() -> void:
	var crab: BayCrab = auto_free(BayCrab.new())
	add_child(crab)
	crab.become("crab", 1.0, 1)
	var beat: Array[Vector3] = [Vector3.ZERO, Vector3(1, 0, 0)]
	crab.settle(beat, func(_at: Vector3) -> float: return 0.0)
	_live(crab, Vector3(1, 0, 0), 6.0)
	assert_int(crab.state).is_equal(BayCrab.State.HIDING)
	_live(crab, FAR, 8.0)
	assert_int(crab.state).is_not_equal(BayCrab.State.HIDING)


# Lets [param seconds] go by with somebody running about at [param at].
func _live(creature: BayCreature, at: Vector3, seconds: float) -> void:
	for i: int in int(seconds / TICK):
		creature.step(TICK, at, 6.0)
		creature._clips.advance(TICK)
