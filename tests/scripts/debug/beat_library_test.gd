extends GameTestSuite
## Tests for the moments' chapters and lookups (#350): what the F3 picker and
## the editor workspace ask of BeatLibrary.


func test_chapters_come_in_the_order_of_their_first_moment() -> void:
	var presets: Array[BeatPreset] = [
		_moment("late", "Second", 30), _moment("early", "First", 10),
		_moment("middle", "Second", 20)]

	assert_array(Array(BeatLibrary.chapters_in(presets))).contains_exactly(["First", "Second"])


func test_moments_with_no_chapter_are_listed_last_as_other() -> void:
	var presets: Array[BeatPreset] = [_moment("loose", "", 1), _moment("home", "Home", 50)]

	assert_array(Array(BeatLibrary.chapters_in(presets))).contains_exactly(
			["Home", BeatPreset.NO_CHAPTER])
	var other: Array[BeatPreset] = BeatLibrary.in_chapter_of(presets, BeatPreset.NO_CHAPTER)
	assert_str(String(other[0].id())).is_equal("loose")


func test_a_chapter_typed_as_other_is_the_same_heading() -> void:
	var presets: Array[BeatPreset] = [
		_moment("named", "Other", 10), _moment("unnamed", "", 20), _moment("home", "Home", 30)]

	assert_array(Array(BeatLibrary.chapters_in(presets))).contains_exactly(["Home", "Other"])
	assert_int(BeatLibrary.in_chapter_of(presets, "Other").size()).is_equal(2)


func test_a_chapters_moments_are_in_picker_order() -> void:
	var presets: Array[BeatPreset] = [
		_moment("b", "Home", 20), _moment("c", "Away", 5), _moment("a", "Home", 10)]

	var home: Array[BeatPreset] = BeatLibrary.in_chapter_of(presets, "Home")

	assert_array(_ids(home)).contains_exactly(["a", "b"])


func test_moments_can_be_found_by_quest_and_by_stage() -> void:
	var asked: BeatPreset = _moment("asked", "Home", 10)
	asked.quest = &"home_errand"
	asked.stage = &"asked"
	var stew: BeatPreset = _moment("stew", "Home", 20)
	stew.quest = &"home_errand"
	stew.stage = &"stew"
	var none: BeatPreset = _moment("none", "Home", 5)
	var presets: Array[BeatPreset] = [stew, none, asked]

	assert_array(_ids(BeatLibrary.at_stage_of(presets, &"home_errand"))).contains_exactly(
			["asked", "stew"])
	assert_array(_ids(BeatLibrary.at_stage_of(presets, &"home_errand", &"stew"))) \
			.contains_exactly(["stew"])
	assert_array(BeatLibrary.at_stage_of(presets, &"another_quest")).is_empty()


func test_the_home_moments_are_in_the_home_chapter() -> void:
	for id: StringName in [&"home_opening", &"home_ashore", &"home_stew"]:
		assert_str(BeatLibrary.find(id).chapter).is_equal("Home")
	assert_array(_ids(BeatLibrary.in_chapter("Home"))).contains(
			["home_opening", "home_ashore", "home_stew"])


func _moment(title: String, chapter: String, order: int) -> BeatPreset:
	var preset: BeatPreset = BeatPreset.new()
	preset.title = title
	preset.chapter = chapter
	preset.order = order
	return preset


func _ids(presets: Array[BeatPreset]) -> Array:
	var ids: Array = []
	for preset: BeatPreset in presets:
		ids.append(String(preset.id()))
	return ids
