extends GameTestSuite
## The Play area in the dock, with a stand-in editor: choosing a moment, what
## Now playing and This run show, and the F7/F8 choice.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _area: SePlayArea
var _launch: String


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_give_godot_its_keys()
	_services = SeServices.new(_editor)
	_services.areas = SeAreaRegistry.discover()
	_launch = "user://se_play_launch%s_%d.cfg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_services.player.launch_path = _launch
	_services.player.pictures_dir = "user://se_play_pictures%d" % OS.get_process_id()


func after_test() -> void:
	_services.shutdown()
	if FileAccess.file_exists(_launch):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_launch))
	await get_tree().process_frame


func test_it_offers_the_chosen_moment_and_what_it_does() -> void:
	_services.workspace.set_moment(&"workshop")
	await _open()

	assert_str(_text_of("Start from")).contains("Workshop: try things out")
	var buttons: Array = _item("buttons")["buttons"]
	assert_array(buttons.map(func(each: Dictionary) -> String: return each["label"])) \
			.contains_exactly(["Play", "Stop", "Replay this part", "Restart the moment",
			"Picture", "Game inside Godot"])
	assert_str(str(_item("notice")["text"])).is_equal(
			"Nothing is running. Press Play to start the moment.")


func test_with_nothing_running_only_play_can_be_pressed() -> void:
	await _open()

	assert_bool(_services.commands.find(SePlayArea.PLAY).is_enabled()).is_true()
	for id: StringName in [SePlayArea.STOP, SePlayArea.REPLAY, SePlayArea.RESTART,
			SePlayArea.PICTURE]:
		assert_bool(_services.commands.find(id).is_enabled()).is_false()


func test_it_starts_from_the_last_moment_or_the_open_locations_first() -> void:
	await _open()
	assert_str(String(_area.chosen().id)).is_not_empty()

	_services.location_opened(WORKSHOP)
	assert_str(String(_area.chosen().id)).is_equal("workshop")
	_services.memory.remember(SeMemory.MOMENT, "home_stew")
	assert_str(String(_area.chosen().id)).is_equal("home_stew")


func test_the_picker_groups_moments_by_chapter_and_choosing_one_keeps_it() -> void:
	await _open()

	_services.commands.run(SePlayArea.CHOOSE)
	var items: Array = _panel().picker().se_report()["items"]
	var workshop: Array = items.filter(func(each: Dictionary) -> bool: return each["id"] == "workshop")
	assert_str(str(workshop[0]["group"])).is_equal("Workshop")
	# The heading says "Workshop", so the line doesn't say it again.
	assert_str(str(workshop[0]["label"])).is_equal("Try things out")
	assert_bool(_panel().picker().choose("workshop")).is_true()

	assert_str(String(_services.workspace.moment)).is_equal("workshop")
	assert_str(_services.memory.text(SeMemory.MOMENT)).is_equal("workshop")


func test_play_starts_the_chosen_moment() -> void:
	_services.workspace.set_moment(&"workshop")
	await _open()

	assert_bool(_services.commands.run(SePlayArea.PLAY)).is_true()

	assert_array(_editor.played).contains_exactly([WORKSHOP])
	assert_bool(_services.commands.find(SePlayArea.STOP).is_enabled()).is_true()


func test_unsaved_work_is_asked_about_in_the_dock() -> void:
	_services.workspace.set_moment(&"workshop")
	_editor.unsaved_paths = PackedStringArray([WORKSHOP])
	await _open()

	_services.commands.run(SePlayArea.PLAY)

	var banner: Dictionary = _item("banner")
	assert_str(str(banner["text"])).contains("Not saved yet: Workshop (the scene)")
	var actions: PackedStringArray = banner["actions"]
	assert_array(Array(actions)).contains_exactly(["Save all and continue", "Cancel"])
	assert_bool(_services.commands.find(SePlayArea.PLAY).is_enabled()).is_false()

	_services.save_first.save_all_and_continue()

	assert_array(_editor.played).contains_exactly([WORKSHOP])
	assert_dict(_item("banner")).is_empty()


