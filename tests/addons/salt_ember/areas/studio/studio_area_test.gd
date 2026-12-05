extends GameTestSuite
## The Studio area, Home's studio line and the footer, in the real dock with a
## stand-in editor and a stand-in for the studio command.

const BASH: String = "C:/somewhere/Git/bin/bash.exe"
const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _folder: String
var _calls: Array[Dictionary] = []
var _windows: Array[StudioCommand] = []


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = _areas()
	_calls = []
	_windows = []
	_folder = ProjectSettings.globalize_path("user://se_studio_area%s_%d"
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id()])
	DirAccess.make_dir_recursive_absolute(_folder.path_join(".git/studio"))
	var head: FileAccess = FileAccess.open(_folder.path_join(".git/HEAD"), FileAccess.WRITE)
	head.store_string("ref: refs/heads/studio\n")
	head.close()
	_services.studio.runner = func(kind: StringName, command: StudioCommand, _finish: bool,
			done: Callable) -> void:
		_calls.append({"kind": kind, "command": command, "done": done})
	_services.studio.later = func(_seconds: float, _then: Callable) -> void: pass
	_services.studio.clock = func() -> float: return 5000.0
	_services.studio.opener = func(command: StudioCommand) -> bool:
		_windows.append(command)
		return true


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_elsewhere_it_says_so_and_offers_the_guide() -> void:
	await _open(_folder.path_join("not_there"))
	await _show_studio()

	var notice: Dictionary = _items("notice")[0]
	assert_str(str(notice["text"])).contains("isn't your Studio workspace")
	assert_str(str(notice["action"])).is_equal("Open the guide")
	assert_array(_items("field")).is_empty()
	assert_array(_calls).is_empty()
	assert_str(str(_view.report()["status"]["action"])).is_empty()


func test_it_says_what_is_saved_backed_up_and_waiting() -> void:
	await _open(_folder)
	await _show_studio()
	_answer(SeStudio.STATUS_KIND, _status(["M scenes/workshop/workshop.tscn"]))
	_answer(SeStudio.UPDATES_KIND, "format=1\nrunning=no\nchecked=yes\nwaiting=1\n"
			+ "change=A new lantern\nart_checked=yes\nart_waiting=no\n")
	await _settle()

	assert_array(_fact_texts()).contains([
		"Everything is saved.", "Last checkpoint: “Moved the rocks”",
		"The backup has every checkpoint.", "1 update is waiting.",
	])
	assert_str(str(_items("field")[0]["text"])).is_equal("Changed Workshop")
	var footer: Dictionary = _view.report()["status"]
	assert_str(str(footer["text"])).contains("checkpoint just now").contains("backed up")
	assert_str(str(footer["action"])).is_equal("Checkpoint…")


func test_save_checkpoint_makes_one_with_the_message_shown() -> void:
	await _open(_folder)
	await _show_studio()
	_answer(SeStudio.STATUS_KIND, _status(["M scenes/workshop/workshop.tscn"]))
	await _settle()

	assert_bool(_services.commands.run(SeStudioArea.SAVE_COMMAND)).is_true()
	_answer(SeStudio.CHECKPOINT_KIND, "format=1\nresult=ok\nmessage=Changed Workshop\n"
			+ "files=1\nbacked_up=yes\nart_changes=0\ntext=Checkpoint saved: Changed Workshop\n")
	await _settle()

	assert_str(FileAccess.get_file_as_string(_folder.path_join(StudioCommand.MESSAGE_PATH))) \
			.is_equal("Changed Workshop")
	assert_array(_fact_texts()).contains(["Checkpoint saved: “Changed Workshop”"])


func test_updating_asks_before_it_does_anything() -> void:
	await _open(_folder)
	# A short panel: the question would be below what is on screen.
	_view.size = Vector2(280, 420)
	await _show_studio()

	_services.commands.run(SeStudioArea.UPDATE_NOW_COMMAND)
	assert_array(_windows).is_empty()

	_services.commands.run(SeStudioArea.UPDATE_COMMAND)
	await _settle()

	assert_str(str(_items("banner")[0]["text"])).contains("close")
	assert_array(_windows).is_empty()
	assert_bool(_on_screen(_view.area(&"studio"))).is_true()

	_services.commands.run(SeStudioArea.UPDATE_NOW_COMMAND)

	assert_int(_windows.size()).is_equal(1)


func test_home_says_how_the_studio_stands_in_one_line() -> void:
	await _open(_folder)
	_answer(SeStudio.STATUS_KIND, _status([]))
	await _settle()

	var lines: Array[String] = []
	for item: Dictionary in _items("row"):
		lines.append(str(item["title"]))
	assert_bool(lines.any(func(line: String) -> bool:
			return line.begins_with("Checkpoint just now"))).is_true()


func test_a_suggested_message_names_what_changed() -> void:
	assert_str(SeStudioArea.suggested_message(PackedStringArray())) \
			.is_equal("A mark to come back to")
	assert_str(SeStudioArea.suggested_message(PackedStringArray(["Workshop", "Sit"]))) \
			.is_equal("Changed Workshop and Sit")
	assert_str(SeStudioArea.suggested_message(PackedStringArray(["A", "B", "C", "D"]))) \
			.is_equal("Changed A, B and 2 more")


# Whether the question is inside what the panel's scroll shows.
func _on_screen(area: SeArea) -> bool:
	var banner: SeBanner = null
	for node: Node in area.find_children("*", "PanelContainer", true, false):
		if node is SeBanner:
			banner = node as SeBanner
	var above: Node = area.get_parent()
	while not above is ScrollContainer:
		above = above.get_parent()
	return (above as ScrollContainer).get_global_rect().encloses(banner.get_global_rect())


func _areas() -> Array[SeAreaRegistry.Info]:
	var found: Array[SeAreaRegistry.Info] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME or info.id == &"studio":
			found.append(info)
	return found


func _open(folder: String) -> void:
	_services.studio.set_up(folder, BASH)
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(420, 900)
	add_child(_view)
	await _settle()


func _show_studio() -> void:
	_services.show_area(&"studio")
	await _settle()


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


func _status(files: Array[String]) -> String:
	var text: String = "format=1\nrunning=no\non_studio_branch=yes\ngit_unfinished=no\n" \
			+ "interrupted_update=no\ninterrupted_go_back=no\nchanged=%d\n" % files.size() \
			+ "scenes_changed=no\ncheckpoint_time=4990\ncheckpoint_when=Fri 04 Dec 15:20\n" \
			+ "checkpoint_message=Moved the rocks\nhas_backup=yes\nnot_backed_up=0\n" \
			+ "art_changes=0\nart_moved=no\nart_unpushed=no\n"
	for file: String in files:
		text += "file=%s\n" % file
	return text


func _answer(kind: StringName, output: String) -> void:
	for call_made: Dictionary in _calls:
		if call_made["kind"] == kind and not call_made.has("answered"):
			call_made["answered"] = true
			var result: SeJobs.Result = SeJobs.Result.new()
			result.output = output
			var done: Callable = call_made["done"]
			done.call(result)
			return
	fail("no %s command is waiting" % kind)


func _items(kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			found.append(item)
	return found


func _fact_texts() -> Array[String]:
	var texts: Array[String] = []
	for item: Dictionary in _items("fact"):
		texts.append(str(item["text"]))
	return texts
