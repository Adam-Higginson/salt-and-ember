extends GameTestSuite


func test_entry_reveals_a_whole_region_once_and_only_parts_new_clouds() -> void:
	var home: HomeExploration = HomeExploration.new()
	home.visit(Vector3(38, 1, 10))
	home.visit(Vector3(37, 2, 17))
	home.visit(Vector3(200, 0, 200))
	assert_int(home.save().size()).is_equal(1)
	var first: Image = home.wash()
	assert_float(first.get_pixel(138, 71).r).is_equal(1.0)
	assert_float(first.get_pixel(136, 95).r).is_zero()
	assert_float(home.turn_page().get_pixel(138, 71).r).is_zero()
	home.visit(Vector3(22, 10, 32))
	assert_float(home.wash().get_pixel(136, 95).r).is_equal(1.0)
	assert_object(home.turn_page()).is_same(first)
	assert_float(first.get_pixel(136, 95).r).is_zero()
	assert_object(home.turn_page()).is_same(home.wash())


func test_six_visits_clear_every_cell_including_the_coast_and_cliffs() -> void:
	var home: HomeExploration = HomeExploration.new()
	for at: Vector3 in [Vector3(37, 1, 17), Vector3(22, 10, 32), Vector3(-16, 10, 37),
			Vector3(0, 36, 70), Vector3(21, 28, 100), Vector3(8, 5, 130)]:
		home.visit(at)
	assert_int(home.save().size()).is_equal(6)
	assert_bool(home.wash().get_data().has(0)).is_false()


func test_regions_round_trip_through_the_voyage_without_replaying_the_reveal() -> void:
	var home: HomeExploration = HomeExploration.new()
	home.visit(Vector3.ZERO)
	var data: Dictionary = SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY, null, home)
	assert_bool(data.has("home_steps")).is_false()
	var copy: Dictionary = JSON.parse_string(JSON.stringify(data))
	home.reset()
	SaveGame.restore(copy, null, null, null, null, home)
	assert_float(home.wash().get_pixel(96, 48).r).is_equal(1.0)
	assert_object(home.turn_page()).is_same(home.wash())
	SaveGame.restore({}, null, null, null, null, home)
	assert_int(home.save().size()).is_zero()
	assert_float(home.wash().get_pixel(96, 48).r).is_zero()


func test_legacy_footprints_count_as_visits_and_invalid_regions_are_ignored() -> void:
	var home: HomeExploration = HomeExploration.new()
	var legacy: Dictionary = {"home_steps": [58.0 * 192 + 134, -1, 90000, null],
			"home_map": {"regions": ["removed", false], "ink": "old paint"}}
	SaveGame.restore(legacy, null, null, null, null, home)
	assert_array(home.save()).contains_exactly(["jetty"])
	assert_float(home.wash().get_pixel(138, 71).r).is_equal(1.0)
	assert_float(home.wash().get_pixel(136, 95).r).is_zero()
