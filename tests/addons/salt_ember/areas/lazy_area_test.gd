extends GameTestSuite
## The areas whose panels wait until they're wanted (#356): editor start-up
## makes only their commands.

const LAZY: Array[StringName] = [&"home", &"story", &"world", &"play", &"studio"]

var _services: SeServices
var _view: SeDockView


func before_test() -> void:
	_services = SeServices.new(SeFakeEditor.new())
	_services.areas = SeAreaRegistry.discover()
	_view = auto_free(SeDockView.new(_services))


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_no_panel_is_made_at_start() -> void:
	for id: StringName in LAZY:
		assert_object(_area(id).panel).is_null()
		assert_bool(_area(id).is_built()).is_false()


func test_showing_an_area_makes_and_builds_its_panel() -> void:
	add_child(_view)
	for id: StringName in LAZY:
		_services.show_area(id)

		assert_object(_area(id).panel).is_not_null()
		assert_bool(_area(id).is_built()).is_true()


func test_a_command_asked_for_first_makes_the_panel_and_shows_the_area() -> void:
	add_child(_view)

	_area(&"studio").ask(&"go_to_checkpoint")

	assert_object(_area(&"studio").panel).is_not_null()
	assert_str(String(_view.current_area())).is_equal("studio")


func test_update_and_reopen_cannot_run_before_it_has_been_asked() -> void:
	assert_bool(_services.commands.find(SeStudioArea.UPDATE_NOW_COMMAND).is_enabled()).is_false()
	assert_object(_area(&"studio").panel).is_null()


func test_the_quest_desk_waits_until_a_quest_is_wanted() -> void:
	var quests: Control = (_area(&"story") as SeStoryArea).quests

	assert_bool(quests.call(&"has_desk")).is_false()
	assert_object(_services.commands.find(&"quest.new")).is_not_null()
	assert_object(_services.panel(&"quest")).is_not_null()

	add_child(_view)
	_services.show_area(&"story")

	assert_bool(quests.call(&"has_desk")).is_true()


func test_a_point_wanted_before_the_desk_exists_still_reaches_it() -> void:
	var quests: Control = (_area(&"story") as SeStoryArea).quests
	var asked: Array[StringName] = []
	_services.panel_requested.connect(func(id: StringName) -> void: asked.append(id))

	_services.point_wanted.emit("Twin/Point")

	var desk: SeQuestDesk = quests.call(&"desk")
	assert_str(desk.point_path).is_equal("Twin/Point")
	assert_int(desk.view).is_equal(SeQuestDesk.View.POINT)
	assert_array(asked).contains_exactly([SeQuestDesk.PANEL])


func _area(id: StringName) -> SeLazyArea:
	return _view.area(id) as SeLazyArea
