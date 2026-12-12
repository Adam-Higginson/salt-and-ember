extends GameTestSuite
## The one knock down the chain (#440), on the home island: once, the first
## time you put your hand on it, if you're still there to hear it.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: Node3D = null
var _walk: HomeWalk = null
var _chain: SummitChain = null
var _knock: ChainKnock = null
var _knocks: int = 0


func before_test() -> void:
	Game.dialogue.reset()
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_chain = root.get_node(^"Errand/SummitChain") as SummitChain
	_knock = _chain.get_node(^"ChainKnock") as ChainKnock
	_knocks = 0
	_knock.knocked.connect(func() -> void: _knocks += 1)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	Game.dialogue.reset()


# Puts your hand on the chain from right beside it, with a short wait.
func _touch() -> void:
	_knock.delay = 0.2
	_knock.answer_delay = 0.2
	place_player_3d(_runner, _chain.global_position + Vector3(1.0, 0.0, 0.0))
	_chain.touch(_walk.player)


func test_the_chain_knocks_once_after_your_first_touch() -> void:
	_touch()
	assert_int(_knocks).is_equal(0)
	assert_bool(await wait_for_signal(_knock.heard, 2.0)).is_true()
	assert_int(_knocks).is_equal(1)
	assert_bool(Game.dialogue.is_set(ChainKnock.FLAG)).is_true()
	# The hum carries on, and another touch brings no second knock.
	assert_bool(_chain.is_humming).is_true()
	_chain.touch(_walk.player)
	await physics_ticks(_runner, 60)
	assert_int(_knocks).is_equal(1)


func test_walk_off_first_and_it_waits_for_next_time() -> void:
	_touch()
	place_player_3d(_runner, _chain.global_position + Vector3(20.0, 0.0, 0.0))
	await physics_ticks(_runner, 60)
	assert_int(_knocks).is_equal(0)
	assert_bool(Game.dialogue.is_set(ChainKnock.FLAG)).is_false()
	_touch()
	assert_bool(await wait_for_signal(_knock.heard, 2.0)).is_true()
	assert_int(_knocks).is_equal(1)


func test_a_restored_evening_does_not_knock_again() -> void:
	Game.dialogue.set_flag(ChainKnock.FLAG)
	_touch()
	await physics_ticks(_runner, 60)
	assert_int(_knocks).is_equal(0)


func test_the_tap_falls_between_two_of_the_hums_rumbles() -> void:
	var hum: ChainHum = _chain.get_node(^"Hum") as ChainHum
	# The scene's own delay: the other tests shorten it.
	var into_throb: float = fmod(_knock.delay, hum.pulse_seconds)
	assert_float(into_throb).is_greater(hum.pulse_seconds * 0.6)
	assert_float(into_throb + _knock.tap_seconds).is_less(hum.pulse_seconds)


func test_the_lantern_waves_the_knock_away() -> void:
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	spirit.visible = true
	_knock.heard.emit()
	assert_str(spirit.saying()).is_equal("Only the sea. Having a tug.")


func test_the_first_touch_always_gets_the_first_touch_words() -> void:
	var picker: RemarkPicker = RemarkPicker.new()
	var lines: Array[Remark] = DialogueLibrary.remarks(&"home_errand")
	var places: Dictionary[StringName, Vector3] = {&"lantern": Vector3.ZERO}
	var state: DialogueState = DialogueState.new()
	for _try: int in 30:
		assert_str(picker.pick(lines, places, state, 0.0, &"hum").key).contains("hum_1")
	state.set_flag(&"home_chain")
	for _try: int in 30:
		assert_str(picker.pick(lines, places, state, 0.0, &"hum").key).contains("hum_2")
