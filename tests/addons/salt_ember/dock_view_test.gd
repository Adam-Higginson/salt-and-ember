extends GameTestSuite
## The dock and its Home area, with a stand-in editor.

const LOCATION: String = "res://scenes/prototype/islands/cove.tscn"
const FIXTURES: String = "res://tests/fixtures/salt_ember_areas"

var _editor: SeFakeEditor
var _services: SeServices


# Home alone, whatever areas have been built since, so these tests keep
# meaning the same as areas arrive.
func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = _home_alone()


func after_test() -> void:
	_services.shutdown()
	# Lets rows queued for freeing go before orphans are counted.
	await get_tree().process_frame


func test_it_opens_on_home_with_somewhere_to_start() -> void:
	var view: SeDockView = await _view()

	assert_str(String(view.current_area())).is_equal("home")
	var notice: Dictionary = _item(view, "notice")
	assert_str(str(notice["action"])).is_equal("Choose a location…")
	assert_dict(_item(view, "card")).is_empty()


func test_home_shows_where_you_left_off() -> void:
	_services.memory.remember(SeMemory.LOCATION, LOCATION)
	_select_there("Shots/OverYourShoulder")

	var view: SeDockView = await _view()

	var card: Dictionary = _item(view, "card")
	assert_str(str(card["title"])).is_equal("Cove")
	assert_str(str(card["meta"])).contains("Selected Over your shoulder")
	assert_dict(_item(view, "notice")).is_empty()


func test_continue_goes_back_to_the_location_and_selection() -> void:
	_services.memory.remember(SeMemory.LOCATION, LOCATION)
	_select_there("Shots/Wide")
	await _view()

	assert_bool(_services.commands.run(SeHomeArea.CONTINUE_COMMAND)).is_true()

	assert_array(_editor.opened).contains_exactly([LOCATION])
	assert_array(_editor.screens).contains_exactly(["3D"])
	# The editor opens it, then says so.
	var root: Node3D = auto_free(Node3D.new())
	var shots: Node3D = Node3D.new()
	shots.name = "Shots"
	root.add_child(shots)
	var wide: Marker3D = Marker3D.new()
	wide.name = "Wide"
	shots.add_child(wide)
	_editor.root = root
	_editor.root_path = LOCATION
	_services.location_opened(LOCATION)
	assert_object(_editor.selected).is_same(wide)


func test_there_is_nothing_to_continue_at_first() -> void:
	await _view()

	assert_bool(_services.commands.find(SeHomeArea.CONTINUE_COMMAND).is_enabled()).is_false()


func test_the_header_names_the_open_location() -> void:
	var view: SeDockView = await _view()
	assert_str(str(view.report()["location"])).is_equal("No location open")

	_services.location_opened(LOCATION)

	assert_str(str(view.report()["location"])).is_equal("Cove")


func test_a_long_location_name_does_not_widen_the_dock() -> void:
	var view: SeDockView = await _view()
	var before: float = view.get_combined_minimum_size().x

	_services.location_opened("res://a_very_long_location_name_that_no_header_could_hold.tscn")
	await get_tree().process_frame

	assert_float(view.get_combined_minimum_size().x).is_equal(before)


