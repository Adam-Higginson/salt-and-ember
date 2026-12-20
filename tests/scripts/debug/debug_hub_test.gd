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


# What a restart in a linked run relies on: a plain load keeps a scene's clips,
# and those of the files it uses.
func test_a_scene_read_afresh_has_what_its_files_say_now() -> void:
	var stem: String = "user://afresh_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var inner: String = stem + "_inner.tscn"
	var outer: String = stem + ".tscn"
	var resource: String = stem + ".tres"
	var shader: String = stem + ".gdshader"
	_write_text(resource, '[gd_resource type="Resource" format=3]\n\n[resource]\n'
			+ 'resource_name = "old"\n')
	_write_text(shader, "shader_type spatial;\n// old\n")
	_write_clip_scene(inner, 1.0)
	_write_clip_scene(outer, 1.0, inner, resource, shader)
	var held: Node = (load(outer) as PackedScene).instantiate()
	_write_clip_scene(inner, 2.0)
	_write_clip_scene(outer, 3.0, inner, resource, shader)
	_write_text(resource, '[gd_resource type="Resource" format=3]\n\n[resource]\n'
			+ 'resource_name = "new"\n')
	_write_text(shader, "shader_type spatial;\n// new\n")

	var again: Node = DebugHub.read_afresh(outer, []).instantiate()

	var outer_value: float = _clip_value(again, ^"Moves")
	var inner_value: float = _clip_value(again, ^"Inner/Moves")
	var used: Resource = again.get_meta(&"used")
	var drawn: Shader = again.get_meta(&"drawn")
	var said: String = used.resource_name
	var code: String = drawn.code
	held.free()
	again.free()
	for path: String in [outer, inner, resource, shader]:
		DirAccess.remove_absolute(path)
	assert_float(outer_value).is_equal_approx(3.0, 0.001)
	assert_float(inner_value).is_equal_approx(2.0, 0.001)
	assert_str(said).is_equal("new")
	assert_str(code).contains("// new")


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _clip_value(root: Node, path: NodePath) -> float:
	var player: AnimationPlayer = root.get_node(path) as AnimationPlayer
	var value: float = player.get_animation(&"c").track_get_key_value(0, 0)
	return value


func _write_clip_scene(path: String, value: float, child: String = "",
		resource: String = "", shader: String = "") -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	var uses: String = ""
	var holds: String = ""
	var keeps: String = ""
	if not resource.is_empty():
		uses += """[ext_resource type="Resource" path="%s" id="r"]
[ext_resource type="Shader" path="%s" id="s"]
""" % [resource, shader]
		keeps = """metadata/used = ExtResource("r")
metadata/drawn = ExtResource("s")
"""
	if not child.is_empty():
		uses += """[ext_resource type="PackedScene" path="%s" id="p"]
""" % child
		holds = """
[node name="Inner" parent="." instance=ExtResource("p")]
"""
	file.store_string("""[gd_scene format=3]

%s[sub_resource type="Animation" id="a"]
tracks/0/type = "value"
tracks/0/path = NodePath("Moves:speed_scale")
tracks/0/keys = {"times": PackedFloat32Array(0), "transitions": PackedFloat32Array(1), "update": 0, "values": [%.1f]}

[sub_resource type="AnimationLibrary" id="l"]
_data = {&"c": SubResource("a")}

[node name="Root" type="Node"]
%s
[node name="Moves" type="AnimationPlayer" parent="."]
libraries/ = SubResource("l")
%s""" % [uses, value, keeps, holds])


func test_a_restart_that_read_everything_says_so() -> void:
	var said: Dictionary = _restart_reply_after_spoiling("")

	assert_bool(said["refreshed"]).is_true()
	assert_array(said["stale_files"]).is_empty()


func test_a_scene_that_cannot_be_read_again_is_not_a_clean_restart() -> void:
	var said: Dictionary = _restart_reply_after_spoiling(".tscn")

	assert_bool(said["refreshed"]).is_false()
	assert_str(str(said["stale_files"])).contains(".tscn")


func test_a_file_the_scene_uses_that_cannot_be_read_again_is_named() -> void:
	var said: Dictionary = _restart_reply_after_spoiling(".tres")

	assert_bool(said["refreshed"]).is_false()
	assert_str(str(said["stale_files"])).contains(".tres")


