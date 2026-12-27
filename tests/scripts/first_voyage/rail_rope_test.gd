extends GameTestSuite

const RailRope = preload("res://scripts/first_voyage/rail_rope.gd")


func test_pinned_rope_yields_and_settles_after_contact() -> void:
	var person := Node3D.new()
	add_child(person)
	var rope := RailRope.new()
	add_child(rope)
	rope.set_physics_process(false)
	rope.hang(Vector3.UP, Vector3(1.6, 1, 0), person)
	var end: Vector3 = rope._points[-1]
	person.position = Vector3(0.8, 0, -0.34)
	for i: int in 30:
		rope._physics_process(1.0 / 60.0)
	var displaced: float = rope._points[8].z
	assert_float(displaced).is_greater(0.1)
	person.position.z = -2
	for i: int in 180:
		rope._physics_process(1.0 / 60.0)
	assert_float(absf(rope._points[8].z)).is_less(displaced * 0.5)
	assert_float(rope._points[8].y).is_less(0.0)
	assert_vector(rope._points[0]).is_equal(Vector3.ZERO)
	assert_vector(rope._points[-1]).is_equal(end)
	rope.free()
	person.free()
