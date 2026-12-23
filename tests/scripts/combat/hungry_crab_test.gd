extends GameTestSuite
## Tests for the test beach's crab and the knife beside its bait (#873).

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"

var _runner: GdUnitSceneRunner = null
var _crab: HungryCrab = null
var _player: Player3D = null


func test_bait_buys_one_good_hit_and_no_more() -> void:
	await _start()
	_lay_fish(_crab.global_position + Vector3(0, 0, 1))
	await physics_ticks(_runner, 60)
	assert_bool(_crab.is_eating()).is_true()

	assert_bool(_crab.take_strike(Vector3.ZERO, 10)).is_true()

	assert_int(_crab.cycle.damage_taken).is_equal(10 * Crab.CRITICAL_FACTOR)
	assert_bool(_crab.is_eating()).is_false()
	assert_bool(_crab.take_strike(Vector3.ZERO, 10)).is_false()


func test_once_hit_at_a_meal_it_is_wary_of_food() -> void:
	await _start()
	_lay_fish(_crab.global_position + Vector3(0, 0, 1))
	await physics_ticks(_runner, 60)
	_crab.take_strike(Vector3.ZERO, 10)

	await physics_ticks(_runner, 120)

	assert_bool(_crab.is_eating()).is_false()


func test_a_killing_hit_at_a_meal_leaves_it_dead() -> void:
	await _start()
	_lay_fish(_crab.global_position + Vector3(0, 0, 1))
	await physics_ticks(_runner, 60)

	_crab.take_strike(Vector3.ZERO, _crab.cycle.health)

	assert_bool(_crab.is_dead()).is_true()


func test_the_knife_cuts_beside_a_fish_on_the_sand() -> void:
	await _start()
	_crab.process_mode = Node.PROCESS_MODE_DISABLED
	_player = place_player_3d(_runner, Vector3(20, 0.1, 15))
	_lay_fish(Vector3(20, 0, 14.5))
	await physics_ticks(_runner, 10)
	var detector: InteractionDetector3D = \
			_player.get_node("InteractionDetector") as InteractionDetector3D
	assert_object(detector.focused).is_not_null()

	await press(_runner, "use_tool")

	assert_bool(duellist_of(_player).is_striking()).is_true()


func test_the_knife_is_back_in_hand_once_the_food_has_gone() -> void:
	await _start()
	_player.toolbar.add(ItemInstance.new(TestBeach.HERRING))
	await physics_ticks(_runner, 3)
	assert_bool(duellist_of(_player).is_knife_out()).is_false()

	_player.toolbar.take_top()
	await physics_ticks(_runner, 3)

	assert_bool(duellist_of(_player).is_knife_out()).is_true()


func _start() -> void:
	_runner = scene_runner(BEACH)
	_crab = _runner.scene().get_node("Crab") as HungryCrab
	_player = _runner.find_child("Player") as Player3D
	await physics_ticks(_runner, 5)


func _lay_fish(at: Vector3) -> void:
	Smell.lay(_runner.scene(), at, ItemInstance.new(TestBeach.HERRING))
