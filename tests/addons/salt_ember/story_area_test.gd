extends GameTestSuite
## Story and Home's story lines, in the real dock with a stand-in editor.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"
const WORKSHOP_MOMENT: String = "Workshop: try things out"
## As its row reads under the Workshop chapter.
const WORKSHOP_ROW: String = "Try things out"

var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = _areas()
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(420, 900)
	add_child(_view)
	await _settle()


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_story_lists_chapters_and_their_moments_with_their_kind() -> void:
	await _show_story()

	assert_str(_secondary_of("Workshop")).is_equal("1 moment")
	assert_str(_secondary_of(WORKSHOP_ROW)).is_not_empty()


# At half a screen the dock is narrow, and titles were cut off to say the kind.
func test_a_narrow_dock_gives_a_moments_title_the_room() -> void:
	_view.size = Vector2(280, 900)
	await _show_story()

	var row: SeListRow = _row(WORKSHOP_ROW)
	assert_str(row.secondary()).is_empty()
	assert_str(row.tooltip_text).contains("Cutscene")

	_view.size = Vector2(480, 900)
	await _settle()

	assert_str(_row(WORKSHOP_ROW).secondary()).is_equal("Cutscene")


func test_a_moment_does_not_say_its_chapter_twice() -> void:
	assert_str(SeStoryPanel.title_under("Home: the stew", "Home")).is_equal("The stew")
	assert_str(SeStoryPanel.title_under("Demo: sit", "Other")).is_equal("Demo: sit")
	assert_str(SeStoryPanel.title_under("Home: ", "Home")).is_equal("Home: ")


func test_choosing_a_moment_shows_what_can_be_done_with_it() -> void:
	await _show_story()

	_row(WORKSHOP_ROW).chosen.emit()
	await _settle()

	var card: Dictionary = _items("card")[0]
	assert_str(str(card["title"])).is_equal(WORKSHOP_MOMENT)
	assert_str(str(card["meta"])).contains("Runs Workshop")
	var labels: Array[String] = []
	for action: Dictionary in card["actions"]:
		labels.append(str(action["label"]))
	assert_array(labels).contains_exactly(
			["Play from here", "Open location", "Open conversation", "Show timelines"])
	assert_str(String(_services.workspace.moment)).is_equal("workshop")


func test_play_from_here_asks_about_unsaved_work_first() -> void:
	var launch: String = "user://se_story_launch%s_%d.cfg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_services.player.launch_path = launch
	_editor.unsaved_paths = PackedStringArray([WORKSHOP])
	_editor.unsaved_scenes = true
	await _show_story()
	_row(WORKSHOP_ROW).chosen.emit()

	assert_bool(_services.commands.run(SeStoryArea.PLAY_COMMAND)).is_true()

	assert_bool(_services.save_first.is_asking()).is_true()
	assert_array(_editor.played).is_empty()

	_services.save_first.save_all_and_continue()

	assert_array(_editor.played).contains_exactly([WORKSHOP])
	var request: LaunchRequest = LaunchRequest.take(launch, true, Time.get_unix_time_from_system())
	assert_str(String(request.moment)).is_equal("workshop")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(launch))


func test_open_location_and_open_conversation() -> void:
	await _show_story()
	_row(WORKSHOP_ROW).chosen.emit()

	_services.commands.run(SeStoryArea.OPEN_LOCATION_COMMAND)
	_services.commands.run(SeStoryArea.OPEN_CONVERSATION_COMMAND)

	assert_array(_editor.opened).contains_exactly([WORKSHOP])
	# No Script panel here, so the conversation opens as a text file.
	assert_array(_editor.text_files).contains_exactly(["res://data/dialogue/workshop.dlg"])


func test_the_moves_a_conversation_plays_are_found() -> void:
	var moves: PackedStringArray = SeStoryPanel.moves_used("workshop")

	assert_array(Array(moves)).is_not_empty()


func test_a_conversation_opens_out_into_its_sections() -> void:
	await _show_story()

	_row("Workshop", "section").chosen.emit()
	await _settle()

	var card: Dictionary = _items("card")[0]
	assert_str(str(card["kicker"])).is_equal("Conversation")
	assert_str(str(card["meta"])).contains("Played by " + WORKSHOP_MOMENT)


func test_opening_another_conversation_leaves_the_rows_above_where_they_were() -> void:
	await _show_story()

	_row("Awakening").chosen.emit()
	await _settle()
	_row("Chest").chosen.emit()
	await _settle()

	# Both still show their sections, so nothing above the click moved.
	var before: int = _titles().find("Chest")
	assert_int(before - _titles().find("Awakening")).is_greater(1)
	_row("Chest").chosen.emit()
	await _settle()
	assert_int(_titles().find("Chest")).is_equal(before)