func test_now_playing_follows_the_game() -> void:
	await _open()
	_services.link.session_started()
	_services.link.receive(LinkMessages.STARTED, [LinkMessages.started(&"workshop")])
	_services.link.receive(LinkMessages.NOW, [LinkMessages.now("workshop", "start", 12,
			"So this is the workshop.", "twin", "twin_close", true,
			[LinkMessages.clip("bell_swings", 1.0, 2.0)] as Array[Dictionary],
			{"title": "Sunset (placeholder)", "position": 1.0, "length": 90.0, "loop": true},
			PackedStringArray(["bell"]))])

	var facts: PackedStringArray = _facts()
	assert_str(facts[0]).contains("Workshop: try things out")
	assert_str(facts[1]).contains("Your twin: “So this is the workshop.”")
	assert_str(facts[1]).contains("Line 1 of")
	assert_str(facts[2]).is_equal("Shot · Twin close")
	assert_str(facts[3]).is_equal("Move · Bell swings · 1.0 of 2.0 s")
	assert_str(facts[4]).contains("Music · Sunset (placeholder) · 0:01 of 1:30")
	assert_str(facts[5]).is_equal("Sound · Bell")
	assert_str(facts[6]).contains("Waiting for you")
	assert_str(str(_view.report()["status"]["text"])).contains("▶ Playing: Workshop")
	assert_bool(_view.report()["playing"]).is_true()


func test_a_game_playing_nothing_says_so_and_stopping_clears_it() -> void:
	await _open()
	_services.link.session_started()

	assert_array(Array(_facts())).contains(["Nothing is playing: the game is yours."])

	_services.link.session_stopped()
	assert_array(Array(_facts())).not_contains(["Nothing is playing: the game is yours."])
	assert_bool(_view.report()["playing"]).is_false()


func test_a_game_frozen_on_an_error_is_explained() -> void:
	await _open()
	_services.link.session_started()

	_services.link.session_broken(true)

	assert_str(str(_item("notice")["text"])).contains("stopped on an error")
	assert_bool(_services.commands.find(SePlayArea.REPLAY).is_enabled()).is_false()


func test_this_runs_errors_are_listed_plainly_and_open_the_script() -> void:
	await _open()
	assert_array(Array(_facts())).contains(["Nothing has run yet."])
	_services.link.session_started()
	assert_array(Array(_facts())).contains(["No problems in this run"])

	_services.link.receive(LinkMessages.ERROR, [LinkMessages.problem(
			"Cannot call method 'open' on a null value.", "script", "res://scripts/a.gd", 7)])

	var row: Dictionary = _fact_starting("Something the game needed")
	assert_str(str(row["secondary"])).is_equal("a.gd, line 7")
	assert_str(str(row["action"])).is_equal("Open")

	# The same thing said again (the moment restarted) is one row.
	_services.link.receive(LinkMessages.ERROR, [LinkMessages.problem(
			"Cannot call method 'open' on a null value.", "script", "res://scripts/a.gd", 7)])
	var rows: Array = Array(_facts()).filter(
			func(text: String) -> bool: return text.begins_with("Something the game needed"))
	assert_int(rows.size()).is_equal(1)


func test_a_message_the_dock_caused_is_said_on_the_status_line() -> void:
	await _open()
	var said: Array[String] = []
	_services.status_message.connect(func(text: String, _bad: bool) -> void: said.append(text))
	_services.link.session_started()

	_services.link.receive(LinkMessages.ERROR, [LinkMessages.problem("Nothing to replay.")])

	assert_array(said).contains(["Nothing to replay."])


func test_a_picture_is_offered_to_look_at() -> void:
	await _open()
	_services.link.session_started()
	_services.link.send = func(_message: String, _data: Array) -> bool: return true

	assert_bool(_services.commands.run(SePlayArea.PICTURE)).is_true()
	_services.link.receive(LinkMessages.PICTURE, [LinkMessages.picture("C:/pics/a.png")])

	var row: Dictionary = _fact_starting("Picture saved")
	assert_str(str(row["secondary"])).is_equal("a.png")
	assert_str(str(row["action"])).is_equal("Show it")


