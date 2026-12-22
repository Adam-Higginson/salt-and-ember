extends GameTestSuite

const Kit := preload("res://scripts/cleaning/cleaning_kit.gd")
const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")
const Pail := preload("res://scripts/cleaning/pail.gd")


func _window() -> Surface:
	return Surface.new(Vector2i(192,192), 15., [Rect2i(0,0,96,96), Rect2i(96,0,96,96),
			Rect2i(0,96,96,96), Rect2i(96,96,96,96)], 9)


func test_sponge_lathers_and_wiping_stays_inside_the_pane() -> void:
	var glass: Surface = _window()
	var near_bar: Vector2 = Vector2(0.48, 0.25)
	glass.stroke(near_bar, Kit.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(92, 48).g).is_greater(0.0)
	assert_float(glass.mask.get_pixel(98, 48).g).is_zero()
	glass.lift()
	assert_float(glass.mask.get_pixel(92, 48).b).is_greater(0.0)
	assert_bool(glass.finish_if_clean()).is_false()


func test_lifting_leaves_no_trail_and_full_wash_can_finish() -> void:
	var glass: Surface = _window()
	glass.stroke(Vector2(0.1, 0.2), Kit.Tool.SPONGE)
	glass.lift()
	glass.stroke(Vector2(0.4, 0.2), Kit.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48, 38).g).is_zero()
	for tool: Kit.Tool in [Kit.Tool.SPONGE, Kit.Tool.CLOTH]:
		assert_bool(glass.finish_if_clean()).is_false()
		for y: int in range(8, glass.mask.get_height(), 15):
			glass.squeeze(tool, 1.0)
			glass.stroke(Vector2(5, y) / glass.mask.get_height(), tool)
			glass.stroke(Vector2(186, y) / glass.mask.get_height(), tool)
	assert_bool(glass.finish_if_clean()).is_true()


func test_condition_tracks_only_what_each_tool_picks_up() -> void:
	var glass: Surface = _window()
	var point: Vector2 = Vector2(.24, .25)
	glass.stroke(point, Kit.Tool.CLOTH)
	assert_float(glass.kit.used[Kit.Tool.CLOTH]).is_zero()
	glass.lift()
	glass.stroke(point, Kit.Tool.SPONGE)
	var salt: float = glass.kit.used[Kit.Tool.SPONGE]
	assert_float(salt).is_greater(0.0)
	glass.lift()
	glass.stroke(point, Kit.Tool.CLOTH)
	assert_float(glass.kit.used[Kit.Tool.CLOTH]).is_greater(0.0)
	glass.squeeze(Kit.Tool.CLOTH, 1.0)
	assert_float(glass.kit.used[Kit.Tool.CLOTH]).is_zero()
	assert_float(glass.kit.used[Kit.Tool.SPONGE]).is_equal(salt)
	glass.squeeze(Kit.Tool.SPONGE, 1.0)
	assert_float(glass.kit.used[Kit.Tool.SPONGE]).is_zero()


func test_partial_squeeze_and_interrupted_pour() -> void:
	var glass: Surface = _window()
	glass.kit.used[0] = .75
	glass.squeeze(Kit.Tool.SPONGE, .25)
	assert_float(glass.kit.used[0]).is_equal(.5)
	assert_float(glass.kit.dirt).is_greater(0.0)
	glass.kit.pour(.5, 3.0)
	assert_float(glass.kit.water).is_between(.1, .9)
	var left: float = glass.kit.water
	glass.kit.pour(0.0, 1.0)
	glass.kit.refill()
	assert_float(glass.kit.water).is_equal(left)
	glass.kit.pour(1.0, 3.0)
	assert_float(glass.kit.water).is_zero()
	glass.kit.refill()
	assert_float(glass.kit.dirt).is_zero()
	assert_float(glass.kit.water).is_equal(1.0)


