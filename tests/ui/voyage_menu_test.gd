extends GameTestSuite
## Tests for choosing a voyage on the title screen (#877): which slot New Game
## takes, that giving one up and deleting ask first, and that a voyage that
## can't be read can't be picked to carry on.

var _menu: VoyageMenu
var _asked: Array[String] = []


func before_test() -> void:
	use_test_saves()
	erase_test_save()
	_asked = []


func after_test() -> void:
	get_tree().paused = false
	use_test_saves()
	erase_test_save()
	Game.set_hero_name("")
	# The cards filled again are freed at the end of the frame.
	await get_tree().process_frame


func test_the_menu_says_which_build_this_is_until_it_is_left() -> void:
	_open()
	var tag: BuildTag = _menu.find_child("BuildTag", true, false) as BuildTag
	assert_str(tag.shown_text()).is_equal(BuildInfo.label())
	_menu.hide()
	assert_bool(tag.is_showing).is_false()
	_menu.show()
	assert_bool(tag.is_showing).is_true()
	_press("NewGame")
	assert_bool(tag.is_showing).is_false()


func test_new_game_takes_the_first_empty_slot() -> void:
	_fill([1])
	_open()
	_press("NewGame")
	assert_array(_asked).is_equal(["new"])
	assert_int(_menu.chosen_slot).is_equal(2)


func test_with_every_slot_taken_new_game_asks_which_to_give_up() -> void:
	_fill([1, 2, 3])
	_open()
	_press("NewGame")
	assert_array(_asked).is_empty()
	_press("Slot3/Card")
	assert_bool(get_tree().paused).is_true()
	_answer(false)
	assert_array(_asked).is_empty()
	_press("Slot2/Card")
	_answer(true)
	assert_array(_asked).is_equal(["new"])
	assert_int(_menu.chosen_slot).is_equal(2)
	# Not gone yet: the new character hasn't been named.
	assert_bool(VoyageSlots.summary(2).can_continue()).is_true()


func test_continue_takes_the_newest_and_a_card_takes_its_own() -> void:
	_fill([1, 2])
	_open()
	_press("Continue")
	assert_int(_menu.chosen_slot).is_equal(2)
	_open()
	_press("Voyages")
	_press("Slot1/Card")
	assert_int(_menu.chosen_slot).is_equal(1)
	assert_array(_asked).is_equal(["continue", "continue"])


func test_deleting_asks_first_and_the_last_one_leaves_nothing_to_continue() -> void:
	_fill([1])
	_open()
	_press("Voyages")
	_press("Slot1/Beside/Delete")
	assert_object(get_viewport().gui_get_focus_owner()).is_same(_node("NoButton"))
	# The mouse passing over a card behind the question leaves it be.
	(_node("Slot1/Card") as Button).mouse_entered.emit()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(_node("NoButton"))
	_answer(false)
	assert_bool(VoyageSlots.summary(1).can_continue()).is_true()
	_press("Slot1/Beside/Delete")
	_answer(true)
	assert_bool(VoyageSlots.summary(1).is_empty()).is_true()
	assert_bool((_node("Continue") as Button).disabled).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(_node("Slot1/Card"))


func test_a_voyage_that_cannot_be_read_can_only_be_deleted_or_replaced() -> void:
	for slot: int in range(1, VoyageSlots.COUNT + 1):
		var file: FileAccess = FileAccess.open(VoyageSlots.path_of(slot), FileAccess.WRITE)
		file.store_string("not a voyage {")
		file.close()
	_open()
	_press("Voyages")
	assert_bool((_node("Slot1/Card") as Button).disabled).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(_node("Slot1/Beside/Delete"))
	_menu._close_voyages()
	_press("NewGame")
	assert_bool((_node("Slot1/Card") as Button).disabled).is_false()


func test_the_title_has_the_presets_and_every_picture_setting_on_its_own_page() -> void:
	_fill([])
	_open()
	_press("Settings")
	_press("Advancedgraphics")
	var scale: Button = _node("RenderScale") as Button
	assert_bool(scale.is_visible_in_tree()).is_true()
	for row: GraphicsRows.Row in GraphicsRows.all():
		assert_object(_node(row.name)).is_not_null()
	scale.pressed.emit()
	assert_str(scale.text).is_equal(GameSettings.render_scale_text())
	# Back one page at a time.
	for page: String in ["Settings", "Main"]:
		var press: InputEventAction = InputEventAction.new()
		press.action = &"ui_cancel"
		press.pressed = true
		_menu._unhandled_input(press)
		assert_bool((_node("Fullscreen") as Control).is_visible_in_tree()) \
				.is_equal(page == "Settings")
	assert_bool((_node("NewGame") as Control).is_visible_in_tree()).is_true()
	GameSettings.restore_defaults()


func _fill(slots: Array[int]) -> void:
	for slot: int in slots:
		Game.set_hero_name("Ola")
		VoyageSlots.begin(slot)


func _open() -> void:
	_menu = VoyageMenu.new()
	auto_free(_menu)
	_menu.has_save = VoyageSlots.last_played() != 0
	_menu.new_game_requested.connect(func() -> void: _asked.append("new"))
	_menu.continue_requested.connect(func() -> void: _asked.append("continue"))
	add_child(_menu)


func _press(which: String) -> void:
	(_node(which) as Button).pressed.emit()


func _node(which: String) -> Node:
	var parts: PackedStringArray = which.split("/")
	var found: Node = _menu.find_child(parts[0], true, false)
	return found if parts.size() == 1 else found.get_node("/".join(parts.slice(1)))


func _answer(yes: bool) -> void:
	(_menu.find_child("YesButton" if yes else "NoButton", true, false) as Button).pressed.emit()
