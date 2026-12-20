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
var _errand: HomeErrand = null
var _tower: BellTower = null
var _voice: Speaker = null
# What the lantern has finished saying.
var _said: Array[String] = []


func before_test() -> void:
	Game.dialogue.reset()
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(root)
	# On foot, or the lantern's voice stands still.
	root.begin_at_opening(true)
	_runner = scene_runner(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_chain = root.get_node(^"Errand/SummitChain") as SummitChain
	_knock = _chain.get_node(^"ChainKnock") as ChainKnock
	_knocks = 0
	_knock.knocked.connect(func() -> void: _knocks += 1)
	await physics_ticks(_runner, 30)
	_errand = root.get_node(^"Errand") as HomeErrand
	_errand.bells_delay = 0.1
	_tower = root.get_tree().get_first_node_in_group(HomeErrand.BELL_TOWER_GROUP) as BellTower
	_tower.peal_gap = 0.05
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	spirit.visible = true
	_voice = spirit.get_node(^"Voice") as Speaker
	_voice.hush()
	_voice.base_seconds = 0.2
	_voice.seconds_per_letter = 0.0
	_voice.pause_seconds = 0.0
	_said = []
	_voice.said.connect(func(line: String) -> void: _said.append(line))


func after_test() -> void:
	Game.dialogue.reset()


# Puts your hand on the chain from right beside it, with a short wait.
func _touch() -> void:
	_knock.delay = 0.2
	_knock.answer_delay = 0.2
	_knock.earliest = 0.2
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


func test_walk_off_and_it_still_sounds() -> void:
	_touch()
	# A hand that would have stayed much longer.
	_knock.delay = 30.0
	place_player_3d(_runner, _chain.global_position + Vector3(20.0, 0.0, 0.0))
	await physics_ticks(_runner, 60)
	assert_int(_knocks).is_equal(1)
	assert_bool(Game.dialogue.is_set(ChainKnock.FLAG)).is_true()
	# And the answer follows the knock, not the time it would have come.
	assert_bool(_knock.is_pending()).is_false()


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


# --- The bells wait (#494) --------------------------------------------------

# Everything but the chain done, so touching it makes the bells due.
func _leave_the_chain_to_last() -> void:
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs"]:
		Game.dialogue.set_flag(flag)


func test_the_bells_wait_for_the_knock_and_its_answer() -> void:
	_leave_the_chain_to_last()
	var answered_first: Array[bool] = [false]
	_tower.struck.connect(func(strike: int) -> void:
		if strike == 0:
			answered_first[0] = "Only the sea. Having a tug." in _said)
	_touch()
	_knock.delay = 1.0
	assert_bool(await wait_for_signal(_errand.bells_rang, 8.0)).is_true()
	assert_int(_knocks).is_equal(1)
	assert_bool(answered_first[0]).is_true()


func test_walking_off_at_once_still_rings_the_bells() -> void:
	_leave_the_chain_to_last()
	_touch()
	_knock.delay = 30.0
	place_player_3d(_runner, _chain.global_position + Vector3(20.0, 0.0, 0.0))
	var from: int = Engine.get_physics_frames()
	assert_bool(await wait_for_signal(_errand.bells_rang, 30.0)).is_true()
	assert_int(_knocks).is_equal(1)
	# Well short of the longest they'd wait: the answer let them go.
	assert_int(Engine.get_physics_frames() - from).is_less(
			roundi(_errand.knock_wait_limit * 0.5) * Engine.physics_ticks_per_second)


func test_the_bells_ring_even_if_the_knock_never_does() -> void:
	_leave_the_chain_to_last()
	_errand.knock_wait_limit = 0.5
	_touch()
	_knock.delay = 100.0
	assert_bool(await wait_for_signal(_errand.bells_rang, 4.0)).is_true()
	assert_int(_knocks).is_equal(0)


func test_the_round_is_not_marked_until_the_peal_is_over() -> void:
	_tower.peal_gap = 0.4
	# Shorter than the peal: guessing from it would mark the bells early.
	_errand.strike_gap = 0.05
	_errand.ring_bells()
	await physics_ticks(_runner, 40)
	assert_bool(_tower.is_ringing()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()
	assert_bool(await wait_for_signal(_errand.bells_rang, 3.0)).is_true()
	assert_bool(_tower.is_ringing()).is_false()


func test_a_tower_that_never_finishes_still_marks_the_bells() -> void:
	_tower.peal_gap = 0.1
	# Stuck mid-peal: it takes no new ring, and never says it's done.
	_tower.set(&"_ringing", true)
	_errand.ring_bells()
	assert_bool(await wait_for_signal(_errand.bells_rang, 10.0)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_true()
