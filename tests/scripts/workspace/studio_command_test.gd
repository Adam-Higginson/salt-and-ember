extends GameTestSuite
## The command lines the editor runs studio.sh with, and how it knows the
## user's workspace (#350).

const BASH: String = "C:/Program Files/Git/bin/bash.exe"

## Unique to this copy of Godot: user:// is shared by every run.
var _root: String = "user://studio_command_test_%s_%d" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func after_test() -> void:
	_erase(_root)


func test_knows_the_workspace_by_its_state_folder_and_branch() -> void:
	var project: String = _project("ws", "ref: refs/heads/studio\n")
	assert_bool(StudioCommand.is_workspace(project)).is_false()
	DirAccess.make_dir_recursive_absolute(project.path_join(".git/studio"))
	assert_bool(StudioCommand.is_workspace(project)).is_true()


func test_another_branch_is_not_the_workspace() -> void:
	for head: String in ["ref: refs/heads/main\n", "ref: refs/heads/studio-2\n", "0123456789ab\n"]:
		var project: String = _project("other", head)
		DirAccess.make_dir_recursive_absolute(project.path_join(".git/studio"))
		assert_bool(StudioCommand.is_workspace(project)).override_failure_message(head).is_false()


func test_a_worktree_or_a_plain_folder_is_not_the_workspace() -> void:
	# A worktree, like the staging copy, has a .git file, not a folder.
	var project: String = _root.path_join("staging")
	DirAccess.make_dir_recursive_absolute(project)
	_write(project.path_join(".git"), "gitdir: elsewhere\n")
	assert_bool(StudioCommand.is_workspace(project)).is_false()
	assert_bool(StudioCommand.is_workspace(_root.path_join("nothing"))).is_false()


func test_uses_the_bash_studio_cmd_uses() -> void:
	var all: Callable = func(_path: String) -> bool: return true
	assert_str(StudioCommand.find_bash(["D:/Apps"], all)).is_equal(StudioCommand.USUAL_BASH)
	var cmd: String = FileAccess.get_file_as_string("res://studio.cmd")
	assert_str(cmd).contains(StudioCommand.USUAL_BASH.replace("/", "\\"))


func test_finds_bash_installed_elsewhere_and_never_a_plain_one() -> void:
	var asked: Array[String] = []
	var elsewhere: Callable = func(path: String) -> bool:
		asked.append(path)
		return path == "D:/Apps/Git/bin/bash.exe"
	assert_str(StudioCommand.find_bash(["", "D:\\Apps"], elsewhere)) \
			.is_equal("D:/Apps/Git/bin/bash.exe")
	for path: String in asked:
		assert_bool(path.is_absolute_path() and path.ends_with("Git/bin/bash.exe")).is_true()
	var none: Callable = func(_path: String) -> bool: return false
	assert_str(StudioCommand.find_bash(["D:/Apps"], none)).is_empty()


func test_builds_the_commands() -> void:
	var script: String = "C:/my ws/tools/studio/studio.sh"
	var status: StudioCommand = StudioCommand.status("C:/my ws/", BASH)
	assert_str(status.program).is_equal(BASH)
	assert_array(status.arguments).contains_exactly([script, "status", "--plain"])
	assert_bool(status.own_window).is_false()
	assert_array(StudioCommand.updates_waiting("C:/my ws", BASH).arguments) \
			.contains_exactly([script, "updates-waiting"])


func test_the_update_has_a_window_of_its_own() -> void:
	var update: StudioCommand = StudioCommand.update_and_reopen(
			"C:/ws", BASH, 4242, "C:/Godot/godot.exe")
	assert_array(update.arguments).contains_exactly(["C:/ws/tools/studio/studio.sh",
			"get-updates", "--reopen", "--editor-pid", "4242",
			"--editor-exe", "C:/Godot/godot.exe"])
	assert_bool(update.own_window).is_true()
	assert_str(StudioCommand.report_path("C:/ws")).is_equal("C:/ws/.git/studio/last_update")


func test_a_checkpoint_message_goes_in_a_file_not_an_argument() -> void:
	var project: String = _project("ws", "ref: refs/heads/studio\n")
	var message: String = "Say \"hi\" to * and @all, 100% café"
	var command: StudioCommand = StudioCommand.checkpoint(project, BASH, message)
	var file: String = project.path_join(StudioCommand.MESSAGE_PATH)
	assert_array(command.arguments).contains_exactly([project.path_join("tools/studio/studio.sh"),
			"checkpoint", "--from-editor", "--message-file", file])
	assert_str(FileAccess.get_file_as_string(file)).is_equal(message)


func test_it_runs_in_the_editor() -> void:
	var script: GDScript = load("res://scripts/workspace/studio_command.gd")
	assert_bool(script.is_tool()).is_true()


## A folder standing in for a project with a .git folder and [param head].
func _project(folder: String, head: String) -> String:
	var project: String = ProjectSettings.globalize_path(_root.path_join(folder))
	DirAccess.make_dir_recursive_absolute(project.path_join(".git"))
	_write(project.path_join(".git/HEAD"), head)
	return project


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _erase(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for file: String in dir.get_files():
		dir.remove(file)
	for folder: String in dir.get_directories():
		_erase(path.path_join(folder))
	DirAccess.remove_absolute(path)
