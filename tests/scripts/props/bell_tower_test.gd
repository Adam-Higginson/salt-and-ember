extends GameTestSuite
## Tests for BellTower (#301): the bells #297 rings at sundown and #229 rings
## at the break.


func test_a_ring_strikes_each_time_and_says_when_its_done() -> void:
	var tower: BellTower = _new_tower()
	var struck: Array[int] = []
	tower.struck.connect(func(index: int) -> void: struck.append(index))

	tower.ring(3, 0.02)
	assert_bool(tower.is_ringing()).is_true()
	var told: Array[int] = [0]
	tower.rang.connect(func(count: int) -> void: told[0] = count)
	await tower.rang

	assert_int(told[0]).is_equal(3)
	assert_array(struck).contains_exactly([0, 1, 2])
	assert_bool(tower.is_ringing()).is_false()


func test_a_second_ring_cannot_start_over_the_first() -> void:
	var tower: BellTower = _new_tower()
	var struck: Array[int] = [0]
	tower.struck.connect(func(_index: int) -> void: struck[0] += 1)

	tower.ring(2, 0.02)
	tower.ring(5, 0.02)
	await tower.rang

	assert_int(struck[0]).is_equal(2)


func test_the_alarm_is_many_quick_strikes() -> void:
	var tower: BellTower = _new_tower()
	tower.alarm_gap = 0.01
	tower.alarm_count = 6

	var told: Array[int] = [0]
	tower.rang.connect(func(count: int) -> void: told[0] = count)

	tower.ring_alarm()
	await tower.rang

	assert_int(told[0]).is_equal(6)


func test_it_can_be_found_by_its_group() -> void:
	var tower: BellTower = _new_tower()

	assert_object(get_tree().get_first_node_in_group(BellTower.GROUP)).is_same(tower)


func test_it_has_two_bells() -> void:
	assert_int(_new_tower().bell_count()).is_equal(2)


func _new_tower() -> BellTower:
	var scene: PackedScene = load("res://scenes/props/home/bell_tower.tscn") as PackedScene
	var tower: BellTower = scene.instantiate() as BellTower
	add_child(tower)
	auto_free(tower)
	return tower