func test_a_problem_is_said_plainly_and_a_click_opens_its_line() -> void:
	await _found(StoryReport.line_for("error", "clip", "workshop.dlg line 3",
			"@play wavez: no AnimationPlayer in the group 'clips' has a clip called 'wavez'"))
	await _show_story()

	var sentence: String = "A move called “wavez” is played, but no location has it."
	_row(sentence).activated.emit()

	assert_array(_editor.text_files).contains_exactly(["res://data/dialogue/workshop.dlg"])
	assert_int(_services.wanted_line).is_equal(3)


func test_with_no_problems_it_says_so_and_home_does_too() -> void:
	await _found("")

	var home: Array[String] = _titles()
	await _show_story()

	assert_bool(home.any(func(title: String) -> bool:
			return title.begins_with("Nothing leads nowhere"))).is_true()


func test_continue_brings_back_the_moment_and_the_conversation_to_write() -> void:
	var wanted: Array[String] = []
	_services.conversation_wanted.connect(
			func(id: StringName, section: StringName, _line: int) -> void:
				wanted.append("%s %s" % [id, section]))
	_services.commands.add(SeCommand.new(SeServices.SCRIPT_COMMAND, "Script", func() -> void: pass))
	_services.memory.remember(SeMemory.LOCATION, WORKSHOP)
	_services.memory.remember(SeMemory.MOMENT, "workshop")
	_services.memory.remember(SeMemory.CONVERSATION, "workshop")
	_services.memory.remember(SeMemory.SECTION, "again")

	assert_bool(_services.commands.run(SeHomeArea.CONTINUE_COMMAND)).is_true()

	assert_str(String(_services.workspace.moment)).is_equal("workshop")
	assert_str(String(_services.workspace.conversation)).is_equal("workshop")
	assert_array(wanted).contains_exactly(["workshop again"])


func test_continue_goes_back_to_the_timeline_you_were_on() -> void:
	var wanted: Array[StringName] = []
	_services.conversation_wanted.connect(
			func(id: StringName, _section: StringName, _line: int) -> void: wanted.append(id))
	_services.commands.add(SeCommand.new(SeServices.SCRIPT_COMMAND, "Script", func() -> void: pass))
	var root: Node = auto_free(Node.new())
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Clips"
	root.add_child(player)
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"bell_swings", Animation.new())
	player.add_animation_library(&"", library)
	player.assigned_animation = &"bell_swings"
	_editor.root = root
	_editor.root_path = WORKSHOP
	_editor.selected = player
	_services.memory.remember(SeMemory.CONVERSATION, "workshop")
	_services.location_opened(WORKSHOP)
	_services.workspace.set_selection(WorkspaceThing.from_node(player, root))
	await _settle()

	assert_str(str(_items("card")[0]["meta"])).contains("Timeline").contains("Bell swings")

	assert_bool(_services.commands.run(SeHomeArea.CONTINUE_COMMAND)).is_true()

	assert_array(_editor.animations_shown).contains_exactly([&"bell_swings"])
	# The Script panel would cover the Animation panel.
	assert_array(wanted).is_empty()


func test_home_shows_the_chapters_and_the_activities_that_are_there() -> void:
	var titles: Array[String] = _titles()

	assert_array(titles).contains(["Workshop", "Write a conversation"])
	# No Direct, Play or Audio area in this dock, so nothing offers them.
	assert_array(titles).not_contains(["Compose a shot", "Play from a moment", "Add music"])


# Finishes a check that found [param lines].
func _found(lines: String) -> void:
	_services.problems.kept_path = "user://se_story_problems%s_%d.txt" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_services.problems.runner = func(done: Callable) -> void:
			done.call(lines + "\n" + StoryReport.done_line(0, 0))
	_services.problems.check_now()
	DirAccess.remove_absolute(_services.problems.kept_path)
	await get_tree().process_frame
	await get_tree().process_frame


func _areas() -> Array[SeAreaRegistry.Info]:
	var found: Array[SeAreaRegistry.Info] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME or info.id == &"story":
			found.append(info)
	return found


func _show_story() -> void:
	_services.show_area(&"story")
	await _settle()


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


# The row on screen called [param title], whose small text holds [param about].
func _row(title: String, about: String = "") -> SeListRow:
	var area: SeArea = _view.area(_view.current_area())
	for node: Node in area.find_children("*", "PanelContainer", true, false):
		var row: SeListRow = node as SeListRow
		# contains("") is false in Godot, so no wording asked for is checked first.
		var wanted: bool = about.is_empty()
		if row != null and row.title() == title and (wanted or row.secondary().contains(about)):
			return row
	fail("No row %s." % title)
	return SeListRow.new()


func _secondary_of(title: String) -> String:
	return _row(title).secondary()


func _items(kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			found.append(item)
	return found


func _titles() -> Array[String]:
	var found: Array[String] = []
	for item: Dictionary in _items("row"):
		found.append(str(item["title"]))
	return found
