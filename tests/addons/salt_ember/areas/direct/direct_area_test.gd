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


func test_its_commands_are_asked_about_without_making_the_panel() -> void:
	_services.location_opened(PATH)
	_services.workspace.set_selection(
			WorkspaceThing.from_node(_room.get_node("Wide"), _room))
	await get_tree().process_frame

	for id: StringName in [SeDirectArea.LOOK_THROUGH, SeDirectArea.SET_TO_VIEW,
			SeDirectArea.NEW_SHOT]:
		assert_bool(_services.commands.find(id).is_enabled()).is_true()
	for id: StringName in [SeDirectArea.STOP_LOOKING, SeDirectArea.GO_TO_MARK,
			SeDirectArea.OPEN_TIMELINE, SeDirectArea.STOP_PREVIEW]:
		assert_bool(_services.commands.find(id).is_enabled()).is_false()
	assert_object(_area().panel).is_null()


func test_a_command_run_before_direct_was_shown_does_its_work() -> void:
	_services.location_opened(PATH)
	_services.workspace.set_selection(
			WorkspaceThing.from_node(_room.get_node("Wide"), _room))

	assert_bool(_services.commands.run(SeDirectArea.LOOK_THROUGH)).is_true()

	assert_object(_panel().director().looking()).is_same(_room.get_node("Wide"))
	assert_bool(_services.commands.find(SeDirectArea.STOP_LOOKING).is_enabled()).is_true()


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


func test_looking_through_a_shot_no_name_is_asked_for_only_to_be_refused() -> void:
	_editor.preview_tick = auto_free(CheckBox.new())
	add_child(_editor.preview_tick)
	_editor.preview_tick.button_pressed = true
	_services.location_opened(PATH)
	await _show()

	_services.commands.run(SeDirectArea.NEW_MARK)
	_services.commands.run(SeDirectArea.NEW_SHOT)

	for node: Node in _view.find_children("*", "PopupPanel", true, false):
		if node is SeNamePrompt:
			assert_bool((node as SeNamePrompt).visible).is_false()


func test_the_game_frame_is_over_the_view_only_while_direct_is_shown() -> void:
	_give_a_view(Vector2(1000, 1500))
	_services.location_opened(PATH)
	await _show()

	var overlay: SeFrameOverlay = _overlay()
	assert_bool(overlay.visible).is_true()
	assert_str(overlay.badge()).is_equal("Game frame 16:9")

	_services.show_area(&"home")
	await get_tree().process_frame
	await get_tree().process_frame

	assert_bool(overlay.visible).is_false()


func test_looking_through_a_camera_in_a_tall_view_shows_the_whole_shot() -> void:
	_give_a_view(Vector2(1000, 1500))
	_editor.preview_tick = auto_free(CheckBox.new())
	add_child(_editor.preview_tick)
	_services.location_opened(PATH)
	await _show()
	var director: SeDirector = _panel().director()

	await director.look_through(_room.get_node("Wide") as Node3D)
	await get_tree().process_frame

	assert_bool(_overlay().showing_shot()).is_true()
	assert_str(_overlay().badge()).contains("Looking through: Wide")

	# A view wide enough holds the whole shot in Godot's own Preview.
	_editor.panel.size = Vector2(1600, 800)
	await get_tree().process_frame

	assert_bool(_overlay().showing_shot()).is_false()


func test_moving_your_view_takes_a_marker_shot_s_picture_away() -> void:
	_give_a_view(Vector2(1600, 800))
	var door: Marker3D = Marker3D.new()
	door.name = "Door"
	door.add_to_group(&"shots")
	door.position = Vector3(1, 1, 1)
	_room.add_child(door)
	_services.location_opened(PATH)
	await _show()

	await _panel().director().look_through(door)
	await get_tree().process_frame
	assert_bool(_overlay().showing_shot()).is_true()

	_editor.camera.global_position += Vector3(0, 0, 1)
	await get_tree().process_frame
	await get_tree().process_frame

	assert_bool(_overlay().showing_shot()).is_false()
	assert_str(_overlay().badge()).is_equal("Moving: Door")


func test_someone_who_cant_be_moved_isnt_offered_a_mark() -> void:
	_stand_someone("Owned", "res://data/people/heron.tres", true)
	_stand_someone("Inner", "res://data/people/wren.tres", false)
	_services.location_opened(PATH)
	await _show()

	_services.workspace.set_selection(
			WorkspaceThing.from_node(_room.get_node("Inner"), _room))
	await get_tree().process_frame

	var card: Dictionary = _first("card")
	assert_str(str(card["meta"])).contains("another scene")
	var actions: Array = card["actions"]
	assert_array(actions.map(
			func(action: Dictionary) -> String: return action["label"])) \
			.contains_exactly(["Preview a performance…"])

	_services.workspace.set_selection(
			WorkspaceThing.from_node(_room.get_node("ByTheDoor"), _room))
	await get_tree().process_frame
	_services.commands.run(SeDirectArea.PUT_SOMEONE)

	var offered: Array = _first("picker")["items"]
	assert_array(offered.map(func(item: Dictionary) -> String: return item["id"])) \
			.contains_exactly(["Owned"])


func test_a_player_s_timeline_opens_at_the_move_last_open() -> void:
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Moves"
	player.add_to_group(&"clips")
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"bell_swings", Animation.new())
	library.add_animation(&"closer_in", Animation.new())
	player.add_animation_library(&"", library)
	_room.add_child(player)
	_services.location_opened(PATH)
	await _show()
	_services.workspace.set_selection(WorkspaceThing.from_node(player, _room))
	await get_tree().process_frame

	_services.commands.run(SeDirectArea.OPEN_TIMELINE)
	player.assigned_animation = "closer_in"
	_services.commands.run(SeDirectArea.OPEN_TIMELINE)

	assert_array(_editor.animations_shown).contains_exactly([&"bell_swings", &"closer_in"])


func test_a_timeline_s_card_leads_to_adding_music_to_it() -> void:
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Moves"
	player.add_to_group(&"clips")
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"bell_swings", Animation.new())
	player.add_animation_library(&"", library)
	_room.add_child(player)
	player.owner = _room
	_services.location_opened(PATH)
	await _show()
	_services.workspace.set_selection(WorkspaceThing.from_node(player, _room))
	await get_tree().process_frame

	assert_bool(_services.commands.run(SeDirectArea.ADD_AUDIO)).is_true()

	assert_array(_editor.animations_shown).contains([&"bell_swings"])
	assert_str(String(_view.current_area())).is_equal("audio")


# Someone in the room: part of it if [param owned], else of a scene inside it.
func _stand_someone(node_name: String, person: String, owned: bool) -> void:
	var script: GDScript = GDScript.new()
	script.source_code = "extends Node3D\nvar person: Resource\n"
	script.reload()
	var someone: Node3D = Node3D.new()
	someone.name = node_name
	someone.set_script(script)
	someone.set(&"person", load(person))
	_room.add_child(someone)
	if owned:
		someone.owner = _room


# A stand-in for the editor's 3D view, [param size] big, to draw over.
func _give_a_view(size: Vector2) -> void:
	_editor.panel = auto_free(Control.new())
	_editor.panel.size = size
	add_child(_editor.panel)


func _area() -> SeDirectArea:
	return _view.find_children("*", "", true, false).filter(
			func(node: Node) -> bool: return node is SeDirectArea)[0]


func _overlay() -> SeFrameOverlay:
	return _editor.panel.get_children().filter(
			func(node: Node) -> bool: return node is SeFrameOverlay)[0]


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


func _panel() -> SeDirectPanel:
	return _area().loaded() as SeDirectPanel
