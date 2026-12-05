extends GameTestSuite
## The kit's behaviour that areas rely on.

var _picked: Array[String] = []


func before_test() -> void:
	_picked.clear()


func test_the_picker_finds_items_holding_every_word() -> void:
	var items: Array[SePickerItem] = [
		SePickerItem.new("a", "Over your shoulder", "Shots", "over_shoulder"),
		SePickerItem.new("b", "Over the bay", "Shots"),
		SePickerItem.new("c", "By the door", "Marks"),
	]

	assert_array(_ids(SePicker.filtered(items, "over sho"))).contains_exactly(["a", "b"])
	assert_array(_ids(SePicker.filtered(items, "SHOULDER"))).contains_exactly(["a"])
	assert_array(_ids(SePicker.filtered(items, "marks door"))).contains_exactly(["c"])
	assert_array(_ids(SePicker.filtered(items, ""))).contains_exactly(["a", "b", "c"])
	assert_array(_ids(SePicker.filtered(items, "nothing"))).is_empty()


func test_choosing_from_the_picker_gives_the_id() -> void:
	var picker: SePicker = auto_free(SePicker.new())
	add_child(picker)
	picker.set_items([SePickerItem.new("a", "Cove"), SePickerItem.new("b", "Ship")])
	picker.picked.connect(_picked.append)

	picker.search("shi")
	assert_bool(picker.choose("a")).is_false()
	assert_bool(picker.choose("b")).is_true()

	assert_array(_picked).contains_exactly(["b"])


func test_the_picker_gives_its_small_text_what_it_needs_and_the_name_the_rest() -> void:
	var picker: SePicker = auto_free(SePicker.new())
	add_child(picker)
	var tree: Tree = picker.find_children("*", "Tree", true, false)[0] as Tree

	picker.set_items([SePickerItem.new("a", "The opening cutscene", "Home", "home_opening")])

	var needed: float = tree.get_theme_font(&"font").get_string_size(
			"home_opening", HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			tree.get_theme_font_size(&"font_size")).x
	var half: int = floori(SeStyle.px(SePicker.WIDTH) / 2.0)
	assert_int(tree.get_column_width(1)).is_between(ceili(needed), half)
	assert_bool(tree.is_column_expanding(1)).is_false()
	assert_bool(tree.is_column_expanding(0)).is_true()
	# However long the small text is, the name keeps half.
	picker.set_items([SePickerItem.new("b", "Cove", "", "a_very_long_detail".repeat(8))])
	assert_int(tree.get_column_width(1)).is_equal(half)


func test_a_row_gives_its_small_text_the_room_it_needs() -> void:
	var row: SeListRow = auto_free(SeListRow.new("Show Salt & Ember", "Alt+Shift+E"))
	row.theme = SeStyle.build_theme(Theme.new())
	row.size = Vector2(400, 28)
	add_child(row)
	await get_tree().process_frame
	await get_tree().process_frame

	var small: Label = null
	for label: Node in row.find_children("*", "Label", true, false):
		if (label as Label).text == "Alt+Shift+E":
			small = label
	var needed: float = small.get_theme_font(&"font").get_string_size("Alt+Shift+E",
			HORIZONTAL_ALIGNMENT_LEFT, -1, small.get_theme_font_size(&"font_size")).x
	assert_float(small.size.x).is_greater_equal(needed)


func test_a_one_click_row_acts_on_the_first_press_and_others_on_the_double() -> void:
	var once: SeListRow = auto_free(SeListRow.new("Compose a shot"))
	once.one_click = true
	add_child(once)
	var twice: SeListRow = auto_free(SeListRow.new("Over your shoulder"))
	add_child(twice)
	once.activated.connect(_picked.append.bind("once"))
	twice.activated.connect(_picked.append.bind("twice"))

	once._gui_input(_click(false))
	once._gui_input(_click(true))
	twice._gui_input(_click(false))
	assert_array(_picked).contains_exactly(["once"])
	twice._gui_input(_click(true))

	assert_array(_picked).contains_exactly(["once", "twice"])


func test_a_row_takes_no_more_than_two_actions() -> void:
	var row: SeListRow = auto_free(SeListRow.new("A shot"))

	row.add_action(null, "Preview", func() -> void: pass)
	row.add_action(null, "More", func() -> void: pass)

	var actions: PackedStringArray = row.se_report()["actions"]
	assert_array(Array(actions)).contains_exactly(["Preview", "More"])
	assert_object(row.add_action(null, "Third", func() -> void: pass)).is_null()


