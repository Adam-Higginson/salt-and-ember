extends GameTestSuite
## Tests for sneaking on the test beach (#873): what the crab can see and hear,
## and that a fighting crab can't be bribed but can always be lost.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const FAR_AWAY: Vector3 = Vector3(3, 0.1, 20)

var _runner: GdUnitSceneRunner = null
var _beach: TestBeach = null
var _crab: HungryCrab = null
var _player: Player3D = null


func test_it_sees_in_front_but_not_behind() -> void:
	await _start()

	await _stand(_crab.global_position + Vector3(0, 0.1, 5))
	assert_bool(_crab.sees(_player)).is_true()
	await _stand(_crab.global_position + Vector3(0, 0.1, -5))
	assert_bool(_crab.sees(_player)).is_false()


func test_it_cannot_see_through_rock() -> void:
	await _start()
	var spot: Vector3 = _crab.global_position + Vector3(0, 0.1, 5)
	await _stand(spot)
	assert_bool(_crab.sees(_player)).is_true()

	_beach.add_child(static_box(Vector3(3, 4, 0.5), _crab.global_position + Vector3(0, 0, 2.5)))
	await physics_ticks(_runner, 2)

	assert_bool(_crab.sees(_player)).is_false()


func test_grass_hides_you_only_when_you_crouch() -> void:
	await _start()
	var patch: TallGrass = TallGrass.new()
	_beach.add_child(patch)
	patch.global_position = _crab.global_position + Vector3(0, 0, 4)
	await _stand(patch.global_position + Vector3(0, 0.1, 0))
	assert_bool(_crab.sees(_player)).is_true()

	await press(_runner, "sneak")
	await physics_ticks(_runner, 2)

	assert_bool(_beach.sneaker.is_sneaking()).is_true()
	assert_bool(_crab.sees(_player)).is_false()


func test_only_the_button_latches_a_crouch_so_the_hint_never_lies() -> void:
	await _start()
	Input.action_press("move_up", Sneaker.GENTLE_STICK * 0.5)
	await physics_ticks(_runner, 4)
	assert_bool(_beach.sneaker.is_sneaking()).is_true()
	assert_bool(_beach.sneaker.is_latched()).is_false()
	Input.action_release("move_up")

	await press(_runner, "sneak")
	await physics_ticks(_runner, 2)
	assert_bool(_beach.sneaker.is_latched()).is_true()


func test_creeping_is_quieter_than_walking_and_walking_than_running() -> void:
	assert_float(Sneaker.CREEP).is_less(Sneaker.WALK)
	await _start()
	_player.global_position = Vector3(9, 0.1, 25)
	await walk(_runner, "move_up", 40)
	var walking: float = _beach.sneaker.loudness
	await press(_runner, "sneak")
	await physics_ticks(_runner, 60)
	await walk(_runner, "move_up", 40)

	assert_float(_beach.sneaker.loudness).is_greater(0.0).is_less(walking)


func test_a_fighting_crab_takes_no_notice_of_food() -> void:
	await _start()
	await _make_it_fight()

	Smell.lay(_beach, _crab.global_position + Vector3(1, 0, 0), ItemInstance.new(TestBeach.HERRING))
	await physics_ticks(_runner, 60)

	assert_int(_crab.mood).is_equal(HungryCrab.Mood.FIGHTING)
	assert_bool(_crab.is_eating()).is_false()


func test_lose_it_and_it_calms_down_and_can_be_tempted_again() -> void:
	await _start()
	await _make_it_fight()

	_player.global_position = FAR_AWAY
	await _until(func() -> bool: return _crab.mood == HungryCrab.Mood.CALM, 900)
	assert_int(_crab.mood).is_equal(HungryCrab.Mood.CALM)

	Smell.lay(_beach, _crab.global_position + Vector3(1, 0, 0), ItemInstance.new(TestBeach.HERRING))
	await _until(_crab.is_eating, 300)
	assert_bool(_crab.is_eating()).is_true()


func test_get_well_ahead_of_it_in_the_open_and_it_goes_home() -> void:
	await _start()
	var post: Vector3 = _crab.global_position
	await _make_it_fight()

	await _stand(_crab.global_position + Vector3(0, 0.1, _crab.give_up_range + 1.0))
	assert_int(_crab.mood).is_equal(HungryCrab.Mood.CALM)

	await _until(func() -> bool: return _crab.global_position.distance_to(post) < 0.6, 600)
	assert_float(_crab.global_position.distance_to(post)).is_less(0.6)


