extends GameTestSuite
## Tests for what the throwing arm leaves in hand: the knife once the food has
## gone, and an empty slot when that's what you chose.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const LETTUCE: Item = preload("res://data/items/lettuce.tres")
const HERRING: Item = preload("res://data/items/herring.tres")

var _runner: GdUnitSceneRunner = null
var _thrower: Thrower = null
var _toolbar: Toolbar = null


func before_test() -> void:
	_runner = scene_runner(BEACH)
	_thrower = _runner.find_child("Thrower") as Thrower
	_toolbar = _thrower.player.toolbar
	_toolbar.restore({})
	_toolbar.set_tool(0, KNIFE)
	await physics_ticks(_runner, 5)


func test_an_empty_slot_between_full_ones_can_be_chosen_from_either_side() -> void:
	for item: Item in [TOMATO, HERRING, LETTUCE]:
		_toolbar.add(ItemInstance.new(item))
	_toolbar.take_item(2)

	_toolbar.select(1)
	await physics_ticks(_runner, 5)
	_toolbar.select_next()
	await physics_ticks(_runner, 5)
	assert_int(_toolbar.selected_index).is_equal(2)

	_toolbar.select(3)
	await physics_ticks(_runner, 5)
	_toolbar.select_previous()
	await physics_ticks(_runner, 5)
	assert_int(_toolbar.selected_index).is_equal(2)


func test_throwing_the_last_of_the_food_draws_the_knife() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await physics_ticks(_runner, 5)

	assert_object(_thrower.throw()).is_not_null()
	await physics_ticks(_runner, 5)

	assert_object(_toolbar.selected_tool()).is_same(KNIFE)


func test_a_tap_goes_shorter_than_a_full_hold() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()

	await _press()
	var tap: float = _distance()
	assert_float(_thrower.player.camera_rig.throw_shoulder).is_equal(0.0)
	_thrower.cancel()
	await _release()
	await _hold_to_full()

	assert_float(_distance()).is_greater(tap + 3.0)
	assert_float(_thrower.player.camera_rig.throw_shoulder).is_greater(0.5)


func test_full_power_stays_full_while_held() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()

	await _hold_to_full()
	var first: float = _distance()
	await physics_ticks(_runner, 90)

	assert_float(_thrower.power()).is_equal(1.0)
	assert_float(_distance()).is_equal_approx(first, 0.2)


func test_looking_up_or_down_moves_where_it_lands() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()
	var rig: CameraRig = _thrower.player.camera_rig
	rig.pitch = deg_to_rad(-18.0)
	await _hold_to_full()
	var level: float = _distance()

	rig.pitch = deg_to_rad(-60.0)
	var down: float = _distance()
	rig.pitch = deg_to_rad(40.0)
	var up: float = _highest()
	rig.pitch = deg_to_rad(-18.0)

	assert_float(down).is_less(2.5)
	assert_float(level).is_greater(down + 4.0)
	assert_float(up).is_greater(_highest() + 1.0)


func test_interact_puts_the_throw_away_and_keeps_the_food() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()
	await _hold_to_full()

	await press(_runner, "interact")
	await physics_ticks(_runner, 5)

	assert_bool(_thrower.is_aiming()).is_false()
	assert_str(String(_toolbar.top().item.id)).is_equal("herring")
	assert_bool(_thrower.player.is_dodging()).is_false()
	# Still holding Use: it takes a new press to aim again.
	await physics_ticks(_runner, 10)
	assert_bool(_thrower.is_aiming()).is_false()
	await _release()
	assert_str(String(_toolbar.top().item.id)).is_equal("herring")


func test_changing_slot_puts_the_throw_away() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	_toolbar.add(ItemInstance.new(TOMATO))
	await _stand_in_the_open()
	await _hold_to_full()

	_toolbar.select_previous()
	await physics_ticks(_runner, 5)

	assert_bool(_thrower.is_aiming()).is_false()


func test_a_heavy_thing_lands_shorter_than_a_medium_one() -> void:
	await _stand_in_the_open()
	_toolbar.add(ItemInstance.new(HERRING))
	await physics_ticks(_runner, 3)
	await _hold_to_full()
	var medium: float = _distance()
	_thrower.cancel()
	await _release()
	_toolbar.take_top()

	_toolbar.add(ItemInstance.new(load("res://data/items/firewood.tres") as Item))
	await physics_ticks(_runner, 3)
	await _hold_to_full()

	assert_float(_distance()).is_less(medium - 3.0)


