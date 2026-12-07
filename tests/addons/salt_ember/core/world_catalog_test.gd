extends GameTestSuite
## What the World area offers, read from the game's own folders. The art in
## assets/third_party isn't in CI, so nothing here counts on it.

var _services: SeServices


func before_test() -> void:
	_services = SeServices.new(SeFakeEditor.new())


func after_test() -> void:
	_services.shutdown()


func test_characters_are_the_people_with_a_look_the_main_three_first() -> void:
	var characters: Array[SeCatalogWorld.Character] = _world().characters()
	var ids: Array[String] = []
	for each: SeCatalogWorld.Character in characters:
		ids.append(String(each.id))
		assert_bool(FileAccess.file_exists(each.scene)).is_true()

	assert_array(ids.slice(0, 3)).contains_exactly(["twin", "lantern", "heron"])
	assert_array(ids).contains(["fisherman"])
	# The old restaurant's customers have no 3D figure.
	assert_array(ids).not_contains(["wren"])


func test_an_islander_is_copied_from_where_they_stand() -> void:
	var fisherman: SeCatalogWorld.Character = _world().character(&"fisherman")

	assert_str(fisherman.scene).is_equal("res://scenes/prototype/people/islander_cast.tscn")
	assert_str(fisherman.copied_from).contains("home_islanders")
	assert_str(_world().character(&"twin").copied_from).is_empty()


func test_props_are_listed_by_plain_name_under_their_heading() -> void:
	var titles: Array[String] = []
	for each: SeCatalogWorld.Asset in _world().assets(&"greybox"):
		titles.append(each.title)
		assert_bool(each.placeable).is_true()

	assert_array(titles).contains(["Crate", "Lantern"])


func test_materials_are_dragged_not_placed() -> void:
	var materials: Array[SeCatalogWorld.Asset] = _world().assets(&"materials")

	assert_array(materials).is_not_empty()
	assert_bool(materials[0].placeable).is_false()


func test_headings_are_only_those_with_something_under_them() -> void:
	var ids: Array[String] = []
	for each: SeCatalogWorld.Category in _world().categories():
		ids.append(String(each.id))
		assert_array(_world().assets(each.id)).is_not_empty()

	assert_array(ids).contains(["greybox", "dressing", "materials"])


func test_the_skies_and_the_sculpted_ground_are_found() -> void:
	assert_array(Array(_world().skies())).contains(
			["res://data/art/environments/home_dusk.tres"])
	assert_array(Array(_world().terrain_scenes())).contains(
			["res://scenes/props/home/home_island.tscn"])


func _world() -> SeCatalogWorld:
	return SeCatalogWorld.of(_services.catalog)
