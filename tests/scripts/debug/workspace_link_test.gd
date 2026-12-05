extends GameTestSuite
## Tests for the game's end of the live link to the editor workspace (#350):
## the editor's messages call the hub, and what plays is said once per change.

const HERON: PackedScene = preload("res://scenes/prototype/people/heron.tscn")


## A hub that notes what it is asked to do.
class RecordingHub extends DebugHub:
	var asked: PackedStringArray = PackedStringArray()
	var wanted: LaunchRequest = null


	func replay_cutscene() -> bool:
		asked.append("replay")
		return true


	func restart_beat() -> bool:
		asked.append("restart")
		return true


	func start_launch(request: LaunchRequest) -> bool:
		asked.append("start")
		wanted = request
		return true


# Each message sent: [its name, its Dictionary].
var _sent: Array[Array] = []


func before_test() -> void:
	_sent = []
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_the_link_needs_both_a_debugger_and_the_editors_word() -> void:
	var run: PackedStringArray = PackedStringArray(["--scene", "a.tscn", LinkMessages.RUN_ARG])

	assert_bool(WorkspaceLink.is_wanted(true, run)).is_true()
	assert_bool(WorkspaceLink.is_wanted(false, run)).is_false()
	# Run from an editor with no workspace listening: every message would warn.
	assert_bool(WorkspaceLink.is_wanted(true, PackedStringArray(["--scene", "a.tscn"]))).is_false()


func test_the_editors_messages_call_what_the_keys_call() -> void:
	var link: WorkspaceLink = _link()
	var hub: RecordingHub = auto_free(RecordingHub.new())
	link.hub = hub

	assert_bool(link.receive("replay", [])).is_true()
	assert_bool(link.receive("restart", [])).is_true()
	assert_bool(link.receive("start", [{"moment": "home_stew", "run": "stew"}])).is_true()

	# Nothing is done while the message is being handed over (it can arrive in
	# the middle of any script), only once that has finished.
	assert_array(Array(hub.asked)).is_empty()
	await get_tree().process_frame
	await get_tree().process_frame

	assert_array(Array(hub.asked)).is_equal(["replay", "restart", "start"])
	assert_str(String(hub.wanted.moment)).is_equal("home_stew")
	assert_str(hub.wanted.run).is_equal("stew")


func test_a_start_naming_no_moment_is_answered_with_why() -> void:
	var link: WorkspaceLink = _link()
	var hub: RecordingHub = auto_free(RecordingHub.new())
	link.hub = hub

	link.receive("start", [])

	assert_array(Array(hub.asked)).is_empty()
	assert_str(_sent[0][0]).is_equal(LinkMessages.ERROR)


func test_a_picture_is_taken_where_the_editor_says_and_answered() -> void:
	var link: WorkspaceLink = _link()
	var path: String = "user://se_link_picture%s_%d.png" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]

	assert_bool(link.receive("picture", [{"path": path}])).is_true()
	await get_tree().process_frame
	await get_tree().process_frame

	# Tests draw nothing, so the answer says so rather than saving a blank one.
	assert_array(_sent).is_equal([[LinkMessages.PICTURE,
			{"path": path, "error": "The game hasn't drawn anything yet."}]])


func test_a_picture_naming_no_place_is_answered_with_why() -> void:
	_link().receive("picture", [])

	assert_str(_sent[0][0]).is_equal(LinkMessages.ERROR)


func test_a_picture_is_written_as_a_png_in_a_folder_made_for_it() -> void:
	var folder: String = "user://se_pictures%s_%d" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	var path: String = folder.path_join("one.png")
	var image: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)

	assert_str(WorkspaceLink.save_picture(image, path)).is_empty()

	assert_vector(Image.load_from_file(path).get_size()).is_equal(Vector2i(8, 8))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))


func test_a_message_that_isnt_ours_is_left_alone() -> void:
	assert_bool(_link().receive("something_else", [])).is_false()


func test_a_moment_starting_is_said() -> void:
	_link().moment_started(&"home_stew")

	assert_array(_sent).is_equal([[LinkMessages.STARTED, {"moment": "home_stew"}]])