func test_being_hit_or_taken_away_puts_the_throw_away() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()
	var player: Player3D = _thrower.player

	await _hold_to_full()
	player.knock_back(Vector3(1, 0, 0), 0.4)
	await physics_ticks(_runner, 3)
	assert_bool(_thrower.is_aiming()).is_false()
	await _release()
	await physics_ticks(_runner, 40)

	await _hold_to_full()
	var taken: int = player.take_controls()
	await physics_ticks(_runner, 3)
	assert_bool(_thrower.is_aiming()).is_false()
	player.give_back_controls(taken)
	assert_str(String(_toolbar.top().item.id)).is_equal("herring")


func test_the_mark_moves_smoothly_while_walking() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()
	await _hold_to_full()
	var last: Vector3 = _end()

	_runner.simulate_action_press("move_up")
	var most: float = 0.0
	for i: int in 40:
		await physics_ticks(_runner, 1)
		most = maxf(most, last.distance_to(_end()))
		last = _end()
	_runner.simulate_action_release("move_up")

	assert_float(most).is_less(0.5)


func test_a_wall_close_by_stops_the_arc_and_what_is_thrown() -> void:
	_toolbar.add(ItemInstance.new(load("res://data/items/firewood.tres") as Item))
	await _stand_in_the_open()
	_thrower.player.camera_rig.yaw = 0.0
	_runner.scene().add_child(static_box(Vector3(6, 6, 0.3), Vector3(300, 3, -0.8)))
	await _hold_to_full()
	assert_float(_end().z).is_greater(-0.8)

	var thrown: ThrownFood = _thrower.throw()
	await _release()
	await physics_ticks(_runner, 90)

	assert_float(thrown.global_position.z).is_greater(-0.8)


func test_locked_on_a_full_hold_comes_down_on_the_target() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await _stand_in_the_open()
	var mark: Node3D = Node3D.new()
	_runner.scene().add_child(mark)
	mark.global_position = Vector3(304, 0, -5)
	_thrower.player.lock_target = mark

	await _hold_to_full()

	assert_float((_end() - mark.global_position).slide(Vector3.UP).length()).is_less(0.6)
	# Walking round it doesn't push the throw off.
	_runner.simulate_action_press("move_left")
	await physics_ticks(_runner, 30)
	assert_float((_end() - mark.global_position).slide(Vector3.UP).length()).is_less(0.6)
	_runner.simulate_action_release("move_left")
	_thrower.player.lock_target = null


func test_every_throwable_item_has_a_weight_and_a_landing() -> void:
	for file: String in DirAccess.get_files_at("res://data/items"):
		var item: Item = load("res://data/items/" + file.trim_suffix(".remap")) as Item
		if item == null or not item.throwable or item.is_vessel():
			continue
		assert_int(item.throw_weight).override_failure_message(
				"%s has no throw weight" % file).is_not_equal(Item.ThrowWeight.UNSET)
		assert_int(item.landing).override_failure_message(
				"%s has no landing" % file).is_not_equal(Item.Landing.UNSET)


# Clear of the beach's things, on a flat floor of its own.
func _stand_in_the_open() -> void:
	var floor_box: StaticBody3D = static_box(Vector3(80, 1, 80), Vector3(300, -0.5, 0))
	_runner.scene().add_child(floor_box)
	place_player_3d(_runner, Vector3(300, 0.1, 0))
	await physics_ticks(_runner, 20)


func _press() -> void:
	_runner.simulate_action_press("use_tool")
	await physics_ticks(_runner, 2)


func _release() -> void:
	_runner.simulate_action_release("use_tool")
	await physics_ticks(_runner, 3)


func _hold_to_full() -> void:
	await _press()
	for i: int in 200:
		if _thrower.power() >= 1.0:
			break
		await physics_ticks(_runner, 1)


func _end() -> Vector3:
	var arc: PackedVector3Array = _thrower.arc()
	return arc[arc.size() - 1]


func _distance() -> float:
	return (_end() - _thrower.player.global_position).slide(Vector3.UP).length()


func _highest() -> float:
	var highest: float = 0.0
	for point: Vector3 in _thrower.arc():
		highest = maxf(highest, point.y)
	return highest
