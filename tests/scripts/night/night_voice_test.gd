extends GameTestSuite
## Where the night's speech bubbles go: over whoever speaks, or at the edge of
## the picture they are nearest to.

const Voice = preload("res://scripts/night/night_voice.gd")


func test_words_are_over_whoever_can_be_seen() -> void:
	var camera: Camera3D = _camera()
	var right: Vector2 = Voice.place(camera, Vector3(1, 0, -4))
	var left: Vector2 = Voice.place(camera, Vector3(-1, 0, -4))
	assert_float(right.x).is_greater(0.5)
	assert_float(left.x).is_less(0.5)
	assert_float(right.x + left.x).is_equal_approx(1.0, 0.01)


func test_somebody_out_of_the_picture_speaks_from_their_side() -> void:
	var camera: Camera3D = _camera()
	assert_float(Voice.place(camera, Vector3(2, 0, 3)).x).is_greater(0.8)
	assert_float(Voice.place(camera, Vector3(-2, 0, 3)).x).is_less(0.2)


func test_somebody_on_the_floor_above_speaks_from_the_top() -> void:
	var camera: Camera3D = _camera()
	for z: float in [-3.0, 3.0]:
		assert_float(Voice.place(camera, Vector3(0.5, 2.6, z)).y).is_less(0.2)


# A second cue started as soon as the first ends must get its own bubble.
func test_consecutive_remarks_finish_on_their_own_speakers() -> void:
	var voice: Voice = Voice.new()
	auto_free(voice)
	var runner: GdUnitSceneRunner = scene_runner(voice)
	var heard: Array[StringName] = []
	voice.said.connect(func(_words: String) -> void: heard.append(voice.who))
	_exchange(voice)
	await physics_ticks(runner, 100)
	assert_array(heard).is_equal([&"twin", &"lantern"])
	assert_bool(voice.is_busy()).is_false()


func _exchange(voice: Voice) -> void:
	await voice.cue(&"trees", 0.5)
	await voice.cue(&"gate", 0.5)


func _camera() -> Camera3D:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	return camera