func test_loaded_sponge_leaves_a_streak_until_rinsed() -> void:
	var glass: Surface = _window()
	glass.mask.fill(Color.BLACK)
	glass.kit.used[0] = 1.0
	glass.stroke(Vector2(.25,.25), Kit.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48,48).r).is_greater(0.0)
	glass.squeeze(Kit.Tool.SPONGE, 1.0)
	glass.stroke(Vector2(.25,.25), Kit.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48,48).r).is_zero()


func test_volume_and_level_agree_after_partial_pours() -> void:
	var glass: Surface = _window()
	glass.kit.pour(.15, 1.)
	assert_float(glass.kit.water).is_equal(1.)
	for amount: float in [.2,.45,.75,1.]:
		glass.kit.water = amount
		for slope: float in [0.,.3,1.,4.,12.]:
			assert_float(glass.kit.volume(slope, glass.kit.level(slope))).is_equal_approx(amount,.003)


func test_stick_drift_trigger_hysteresis_and_rearming() -> void:
	var controls := preload("res://scripts/cleaning/wash_pad.gd").new()
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_RIGHT_Y
	motion.axis_value = .12
	controls.axis(motion)
	assert_bool(controls.direction().is_zero_approx()).is_true()
	motion.axis_value = .95
	controls.axis(motion)
	controls.armed = false
	assert_float(controls.tip()).is_zero()
	motion.axis_value = 0.
	controls.axis(motion)
	motion.axis_value = .95
	controls.axis(motion)
	assert_float(controls.tip()).is_equal(1.)
	motion.axis = JOY_AXIS_TRIGGER_LEFT
	assert_bool(controls.axis(motion)).is_true()
	motion.axis_value = .45
	assert_bool(controls.axis(motion)).is_false()
	motion.axis_value = .82
	assert_bool(controls.axis(motion)).is_false()
	motion.axis_value = .04
	controls.axis(motion)
	motion.axis_value = .82
	assert_bool(controls.axis(motion)).is_true()
	motion.axis = JOY_AXIS_TRIGGER_RIGHT
	controls.axis(motion)
	assert_float(controls.pressure).is_greater(.7)
	controls.reset(-1)
	assert_float(controls.pressure).is_zero()


func test_guided_wash_takes_two_or_three_rinses_then_one_cloth() -> void:
	var glass: Surface = _window()
	var rinses: int = 0
	for y: int in range(8,192,13):
		glass.lift()
		for x: int in range(4,192,5):
			glass.stroke(Vector2(x,y)/192.,Kit.Tool.SPONGE)
			if glass.kit.used[0] >= Kit.RINSE_AT:
				glass.squeeze(Kit.Tool.SPONGE,1.)
				rinses += 1
	assert_bool(glass.finish_if_clean()).is_false()
	assert_bool(glass.washed).is_true()
	assert_int(rinses).is_between(2,3)
	glass.kit.used[1] = 1.
	for y: int in range(8,192,13):
		glass.lift()
		glass.stroke(Vector2(5,y)/192.,Kit.Tool.CLOTH)
		glass.stroke(Vector2(186,y)/192.,Kit.Tool.CLOTH)
	assert_bool(glass.finish_if_clean()).is_true()


func test_each_pane_can_be_polished_before_washing_the_next() -> void:
	var glass: Surface = _window()
	for pane: int in 4:
		var origin: Vector2 = Vector2(pane%2, floori(pane/2.))*96.
		for tool: Kit.Tool in [Kit.Tool.SPONGE, Kit.Tool.CLOTH]:
			glass.squeeze(Kit.Tool.SPONGE,1.)
			for y: int in range(6,96,12):
				glass.lift()
				glass.stroke((origin+Vector2(4,y))/192.,tool)
				glass.stroke((origin+Vector2(92,y))/192.,tool)
			glass.finish_if_clean()
		assert_bool(glass.complete).is_equal(pane == 3)


