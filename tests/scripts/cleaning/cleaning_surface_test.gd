extends GameTestSuite

const Surface := preload("res://scripts/cleaning/cleaning_surface.gd")


func test_soap_requires_water_and_wiping_stays_inside_the_pane() -> void:
	var glass: Surface = Surface.new()
	var near_bar: Vector2 = Vector2(0.48, 0.25)
	glass.stroke(near_bar, Surface.Tool.SOAP)
	assert_float(glass.mask.get_pixel(92, 48).b).is_zero()
	glass.refresh()
	glass.stroke(near_bar, Surface.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(92, 48).g).is_greater(0.0)
	assert_float(glass.mask.get_pixel(98, 48).g).is_zero()
	glass.refresh()
	glass.stroke(near_bar, Surface.Tool.SOAP)
	assert_float(glass.mask.get_pixel(92, 48).b).is_greater(0.0)
	assert_bool(glass.finish_if_clean()).is_false()


func test_lifting_leaves_no_trail_and_full_wash_can_finish() -> void:
	var glass: Surface = Surface.new()
	glass.stroke(Vector2(0.1, 0.2), Surface.Tool.SPONGE)
	glass.lift()
	glass.stroke(Vector2(0.4, 0.2), Surface.Tool.SPONGE)
	assert_float(glass.mask.get_pixel(48, 38).g).is_zero()
	for tool: Surface.Tool in [Surface.Tool.SPONGE, Surface.Tool.SOAP, Surface.Tool.SPONGE,
			Surface.Tool.RINSE, Surface.Tool.CLOTH]:
		assert_bool(glass.finish_if_clean()).is_false()
		for y: int in range(8, Surface.SIDE, 15):
			glass.refresh()
			glass.stroke(Vector2(5, y) / Surface.SIDE, tool)
			glass.stroke(Vector2(186, y) / Surface.SIDE, tool)
	assert_bool(glass.finish_if_clean()).is_true()
