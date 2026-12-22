extends GameTestSuite
## The storm night always ends with the player at the oars, and the promise is
## made exactly once on the way.

const SCENE_FILE: String = "res://scenes/prototype/intro/home_waters.tscn"
const Night = preload("res://scripts/night/night.gd")
const Notes = preload("res://scripts/reading/voyage_notes.gd")

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _walk: HomeWalk
var _night: Night


func after_test() -> void:
	Input.action_release(&"interact")
	Game.dialogue.reset()


func _ashore(emergency: bool) -> void:
	Game.dialogue.reset()
	_world = (load(SCENE_FILE) as PackedScene).instantiate() as HomeWaters
	_world.emergency_crossing = emergency
	_world.title.enabled = true
	_world.title.settle_seconds = 0.1
	_world.title.pullback_seconds = 0.4
	_world.title.lettering_fade = 0.05
	_walk = _world.get_node(^"Walk") as HomeWalk
	_walk.hold_seconds = 0.5
	_walk.view_talk = &""
	_walk.hand_over_seconds = 0.3
	_walk.boarding_seconds = 0.2
	auto_free(_world)
	_runner = scene_runner(_world)
	hold_islanders_still(_world)
	_night = _world.get_node(^"Night") as Night
	await physics_ticks(_runner, 2)
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func test_the_promise_ends_with_you_rowing_into_the_storm() -> void:
	await _ashore(false)
	var parted: Array[int] = []
	_night.goodbye.parted.connect(func() -> void: parted.append(1))
	_night._end()
	assert_bool(_walk.player.controls_enabled).is_false()
	assert_bool(Game.dialogue.is_set(&"home_promise")).is_false()
	for i: int in 4800:
		if _walk.phase == HomeWalk.Phase.ROWING:
			break
		if i % 12 == 0:
			_runner.simulate_action_press("interact")
		elif i % 12 == 6:
			_runner.simulate_action_release("interact")
		await physics_ticks(_runner, 1)
	assert_int(_walk.phase).is_equal(HomeWalk.Phase.ROWING)
	assert_array(parted).contains_exactly([1])
	assert_bool(Game.dialogue.is_set(&"home_promise")).is_true()
	assert_bool(Notes.has_unread(Game.dialogue)).is_true()
	assert_bool(_world.emergency_crossing).is_true()
	assert_bool(_world.boat.controls_enabled).is_true()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(_walk.rowing_camera)
	# Clem isn't aboard: she's gone back for Nell.
	assert_bool((_world.get_node(^"Islanders/Twin") as Crewmate).is_present()).is_true()


func test_the_boat_waits_for_the_night_when_the_storm_comes_next() -> void:
	await _ashore(true)
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs",
			&"home_chain", &"home_bells", &"home_stew"] as Array[StringName]:
		Game.dialogue.set_flag(flag)
	assert_array(_walk.missing()).contains_exactly([&"sleep"])
	assert_bool(_walk.board()).is_false()
	Game.dialogue.set_flag(&"home_twins_asleep")
	assert_array(_walk.missing()).is_empty()
