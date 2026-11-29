extends GameTestSuite
## [GroundFinish]: the finishing passes the island's build tool runs over the
## grid of heights (#316).

const SIZE: int = 24


func test_a_spike_is_cut_down_to_the_ground_round_it() -> void:
	var grid: PackedFloat32Array = _flat(2.0)
	_put(grid, 12, 12, 9.0)
	_put(grid, 13, 12, 7.0)
	var cut: PackedFloat32Array = GroundFinish.opened(grid, SIZE, SIZE, 3)
	assert_float(_read(cut, 12, 12)).is_equal_approx(2.0, 0.001)
	assert_float(_read(cut, 13, 12)).is_equal_approx(2.0, 0.001)


func test_an_even_slope_comes_through_unchanged() -> void:
	var grid: PackedFloat32Array = _flat(0.0)
	for j: int in SIZE:
		for i: int in SIZE:
			_put(grid, i, j, i * 0.4 + j * 0.1)
	var cut: PackedFloat32Array = GroundFinish.opened(grid, SIZE, SIZE, 3)
	# Away from the grid's edge, where the window is cut short.
	for j: int in range(4, SIZE - 4):
		for i: int in range(4, SIZE - 4):
			assert_float(_read(cut, i, j)).is_equal_approx(_read(grid, i, j), 0.001)


func test_a_broad_step_keeps_its_edge() -> void:
	var grid: PackedFloat32Array = _flat(0.0)
	for j: int in SIZE:
		for i: int in range(12, SIZE):
			_put(grid, i, j, 5.0)
	var cut: PackedFloat32Array = GroundFinish.opened(grid, SIZE, SIZE, 3)
	assert_float(_read(cut, 11, 12)).is_equal_approx(0.0, 0.001)
	assert_float(_read(cut, 12, 12)).is_equal_approx(5.0, 0.001)


func test_nothing_is_ever_raised() -> void:
	var grid: PackedFloat32Array = _flat(3.0)
	_put(grid, 5, 5, -4.0)
	_put(grid, 15, 9, 8.0)
	var cut: PackedFloat32Array = GroundFinish.opened(grid, SIZE, SIZE, 2)
	for i: int in grid.size():
		assert_bool(cut[i] <= grid[i] + 0.001).is_true()


func test_cutting_follows_the_weights_and_stops_at_the_floor() -> void:
	var grid: PackedFloat32Array = _flat(2.0)
	_put(grid, 6, 6, 10.0)
	_put(grid, 12, 12, 10.0)
	_put(grid, 18, 18, 10.0)
	var cut: PackedFloat32Array = GroundFinish.opened(grid, SIZE, SIZE, 3)
	var weights: PackedFloat32Array = _flat(1.0)
	_put(weights, 12, 12, 0.5)
	_put(weights, 18, 18, 0.0)
	var floors: PackedFloat32Array = _flat(-INF)
	_put(floors, 6, 6, 4.0)
	var out: PackedFloat32Array = GroundFinish.cut_down(grid, cut, weights, floors)
	# Held at its floor, half cut, and left alone.
	assert_float(_read(out, 6, 6)).is_equal_approx(4.0, 0.001)
	assert_float(_read(out, 12, 12)).is_equal_approx(6.0, 0.001)
	assert_float(_read(out, 18, 18)).is_equal_approx(10.0, 0.001)


func _flat(value: float) -> PackedFloat32Array:
	var grid: PackedFloat32Array = PackedFloat32Array()
	grid.resize(SIZE * SIZE)
	grid.fill(value)
	return grid


func _put(grid: PackedFloat32Array, i: int, j: int, value: float) -> void:
	grid[j * SIZE + i] = value


func _read(grid: PackedFloat32Array, i: int, j: int) -> float:
	return grid[j * SIZE + i]
