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


func test_a_struck_bell_swings_and_comes_to_rest() -> void:
	var tower: BellTower = _new_tower()
	tower.swing_drag = 6.0
	var bell: Node3D = tower.get_node(^"Bells").get_child(0) as Node3D
	var sounded: Array[int] = []
	tower.sounded.connect(func(which: int) -> void: sounded.append(which))

	tower.strike(0)
	for i: int in 5:
		tower._process(0.02)
	assert_float(absf(bell.rotation.x)).is_greater(0.0)
	for i: int in 400:
		tower._process(0.02)

	assert_float(bell.rotation.x).is_equal(0.0)
	assert_array(sounded).contains_exactly([0])


func test_the_first_strike_puts_up_some_gulls_and_the_next_the_rest() -> void:
	var tower: BellTower = _new_tower()
	var flock: BelfryGulls = tower.get_node(^"Gulls") as BelfryGulls
	flock.slowest = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	var all: int = flock.gulls.size()
	assert_int(flock.perched_count()).is_equal(all)

	tower.strike(0)
	await get_tree().create_timer(0.1).timeout
	assert_int(flock.perched_count()).is_between(1, all - 1)
	tower.strike(1)
	await get_tree().create_timer(0.1).timeout

	assert_int(flock.perched_count()).is_equal(0)


# Whoever has the rope says when each pull starts. The rope comes down with them, and the bell
# sounds at the end of it.
func test_with_a_beat_the_bell_swings_out_with_the_pull_and_then_sounds() -> void:
	var tower: BellTower = _new_tower()
	tower.swing_seconds = 0.4
	var hands: Node = auto_free(Node.new())
	add_child(hands)
	hands.add_user_signal(&"pulled")
	var line: Node3D = tower.get_node(^"Rope") as Node3D
	var heard: Array[int] = []
	var low: Array[float] = []
	tower.struck.connect(func(index: int) -> void:
		heard.append(index)
		low.append(line.position.y))
	tower.ring(2, -1.0, func() -> void: await Signal(hands, &"pulled"))
	await await_millis(100)
	assert_array(heard).is_empty()
	assert_float(line.position.y).is_equal(0.0)
	hands.emit_signal(&"pulled")
	assert_array(heard).is_empty()
	await await_millis(300)
	assert_array(heard).contains_exactly([0])
	assert_float(low[0]).is_less(-0.05)
	assert_bool(tower.is_ringing()).is_true()
	hands.emit_signal(&"pulled")
	await await_millis(300)
	assert_array(heard).contains_exactly([0, 1])
	assert_bool(tower.is_ringing()).is_false()