func test_out_of_its_sight_it_gives_up_however_much_noise_you_make() -> void:
	await _start()
	await _make_it_fight()
	_player.global_position = _crab.global_position + Vector3(0, 0.1, 9.5)
	_beach.add_child(static_box(Vector3(30, 4, 0.5), _crab.global_position + Vector3(0, 0, 5)))

	for i: int in int(_crab.lose_seconds * 60.0) + 60:
		Sneaker.noise(get_tree(), _player.global_position, Sneaker.RUN)
		await physics_ticks(_runner, 1)

	assert_int(_crab.mood).is_not_equal(HungryCrab.Mood.FIGHTING)


func test_a_noise_brings_it_to_look_but_not_to_fight() -> void:
	await _start()
	var from: Vector3 = _crab.global_position + Vector3(0, 0, -7)
	var was: float = _crab.global_position.distance_to(from)

	for i: int in 90:
		Sneaker.noise(get_tree(), from, 9.0)
		await physics_ticks(_runner, 1)

	assert_float(_crab.global_position.distance_to(from)).is_less(was - 0.5)
	assert_int(_crab.mood).is_equal(HungryCrab.Mood.WARY)


func test_a_blow_it_never_saw_coming_counts_once() -> void:
	await _start()

	assert_bool(_crab.take_strike(Vector3.ZERO, 10)).is_true()
	assert_int(_crab.cycle.damage_taken).is_equal(10 * Crab.CRITICAL_FACTOR)

	assert_bool(_crab.take_strike(Vector3.ZERO, 10)).is_false()
	assert_int(_crab.mood).is_equal(HungryCrab.Mood.FIGHTING)


func test_rockclaw_commits_to_the_old_line_and_leaves_an_opening() -> void:
	await _start()
	await _make_it_fight()
	await _until(func() -> bool: return _crab.cycle.is_committed(), 300)
	assert_bool(_crab.cycle.is_committed()).is_true()
	var first_tell: float = _crab.cycle.tell_seconds()
	var first_commit: float = _crab.cycle.commit_seconds
	var yaw: float = _crab.rotation.y
	var hearts: Hearts = (_player.get_node("Duellist") as Duellist).hearts
	var before: int = hearts.halves
	_player.global_position = _crab.global_position + _crab.global_basis.x * 1.5
	await _until(func() -> bool: return _crab.cycle.is_open(), 120)
	assert_bool(_crab.cycle.is_open()).is_true()
	assert_float(_crab.rotation.y).is_equal_approx(yaw, 0.001)
	assert_int(hearts.halves).is_equal(before)
	assert_float(first_tell).is_greater(_crab.cycle.tell_seconds())
	assert_float(first_commit).is_greater(_crab.cycle.commit_seconds)
	# The wedged claw anchors him through ordinary cuts.
	assert_bool(_crab.take_strike(Vector3.RIGHT * Duellist.CHOP.push, Duellist.CHOP.damage)).is_true()
	assert_bool(_crab.is_skidding()).is_false()
	assert_bool(_crab.take_strike(Vector3.RIGHT * Duellist.SLICE.push, Duellist.SLICE.damage)).is_true()


func test_cover_stops_a_committed_slam() -> void:
	await _start()
	await _make_it_fight()
	await _until(func() -> bool: return _crab.cycle.is_committed(), 300)
	assert_bool(_crab.cycle.is_committed()).is_true()
	var hearts: Hearts = (_player.get_node("Duellist") as Duellist).hearts
	var before: int = hearts.halves
	var middle: Vector3 = _crab.global_position.lerp(_player.global_position, 0.5)
	_beach.add_child(static_box(Vector3(2, 4, 0.1), middle))
	await _until(func() -> bool: return _crab.cycle.is_open(), 120)
	assert_bool(_crab.lunge_reaches(_player.global_position)).is_true()
	assert_bool(_crab.cycle.is_open()).is_true()
	assert_int(hearts.halves).is_equal(before)


func _start() -> void:
	_runner = scene_runner(BEACH)
	_beach = _runner.scene() as TestBeach
	_crab = _beach.crab
	_player = _beach.player
	# It looks straight ahead, so where it's facing is known.
	_crab.look_degrees = 0.0
	_player.global_position = FAR_AWAY
	await physics_ticks(_runner, 5)


func _stand(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	await physics_ticks(_runner, 12)


func _make_it_fight() -> void:
	await _stand(_crab.global_position + Vector3(0, 0.1, 4))
	await _until(func() -> bool: return _crab.mood == HungryCrab.Mood.FIGHTING, 200)
	assert_int(_crab.mood).is_equal(HungryCrab.Mood.FIGHTING)


func _until(done: Callable, most: int) -> void:
	for i: int in most:
		if done.call():
			return
		await physics_ticks(_runner, 1)
