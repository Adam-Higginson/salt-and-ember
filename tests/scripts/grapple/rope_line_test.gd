extends GameTestSuite
## Tests that a rope is where it says it is (#873): riders hang from it, so it must
## stay tied at both ends, move with the wind and never run away.

const FROM: Vector3 = Vector3(0, 8, 0)
const TO: Vector3 = Vector3(20, 4, 0)


func after_test() -> void:
	WindModel.reset_shared()


func test_its_ends_stay_tied_and_its_middle_sways() -> void:
	var rope: RopeLine = _rope()
	var least: Vector3 = Vector3.INF
	var most: Vector3 = -Vector3.INF
	for i: int in 400:
		WindModel.shared.advance(0.1)
		assert_vector(rope.point(0.0)).is_equal_approx(FROM, Vector3.ONE * 0.001)
		assert_vector(rope.point(1.0)).is_equal_approx(TO, Vector3.ONE * 0.001)
		least = least.min(rope.point(0.5))
		most = most.max(rope.point(0.5))

	assert_float(least.distance_to(most)).is_between(0.1, 2.0)
	assert_float(most.y).is_less(FROM.lerp(TO, 0.5).y)


func test_a_stronger_wind_leans_it_further() -> void:
	var rope: RopeLine = _rope()

	assert_float(_lean(rope, 0.0)).is_equal_approx(0.0, 0.001)
	assert_float(_lean(rope, 2.0)).is_greater(_lean(rope, 0.7))


func test_a_weight_pulls_it_down_most_where_it_hangs() -> void:
	var rope: RopeLine = _rope()
	var before: float = rope.point(0.3).y
	rope.dip_at = 0.3
	rope.dip = 0.5

	assert_float(rope.point(0.3).y).is_equal_approx(before - 0.5, 0.001)
	assert_vector(rope.point(1.0)).is_equal_approx(TO, Vector3.ONE * 0.001)


# How far the middle leans on average at a wind of [param strength].
func _lean(rope: RopeLine, strength: float) -> float:
	WindModel.reset_shared()
	WindModel.shared.set_target(strength, 0.0)
	var total: float = 0.0
	for i: int in 400:
		WindModel.shared.advance(0.1)
		total += (rope.point(0.5) - FROM.lerp(TO, 0.5)).slide(Vector3.UP).length()
	return total / 400.0


func _rope() -> RopeLine:
	var rope: RopeLine = RopeLine.new()
	auto_free(rope)
	rope.lay(FROM, TO, 1.0, 1.0)
	return rope
