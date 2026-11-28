extends GameTestSuite
## Tests for the shared wind (#257): its values over time, easing, and that the
## things that read it (chimney smoke, lamps, rain) lean the way it blows.


func before_test() -> void:
	WindModel.reset_shared()


func after_test() -> void:
	WindModel.reset_shared()


func test_gust_stays_between_zero_and_one_and_actually_varies() -> void:
	var wind: WindModel = WindModel.new()
	var lowest: float = INF
	var highest: float = -INF
	for step: int in 2000:
		var gust: float = wind.gust_at(step * 0.5)
		assert_float(gust).is_between(0.0, 1.0)
		lowest = minf(lowest, gust)
		highest = maxf(highest, gust)
	assert_float(highest - lowest).is_greater(0.5)


func test_gust_repeats_with_its_long_period() -> void:
	# The two waves have periods 41 and 17, so the gust repeats every 697 s.
	var wind: WindModel = WindModel.new()
	var period: float = WindModel.GUST_SECONDS_LONG * WindModel.GUST_SECONDS_SHORT
	assert_float(wind.gust_at(13.7)).is_equal_approx(wind.gust_at(13.7 + period), 0.0001)


func test_gusts_are_slow() -> void:
	# Nothing flaps: a second never changes the gust by much.
	var wind: WindModel = WindModel.new()
	for step: int in 600:
		var change: float = absf(wind.gust_at(step + 1.0) - wind.gust_at(step))
		assert_float(change).is_less(0.15)


func test_same_seed_gives_the_same_wind_and_another_seed_a_different_one() -> void:
	var first: WindModel = WindModel.new()
	var second: WindModel = WindModel.new()
	first.seed_value = 7
	second.seed_value = 7
	assert_float(first.gust_at(31.0)).is_equal(second.gust_at(31.0))
	assert_vector(first.direction_at(31.0)).is_equal(second.direction_at(31.0))
	second.seed_value = 8
	assert_bool(is_equal_approx(first.gust_at(31.0), second.gust_at(31.0))).is_false()


func test_direction_is_a_unit_vector_that_veers_a_little_about_its_base() -> void:
	var wind: WindModel = WindModel.new()
	for step: int in 400:
		var direction: Vector2 = wind.direction_at(step * 0.7)
		assert_float(direction.length()).is_equal_approx(1.0, 0.0001)
		assert_float(absf(angle_difference(direction.angle(), wind.base_angle))) \
				.is_less_equal(WindModel.VEER_RADIANS + 0.0001)


func test_default_wind_blows_downwind_along_x_and_a_little_z() -> void:
	var direction: Vector2 = WindModel.new().direction()
	assert_float(direction.x).is_greater(0.5)
	assert_float(direction.y).is_greater(0.0)


func test_strength_eases_towards_its_target() -> void:
	var wind: WindModel = WindModel.new()
	wind.set_target(2.0, 4.0)
	wind.advance(1.0)
	assert_float(wind.strength).is_greater(1.0)
	assert_float(wind.strength).is_less(1.5)
	var before: float = wind.strength
	wind.advance(1.0)
	assert_float(wind.strength).is_greater(before)
	for step: int in 60:
		wind.advance(1.0)
	assert_float(wind.strength).is_equal_approx(2.0, 0.01)


func test_strength_target_is_clamped() -> void:
	var wind: WindModel = WindModel.new()
	wind.set_target(99.0)
	assert_float(wind.target_strength).is_equal(WindModel.MAX_STRENGTH)
	wind.set_target(-1.0)
	assert_float(wind.target_strength).is_equal(0.0)


func test_a_calm_wind_stops_pushing() -> void:
	var wind: WindModel = WindModel.new()
	wind.set_target(0.0, 0.0)
	wind.advance(0.1)
	assert_float(wind.push()).is_equal(0.0)
	assert_float(wind.velocity().length()).is_equal(0.0)


func test_travel_carries_things_along_the_wind_and_never_jumps_when_it_strengthens() -> void:
	var wind: WindModel = WindModel.new()
	for step: int in 60:
		wind.advance(1.0 / 60.0)
	var before: Vector2 = wind.travel
	assert_float(before.length()).is_greater(0.5)
	assert_float(before.normalized().dot(wind.direction())).is_greater(0.9)
	wind.set_target(3.0, 2.0)
	wind.advance(1.0 / 60.0)
	assert_float(wind.travel.distance_to(before)).is_less(0.1)


func test_smoke_leans_the_way_the_wind_blows() -> void:
	var smoke: WindSmoke = auto_free(WindSmoke.new())
	auto_free(smoke)
	var wind: WindModel = WindModel.new()
	var push: Vector3 = smoke.gravity_for(wind)
	assert_float(push.y).is_equal_approx(smoke.rise, 0.0001)
	var sideways: Vector2 = Vector2(push.x, push.z)
	assert_float(sideways.normalized().dot(wind.direction())).is_greater(0.999)
	# The usual breeze leans it about as much as the old fixed push did.
	assert_float(sideways.length()).is_equal_approx(0.27, 0.05)
	wind.base_angle = PI
	var other: Vector3 = smoke.gravity_for(wind)
	assert_float(other.x).is_less(0.0)


