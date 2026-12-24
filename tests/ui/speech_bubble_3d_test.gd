extends GameTestSuite
## Tests for how a bubble in the world sizes and fades with distance, and
## that it shows the words it's given.


func test_up_close_it_keeps_the_same_size_on_screen() -> void:
	assert_float(SpeechBubble3D.scale_at(SpeechBubble3D.NEAR / 2.0)).is_equal_approx(0.5, 0.001)
	assert_float(SpeechBubble3D.scale_at(SpeechBubble3D.NEAR)).is_equal_approx(1.0, 0.001)


func test_further_away_it_shrinks_on_screen_more_gently() -> void:
	var far: float = SpeechBubble3D.NEAR * 4.0

	# Twice its true size at four times the distance: half as big on screen,
	# not a quarter.
	assert_float(SpeechBubble3D.scale_at(far)).is_equal_approx(2.0, 0.001)


func test_it_fades_out_far_away() -> void:
	assert_float(SpeechBubble3D.fade_at(SpeechBubble3D.FADE_START - 1.0)).is_equal(1.0)
	assert_float(SpeechBubble3D.fade_at(SpeechBubble3D.FADE_END + 1.0)).is_equal(0.0)


func test_it_shows_the_words_its_given() -> void:
	var bubble: SpeechBubble3D = auto_free(SpeechBubble3D.new())
	var anchor: Node3D = auto_free(Node3D.new())

	bubble.say("Hm.", anchor, SpeechBubble.Style.THOUGHT)

	assert_str(bubble.text).is_equal("Hm.")


func test_it_isnt_smoothed_between_physics_ticks() -> void:
	var bubble: SpeechBubble3D = auto_free(SpeechBubble3D.new())

	# It's placed every frame; smoothing it between physics ticks too makes it shake.
	assert_int(bubble.physics_interpolation_mode).is_equal(Node.PHYSICS_INTERPOLATION_MODE_OFF)


func test_it_is_placed_after_the_camera_has_moved() -> void:
	var rig: CameraRig = (load("res://scenes/prototype/player.tscn") as PackedScene) \
			.instantiate().get_node("CameraRig") as CameraRig
	auto_free(rig.owner)
	var bubble: SpeechBubble3D = auto_free(SpeechBubble3D.new())

	assert_int(bubble.process_priority).is_greater(rig.process_priority)


func test_a_bubble_draws_its_picture_only_while_it_shows() -> void:
	var bubble: SpeechBubble3D = auto_free(SpeechBubble3D.new())
	var anchor: Node3D = auto_free(Node3D.new())
	assert_bool(bubble.is_drawing()).is_false()

	bubble.say("Hm.", anchor)
	bubble.shown = 0.4
	bubble._process(0.0)
	assert_bool(bubble.is_drawing()).is_true()

	# Faded right out, it stops (#669).
	bubble.shown = 0.0
	bubble._process(0.0)
	assert_bool(bubble.is_drawing()).is_false()


func test_a_bubble_with_room_is_left_where_it_is() -> void:
	assert_vector(SpeechBubble3D.nudge(Vector2.ZERO, Vector2(0.4, 0.1), Vector2(1.0, 0.2),
			Vector2(3.0, 2.0))).is_equal(Vector2.ZERO)


func test_a_bubble_at_the_edge_slides_in_until_all_of_it_shows() -> void:
	var offset: Vector2 = Vector2(0.4, 0.1)
	var extent: Vector2 = Vector2(1.0, 0.2)
	var half: Vector2 = Vector2(3.0, 2.0)
	for tip: Vector2 in [Vector2(2.9, 0.0), Vector2(-2.95, 1.9), Vector2(0.0, 2.3)]:
		var middle: Vector2 = tip + offset + SpeechBubble3D.nudge(tip, offset, extent, half)
		assert_float(absf(middle.x) + extent.x / 2.0).is_less_equal(half.x)
		assert_float(absf(middle.y) + extent.y / 2.0).is_less_equal(half.y)


func test_a_bubble_leaves_the_screen_with_its_speaker() -> void:
	var offset: Vector2 = Vector2(0.4, 0.1)
	var extent: Vector2 = Vector2(1.0, 0.2)
	var half: Vector2 = Vector2(3.0, 2.0)
	var tip: Vector2 = Vector2(5.0, 0.0)
	var middle: Vector2 = tip + offset + SpeechBubble3D.nudge(tip, offset, extent, half)
	assert_float(middle.x - extent.x / 2.0).is_greater(half.x)


func test_a_bubble_slides_off_the_words_at_the_side_and_stays_on_screen() -> void:
	var half: Vector2 = Vector2(2.0, 1.0)
	# The objective, in the top right corner.
	var words: Rect2 = Rect2(1.2, 0.5, 0.8, 0.5)
	var extent: Vector2 = Vector2(1.0, 0.3)
	var middles: Array[Vector2] = [Vector2(1.5, 0.75), Vector2(1.0, 0.55), Vector2(1.7, 0.4)]

	for middle: Vector2 in middles:
		var moved: Vector2 = middle + SpeechBubble3D.keep_clear_of(middle, extent, words, half)
		var bubble: Rect2 = Rect2(moved - extent / 2.0, extent)
		assert_bool(bubble.intersects(words)).is_false()
		assert_bool(Rect2(-half, half * 2.0).encloses(bubble)).is_true()


func test_a_bubble_clear_of_the_words_stays_where_it_is() -> void:
	var shift: Vector2 = SpeechBubble3D.keep_clear_of(Vector2.ZERO, Vector2(1.0, 0.3),
			Rect2(1.2, 0.5, 0.8, 0.5), Vector2(2.0, 1.0))

	assert_vector(shift).is_equal(Vector2.ZERO)


func test_a_close_lens_does_not_blow_the_words_up() -> void:
	assert_float(SpeechBubble3D.lens_scale(SpeechBubble3D.ORDINARY_FOV)).is_equal_approx(1.0, 0.001)
	assert_float(SpeechBubble3D.lens_scale(95.0)).is_equal(1.0)
	assert_float(SpeechBubble3D.lens_scale(36.0)).is_less(0.6)
