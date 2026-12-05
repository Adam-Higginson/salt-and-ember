extends GameTestSuite
## The Driver works the dock through request files, for testing the real editor.


# A bottom panel's content with a picker of its own.
class PickerContent:
	extends VBoxContainer
	var _picker: SePicker = SePicker.new()


	func _init() -> void:
		add_child(_picker)


	func picker() -> SePicker:
		return _picker


var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _driver: SeDriver
var _folder: String


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	# Home and a stand-in, whatever areas have been built since.
	_services.areas = SeAreaRegistry.discover("res://tests/fixtures/salt_ember_areas")
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME:
			_services.areas.push_front(info)
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(420, 900)
	add_child(_view)
	_folder = "user://se_drive%s_%d" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_driver = auto_free(SeDriver.new(_services, _view, _folder))
	add_child(_driver)
	# Home builds once the dock is on screen.
	await get_tree().process_frame
	await get_tree().process_frame


func after_test() -> void:
	_services.shutdown()
	# Lets rows queued for freeing go before orphans are counted.
	await get_tree().process_frame
	for box: String in ["inbox", "outbox"]:
		for file: String in DirAccess.get_files_at(_folder.path_join(box)):
			DirAccess.remove_absolute(_folder.path_join(box).path_join(file))
		DirAccess.remove_absolute(_folder.path_join(box))
	DirAccess.remove_absolute(_folder)


func test_it_says_what_can_be_seen() -> void:
	var reply: Dictionary = await _driver.answer({"do": "state"})

	assert_bool(reply["ok"]).is_true()
	assert_str(str(reply["state"]["area"])).is_equal("home")


func test_it_presses_a_button_on_screen() -> void:
	var reply: Dictionary = await _driver.answer({"do": "press", "label": "Choose a location…"})

	assert_bool(reply["ok"]).is_true()
	var picker: Dictionary = reply["state"]["picker"]
	var items: Array = picker["items"]
	assert_array(items).is_not_empty()


func test_it_says_why_it_could_not() -> void:
	var missing: Dictionary = await _driver.answer({"do": "press", "label": "Dance"})
	var greyed: Dictionary = await _driver.answer({"do": "command", "id": "home.continue"})
	var unknown: Dictionary = await _driver.answer({"do": "juggle"})
	var area: Dictionary = await _driver.answer({"do": "area", "id": "kitchen"})

	assert_str(str(missing["error"])).contains("No button")
	assert_str(str(greyed["error"])).contains("didn't run")
	assert_str(str(unknown["error"])).contains("Unknown")
	assert_str(str(area["error"])).contains("No area")


func test_a_key_press_goes_through_godot_s_input() -> void:
	var reply: Dictionary = await _driver.answer({"do": "key", "keys": "Alt+Shift+3"})

	assert_bool(reply["ok"]).is_true()
	assert_str(str(reply["state"]["area"])).is_equal("fixture_direct")


func test_it_reports_how_long_things_took() -> void:
	var reply: Dictionary = await _driver.answer({"do": "state"})

	var timings: Dictionary = reply["timings"]
	assert_bool(timings.has("area refresh")).is_true()


func test_a_request_file_is_answered_under_the_same_name() -> void:
	var request: FileAccess = FileAccess.open(_folder.path_join("inbox/one.json"), FileAccess.WRITE)
	request.store_string(JSON.stringify({"do": "state"}))
	request.close()
	var answer: String = _folder.path_join("outbox/one.json")
	var deadline: int = Time.get_ticks_msec() + 10000

	while not FileAccess.file_exists(answer) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

	var reply: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(answer))
	assert_bool(reply["ok"]).is_true()
	assert_bool(FileAccess.file_exists(_folder.path_join("inbox/one.json"))).is_false()


func test_choose_goes_to_a_bottom_panel_s_picker_while_it_is_up() -> void:
	var panel: SePanel = _services.add_panel(&"fixture", "Fixture",
			func() -> Control: return PickerContent.new())
	auto_free(panel)
	add_child(panel)
	var content: PickerContent = panel.content()
	var picked: Array[String] = []
	content.picker().picked.connect(func(id: String) -> void: picked.append(id))
	var offered: Array[SePickerItem] = [SePickerItem.new("one", "One")]
	content.picker().set_items(offered)
	assert_object(panel.open_picker()).is_null()
	content.picker().open_under(panel)
	assert_object(panel.open_picker()).is_same(content.picker())

	var reply: Dictionary = await _driver.answer({"do": "choose", "id": "one"})

	assert_bool(reply["ok"]).is_true()
	assert_array(picked).contains_exactly(["one"])


func test_a_name_is_typed_into_a_name_row_on_a_panel() -> void:
	var panel: SePanel = _services.add_panel(&"names", "Names",
			func() -> Control: return SeNameRow.new("Name it", "Make"))
	auto_free(panel)
	add_child(panel)
	var row: SeNameRow = panel.content()
	var given: Array[String] = []
	row.named.connect(func(text: String) -> void: given.append(text))

	var reply: Dictionary = await _driver.answer(
			{"do": "name", "placeholder": "Name it", "text": "Oil"})

	assert_bool(reply["ok"]).is_true()
	assert_array(given).contains_exactly(["Oil"])
	assert_str(str((await _driver.answer({"do": "name", "placeholder": "Other",
			"text": "x"}))["error"])).contains("No name field")


func test_choose_goes_to_a_chooser_an_area_has_open_in_the_dock() -> void:
	var chooser: SePicker = SePicker.new()
	_view.add_child(chooser)
	var picked: Array[String] = []
	chooser.picked.connect(func(id: String) -> void: picked.append(id))
	var offered: Array[SePickerItem] = [SePickerItem.new("one", "One")]
	chooser.set_items(offered)
	chooser.open_under(_view)

	var reply: Dictionary = await _driver.answer({"do": "choose", "id": "one"})

	assert_bool(reply["ok"]).is_true()
	assert_array(picked).contains_exactly(["one"])
