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


func test_sloping_span_keeps_both_ends_pinned_when_brushed_then_revisited() -> void:
	var child := Node3D.new()
	add_child(child)
	var rope := RailRope.new()
	add_child(rope)
	rope.set_physics_process(false)
	var end := Vector3(0, 0.74, 1.4)
	rope.hang(Vector3.UP, Vector3.UP + end, child)
	child.position = Vector3(-0.52, 0.37, 0.7)
	var middle: int = RailRope.LINKS >> 1
	for tick: int in 30:
		rope._physics_process(1.0 / 60.0)
	var contact: Vector3 = rope._points[middle]
	assert_float(contact.x).is_greater(0.09)
	child.position = Vector3(30, 0, 0)
	rope._physics_process(1.0 / 60.0)
	assert_vector(rope._points[middle]).is_equal(contact)
	child.position.x = 3.0
	for tick: int in 180:
		rope._physics_process(1.0 / 60.0)
	assert_float(absf(rope._points[middle].x)).is_less(contact.x * 0.5)
	assert_vector(rope._points[0]).is_equal(Vector3.ZERO)
	assert_vector(rope._points[-1]).is_equal_approx(end, Vector3.ONE * 0.001)
	rope.free()
	child.free()


func test_a_rope_out_of_sight_rests_until_the_player_is_near() -> void:
	var person := Node3D.new()
	add_child(person)
	var rope := RailRope.new()
	add_child(rope)
	rope.set_physics_process(false)
	rope.hang(Vector3.UP, Vector3(1.6, 1, 0), person)
	var hung: PackedVector3Array = rope._points.duplicate()
	# Nothing is looking at it here: there's no camera.
	person.position = Vector3(0, 0, RailRope.NEAR + 2.0)
	for tick: int in 20:
		rope._physics_process(1.0 / 60.0)
	assert_bool(rope._points == hung).is_true()
	person.position.z = RailRope.NEAR - 1.5
	for tick: int in 20:
		rope._physics_process(1.0 / 60.0)
	assert_bool(rope._points == hung).is_false()
	rope.free()
	person.free()
