extends GameTestSuite
## The promise on the way home to bed (#807): asked once, only on the way to
## bed, and it always gives the controls back.

const PROMISE: StringName = &"home_little_promise"

var _runner: GdUnitSceneRunner
var _waters: HomeWaters


func before_test() -> void:
	Game.dialogue.reset()
	_waters = (load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene) \
			.instantiate() as HomeWaters
	_waters.title.enabled = true
	_waters.title.settle_seconds = 0.1
	_waters.title.pullback_seconds = 0.4
	_waters.title.lettering_fade = 0.05
	var walk: HomeWalk = _waters.get_node(^"Walk") as HomeWalk
	walk.hold_seconds = 0.5
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	auto_free(_waters)
	_runner = scene_runner(_waters)
	hold_islanders_still(_waters)
	await physics_ticks(_runner, 2)
	_waters.title.press()
	_waters.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	Input.action_release(&"interact")
	Game.dialogue.reset()


# A voyage loaded as the news ended leaves them on the quay with nobody to walk them (#1060).
func test_clem_sets_off_from_the_quay_by_themself() -> void:
	var twin: Crewmate = _waters.get_node(^"Islanders/Twin") as Crewmate
	twin.set_present(true)
	twin.global_position = preload("res://scripts/intro/quay_gathering.gd").TWIN
	Game.dialogue.set_flag(&"home_bedtime")
	await physics_ticks(_runner, 10)
	assert_bool((twin.get_node(^"Walker") as GroundWalker).is_walking).is_true()


func test_nothing_is_asked_before_the_twins_are_sent_to_bed() -> void:
	_come_near()
	await physics_ticks(_runner, 30)
	assert_bool(_player().controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(PROMISE)).is_false()


func test_the_promise_is_made_once_and_gives_the_controls_back() -> void:
	Game.dialogue.set_flag(&"home_bedtime")
	await physics_ticks(_runner, 5)
	_come_near()
	await physics_ticks(_runner, 30)
	assert_bool(_player().controls_enabled).is_false()
	for i: int in 400:
		if _player().controls_enabled:
			break
		_runner.simulate_action_press("interact")
		await physics_ticks(_runner, 4)
		_runner.simulate_action_release("interact")
		await physics_ticks(_runner, 8)
	assert_bool(Game.dialogue.is_set(PROMISE)).is_true()
	assert_bool(_player().controls_enabled).is_true()
	_come_near()
	await physics_ticks(_runner, 30)
	assert_bool(_player().controls_enabled).is_true()


func _come_near() -> void:
	var spot: Node3D = _waters.get_node(^"TwinsPromise") as Node3D
	place_player_3d(_runner, spot.to_global(Vector3(1.6, 0.1, 0.4)))


func _player() -> Player3D:
	return (_waters.get_node(^"Walk") as HomeWalk).player
