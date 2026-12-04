extends GameTestSuite
## The Direct area in a dock: what it shows for a location, and what its
## commands offer for what is selected.

const PATH: String = "res://scenes/direct_area_room.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _room: Node3D


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = SeAreaRegistry.discover()
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(340, 1200)
	add_child(_view)
	_room = auto_free(Node3D.new())
	_room.name = "Room"
	_room.scene_file_path = PATH
	var shot: Camera3D = Camera3D.new()
	shot.name = "Wide"
	shot.add_to_group(&"shots")
	_room.add_child(shot)
	var mark: Marker3D = Marker3D.new()
	mark.name = "ByTheDoor"
	mark.add_to_group(&"marks")
	_room.add_child(mark)
	add_child(_room)
	_editor.root = _room
	_editor.root_path = PATH
	_editor.camera = auto_free(Camera3D.new())
	add_child(_editor.camera)


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_with_no_location_it_says_to_open_one() -> void:
	_editor.root = null
	_editor.root_path = ""
	await _show()

	var notice: Dictionary = _first("notice")
	assert_str(str(notice["text"])).contains("Open a location")
	assert_str(str(notice["action"])).is_equal("Choose a location…")


func test_it_lists_the_shots_as_tiles_and_the_marks_as_rows() -> void:
	_services.location_opened(PATH)
	await _show()

	assert_str(str(_first("tile")["title"])).is_equal("Wide")
	assert_str(str(_first("row")["title"])).is_equal("By the door")
	assert_str(str(_first("card")["title"])).is_equal("Nothing selected")


func test_a_selected_shot_has_look_through_first() -> void:
	_services.location_opened(PATH)
	await _show()

	_services.workspace.set_selection(
			WorkspaceThing.from_node(_room.get_node("Wide"), _room))
	await get_tree().process_frame

	var card: Dictionary = _first("card")
	assert_str(str(card["kicker"])).is_equal("Selected · shot")
	assert_str(str(card["title"])).is_equal("Wide")
	var actions: Array = card["actions"]
	var labels: Array = actions.map(
			func(action: Dictionary) -> String: return action["label"])
	assert_array(labels).contains_exactly(["Look through", "Set to my view", "New push-in"])
	assert_str(str(_first("tile")["selected"])).is_equal("true")
	assert_bool(_services.commands.find(SeDirectArea.LOOK_THROUGH).is_enabled()).is_true()
	assert_bool(_services.commands.find(SeDirectArea.GO_TO_MARK).is_enabled()).is_false()


func test_new_shot_asks_for_a_name_and_adds_it() -> void:
	_services.location_opened(PATH)
	await _show()

	_services.commands.run(SeDirectArea.NEW_SHOT)
	var prompt: SeNamePrompt = _view.find_children("*", "PopupPanel", true, false) \
			.filter(func(node: Node) -> bool: return node is SeNamePrompt)[0]
	assert_bool(prompt.visible).is_true()
	prompt.write("Low and wide")
	prompt.accept()

	assert_bool(_room.has_node("Shots/LowAndWide")).is_true()


# Shows Direct and lets it build and refresh.
func _show() -> void:
	_services.show_area(&"direct")
	await get_tree().process_frame
	await get_tree().process_frame


# The first thing of [param kind] the dock shows.
func _first(kind: String) -> Dictionary:
	var items: Array = _view.report()["items"]
	for item: Dictionary in items:
		if item.get("kind") == kind:
			return item
	return {}
