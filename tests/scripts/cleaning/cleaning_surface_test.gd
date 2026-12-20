extends GameTestSuite

const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")


func test_sponge_lathers_and_wiping_stays_inside_the_pane() -> void:
	var glass: Surface = Surface.new()
	var near_bar: Vector2 = Vector2(0.48, 0.25)
	glass.stroke(near_bar, Surface.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(92, 48).g).is_greater(0.0)
	assert_float(glass.mask.get_pixel(98, 48).g).is_zero()
	glass.lift()
	assert_float(glass.mask.get_pixel(92, 48).b).is_greater(0.0)
	assert_bool(glass.finish_if_clean()).is_false()


func test_lifting_leaves_no_trail_and_full_wash_can_finish() -> void:
	var glass: Surface = Surface.new()
	glass.stroke(Vector2(0.1, 0.2), Surface.Tool.SPONGE)
	glass.lift()
	glass.stroke(Vector2(0.4, 0.2), Surface.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48, 38).g).is_zero()
	for tool: Surface.Tool in [Surface.Tool.SPONGE, Surface.Tool.CLOTH]:
		assert_bool(glass.finish_if_clean()).is_false()
		for y: int in range(8, Surface.SIDE, 15):
			glass.squeeze(tool, 1.0)
			glass.stroke(Vector2(5, y) / Surface.SIDE, tool)
			glass.stroke(Vector2(186, y) / Surface.SIDE, tool)
	assert_bool(glass.finish_if_clean()).is_true()


func test_condition_tracks_only_what_each_tool_picks_up() -> void:
	var glass: Surface = Surface.new()
	var point: Vector2 = Vector2(.24, .25)
	glass.stroke(point, Surface.Tool.CLOTH)
	assert_float(glass.used[Surface.Tool.CLOTH]).is_zero()
	glass.lift()
	glass.stroke(point, Surface.Tool.SPONGE)
	var salt: float = glass.used[Surface.Tool.SPONGE]
	assert_float(salt).is_greater(0.0)
	glass.lift()
	glass.stroke(point, Surface.Tool.CLOTH)
	assert_float(glass.used[Surface.Tool.CLOTH]).is_greater(0.0)
	glass.squeeze(Surface.Tool.CLOTH, 1.0)
	assert_float(glass.used[Surface.Tool.CLOTH]).is_zero()
	assert_float(glass.used[Surface.Tool.SPONGE]).is_equal(salt)
	glass.squeeze(Surface.Tool.SPONGE, 1.0)
	assert_float(glass.used[Surface.Tool.SPONGE]).is_zero()


func test_partial_squeeze_and_interrupted_pour() -> void:
	var glass: Surface = Surface.new()
	glass.used[0] = .75
	glass.squeeze(Surface.Tool.SPONGE, .25)
	assert_float(glass.used[0]).is_equal(.5)
	assert_float(glass.dirt).is_greater(0.0)
	glass.pour(.5, 3.0)
	assert_float(glass.water).is_between(.1, .9)
	var left: float = glass.water
	glass.pour(0.0, 1.0)
	glass.refill()
	assert_float(glass.water).is_equal(left)
	glass.pour(1.0, 3.0)
	assert_float(glass.water).is_zero()
	glass.refill()
	assert_float(glass.dirt).is_zero()
	assert_float(glass.water).is_equal(1.0)


func test_loaded_sponge_leaves_a_streak_until_rinsed() -> void:
	var glass: Surface = Surface.new()
	glass.mask.fill(Color.BLACK)
	glass.used[0] = 1.0
	glass.stroke(Vector2(.25,.25), Surface.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48,48).r).is_greater(0.0)
	glass.squeeze(Surface.Tool.SPONGE, 1.0)
	glass.stroke(Vector2(.25,.25), Surface.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48,48).r).is_zero()
