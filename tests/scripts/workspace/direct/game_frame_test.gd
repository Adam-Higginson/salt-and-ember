extends GameTestSuite
## Tests for where the game's 16:9 frame goes in a view, and how wide the view
## must see for the frame to hold the game's picture.


func test_a_wide_view_frames_at_its_own_height_with_bars_at_the_sides() -> void:
	var frame: Rect2 = GameFrame.rect_in(Vector2(2000, 900))

	assert_float(frame.size.y).is_equal_approx(900.0, 0.001)
	assert_float(frame.size.x).is_equal_approx(1600.0, 0.001)
	assert_float(frame.position.x).is_equal_approx(200.0, 0.001)
	assert_float(frame.position.y).is_equal_approx(0.0, 0.001)


func test_a_tall_view_frames_at_its_own_width_with_bars_above_and_below() -> void:
	var frame: Rect2 = GameFrame.rect_in(Vector2(1600, 1500))

	assert_float(frame.size.x).is_equal_approx(1600.0, 0.001)
	assert_float(frame.size.y).is_equal_approx(900.0, 0.001)
	assert_float(frame.position.y).is_equal_approx(300.0, 0.001)


func test_a_view_with_no_size_has_no_frame() -> void:
	assert_bool(GameFrame.rect_in(Vector2.ZERO).has_area()).is_false()


func test_a_wide_view_sees_as_far_up_and_down_as_the_game() -> void:
	assert_float(GameFrame.view_fov(60.0, Vector2(2000, 900))).is_equal_approx(60.0, 0.001)


func test_a_tall_view_sees_further_so_the_frame_still_holds_the_games_picture() -> void:
	var view: Vector2 = Vector2(1600, 1500)
	var seen: float = GameFrame.view_fov(60.0, view)

	assert_float(seen).is_greater(60.0)
	# Inside the frame, the view sees exactly what a 60 degree camera would.
	var frame: Rect2 = GameFrame.rect_in(view)
	var inside: float = tan(deg_to_rad(seen) / 2.0) * frame.size.y / view.y
	assert_float(inside).is_equal_approx(tan(deg_to_rad(30.0)), 0.0001)


func test_what_the_frame_holds_is_the_view_s_fov_the_other_way_round() -> void:
	var view: Vector2 = Vector2(1600, 1500)

	var held: float = GameFrame.fov_in_frame(GameFrame.view_fov(60.0, view), view)

	assert_float(held).is_equal_approx(60.0, 0.001)
	# A view wider than the frame holds all it sees, up and down.
	assert_float(GameFrame.fov_in_frame(70.0, Vector2(2000, 900))).is_equal_approx(70.0, 0.001)
