extends GameTestSuite
## The Script panel's place in the bottom panel (#356): it registers the
## commands at start-up and makes the panel only when it is wanted.

var _services: SeServices
var _dock: SeScriptDock


func before_test() -> void:
	_services = SeServices.new(SeFakeEditor.new())
	_services.player.launch_path = "user://script_dock%s_%d.cfg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_dock = auto_free(SeScriptDock.new(_services))
	_dock.visible = false
	add_child(_dock)


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_no_panel_is_made_at_start() -> void:
	assert_object(_dock.panel).is_null()
	assert_object(_services.commands.find(SeScriptDock.COMMAND_OPEN)).is_not_null()
	assert_object(_services.commands.find(SeScriptDock.COMMAND_MORE)).is_not_null()


func test_its_keys_and_the_driver_asking_leave_it_unmade() -> void:
	for keys: Array in [[KEY_S, false], [KEY_Z, false], [KEY_Y, false], [KEY_Z, true]]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = keys[0]
		key.ctrl_pressed = true
		key.shift_pressed = keys[1]
		key.pressed = true
		assert_bool(_services.commands.handle_key(key)).is_false()
	for command: SeCommand in _services.commands.all():
		command.is_enabled()
		command.in_scope()

	assert_bool(_dock.se_report()["built"]).is_false()
	assert_object(_dock.se_popup()).is_null()
	_dock.apply_theme()
	assert_object(_dock.panel).is_null()


func test_showing_it_makes_and_builds_the_panel() -> void:
	_dock.visible = true

	assert_object(_dock.panel).is_not_null()
	assert_bool(_dock.se_report()["built"]).is_true()


func test_a_command_makes_the_panel_and_asks_to_be_shown() -> void:
	var asked: Array[bool] = []
	_dock.show_requested.connect(func() -> void: asked.append(true))

	assert_bool(_services.commands.run(SeScriptDock.COMMAND_SHOW)).is_true()

	assert_object(_dock.panel).is_not_null()
	assert_int(asked.size()).is_equal(1)


func test_a_line_asked_for_before_the_panel_exists_is_the_one_chosen() -> void:
	var real: SeDlgDocument = SeDlgDocument.open("res://data/dialogue/workshop.dlg")
	var number: int = 0
	for section: DlgSection in real.model.sections():
		for line: DlgLine in section.statements:
			if not line.speaker.is_empty():
				number = line.number

	assert_bool(_services.open_conversation(&"workshop", &"start", number)).is_true()

	var panel: SeScriptPanel = _dock.panel as SeScriptPanel
	var wanted: int = panel.model().line_at(number).id
	assert_bool(panel.selected_card().has_line(wanted)).is_true()


func test_every_method_its_commands_name_is_one_the_panel_has() -> void:
	var panel: Control = _dock.loaded()
	var seen: int = 0
	for command: SeCommand in _services.commands.all():
		if not String(command.id).begins_with("script."):
			continue
		for call: Callable in [command.action, command.enabled, command.key_scope]:
			if not call.is_valid() or not call.get_method() in [&"_do", &"_says"]:
				continue
			var method: StringName = call.get_bound_arguments()[1]
			seen += 1
			assert_bool(panel.has_method(method)) \
					.override_failure_message("%s names %s" % [command.id, method]).is_true()
	assert_int(seen).is_greater(15)
	for method: StringName in [&"add_thing", &"takes", &"open_at"]:
		assert_bool(panel.has_method(method)).is_true()
