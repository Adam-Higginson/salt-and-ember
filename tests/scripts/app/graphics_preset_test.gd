extends GameTestSuite
## The graphics presets (#928): each sets every row it covers and nothing else,
## any row changed by hand makes it Custom, and new players start on one that
## suits their graphics card.


func after_test() -> void:
	GameSettings.restore_defaults()


func test_each_preset_is_in_use_once_chosen_and_no_two_are_the_same() -> void:
	for preset: GraphicsPreset in GraphicsPreset.all():
		preset.use()
		assert_object(GraphicsPreset.now()).is_same(preset)
		assert_str(GraphicsPreset.text()).is_equal("Graphics: " + preset.name)


func test_the_game_as_it_was_made_is_the_last_preset() -> void:
	assert_object(GraphicsPreset.now()).is_same(GraphicsPreset.all()[-1])


func test_changing_any_row_by_hand_makes_it_custom() -> void:
	for row: GraphicsRows.Row in GraphicsRows.all():
		# The preset itself, and the two no preset covers.
		if row.name in ["Graphics", "Resolution", "FrameCap"]:
			continue
		GraphicsPreset.named("Medium").use()
		row.step.call()
		assert_object(GraphicsPreset.now()).override_failure_message(
				"Changing %s didn't make the preset Custom." % row.name).is_null()
		assert_str(GraphicsPreset.text()).is_equal("Graphics: Custom")


func test_a_preset_leaves_the_sound_the_hud_and_the_frame_cap_alone() -> void:
	GameSettings.set_volume(0.4)
	GameSettings.set_talking(0.2)
	GameSettings.set_frame_cap(60)
	GameSettings.set_interface(true, true)
	for preset: GraphicsPreset in GraphicsPreset.all():
		preset.use()
	assert_float(GameSettings.volume()).is_equal_approx(0.4, 0.01)
	assert_float(GameSettings.talking()).is_equal_approx(0.2, 0.01)
	assert_int(GameSettings.frame_cap()).is_equal(60)
	assert_bool(GameSettings.steady_hud and GameSettings.high_contrast).is_true()


func test_stepping_goes_through_them_all_and_from_custom_to_the_lightest() -> void:
	var seen: Array[GraphicsPreset] = []
	for i: int in GraphicsPreset.all().size():
		GraphicsPreset.next()
		seen.append(GraphicsPreset.now())
	assert_array(seen).contains_exactly_in_any_order(GraphicsPreset.all())
	GameSettings.next_grass()
	GraphicsPreset.next()
	assert_object(GraphicsPreset.now()).is_same(GraphicsPreset.all()[0])


func test_no_preset_asks_for_more_than_the_one_above_it() -> void:
	var below: GraphicsPreset = null
	for preset: GraphicsPreset in GraphicsPreset.all():
		if below != null:
			assert_float(preset.render_scale).is_greater_equal(below.render_scale)
			assert_bool(below.lamp_shadows and not preset.lamp_shadows).is_false()
			assert_bool(below.stone_shadows and not preset.stone_shadows).is_false()
			for pair: Array in [[GameSettings.SHADOW_LEVELS, preset.shadows, below.shadows],
					[GameSettings.DRAW_DISTANCES, preset.draw_distance, below.draw_distance],
					[GameSettings.GRASS_REACHES, preset.grass, below.grass],
					[GameSettings.EFFECT_LEVELS, preset.effects, below.effects]]:
				var offered: PackedStringArray = pair[0]
				assert_int(offered.find(str(pair[1]))).is_between(0, offered.find(str(pair[2])))
		below = preset


func test_built_in_graphics_start_lightest_and_a_card_of_its_own_does_not() -> void:
	assert_object(GraphicsPreset.to_start_on(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU)) \
			.is_same(GraphicsPreset.all()[0])
	assert_str(GraphicsPreset.to_start_on(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU).name) \
			.is_equal("High")