func test_a_script_changed_since_launch_is_not_a_clean_restart() -> void:
	# A game that began before any script was written.
	var said: Dictionary = _restart_reply_after_spoiling("", 0)

	assert_bool(said["restarted"]).is_true()
	assert_bool(said["refreshed"]).is_false()
	assert_array(said["stale_scripts"]).is_not_empty()


# What a restart answers when the game holds a scene and one of its files, of
# the kind [param spoiled], has been broken since: none, if it's empty.
func _restart_reply_after_spoiling(spoiled: String, began: int = -1) -> Dictionary:
	var stem: String = "user://stale_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var scene: String = stem + ".tscn"
	var resource: String = stem + ".tres"
	_write_text(resource, '[gd_resource type="Resource" format=3]\n\n[resource]\n'
			+ 'resource_name = "old"\n')
	_write_text(scene, '[gd_scene format=3]\n\n[ext_resource type="Resource" path="%s" id="r"]\n'
			% resource + '\n[node name="Root" type="Node"]\nmetadata/used = ExtResource("r")\n')
	var held: Node = (load(scene) as PackedScene).instantiate()
	if not spoiled.is_empty():
		var path: String = stem + spoiled
		_write_text(path, FileAccess.get_file_as_string(path).replace("[resource]",
				"[resource]\nresource_name = ").replace("[node name=", "[node name= type="))
	var hub: DebugHub = auto_free(DebugHub.new())
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	var said: Array[Dictionary] = []
	link.send = func(message: String, data: Array) -> void:
		if message == LinkMessages.RESTART:
			said.append(data[0])
	link.hub = hub
	if began >= 0:
		link._began = began

	hub.refresh(scene)
	link.restarted()

	held.free()
	DirAccess.remove_absolute(scene)
	DirAccess.remove_absolute(resource)
	return said[0]


func test_a_shader_include_is_read_again_and_one_that_is_gone_is_named() -> void:
	var folder: String = "user://inc_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_absolute(folder)
	var include: String = folder.path_join("a.gdshaderinc")
	var shader: String = folder.path_join("a.gdshader")
	var scene: String = folder.path_join("a.tscn")
	_write_text(include, "// old\n")
	_write_text(shader, 'shader_type spatial;\n#include "a.gdshaderinc"\n')
	_write_text(scene, '[gd_scene format=3]\n\n[node name="Root" type="Node"]\n')
	var held: Shader = load(shader) as Shader
	var held_include: ShaderInclude = load(include) as ShaderInclude
	var stale: Array[String] = []

	_write_text(include, "// new\n")
	DebugHub.read_afresh(scene, stale, folder)

	assert_str(held_include.code).contains("new")
	assert_array(stale).is_empty()

	DirAccess.remove_absolute(include)
	DebugHub.read_afresh(scene, stale, folder)

	assert_array(stale).contains([include])
	assert_object(held).is_not_null()
	DirAccess.remove_absolute(shader)
	DirAccess.remove_absolute(scene)
	DirAccess.remove_absolute(folder)


func test_a_changed_file_held_by_name_shows_its_new_contents() -> void:
	# Nothing lists this one: the game would have asked for it by its name.
	var folder: String = _content_folder()
	var path: String = folder.path_join("named.tres")
	_write_text(path, '[gd_resource type="Resource" format=3]\n\n[resource]\nresource_name = "old"\n')
	var held: Resource = load(path)
	_write_text(path, FileAccess.get_file_as_string(path).replace('"old"', '"new"'))
	var stale: Array[String] = []

	DebugHub.read_changed([folder], 0, stale)

	assert_str(held.resource_name).is_equal("new")
	assert_array(stale).is_empty()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)


func test_a_restart_with_no_moment_is_still_answered() -> void:
	var hub: StubHub = _hub()
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	var replies: Array[Dictionary] = []
	link.send = func(message: String, data: Array) -> void:
		if message == LinkMessages.RESTART:
			replies.append(data[0])
	link.hub = hub
	hub.link = link

	hub.restart_beat()

	assert_int(replies.size()).is_equal(1)
	assert_bool(replies[0]["restarted"]).is_false()
	assert_bool(replies[0]["refreshed"]).is_false()
	hub.link = null


func test_art_changed_and_not_imported_is_named() -> void:
	var folder: String = _content_folder()
	var art: String = folder.path_join("picture.png")
	_write_text(art, "new")
	_write_text(art + ".import", "")
	var stale: Array[String] = []

	DebugHub.read_changed([folder], 0, stale)

	assert_array(stale).contains([art])
	DirAccess.remove_absolute(art + ".import")
	DirAccess.remove_absolute(art)
	DirAccess.remove_absolute(folder)


