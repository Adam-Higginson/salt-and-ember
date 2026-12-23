extends GameTestSuite
## Tests that nobody gets stuck on the hook line (#873): however a ride ends,
## the player has their controls back and the hook goes home for another go.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const TOP: Vector3 = Vector3(-12, 6.1, 9.4)

var _runner: GdUnitSceneRunner = null
var _line: HookLine = null
var _player: Player3D = null


func test_riding_to_the_end_sets_you_down_and_the_hook_comes_back() -> void:
	await _start()

	assert_bool(_line.ride(_player)).is_true()
	assert_bool(_line.ride(_player)).is_false()
	await _until_free(900)

	_is_free()
	await physics_ticks(_runner, 420)
	assert_bool(_player.is_on_floor()).is_true()
	assert_int(_line.state).is_equal(HookLine.State.READY)
	assert_float(_player.global_position.distance_to(_line.point(1.0))).is_less(8.0)


func test_letting_go_part_way_keeps_your_speed_and_your_controls() -> void:
	await _start()
	_line.ride(_player)
	await physics_ticks(_runner, 60)
	var at: Vector3 = _player.global_position

	_line.release()
	_is_free()
	await physics_ticks(_runner, 15)

	assert_float((_player.global_position - at).slide(Vector3.UP).length()).is_greater(1.0)
	await physics_ticks(_runner, 240)
	assert_bool(_player.is_on_floor()).is_true()


func test_being_moved_off_the_line_frees_you() -> void:
	await _start()
	_line.ride(_player)
	await physics_ticks(_runner, 40)

	# As a defeat does, back to the landing.
	_player.global_position = Vector3(3, 0.2, 17)
	await physics_ticks(_runner, 3)

	_is_free()
	assert_float(_player.global_position.distance_to(Vector3(3, 0.2, 17))).is_less(1.0)


func test_a_conversation_on_the_way_down_keeps_the_controls() -> void:
	await _start()
	_line.ride(_player)
	await physics_ticks(_runner, 10)

	_player.controls_enabled = false
	await physics_ticks(_runner, 5)

	assert_bool(_line.is_ridden()).is_false()
	assert_bool(_player.controls_enabled).is_false()
	assert_bool(_player.is_physics_processing()).is_true()


func test_food_sent_down_leaves_the_hook_free_again() -> void:
	await _start()
	var fish: ItemInstance = ItemInstance.new(TestBeach.HERRING)

	assert_bool(_line.hang(fish)).is_true()
	assert_bool(_line.ride(_player)).is_false()
	assert_bool(_line.send()).is_true()
	var ticks: int = 0
	while _line.state != HookLine.State.READY and ticks < 1800:
		await physics_ticks(_runner, 10)
		ticks += 10

	assert_object(_line.hung).is_null()
	assert_bool(_line.ride(_player)).is_true()


func _start() -> void:
	_runner = scene_runner(BEACH)
	_line = _runner.scene().get_node("HookLine") as HookLine
	_player = place_player_3d(_runner, TOP)
	await physics_ticks(_runner, 5)


func _until_free(most: int) -> void:
	var ticks: int = 0
	while _line.is_ridden() and ticks < most:
		await physics_ticks(_runner, 5)
		ticks += 5


func _is_free() -> void:
	assert_bool(_line.is_ridden()).is_false()
	assert_bool(_player.controls_enabled).is_true()
	assert_bool(_player.is_physics_processing()).is_true()