func test_dirty_sponge_soils_clean_glass_and_cannot_clean_itself() -> void:
	var glass: Surface = _window()
	glass.mask.fill(Color.BLACK)
	glass.kit.used[0] = Kit.RINSE_AT
	for pass_index: int in 4:
		glass.lift()
		glass.stroke(Vector2(.08,.24), Kit.Tool.SPONGE)
		glass.stroke(Vector2(.41,.24), Kit.Tool.SPONGE)
	var patch: Color = glass.mask.get_pixel(48,46)
	assert_float(patch.r).is_greater(.7)
	assert_float(patch.a).is_less(.3)
	assert_float(patch.b).is_zero()
	assert_float(glass.kit.used[0]).is_greater_equal(Kit.RINSE_AT)
	glass.lift()
	glass.stroke(Vector2(.25,.24), Kit.Tool.CLOTH)
	assert_float(glass.mask.get_pixel(48,46).r).is_equal(patch.r)
	glass.squeeze(Kit.Tool.SPONGE,1.)
	glass.stroke(Vector2(.08,.24), Kit.Tool.SPONGE)
	glass.stroke(Vector2(.41,.24), Kit.Tool.SPONGE)
	var cleaned: Color = glass.mask.get_pixel(48,46)
	assert_float(cleaned.r).is_zero()
	assert_float(cleaned.a).is_equal(1.)


func test_dirty_sponge_cannot_remove_existing_soil_or_make_suds() -> void:
	var glass: Surface = _window()
	glass.kit.used[0] = Kit.RINSE_AT
	glass.stroke(Vector2(.1,.25), Kit.Tool.SPONGE)
	glass.stroke(Vector2(.4,.25), Kit.Tool.SPONGE)
	var patch: Color = glass.mask.get_pixel(48,48)
	assert_float(patch.r).is_equal(1.)
	assert_float(patch.b).is_zero()
	assert_float(patch.a).is_less(.5)


func test_continuous_rectangle_and_shared_equipment() -> void:
	var kit: Kit = Kit.new()
	var first: Surface = Surface.new(Vector2i(128,64), 9., [], 0, kit)
	var second: Surface = Surface.new(Vector2i(80,50), 5., [], 0, kit)
	first.stroke(Vector2(.49,.49))
	assert_float(first.mask.get_pixel(65,34).g).is_greater(0.)
	assert_float(second.mask.get_pixel(40,25).g).is_zero()
	assert_float(second.kit.used[0]).is_greater(0.)
	second.squeeze(Kit.Tool.SPONGE,1.)
	assert_float(first.kit.dirt).is_greater(0.)
	assert_float(first.kit.used[0]).is_zero()
	assert_float(Surface.new().kit.dirt).is_zero()


func test_custom_regions_exclude_gaps_and_choose_cloth_when_washed() -> void:
	var item: Surface = Surface.new(Vector2i(80,40), 8.,
			[Rect2i(0,0,20,40), Rect2i(30,0,50,40)])
	item.stroke(Vector2(.3,.5))
	assert_float(item.mask.get_pixel(25,20).g).is_zero()
	item.mask.fill(Color(0,1,1))
	item.mask.fill_rect(Rect2i(20,0,10,40), Color.RED)
	assert_bool(item.finish_if_clean()).is_false()
	assert_bool(item.washed).is_true()
	assert_int(item.tool).is_equal(Kit.Tool.CLOTH)
	for y: int in range(2,40,5):
		item.lift()
		item.stroke(Vector2(.01, y/40.))
		item.stroke(Vector2(.99, y/40.))
	assert_bool(item.finish_if_clean()).is_true()


func test_the_bucket_comes_nearer_rather_than_through_a_close_floor() -> void:
	var spread: float = 0.2
	assert_float(Pail.held_at(0.9, INF, spread)).is_equal(0.9)
	assert_float(Pail.held_at(0.9, 5.0, spread)).is_equal(0.9)
	var near: float = Pail.held_at(0.9, 0.6, spread)
	assert_float(near + near * spread * Pail.REACH).is_less(0.6)