func test_new_import_settings_are_looked_at_with_the_source_untouched() -> void:
	var folder: String = _content_folder()
	var art: String = folder.path_join("sound.wav")
	_write_text(art, "same")
	_write_text(art + ".import", "old")
	var since: int = FileAccess.get_modified_time(art)
	# Times are whole seconds.
	OS.delay_msec(1100)
	_write_text(art + ".import", "new")
	var stale: Array[String] = []

	DebugHub.read_changed([folder], since, stale)

	assert_array(stale).contains([art])
	DirAccess.remove_absolute(art + ".import")
	DirAccess.remove_absolute(art)
	DirAccess.remove_absolute(folder)


func test_a_moment_saved_with_another_scene_names_it_at_once() -> void:
	var folder: String = _content_folder()
	var path: String = folder.path_join("moment.tres")
	var preset: BeatPreset = BeatPreset.new()
	preset.scene = "res://old.tscn"
	ResourceSaver.save(preset, path)
	var held: BeatPreset = load(path) as BeatPreset
	_write_text(path, FileAccess.get_file_as_string(path).replace("old.tscn", "new.tscn"))
	var hub: StubHub = _hub()
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	hub.link = link

	assert_str(hub.moment_scene(held)).is_equal("res://new.tscn")

	hub.link = null
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)


func _content_folder() -> String:
	var folder: String = "user://content_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_absolute(folder)
	return folder


func test_a_restart_is_answered_when_its_moment_has_started() -> void:
	var hub: StubHub = _hub()
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	var said: Array[String] = []
	link.send = func(message: String, _data: Array) -> void:
		said.append(message)
	link.hub = hub
	hub.link = link
	hub.last_beat = BeatPreset.new()

	hub.restart_beat()

	assert_array(said).not_contains([LinkMessages.RESTART])

	link.moment_started(&"any")

	assert_array(said).contains([LinkMessages.RESTART])
	hub.link = null



func test_a_film_moment_is_not_answered_before_its_film() -> void:
	var hub: StubHub = _hub()
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	var said: Array[String] = []
	link.send = func(message: String, _data: Array) -> void:
		said.append(message)
	link.hub = hub
	hub.link = link
	hub.last_beat = BeatPreset.new()
	hub.last_beat.home_entry = BeatPreset.HomeEntry.NEW_GAME

	hub.restart_beat()

	assert_array(said).not_contains([LinkMessages.RESTART])

	link.moment_started(&"any")

	# Started, but nothing is playing yet.
	assert_array(said).not_contains([LinkMessages.RESTART])
	hub.link = null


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


func test_f1_steps_through_story_performance_and_hidden() -> void:
	var hub: StubHub = _hub()
	assert_int(hub.page).is_equal(DebugHub.Page.HIDDEN)

	hub._input(_key(KEY_F1))
	assert_int(hub.page).is_equal(DebugHub.Page.STORY)
	hub._input(_key(KEY_F1))
	assert_int(hub.page).is_equal(DebugHub.Page.PERFORMANCE)
	assert_str(hub._performance_bbcode()).contains("fps")
	hub._input(_key(KEY_F1))
	assert_int(hub.page).is_equal(DebugHub.Page.HIDDEN)


func test_frames_are_kept_while_the_overlay_is_hidden() -> void:
	var hub: StubHub = _hub()
	assert_int(hub.page).is_equal(DebugHub.Page.HIDDEN)

	await await_idle_frame()
	await await_idle_frame()
	await await_idle_frame()

	assert_int(hub.frames.size()).is_greater(0)


func test_the_picker_keys_go_past_nine() -> void:
	assert_int(DebugHub.picker_index(KEY_1)).is_equal(0)
	assert_int(DebugHub.picker_index(KEY_9)).is_equal(8)
	assert_int(DebugHub.picker_index(KEY_A)).is_equal(9)
	assert_int(DebugHub.picker_index(KEY_F3)).is_equal(-1)
	for index: int in 35:
		var key: Key = OS.find_keycode_from_string(DebugHub.picker_key_name(index))
		assert_int(DebugHub.picker_index(key)).is_equal(index)
	assert_str(DebugHub.picker_key_name(35)).is_empty()
