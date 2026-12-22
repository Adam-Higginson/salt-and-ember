extends GameTestSuite
## The fright when the door goes: a turn a body can make, and mugs that stay on
## the table.

const Startle = preload("res://scripts/night/night_startle.gd")
const TABLE: float = 0.75


func test_the_head_leads_and_the_hips_come_last() -> void:
	for i: int in 30:
		var t: float = i * 0.05
		var head: float = Startle.reached(t, Startle.HEAD)
		var chest: float = Startle.reached(t, Startle.CHEST)
		assert_float(head).is_greater_equal(chest)
		assert_float(chest).is_greater_equal(Startle.reached(t, Startle.HIPS))


func test_nobody_turns_further_than_a_neck_or_a_waist_can() -> void:
	assert_float(Startle.HEAD_TURN).is_less_equal(75.0)
	assert_float(Startle.CHEST_TURN).is_less_equal(40.0)


func test_a_dropped_mug_never_goes_through_the_table() -> void:
	var from: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, TABLE + 0.1, -0.3))
	var to: Vector3 = Vector3(0.1, TABLE + Startle.GIRTH, 0)
	for i: int in 200:
		var now: Transform3D = Startle.tumble(i * 0.02, from, to, 0.4)
		assert_float(now.origin.y).is_greater_equal(TABLE)
	var rests: Transform3D = Startle.tumble(9.0, from, to, 0.4)
	assert_vector(rests.origin).is_equal_approx(to, Vector3.ONE * 0.001)
	assert_float(absf(rests.basis.y.y)).is_less(0.01)