func test_f7_and_f8_are_only_ours_once_godots_keys_are_moved() -> void:
	await _open()
	var restart: SeCommand = _services.commands.find(SePlayArea.RESTART)
	var replay: SeCommand = _services.commands.find(SePlayArea.REPLAY)
	assert_int(restart.keys).is_equal(SePlayArea.RESTART_KEY)
	assert_str(str(_item_with("notice", "closes the game")["action"])) \
			.is_equal("Use F7 and F8 for Restart and Replay")

	assert_bool(_services.commands.run(SePlayArea.MOVE_KEYS)).is_true()

	var engine: SeEngineKeys = SeEngineKeys.new(_editor)
	assert_bool(engine.are_ours()).is_true()
	assert_int(restart.keys).is_equal(KEY_F7)
	assert_int(replay.keys).is_equal(KEY_F8)
	# The buttons' tooltips name the new keys too.
	assert_str(_button_for(SePlayArea.RESTART).tooltip_text).is_equal(restart.hint())
	assert_str(_button_for(SePlayArea.REPLAY).tooltip_text).is_equal(replay.hint())
	assert_str(str(_item_with("notice", "Shift+F7")["action"])) \
			.is_equal("Put Godot's keys back")
	assert_bool(_services.commands.find(SePlayArea.MOVE_KEYS).is_enabled()).is_false()

	assert_bool(_services.commands.run(SePlayArea.KEYS_BACK)).is_true()

	assert_bool(engine.are_free()).is_false()
	assert_int(restart.keys).is_equal(SePlayArea.RESTART_KEY)
	assert_str(_button_for(SePlayArea.RESTART).tooltip_text).is_equal(restart.hint())


func test_keys_the_user_set_themselves_are_left_alone() -> void:
	_editor.shortcuts[SeEngineKeys.PAUSE] = [_key(KEY_PAUSE)]
	_editor.shortcuts[SeEngineKeys.STOP] = [_key(KEY_END)]
	await _open()

	assert_int(_services.commands.find(SePlayArea.REPLAY).keys).is_equal(KEY_F8)
	assert_bool(_services.commands.find(SePlayArea.KEYS_BACK).is_enabled()).is_false()
	assert_bool(_services.commands.find(SePlayArea.MOVE_KEYS).is_enabled()).is_false()


func test_a_key_with_ctrl_is_not_the_plain_one() -> void:
	var engine: SeEngineKeys = SeEngineKeys.new(_editor)
	var ctrl: InputEventKey = _key(KEY_F8)
	ctrl.ctrl_pressed = true
	_editor.shortcuts[SeEngineKeys.STOP] = [ctrl]
	_editor.shortcuts[SeEngineKeys.PAUSE] = [_key(KEY_PAUSE)]

	assert_bool(engine.are_free()).is_true()
	assert_bool(engine.are_ours()).is_false()


func test_the_game_tabs_tick_box_chooses_where_it_runs() -> void:
	_editor.game_menu = _game_menu()
	await _open()
	var toggle: Dictionary = _button("Game inside Godot")
	assert_bool(toggle["enabled"]).is_true()
	assert_bool(toggle["on"]).is_false()

	assert_bool(_services.commands.run(SePlayArea.INSIDE)).is_true()

	# Embedded and no longer floating in a window of its own.
	assert_bool(_editor.game_menu.is_item_checked(0)).is_true()
	assert_bool(_editor.game_menu.is_item_checked(1)).is_false()
	assert_bool(_button("Game inside Godot")["on"]).is_true()

	_services.commands.run(SePlayArea.INSIDE)
	assert_bool(_editor.game_menu.is_item_checked(0)).is_false()


func test_it_says_where_to_tick_when_it_cant() -> void:
	await _open()
	assert_bool(_button("Game inside Godot")["enabled"]).is_false()

	var window: SeGameWindow = SeGameWindow.new(_editor)
	assert_str(window.why_not()).contains("Embed Game on Next Play")
	_editor.settings[SeGameWindow.MODE_SETTING] = 1
	assert_str(window.why_not()).contains("every project")