func test_smoke_follows_the_shared_wind_each_frame() -> void:
	var smoke: WindSmoke = auto_free(WindSmoke.new())
	smoke.process_material = ParticleProcessMaterial.new()
	var runner: GdUnitSceneRunner = scene_runner(smoke)
	WindModel.shared.base_angle = PI
	WindModel.shared.time = 0.0
	await physics_ticks(runner, 2)
	var material: ParticleProcessMaterial = smoke.process_material as ParticleProcessMaterial
	assert_float(material.gravity.x).is_less(0.0)


func test_lamp_hangs_downwind_and_leans_more_in_a_stronger_wind() -> void:
	var lamp: Swinging = Swinging.new()
	auto_free(lamp)
	lamp.wind_exposed = true
	var wind: WindModel = WindModel.new()
	var tip: Vector3 = lamp.wind_angle(wind, Basis.IDENTITY)
	# Rotating about z by a positive angle swings the hanging end towards +x.
	assert_float(tip.z).is_greater(0.0)
	# Along +z it rotates about x, the other way.
	assert_float(tip.x).is_less(0.0)
	wind.strength = 3.0
	assert_float(lamp.wind_angle(wind, Basis.IDENTITY).length()).is_greater(tip.length() * 2.0)


func test_lamp_leans_the_same_way_in_the_world_however_it_is_turned() -> void:
	var lamp: Swinging = Swinging.new()
	auto_free(lamp)
	var wind: WindModel = WindModel.new()
	var turned: Basis = Basis(Vector3.UP, PI * 0.5)
	var tip: Vector3 = lamp.wind_angle(wind, turned)
	# Turned into the world, the tip should match the unturned one.
	var in_world: Vector3 = turned * tip
	var plain: Vector3 = lamp.wind_angle(wind, Basis.IDENTITY)
	assert_vector(in_world).is_equal_approx(plain, Vector3.ONE * 0.001)


func test_aboard_lamps_ignore_the_wind_by_default() -> void:
	var lamp: Swinging = Swinging.new()
	auto_free(lamp)
	assert_bool(lamp.wind_exposed).is_false()


func test_the_wind_globals_and_autoload_are_declared() -> void:
	# The headless test renderer doesn't keep global values, so this checks
	# they're declared; the driver pushes them.
	for global: StringName in [WindDriver.DIRECTION, WindDriver.STRENGTH, WindDriver.GUST,
			WindDriver.TRAVEL]:
		assert_bool(ProjectSettings.has_setting("shader_globals/" + String(global))).is_true()
	assert_bool(ProjectSettings.has_setting("autoload/Wind")).is_true()


func test_a_cloud_feature_moves_along_the_wind() -> void:
	# Mirrors painted_sky.gdshader: the cloud field is sampled at
	# q = p - wind_travel * cloud_speed, so a feature fixed in the field at
	# `feature` is seen where q == feature, that is at
	# p = feature + wind_travel * cloud_speed.
	var wind: WindModel = WindModel.new()
	var feature: Vector2 = Vector2(1200.0, -300.0)
	var cloud_speed: float = 9.5
	var before: Vector2 = feature + wind.travel * cloud_speed
	for step: int in 600:
		wind.advance(1.0 / 60.0)
	var after: Vector2 = feature + wind.travel * cloud_speed
	var moved: Vector2 = after - before
	assert_float(moved.length()).is_greater(10.0)
	assert_float(moved.normalized().dot(wind.direction())).is_greater(0.95)
	# And the same way the smoke leans and the streaks blow.
	var smoke: WindSmoke = auto_free(WindSmoke.new())
	var push: Vector3 = smoke.gravity_for(wind)
	assert_float(moved.normalized().dot(Vector2(push.x, push.z).normalized())).is_greater(0.95)


func test_a_stratus_feature_moves_along_the_wind_and_stops_in_a_calm() -> void:
	# Mirrors the stratus in painted_sky.gdshader: its noise is sampled at
	# base - wind_travel * drift_speed (in the sky plane, x and z), so a fixed
	# feature is seen where base == feature, at feature + travel * drift_speed.
	var wind: WindModel = WindModel.new()
	var drift_speed: float = 0.003
	var feature: Vector2 = Vector2(0.4, 0.7)
	var before: Vector2 = feature + wind.travel * drift_speed
	for step: int in 1200:
		wind.advance(1.0 / 60.0)
	var moved: Vector2 = feature + wind.travel * drift_speed - before
	assert_float(moved.length()).is_greater(0.0)
	assert_float(moved.normalized().dot(wind.direction())).is_greater(0.95)
	# In a calm the streaks stand still.
	wind.set_target(0.0, 0.0)
	wind.advance(0.1)
	var held: Vector2 = wind.travel
	for step: int in 600:
		wind.advance(1.0 / 60.0)
	assert_vector(wind.travel).is_equal_approx(held, Vector2.ONE * 0.0001)


func test_rain_slants_the_way_the_wind_blows() -> void:
	var rain: RainEffect = auto_free(RainEffect.new())
	var runner: GdUnitSceneRunner = scene_runner(rain)
	WindModel.shared.base_angle = PI
	await physics_ticks(runner, 2)
	assert_float(rain.wind.x).is_less(0.0)
