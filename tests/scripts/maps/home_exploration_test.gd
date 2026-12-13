extends GameTestSuite


func test_steps_reveal_only_the_neighbourhood_and_never_join_distant_visits() -> void:
	var home: HomeExploration = HomeExploration.new()
	home.visit(Vector3(0, 10, 0))
	home.visit(Vector3(0, 1, 0))
	assert_float(home.wash().get_pixel(136, 48).r).is_zero()
	home.visit(Vector3(40, 0, 0))
	assert_int(home.save().size()).is_equal(2)
	var wash: Image = home.wash()
	assert_float(wash.get_pixel(96, 48).r).is_equal(1.0)
	assert_float(wash.get_pixel(116, 48).r).is_zero()
	assert_float(wash.get_pixel(136, 48).r).is_equal(1.0)


func test_visits_clip_at_the_corner_and_ignore_outside_positions() -> void:
	var home: HomeExploration = HomeExploration.new()
	home.visit(Vector3(-96, 0, -48))
	home.visit(Vector3(-97, 0, -47))
	assert_int(home.save().size()).is_equal(1)
	assert_float(home.wash().get_pixel(0, 0).r).is_equal(1.0)


func test_steps_round_trip_through_the_voyage_and_old_saves_clear_them() -> void:
	var home: HomeExploration = HomeExploration.new()
	home.visit(Vector3.ZERO)
	var data: Dictionary = SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY, null, home)
	var copy: Dictionary = JSON.parse_string(JSON.stringify(data))
	home.reset()
	SaveGame.restore(copy, null, null, null, null, home)
	assert_float(home.wash().get_pixel(96, 48).r).is_equal(1.0)
	SaveGame.restore({}, null, null, null, null, home)
	assert_int(home.save().size()).is_zero()
	assert_float(home.wash().get_pixel(96, 48).r).is_zero()
