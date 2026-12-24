extends GameTestSuite
## Somebody else's footsteps: a step is the weight going over to the other foot.


func test_the_lower_foot_takes_the_weight() -> void:
	assert_int(Footfalls.weight_on(0, 0.2)).is_equal(1)
	assert_int(Footfalls.weight_on(1, -0.2)).is_equal(-1)


func test_feet_level_with_each_other_make_no_new_step() -> void:
	assert_int(Footfalls.weight_on(-1, Footfalls.LIFT * 0.5)).is_equal(-1)
	assert_int(Footfalls.weight_on(1, -Footfalls.LIFT * 0.5)).is_equal(1)
