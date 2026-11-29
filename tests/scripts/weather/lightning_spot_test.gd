extends GameTestSuite
## Tests for the lightning's aimed light (#231), and for the rain lighting up
## in a flash: both come and go with the lightning.


func test_the_spot_is_off_in_the_dark() -> void:
	var spot: LightningSpot = _new_spot()
	assert_bool(spot.visible).is_false()
	assert_float(spot.light_energy).is_equal(0.0)


func test_the_spot_is_as_bright_as_the_flash() -> void:
	var spot: LightningSpot = _new_spot()
	spot.peak_energy = 40.0
	spot.set_lightning(0.25)
	assert_bool(spot.visible).is_true()
	assert_float(spot.light_energy).is_equal_approx(10.0, 0.0001)
	spot.set_lightning(0.0)
	assert_bool(spot.visible).is_false()


func test_a_strike_lights_the_spot_and_the_rain() -> void:
	var weather: Weather = (load("res://scenes/prototype/weather/weather.tscn") as PackedScene) \
			.instantiate() as Weather
	add_child(weather)
	auto_free(weather)
	var spot: LightningSpot = _new_spot()
	var rain: RainEffect = weather.get_node("Rain") as RainEffect
	var lightning: Lightning = weather.get_node("Lightning") as Lightning
	assert_float(rain.streak_color().a).is_equal_approx(RainEffect.STREAK_COLOR.a, 0.001)

	lightning.strike()
	lightning.advance(0.01)
	assert_bool(spot.visible).is_true()
	# The streaks are lit up: brighter and more solid.
	assert_float(rain.streak_color().a).is_greater(RainEffect.STREAK_COLOR.a * 2.0)
	assert_float(rain.streak_color().v).is_greater(RainEffect.STREAK_COLOR.v)

	# Then dark again.
	lightning.advance(lightning.flash_seconds * 2.0)
	assert_bool(spot.visible).is_false()
	assert_float(rain.streak_color().a).is_equal_approx(RainEffect.STREAK_COLOR.a, 0.001)


func _new_spot() -> LightningSpot:
	var spot: LightningSpot = LightningSpot.new()
	add_child(spot)
	auto_free(spot)
	return spot
