extends GameTestSuite
## What the quest editor picks from: quests, items, and who and what in the
## open location can be waited for.

var _editor: SeFakeEditor
var _catalog: SeCatalog


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_catalog = SeCatalog.new(_editor)


func test_quests_are_listed_with_their_stages() -> void:
	var quests: SeCatalogQuests = SeCatalogQuests.of(_catalog)

	assert_object(quests.quest(&"home_errand")).is_not_null()
	assert_array(quests.quest(&"home_errand").stages).is_not_empty()
	assert_object(quests.quest(&"no_such_quest")).is_null()


func test_every_item_has_the_name_the_player_sees() -> void:
	var items: Dictionary[StringName, String] = SeCatalogQuests.of(_catalog).items()

	assert_str(items[&"herbs"]).is_equal("Herbs")


func test_the_open_location_s_talkers_points_and_triggers_are_found() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var twin: Crewmate = Crewmate.new()
	twin.name = "Twin"
	twin.talk = &"workshop"
	root.add_child(twin)
	var crate: Node3D = Node3D.new()
	crate.name = "Crate"
	root.add_child(crate)
	var point: InteractionPoint = InteractionPoint.new()
	point.name = "LookInside"
	point.prompt = "Look in the crate"
	point.done = &"home_workshop_crate"
	crate.add_child(point)
	var trigger: StoryTrigger = StoryTrigger.new()
	trigger.name = "ByTheDoor"
	trigger.done = &"home_workshop_met"
	root.add_child(trigger)
	_editor.root = root
	var quests: SeCatalogQuests = SeCatalogQuests.of(_catalog)

	var talkers: Array[SeCatalogQuests.Talker] = quests.talkers()
	assert_int(talkers.size()).is_equal(1)
	assert_str(talkers[0].title).is_equal("Twin")
	assert_str(talkers[0].node_path).is_equal("Twin")
	var spots: Array[SeCatalogQuests.Spot] = quests.spots()
	assert_int(spots.size()).is_equal(2)
	assert_str(spots[0].node_path).is_equal("Crate/LookInside")
	var names: WorkspaceQuestWords.Names = quests.names()
	assert_str(WorkspaceQuestWords.condition("home_workshop_crate", names)) \
			.is_equal("Used “Look in the crate”")
	assert_str(WorkspaceQuestWords.condition("home_workshop_met", names)) \
			.is_equal("Reached “By the door”")
	assert_str(WorkspaceQuestWords.condition("talked.workshop", names)) \
			.is_equal("Talked to Twin")


func test_with_no_location_open_there_is_nobody_and_nothing() -> void:
	var quests: SeCatalogQuests = SeCatalogQuests.of(_catalog)

	assert_array(quests.talkers()).is_empty()
	assert_array(quests.spots()).is_empty()