func test_each_problem_is_sent_once() -> void:
	var link: WorkspaceLink = _link()

	link.send_problem(LinkMessages.problem("It broke.", "error", "res://a.gd", 3))
	link.send_problem(LinkMessages.problem("It broke.", "error", "res://a.gd", 3))
	link.send_problem(LinkMessages.problem("It broke.", "error", "res://a.gd", 4))

	assert_int(_sent.size()).is_equal(2)


func test_logged_problems_are_collected_with_their_kind() -> void:
	var logger: WorkspaceLink.ProblemLogger = WorkspaceLink.ProblemLogger.new()
	var none: Array[ScriptBacktrace] = []

	logger._log_error("push_warning", "core/variant.cpp", 3, "code", "It's odd.", false,
			Logger.ERROR_TYPE_WARNING, none)

	assert_array(logger.drain()).is_equal(
			[LinkMessages.problem("It's odd.", "warning", "core/variant.cpp", 3)])
	assert_array(logger.drain()).is_empty()


func test_nothing_is_said_while_nothing_plays() -> void:
	var link: WorkspaceLink = _link()

	link.send_now()

	assert_array(_sent).is_empty()


func test_a_conversation_is_said_line_by_line_until_it_ends() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var heron: Crewmate = HERON.instantiate() as Crewmate
	heron.position = Vector3(0, 0, -1.2)
	player.get_parent().add_child(heron)
	var conversation: Conversation = Conversation.new()
	player.get_parent().add_child(conversation)
	player.get_parent().scene_file_path = "res://scenes/link_room.tscn"
	var shot: Camera3D = Camera3D.new()
	shot.name = "Wide"
	shot.add_to_group(ShotCues.GROUP)
	player.get_parent().add_child(shot)
	var link: WorkspaceLink = _link()
	link.watch(conversation)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var tree: DialogueTree = DialogueScript.parse("heron: One.\nheron: Two.", &"test")
	conversation.begin_tree(tree, player, heron)

	conversation.cue.emit(&"shot", PackedStringArray(["wide"]))
	link.send_now()
	link.send_now()

	assert_int(_sent.size()).is_equal(1)
	var first: Dictionary = _sent[0][1]
	assert_str(first["conversation"]).is_equal("test")
	assert_str(first["text"]).is_equal("One.")
	assert_str(first["speaker"]).is_equal("heron")
	assert_int(first["line"]).is_equal(1)
	assert_str(first["shot"]).is_equal("wide")
	# The editor needs to know which location's "wide" this is.
	assert_array(first["shot_in"]).is_equal(["res://scenes/link_room.tscn"])
	assert_bool(first["waiting"]).is_true()

	# Said in passing while the script gets on (@say): it is on screen too.
	conversation.say_aside(&"gardener", "Still here.")
	link.send_now()

	var aside: Dictionary = _sent[-1][1]
	assert_str(aside["text"]).is_equal("Still here.")
	assert_str(aside["speaker"]).is_equal("gardener")
	conversation.end_aside()

	conversation.stop()
	link.send_now()

	var last: Dictionary = _sent[-1][1]
	assert_str(last["conversation"]).is_empty()
	assert_str(last["shot"]).is_empty()
	assert_bool(LinkMessages.is_playing(last)).is_false()


func test_a_scenes_own_sound_is_named_while_it_plays() -> void:
	var cues: SoundCues = auto_free(SoundCues.new())
	var gull: AudioStreamPlayer = AudioStreamPlayer.new()
	gull.name = "SeaGull"
	gull.stream = AudioStreamGenerator.new()
	cues.add_child(gull)
	add_child(cues)
	gull.play()

	assert_array(_link().now_snapshot()["sounds"]).contains(["sea_gull"])


# A link that notes what it would send, and only sends when a test asks it to.
func _link() -> WorkspaceLink:
	var link: WorkspaceLink = WorkspaceLink.new()
	link.send = func(message: String, data: Array) -> void:
		_sent.append([message, data[0]])
	add_child(link)
	auto_free(link)
	link.set_process(false)
	return link
