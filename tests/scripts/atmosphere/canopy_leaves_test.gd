extends GameTestSuite
## Wind acts on a falling leaf only while it is in the air.


func test_the_wind_stops_moving_a_leaf_on_landing_even_mid_step() -> void:
	var leaf: CanopyLeaves.Fall = CanopyLeaves.Fall.new()
	leaf.duration = 1.0
	leaf.advance(0.5, Vector3.RIGHT)
	leaf.advance(0.75, Vector3.FORWARD)
	var landed: Vector3 = (Vector3.RIGHT + Vector3.FORWARD) * 0.5
	assert_vector(leaf.drift).is_equal(landed)
	leaf.advance(0.5, Vector3.LEFT)
	assert_vector(leaf.drift).is_equal(landed)


func test_a_new_leaf_starts_at_the_tree_instead_of_inheriting_the_last_gust() -> void:
	var leaf: CanopyLeaves.Fall = CanopyLeaves.Fall.new()
	leaf.duration = 1.0
	leaf.advance(1.0, Vector3.BACK)
	for i: int in 100:
		if leaf.age < leaf.duration:
			break
		leaf.advance(0.25, Vector3.ZERO)
	assert_vector(leaf.drift).is_equal(Vector3.ZERO)
