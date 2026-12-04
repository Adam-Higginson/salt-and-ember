extends GameTestSuite
## Areas are found by their folders, so adding one touches no shared file.

const FIXTURES: String = "res://tests/fixtures/salt_ember_areas"


func test_home_is_found_and_comes_first() -> void:
	var areas: Array[SeAreaRegistry.Info] = SeAreaRegistry.discover()

	assert_str(String(areas[0].id)).is_equal("home")
	assert_str(areas[0].title).is_equal("Home")
	assert_int(areas[0].order).is_equal(10)


func test_areas_come_in_their_order_with_their_entry_points() -> void:
	var areas: Array[SeAreaRegistry.Info] = SeAreaRegistry.discover(FIXTURES)

	assert_int(areas.size()).is_equal(2)
	assert_str(String(areas[0].id)).is_equal("fixture_story")
	assert_str(String(areas[1].id)).is_equal("fixture_direct")
	assert_array(areas[0].entries).is_empty()
	assert_int(areas[1].entries.size()).is_equal(1)


func test_every_area_has_its_own_number_key() -> void:
	var keys: Array[int] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		var number: int = info.order / 10
		assert_int(number).is_between(1, 9)
		assert_array(keys).not_contains([number])
		keys.append(number)
