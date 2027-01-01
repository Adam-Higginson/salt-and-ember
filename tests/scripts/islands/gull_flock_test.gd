extends GameTestSuite
## Tests for the far flock of gulls: with the art it is the real herring gull,
## and a clone without the art still has gulls in its sky (#865).


func test_a_painted_flock_draws_each_gull_once_with_or_without_the_art() -> void:
	var flock: GullFlock = GullFlock.new()
	flock.count = 3
	flock.wingspan = 4.0
	flock.painted = true
	auto_free(flock)
	add_child(flock)
	var birds: int = flock.get_child_count()
	var flat: int = flock.multimesh.instance_count if flock.multimesh != null else 0
	assert_int(birds + flat).is_equal(3)
	assert_bool(birds == 0 or flat == 0).is_true()
	for index: int in birds:
		var bird: Node3D = flock.get_child(index) as Node3D
		assert_vector(bird.position).is_equal_approx(
				flock.gull_at(index, 0.0).origin, Vector3.ONE * 0.01)


func test_a_flock_stays_flat_unless_it_asks_to_be_painted() -> void:
	var flock: GullFlock = GullFlock.new()
	flock.count = 3
	auto_free(flock)
	add_child(flock)
	assert_int(flock.get_child_count()).is_equal(0)
	assert_int(flock.multimesh.instance_count).is_equal(3)


func test_a_painted_gull_nobody_can_see_is_not_left_hanging() -> void:
	var camera: Camera3D = Camera3D.new()
	auto_free(camera)
	add_child(camera)
	camera.make_current()
	var flock: GullFlock = GullFlock.new()
	flock.count = 3
	flock.painted = true
	# Behind the camera, and too far off to count as near it.
	flock.centre = Vector3(0.0, 0.0, 300.0)
	auto_free(flock)
	add_child(flock)
	flock._process(2.0)
	for index: int in flock.get_child_count():
		var bird: Node3D = flock.get_child(index) as Node3D
		assert_vector(bird.position).is_equal_approx(
				flock.gull_at(index, 2.0).origin, Vector3.ONE * 0.01)
