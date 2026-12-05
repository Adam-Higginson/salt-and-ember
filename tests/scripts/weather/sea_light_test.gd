extends GameTestSuite
## The numbers the time of day sets, shared by the sea and the editor's
## preview of it.


func test_night_dawn_and_a_clear_day_give_their_own_rain_and_light() -> void:
	var night: Dictionary[String, Variant] = SeaLight.values(0.0, 0.0, 0.8, 0.15)
	var dawn: Dictionary[String, Variant] = SeaLight.values(1.0, 0.0, 0.8, 0.15)
	var clear: Dictionary[String, Variant] = SeaLight.values(1.0, 1.0, 0.8, 0.15)

	assert_float(night["weather:intensity"]).is_equal_approx(0.8, 0.001)
	assert_float(dawn["weather:intensity"]).is_equal_approx(0.15, 0.001)
	assert_float(clear["weather:intensity"]).is_equal_approx(0.0, 0.001)
	assert_float(night["moon:light_energy"]).is_equal_approx(0.6, 0.001)
	assert_float(clear["moon:light_energy"]).is_equal_approx(1.9, 0.001)
	assert_float(clear["env:fog_depth_end"]).is_equal_approx(220.0, 0.001)


func test_the_water_turns_turquoise_only_as_the_day_clears() -> void:
	var dawn: Dictionary[String, Variant] = SeaLight.values(1.0, 0.0, 0.8, 0.15)
	var clear: Dictionary[String, Variant] = SeaLight.values(1.0, 1.0, 0.8, 0.15)

	var pair: Array = SeaLight.WATER["deep_color"]
	assert_that(dawn["water:deep_color"]).is_equal(pair[0])
	assert_that(clear["water:deep_color"]).is_equal(pair[1])


func test_the_nights_grade_is_none_at_all_on_a_clear_day() -> void:
	var offsets: PackedFloat32Array = PackedFloat32Array([0.0, 0.5])
	var colours: PackedColorArray = PackedColorArray([Color(0, 0, 0.1), Color(0.3, 0.4, 0.6)])

	var graded: PackedColorArray = SeaLight.grade_colours(offsets, colours, 1.0)

	assert_that(graded[0]).is_equal(Color(0, 0, 0))
	assert_that(graded[1]).is_equal(Color(0.5, 0.5, 0.5))