# A button as wide as its words once pushed the whole dock wider at half screen.
func test_nothing_in_it_widens_the_dock() -> void:
	await _open()
	# The dock at its narrowest, less the margin each side of an area.
	var room: float = float(SeStyle.px(SeStyle.DOCK_WIDTH - 2 * SeStyle.SPACE_S))
	assert_float(_area.get_combined_minimum_size().x).is_less_equal(room)

	_services.commands.run(SePlayArea.MOVE_KEYS)
	await get_tree().process_frame

	assert_float(_area.get_combined_minimum_size().x).is_less_equal(room)


func test_it_leaves_the_commands_own_refresh_for_others_to_connect() -> void:
	await _open()

	# The Script panel connects it: a second connection would be an error.
	assert_bool(_services.link.broken_changed.is_connected(
			_services.commands.refresh.unbind(1))).is_false()


func test_home_offers_playing_from_a_moment() -> void:
	var view: SeDockView = await _view_of_all()

	var items: Array = view.report()["items"]
	var rows: Array = items.filter(func(each: Dictionary) -> bool:
			return each["kind"] == "row" and each["title"] == "Play from a moment")
	assert_int(rows.size()).is_equal(1)


func _open() -> void:
	_view = await _view_of_all()
	_view.show_area(&"play")
	await get_tree().process_frame
	await get_tree().process_frame
	_area = _view.area(&"play") as SePlayArea


func _view_of_all() -> SeDockView:
	var view: SeDockView = auto_free(SeDockView.new(_services))
	view.size = Vector2(420, 1400)
	add_child(view)
	await get_tree().process_frame
	await get_tree().process_frame
	return view


func _item(kind: String) -> Dictionary:
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			return item
	return {}


func _item_with(kind: String, text: String) -> Dictionary:
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind and str(item.get("text", "")).contains(text):
			return item
	return {}


func _facts() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == "fact":
			found.append(str(item["text"]))
	return found


func _fact_starting(start: String) -> Dictionary:
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == "fact" and str(item["text"]).begins_with(start):
			return item
	return {}


# Everything on screen after the section [param heading], as one string.
func _text_of(heading: String) -> String:
	var said: PackedStringArray = PackedStringArray()
	var under: bool = false
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == "section":
			under = str(item["title"]) == heading
		elif under:
			said.append(str(item))
	# The chooser is a button, so its words are only on the button itself.
	for button: Button in _area.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			said.append(button.text)
	return " ".join(said)


func _button(label: String) -> Dictionary:
	for button: Dictionary in _item("buttons")["buttons"]:
		if button["label"] == label:
			return button
	return {}


func _give_godot_its_keys() -> void:
	_editor.shortcuts[SeEngineKeys.PAUSE] = [_key(KEY_F7)]
	_editor.shortcuts[SeEngineKeys.STOP] = [_key(KEY_F8)]


func _key(code: Key) -> InputEventKey:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	return key


# The Game tab's menu as Godot builds it: ticking an item ticks it.
func _game_menu() -> PopupMenu:
	var menu: PopupMenu = auto_free(PopupMenu.new())
	menu.add_check_item("Embed Game on Next Play", 6)
	menu.add_check_item("Make Game Workspace Floating on Next Play", 7)
	menu.set_item_checked(1, true)
	menu.set_item_disabled(1, true)
	menu.id_pressed.connect(func(id: int) -> void:
			var index: int = menu.get_item_index(id)
			menu.set_item_checked(index, not menu.is_item_checked(index))
			if id == 6:
				menu.set_item_disabled(1, not menu.is_item_checked(0)))
	return menu


func _panel() -> SePlayPanel:
	return _area.loaded() as SePlayPanel


func _button_for(id: StringName) -> SeCommandButton:
	for node: Node in _panel().find_children("*", "Button", true, false):
		var button: SeCommandButton = node as SeCommandButton
		if button != null and button.command_id() == id:
			return button
	return null
