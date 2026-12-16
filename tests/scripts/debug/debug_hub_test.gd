extends GameTestSuite
## Tests for restarting the last moment (F7, #328) and for what the editor
## workspace asks of the hub (#350). The hub's own screens aren't tested.


## A hub that notes the beats it's told to start instead of changing scene.
class StubHub extends DebugHub:
	var started: Array[BeatPreset] = []
	var requests: Array[LaunchRequest] = []
	var replays: int = 0


	func start_beat(preset: BeatPreset, request: LaunchRequest = null) -> void:
		last_beat = preset
		last_request = request
		started.append(preset)
		requests.append(request)


	func replay_cutscene() -> bool:
		replays += 1
		return true


# Worktrees and runs share the user folder: the name is this process's own.
var _note: String = "user://test_hub_launch%s_%d.cfg" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func after_test() -> void:
	if FileAccess.file_exists(_note):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_note))


func test_f7_restarts_and_f8_replays() -> void:
	var hub: StubHub = _hub()
	var preset: BeatPreset = BeatPreset.new()
	hub.start_beat(preset)

	hub._input(_key(KEY_F7))
	hub._input(_key(KEY_F8))

	assert_array(hub.started).is_equal([preset, preset])
	assert_int(hub.replays).is_equal(1)


func test_shift_f7_and_shift_f8_are_left_to_godot() -> void:
	var hub: StubHub = _hub()
	hub.start_beat(BeatPreset.new())

	hub._input(_key(KEY_F7, true))
	hub._input(_key(KEY_F8, true))

	assert_int(hub.started.size()).is_equal(1)
	assert_int(hub.replays).is_equal(0)


func test_restart_starts_the_last_beat_again() -> void:
	var hub: StubHub = _hub()
	var preset: BeatPreset = BeatPreset.new()
	hub.start_beat(preset)

	assert_bool(hub.restart_beat()).is_true()

	assert_array(hub.started).is_equal([preset, preset])


func test_restart_with_no_beat_says_so_and_starts_nothing() -> void:
	var hub: StubHub = _hub()

	assert_bool(hub.restart_beat()).is_false()

	assert_array(hub.started).is_empty()
	assert_bool(hub.log.has("beat", "no beat to restart")).is_true()


func test_a_beat_a_scene_started_itself_is_remembered() -> void:
	var hub: StubHub = _hub()
	var preset: BeatPreset = BeatPreset.new()

	hub.settle(preset)

	assert_object(hub.last_beat).is_same(preset)


func test_restart_asks_for_the_same_section_again() -> void:
	var hub: StubHub = _hub()
	var request: LaunchRequest = LaunchRequest.make(&"home_stew", "cutscene_demo")
	hub.start_launch(request)

	hub.restart_beat()

	assert_array(hub.requests).is_equal([request, request])


func test_the_editor_starts_the_moment_it_names() -> void:
	var hub: StubHub = _hub()

	assert_bool(hub.start_launch(LaunchRequest.make(&"home_stew"))).is_true()

	assert_str(String(hub.started[0].id())).is_equal("home_stew")


func test_a_moment_the_editor_starts_reads_the_conversations_afresh() -> void:
	var hub: StubHub = _hub()
	var read_before: DialogueTree = DialogueLibrary.find(&"heron")

	hub.start_launch(LaunchRequest.make(&"home_stew"))

	assert_object(DialogueLibrary.find(&"heron")).is_not_same(read_before)


func test_a_moment_that_isnt_there_is_reported() -> void:
	var hub: StubHub = _hub()

	assert_bool(hub.start_launch(LaunchRequest.make(&"no_such_moment"))).is_false()

	assert_array(hub.started).is_empty()
	assert_bool(hub.log.has("error", "no_such_moment")).is_true()


func test_a_note_for_the_scene_being_loaded_sets_it_up() -> void:
	var hub: StubHub = _hub()
	var preset: BeatPreset = BeatLibrary.find(&"home_stew")
	var main: Node = Node.new()
	main.scene_file_path = DebugHub.scene_path(preset.scene)
	get_tree().root.add_child(main)
	var before: Node = get_tree().current_scene
	get_tree().current_scene = main
	LaunchRequest.make(&"home_stew").write(_note)

	var taken: bool = hub.take_launch_request(_note, true)

	get_tree().current_scene = before
	main.free()
	assert_bool(taken).is_true()
	assert_object(hub.pending).is_same(preset)
	assert_str(hub.pending_scene).is_equal(DebugHub.scene_path(preset.scene))
	assert_object(hub.last_beat).is_same(preset)
	assert_bool(FileAccess.file_exists(_note)).is_false()
	# No link in this run: nothing is moved aside.
	assert_str(SaveGame.path).is_equal(test_save)
	hub.pending = null


func test_a_moment_asked_for_with_the_link_open_saves_to_a_copy() -> void:
	var hub: StubHub = _hub()
	hub.link = auto_free(WorkspaceLink.new())
	var preset: BeatPreset = BeatLibrary.find(&"home_stew")
	var main: Node = Node.new()
	main.scene_file_path = DebugHub.scene_path(preset.scene)
	get_tree().root.add_child(main)
	var before: Node = get_tree().current_scene
	get_tree().current_scene = main
	LaunchRequest.make(&"home_stew").write(_note)

	var taken: bool = hub.take_launch_request(_note, true)

	get_tree().current_scene = before
	main.free()
	hub.pending = null
	assert_bool(taken).is_true()
	assert_str(SaveGame.path).is_not_equal(test_save)


func test_a_note_for_another_scene_is_dropped_and_says_so() -> void:
	var hub: StubHub = _hub()
	LaunchRequest.make(&"home_stew").write(_note)

	assert_bool(hub.take_launch_request(_note, true)).is_false()

	assert_object(hub.pending).is_null()
	assert_bool(hub.log.has("error", "wasn't applied")).is_true()
	assert_bool(FileAccess.file_exists(_note)).is_false()


func _key(code: Key, shift: bool = false) -> InputEventKey:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.shift_pressed = shift
	key.pressed = true
	return key


func _hub() -> StubHub:
	var hub: StubHub = StubHub.new()
	add_child(hub)
	auto_free(hub)
	return hub


func test_the_picker_keys_go_past_nine() -> void:
	assert_int(DebugHub.picker_index(KEY_1)).is_equal(0)
	assert_int(DebugHub.picker_index(KEY_9)).is_equal(8)
	assert_int(DebugHub.picker_index(KEY_A)).is_equal(9)
	assert_int(DebugHub.picker_index(KEY_F3)).is_equal(-1)
	for index: int in 35:
		var key: Key = OS.find_keycode_from_string(DebugHub.picker_key_name(index))
		assert_int(DebugHub.picker_index(key)).is_equal(index)
	assert_str(DebugHub.picker_key_name(35)).is_empty()
