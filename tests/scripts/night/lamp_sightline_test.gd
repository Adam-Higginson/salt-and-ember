extends GameTestSuite

const LampSightline = preload("res://scripts/night/lamp_sightline.gd")


func test_an_obstructing_post_stays_visible_and_recovers_as_we_approach() -> void:
	var post: Node3D = Node3D.new()
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.mesh = BoxMesh.new()
	pole.transparency = .12
	post.add_child(pole)
	auto_free(post)
	add_child(post)
	var original: float = pole.transparency
	var view: LampSightline = LampSightline.new(post)
	var eye: Vector3 = Vector3(0, 3, 3)
	view.adjust(eye, Vector3(0, 1, -2))
	assert_bool(pole.is_visible_in_tree()).is_true()
	assert_float(pole.transparency).is_greater(original)
	assert_float(pole.transparency).is_less(1.)
	view.adjust(eye, Vector3(0, 1, -.5))
	assert_bool(pole.is_visible_in_tree()).is_true()
	assert_float(pole.transparency).is_equal(original)
	view.adjust(eye, Vector3(0, 1, -2))
	view.restore()
	assert_float(pole.transparency).is_equal(original)