func test_a_chip_cuts_its_title_to_the_room_and_keeps_its_arrow() -> void:
	var slot: SeChipSlot = auto_free(SeChipSlot.new())
	add_child(slot)
	slot.size = Vector2(140.0, 32.0)

	slot.show_title("A very long location name that cannot fit")
	await get_tree().process_frame
	await get_tree().process_frame

	assert_str(slot.chip.text).starts_with("A ").ends_with("… ▾")
	assert_float(slot.chip.size.x).is_less_equal(140.0)
	assert_float(slot.chip.position.x + slot.chip.size.x).is_equal_approx(140.0, 0.5)
	# With room again the whole title is back.
	slot.size = Vector2(900.0, 32.0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_str(slot.chip.text).is_equal("A very long location name that cannot fit ▾")


func test_the_location_picker_opens_the_one_chosen() -> void:
	var view: SeDockView = await _view()
	_services.commands.run(SeDockView.LOCATION_COMMAND)

	assert_bool(view.location_picker().choose(LOCATION)).is_true()

	assert_array(_editor.opened).contains_exactly([LOCATION])


func test_the_location_picker_lists_the_recent_ones_first() -> void:
	var view: SeDockView = await _view()
	_services.location_opened(LOCATION)

	var items: Array[SePickerItem] = view.location_items()

	assert_str(items[0].id).is_equal(LOCATION)
	assert_str(items[0].group).is_equal("Recent")
	assert_str(items[1].group).is_equal("All")


func test_unsaved_work_shows_in_the_header_and_footer() -> void:
	var view: SeDockView = await _view()
	assert_bool(view.report()["unsaved_dot"]).is_false()

	_editor.unsaved_scenes = true
	view.refresh_saved()

	var report: Dictionary = view.report()
	assert_bool(report["unsaved_dot"]).is_true()
	assert_str(str(report["status"]["text"])).contains("1 unsaved")


func test_home_lists_the_keys_of_the_commands() -> void:
	var view: SeDockView = await _view()

	var keys: Array[String] = []
	for item: Dictionary in view.report()["items"]:
		if item["kind"] == "row":
			keys.append("%s %s" % [item["title"], item["secondary"]])

	assert_array(keys).contains(["Show Home Alt+Shift+1"])


func test_an_area_that_is_not_built_has_no_tab_and_no_entry_point() -> void:
	var view: SeDockView = await _view()

	var tabs: Array = view.report()["tabs"]
	assert_array(tabs).contains_exactly(["home"])
	assert_bool(_sections(view).has("What would you like to do?")).is_false()


func test_entry_points_come_from_the_areas_that_are_there() -> void:
	_services.areas.append_array(SeAreaRegistry.discover(FIXTURES))

	var view: SeDockView = await _view()

	assert_bool(_sections(view).has("What would you like to do?")).is_true()
	var row: Dictionary = {}
	for item: Dictionary in view.report()["items"]:
		if item["kind"] == "row" and item["title"] == "Compose a shot":
			row = item
	assert_str(str(row.get("secondary", ""))).is_equal("Direct")


func test_an_area_is_built_when_first_shown_and_idle_while_hidden() -> void:
	_services.areas.append_array(SeAreaRegistry.discover(FIXTURES))
	var view: SeDockView = await _view()
	var direct: SeArea = view.area(&"fixture_direct")
	assert_bool(direct.is_built()).is_false()

	_services.show_area(&"fixture_direct")
	assert_bool(direct.is_built()).is_true()
	assert_int(direct.get(&"refreshed")).is_equal(1)

	_services.show_area(&"home")
	_services.workspace.set_location("res://elsewhere.tscn")
	await get_tree().process_frame
	assert_int(direct.get(&"refreshed")).is_equal(1)

	_services.show_area(&"fixture_direct")
	assert_int(direct.get(&"refreshed")).is_equal(2)
	# And Home remembers it as where you were.
	assert_str(_services.memory.text(SeMemory.AREA)).is_equal("fixture_direct")


func test_a_new_tab_starts_at_its_top() -> void:
	_services.areas.append_array(SeAreaRegistry.discover(FIXTURES))
	var view: SeDockView = await _view()
	# Home tall enough to scroll, and scrolled well down.
	var tall: Control = auto_free(Control.new())
	tall.custom_minimum_size = Vector2(0, 4000)
	view.area(SeDockView.HOME).add_child(tall)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: ScrollContainer = _scroll_box(view)
	scroll.scroll_vertical = 1500
	assert_int(scroll.scroll_vertical).is_greater(0)

	_services.show_area(&"fixture_direct")
	assert_int(scroll.scroll_vertical).is_equal(0)

	# Showing the tab you're already on leaves you where you were.
	_services.show_area(SeDockView.HOME)
	await get_tree().process_frame
	await get_tree().process_frame
	scroll.scroll_vertical = 1500
	_services.show_area(SeDockView.HOME)
	assert_int(scroll.scroll_vertical).is_equal(1500)


func _home_alone() -> Array[SeAreaRegistry.Info]:
	var found: Array[SeAreaRegistry.Info] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME:
			found.append(info)
	return found


# Remembers the cove with [param node_path] selected in it.
func _select_there(node_path: String) -> void:
	_services.memory.remember(SeMemory.SELECTION, node_path)
	_services.memory.remember(SeMemory.SELECTION_AT, LOCATION)


func _view() -> SeDockView:
	var view: SeDockView = auto_free(SeDockView.new(_services))
	view.size = Vector2(420, 900)
	add_child(view)
	await get_tree().process_frame
	await get_tree().process_frame
	return view


# The scroll box every area sits in.
func _scroll_box(view: SeDockView) -> ScrollContainer:
	return view.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer


# The first thing of [param kind] on screen, or an empty dictionary.
func _item(view: SeDockView, kind: String) -> Dictionary:
	for item: Dictionary in view.report()["items"]:
		if item["kind"] == kind:
			return item
	return {}


func _sections(view: SeDockView) -> Array[String]:
	var found: Array[String] = []
	for item: Dictionary in view.report()["items"]:
		if item["kind"] == "section":
			found.append(str(item["title"]))
	return found
