extends GameTestSuite
## Where the running game's moves have got to, as the monitor remembers it.

var _moves: LiveMoves


func before_test() -> void:
	_moves = LiveMoves.new()


func test_a_move_that_ends_stays_at_its_end() -> void:
	_moves.take([_clip("push", 1.8, 2.0)])

	_moves.take([])

	assert_str(_moves.latest(["push"])).is_equal("push")
	assert_float(_moves.reached("push")).is_equal(2.0)


func test_a_move_stopped_part_way_stays_where_it_was() -> void:
	_moves.take([_clip("push", 0.6, 2.0)])

	_moves.take([])

	assert_float(_moves.reached("push")).is_equal(0.6)


func test_the_move_played_last_is_the_one_that_counts() -> void:
	_moves.take([_clip("push", 1.0, 2.0)])
	_moves.take([_clip("pull", 0.5, 3.0)])
	_moves.take([])

	assert_str(_moves.latest(["push", "pull"])).is_equal("pull")
	assert_str(_moves.latest(["push"])).is_equal("push")
	assert_str(_moves.latest(["pan"])).is_empty()


func test_stopping_the_game_forgets_them() -> void:
	_moves.take([_clip("push", 1.0, 2.0)])

	_moves.clear()

	assert_str(_moves.latest(["push"])).is_empty()


func _clip(name: String, at: float, length: float) -> Dictionary:
	return LinkMessages.clip(name, at, length)