func test_a_card_takes_one_main_action_and_three_others() -> void:
	var card: SeCard = auto_free(SeCard.new())
	card.set_content("Shot", "Over your shoulder", "Used in [b]Workshop[/b]")
	var others: Array[Button] = []
	for index: int in 5:
		var button: Button = Button.new()
		button.text = "Other %d" % index
		others.append(button)
	var main: Button = Button.new()
	main.text = "Preview"

	card.set_actions(main, others)

	var report: Dictionary = card.se_report()
	var actions: Array = report["actions"]
	assert_int(actions.size()).is_equal(4)
	assert_str(str(report["meta"])).is_equal("Used in Workshop")
	# The two that didn't fit are thrown away, not left behind.
	await get_tree().process_frame
	assert_bool(is_instance_valid(others[4])).is_false()


func test_a_tile_asks_for_a_new_picture_only_once_its_source_changed() -> void:
	var browser: SeBrowser = auto_free(SeBrowser.new())
	var asked: Array[String] = []
	var saved: Array[int] = [1]
	browser.pictures = func(id: String, _done: Callable) -> void: asked.append(id)
	browser.stamp = func(_id: String) -> int: return saved[0]
	var items: Array[SePickerItem] = [SePickerItem.new("crate", "Crate")]
	browser.set_items(items, null)

	browser.refresh_pictures()
	assert_int(asked.size()).is_equal(1)
	saved[0] = 2
	browser.refresh_pictures()
	browser.refresh_pictures()

	assert_int(asked.size()).is_equal(2)


func test_a_long_tile_name_is_broken_between_words() -> void:
	assert_str(SeBrowser.tile_text("Lantern perch")).is_equal("Lantern\nperch")
	assert_str(SeBrowser.tile_text("Your twin")).is_equal("Your twin")
	assert_str(SeBrowser.tile_text("Weathervanes")).is_equal("Weathervanes")


func test_the_name_prompt_can_start_from_a_name() -> void:
	var prompt: SeNamePrompt = auto_free(SeNamePrompt.new())
	add_child(prompt)
	prompt.named.connect(_picked.append)

	prompt.ask(null, "Rename the section", "Rename", Callable(), "", "at_the_door")

	assert_str(str(prompt.se_report()["text"])).is_equal("at_the_door")
	assert_bool(prompt.accept()).is_true()
	assert_array(_picked).contains_exactly(["at_the_door"])


func test_the_name_prompt_can_ask_a_question_at_a_spot() -> void:
	var prompt: SeNamePrompt = auto_free(SeNamePrompt.new())
	add_child(prompt)
	prompt.named.connect(_picked.append)

	prompt.ask_at(Vector2(40, 40), "How many seconds?", "Set")

	assert_bool(prompt.visible).is_true()
	assert_str(str(prompt.se_report()["heading"])).is_equal("How many seconds?")
	prompt.answer("   ")
	assert_bool(prompt.visible).is_true()
	assert_array(_picked).is_empty()
	prompt.answer("2.5")
	assert_bool(prompt.visible).is_false()
	assert_array(_picked).contains_exactly(["2.5"])


func test_a_switch_can_start_on_a_part_without_saying_so() -> void:
	var switch: SeSegments = auto_free(SeSegments.new())
	add_child(switch)
	switch.add_part(&"line", "Line's shot")
	switch.add_part(&"live", "Live")
	switch.chosen.connect(func(id: StringName) -> void: _picked.append(String(id)))

	switch.select(&"line")
	assert_array(_picked).is_empty()
	assert_str(str(switch.se_report()["current"])).is_equal("Line's shot")

	switch.choose(&"live")
	assert_array(_picked).contains_exactly(["live"])


func test_a_side_pane_gives_way_to_what_is_beside_it() -> void:
	var pane: SeSidePane = auto_free(SeSidePane.new())
	var side: Control = Control.new()
	var rest: Control = Control.new()
	pane.add_child(side)
	pane.add_child(rest)
	add_child(pane)

	# A share of the width, between its least and its most.
	pane.size = Vector2(1000.0, 200.0)
	await get_tree().process_frame
	assert_float(side.size.x).is_equal(300.0)
	assert_float(rest.size.x).is_equal(692.0)

	# What is beside it needs more: it gives way, but not below its least.
	rest.custom_minimum_size.x = 750.0
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(side.size.x).is_equal(242.0)
	rest.custom_minimum_size.x = 900.0
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(side.size.x).is_equal(190.0)
	assert_float(pane.get_combined_minimum_size().x).is_equal(1098.0)


func _ids(items: Array[SePickerItem]) -> Array[String]:
	var found: Array[String] = []
	for item: SePickerItem in items:
		found.append(item.id)
	return found


func _click(double: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.double_click = double
	return event
