extends GameTestSuite
## The one way the workspace lists the game's content: from files and scene
## text, without loading heavy scenes.

var _editor: SeFakeEditor
var _catalog: SeCatalog


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_catalog = SeCatalog.new(_editor)


func test_moments_are_listed_in_order_with_their_titles() -> void:
	var moments: Array[SeCatalogStory.Moment] = SeCatalogStory.of(_catalog).moments()

	assert_array(moments).is_not_empty()
	var previous: int = moments[0].order
	for moment: SeCatalogStory.Moment in moments:
		assert_str(moment.title).is_not_empty()
		assert_str(moment.scene).starts_with("res://")
		assert_int(moment.order).is_greater_equal(previous)
		previous = moment.order


func test_conversations_have_plain_titles_and_their_sections() -> void:
	var talks: Array[SeCatalogStory.Talk] = SeCatalogStory.of(_catalog).conversations()

	assert_array(talks).is_not_empty()
	for talk: SeCatalogStory.Talk in talks:
		assert_str(talk.title).is_not_empty().not_contains("_")
		assert_str(talk.path).ends_with(".dlg")


func test_a_moment_s_scene_is_a_location() -> void:
	var places: SeCatalogPlaces = SeCatalogPlaces.of(_catalog)
	var paths: Array[String] = []
	for place: SeCatalogPlaces.Location in places.locations():
		paths.append(place.path)

	for moment: SeCatalogStory.Moment in SeCatalogStory.of(_catalog).moments():
		assert_array(paths).contains([moment.scene])


func test_a_location_without_a_name_is_named_after_its_file() -> void:
	var places: SeCatalogPlaces = SeCatalogPlaces.of(_catalog)

	assert_str(places.name_of("res://nowhere/old_lighthouse.tscn")).is_equal("Old lighthouse")


func test_a_missing_scene_has_no_index() -> void:
	assert_object(SeCatalogPlaces.of(_catalog).index_of("res://nowhere.tscn")).is_null()


func test_answers_are_kept_until_the_catalog_is_cleared() -> void:
	var story: SeCatalogStory = SeCatalogStory.of(_catalog)
	var first: SeCatalogStory.Moment = story.moments()[0]
	assert_object(story.moments()[0]).is_same(first)

	_catalog.clear()

	assert_object(SeCatalogStory.of(_catalog).moments()[0]).is_not_same(first)


func test_the_open_scene_s_marks_and_shots_come_from_its_live_tree() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var mark: Marker3D = Marker3D.new()
	mark.name = "ByTheDoor"
	mark.add_to_group(&"marks")
	root.add_child(mark)
	var shot: Marker3D = Marker3D.new()
	shot.name = "OverYourShoulder"
	shot.add_to_group(&"shots")
	root.add_child(shot)
	root.scene_file_path = "res://scenes/open.tscn"
	_editor.root = root
	_editor.root_path = root.scene_file_path

	var direct: SeCatalogDirect = SeCatalogDirect.of(_catalog)

	var marks: Array[WorkspaceThing] = direct.marks("res://scenes/open.tscn")
	var shots: Array[WorkspaceThing] = direct.shots("res://scenes/open.tscn")
	assert_str(marks[0].title).is_equal("By the door")
	assert_str(shots[0].title).is_equal("Over your shoulder")
	assert_str(shots[0].node_path).is_equal("OverYourShoulder")
