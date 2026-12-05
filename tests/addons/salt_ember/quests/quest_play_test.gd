extends GameTestSuite
## Which moment "Play this stage" starts the game at.

const HERE: String = "res://scenes/workshop/workshop.tscn"
const ELSEWHERE: String = "res://scenes/prototype/intro/home_waters.tscn"


func _moment(id: StringName, scene: String = HERE) -> SeCatalogStory.Moment:
	var made: SeCatalogStory.Moment = SeCatalogStory.Moment.new()
	made.id = id
	made.scene = scene
	return made


func _chosen(moments: Array[SeCatalogStory.Moment], open_scene: String = HERE,
		kept: StringName = &"") -> String:
	var found: SeCatalogStory.Moment = SeQuestPlay.choose(moments, &"oil", &"look", open_scene,
			kept)
	return String(found.id) if found != null else ""


func test_the_one_chosen_before_wins() -> void:
	var exact: SeCatalogStory.Moment = _moment(&"exact")
	exact.quest = &"oil"
	exact.stage = &"look"

	assert_str(_chosen([exact, _moment(&"other", ELSEWHERE)], HERE, &"other")) \
			.is_equal("other")


func test_one_made_for_the_stage_beats_one_about_the_quest() -> void:
	var about: SeCatalogStory.Moment = _moment(&"about")
	about.flags = {Quest.started_flag(&"oil"): 1}
	var exact: SeCatalogStory.Moment = _moment(&"exact", ELSEWHERE)
	exact.quest = &"oil"
	exact.stage = &"look"

	assert_str(_chosen([_moment(&"here"), about, exact])).is_equal("exact")
	assert_bool(SeQuestPlay.is_made_for(exact, &"oil", &"look")).is_true()
	assert_bool(SeQuestPlay.is_made_for(about, &"oil", &"look")).is_false()


func test_one_about_the_quest_beats_the_open_location() -> void:
	var about: SeCatalogStory.Moment = _moment(&"about", ELSEWHERE)
	about.flags = {Quest.started_flag(&"oil"): 1}

	assert_str(_chosen([_moment(&"here"), about])).is_equal("about")


func test_in_the_open_location_one_that_only_sets_up_comes_first() -> void:
	var show: SeCatalogStory.Moment = _moment(&"show")
	show.run = "workshop"
	var opening: SeCatalogStory.Moment = _moment(&"opening")
	opening.home_entry = BeatPreset.HomeEntry.OPENING

	assert_str(_chosen([show, opening, _moment(&"calm")])).is_equal("calm")
	# With only shows to choose from, the first still does.
	assert_str(_chosen([show, opening])).is_equal("show")


func test_a_moment_somewhere_else_with_nothing_to_do_with_it_wont_do() -> void:
	assert_str(_chosen([_moment(&"far", ELSEWHERE)])).is_empty()


func test_a_moment_with_no_scene_plays_the_open_location_if_there_is_one() -> void:
	assert_str(_chosen([_moment(&"anywhere", "")])).is_equal("anywhere")
	assert_str(_chosen([_moment(&"anywhere", "")], "")).is_empty()
