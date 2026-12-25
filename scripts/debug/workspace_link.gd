class_name WorkspaceLink
extends Node
## The game's end of the live link to the editor workspace (#350): see
## [LinkMessages] for what is said. The debug hub adds one as a child, only
## where it [method is_wanted]. It has its own message capture, so godot-ai's
## carries on beside it.
##
## Replay, restart and start call the same functions on the hub as F8, F7 and
## the moment picker.

## At most this many different problems are sent in one run.
const PROBLEM_LIMIT: int = 200

## How long a restart waits for its moment's film to begin, in msec.
const FILM_PATIENCE: int = 5000

## A frame is measured at this size: enough to judge, cheap beside a live game.
const LOOK_WIDE: int = 160
const LOOK_HIGH: int = 90
## Held to be one flat colour, and so drawing nothing at all.
const ALL_ONE_COLOUR: float = 0.9
## Enough of one flat colour to be worth doubting, but a wide sky can do this
## too, so the words say "may be" and leave the judgement to whoever looks.
const MOSTLY_ONE_COLOUR: float = 0.35
## Mean luminance at or under which a frame is effectively black.
const TOO_DARK: float = 0.02

## The hub whose functions the editor's messages call.
var hub: DebugHub = null
## Sends a message to the editor: ([param message], [code][data][/code]).
## Tests replace it to see what would be sent.
var send: Callable = func(message: String, data: Array) -> void:
	if EngineDebugger.is_active():
		EngineDebugger.send_message(message, data)

static var _logger: ProblemLogger = null

var _registered: bool = false
## When this game started, for telling which scripts were saved after it.
var _began: int = int(Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0)
var _since: float = 0.0
var _said_ready: bool = false
## Whether a restart is waiting for its moment to start before it's answered.
var _restarting: bool = false
# While a restart waits for its film: when to give up, in msec. 0 otherwise.
var _film_by: int = 0
## The signature of the last "now" sent (see [method LinkMessages.signature]).
var _sent: String = LinkMessages.signature(_idle())
## The last @shot still held, and whether a @wait_for is waiting for a press.
var _shot: String = ""
var _waiting_cue: bool = false
var _seen_problems: Dictionary[String, bool] = {}


## Whether there is an editor workspace to link to: a debugger is attached and
## the run was given [constant LinkMessages.RUN_ARG] (in [param args]).
static func is_wanted(debugger_active: bool, args: PackedStringArray) -> bool:
	return debugger_active and args.has(LinkMessages.RUN_ARG)


## Starts collecting the engine's errors and warnings, to be sent once the
## link is up. Call it as early as you can: whatever is logged before is lost.
static func collect_problems() -> void:
	if _logger == null:
		_logger = ProblemLogger.new()
		OS.add_logger(_logger)


func _enter_tree() -> void:
	if EngineDebugger.is_active() and not EngineDebugger.has_capture(LinkMessages.CAPTURE):
		EngineDebugger.register_message_capture(LinkMessages.CAPTURE, receive)
		_registered = true


func _exit_tree() -> void:
	if _registered:
		EngineDebugger.unregister_message_capture(LinkMessages.CAPTURE)
		_registered = false
		if _logger != null:
			OS.remove_logger(_logger)
			_logger = null


func _process(delta: float) -> void:
	_say_ready()
	_answer_when_the_film_is_up()
	_since += delta
	if _since < LinkMessages.NOW_INTERVAL:
		return
	_since = 0.0
	send_problems()
	send_now()


## Acts on a message from the editor, named without its "salt_ember:" start.
## Returns whether it was one of ours.
##
## The work is done a moment later, never here: the debugger hands a message
## over in the middle of whatever script is running, and loading a scene from
## there pulls the nodes out from under it.
func receive(message: String, data: Array) -> bool:
	var full: String = "%s:%s" % [LinkMessages.CAPTURE, message]
	if full == LinkMessages.REPLAY:
		if hub.talk != null:
			hub.talk.replay.call_deferred()
		else:
			hub.replay_cutscene.call_deferred()
	elif full == LinkMessages.TALK:
		if hub.talk == null:
			report("There's no live preview in this run.")
		else:
			var asked: Dictionary = data[0] if not data.is_empty() and data[0] is Dictionary else {}
			hub.talk.handle.call_deferred(asked)
	elif full == LinkMessages.RESTART:
		hub.restart_beat.call_deferred()
	elif full == LinkMessages.START:
		var first: Variant = data[0] if not data.is_empty() else null
		var request: LaunchRequest = null
		if first is Dictionary:
			var asked: Dictionary = first
			request = LaunchRequest.from_dict(asked)
		if request == null:
			report("The editor asked to start a moment without naming one.")
		else:
			hub.start_launch.call_deferred(request)
	elif full in [LinkMessages.REPLAY_SHOT, LinkMessages.JUMP_SHOT, LinkMessages.TRANSPORT,
			LinkMessages.CAMERA, LinkMessages.PROP, LinkMessages.MEASURE,
			LinkMessages.SIGHTLINE, LinkMessages.STORM, LinkMessages.LOOK,
			LinkMessages.BODIES]:
		if hub.preview == null:
			report("There's no live preview in this run.")
		else:
			var said: Dictionary = data[0] if not data.is_empty() and data[0] is Dictionary else {}
			hub.preview.handle.call_deferred(full, said)
	elif full == LinkMessages.PICTURE:
		var asked_for: Variant = data[0] if not data.is_empty() else null
		var path: String = ""
		if asked_for is Dictionary:
			var wanted: Dictionary = asked_for
			path = str(wanted.get("path", ""))
		if path.is_empty():
			report("The editor asked for a picture without saying where.")
		else:
			take_picture.call_deferred(path)
	else:
		return false
	return true


## Saves what the game shows to [param path] once the next frame is drawn, and
## tells the editor.
func take_picture(path: String) -> void:
	# Without a screen nothing is drawn, and the signal would never come.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var image: Image = null
	if DisplayServer.get_name() != "headless":
		image = get_viewport().get_texture().get_image()
	# Only doubt a picture that saved: an error already says what went wrong.
	var wrong: String = save_picture(image, path)
	var doubt: String = doubt_about(image) if wrong.is_empty() else ""
	send.call(LinkMessages.PICTURE, [_with_edited(LinkMessages.picture(path, wrong, doubt))])


## What is suspicious about [param image], or "" if nothing is. A picture can
## save perfectly and still be no use: a camera inside geometry fills much of
## the frame with one flat colour, and the reply would otherwise say the shot
## was fine (#616).
static func doubt_about(image: Image) -> String:
	var read: Vector2 = measure(image)
	var flat: float = read.x
	var light: float = read.y
	if flat >= ALL_ONE_COLOUR:
		return ("%d%% of this frame is a single flat colour: nothing is being drawn, or the "
				+ "camera is inside something.") % roundi(flat * 100.0)
	if light <= TOO_DARK:
		return "This frame is almost black: no light reaches the camera, or it is inside something."
	if flat >= MOSTLY_ONE_COLOUR:
		return ("%d%% of this frame is a single flat colour, so the camera may be inside or "
				+ "hard against something. Look before you judge the framing.") % roundi(flat * 100.0)
	return ""


## [code]x[/code]: how much of [param image] is one flat colour, 0 to 1.
## [code]y[/code]: its mean luminance, 0 to 1. Measured on a small copy,
## because this runs beside a live game.
static func measure(image: Image) -> Vector2:
	if image == null or image.is_empty():
		return Vector2(1.0, 0.0)
	var small: Image = image.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.resize(LOOK_WIDE, LOOK_HIGH, Image.INTERPOLATE_BILINEAR)
	var counts: Dictionary[int, int] = {}
	var light: float = 0.0
	var most: int = 0
	for y: int in range(small.get_height()):
		for x: int in range(small.get_width()):
			var at: Color = small.get_pixel(x, y)
			light += at.get_luminance()
			var key: int = (int(at.r * 31.0) << 10) | (int(at.g * 31.0) << 5) | int(at.b * 31.0)
			var seen: int = counts[key] + 1 if counts.has(key) else 1
			counts[key] = seen
			most = maxi(most, seen)
	var pixels: float = float(small.get_width() * small.get_height())
	return Vector2(float(most) / pixels, light / pixels)


## Writes [param image] to [param path] as a PNG, making its folder. Returns ""
## or what went wrong.
static func save_picture(image: Image, path: String) -> String:
	if image == null or image.is_empty():
		return "The game hasn't drawn anything yet."
	var made: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made != OK:
		return "Couldn't make the folder (%s)." % error_string(made)
	var saved: Error = image.save_png(path)
	return "" if saved == OK else "Couldn't save it (%s)." % error_string(saved)


## Follows [param node], if it is a conversation, as it joins the scene.
func watch(node: Node) -> void:
	var conversation: Conversation = node as Conversation
	if conversation != null:
		conversation.started.connect(_on_talk_changed)
		conversation.ended.connect(_on_talk_changed)
		conversation.set_aside.connect(_on_talk_changed)
		conversation.line_said.connect(_on_line_said)
		conversation.advanced.connect(_on_advanced)
		conversation.cue.connect(_on_cue)


## Answers a restart: the scripts saved since this game started, which it is
## still running the old ones of.
func restart_asked() -> void:
	# Answered at once only if the scene never changed: else when it's ready.
	if hub != null and not hub.scene_changed:
		restarted()
	else:
		_restarting = true


## Answers a restart: what was read again, and what may be old.
func restarted(refused: bool = false) -> void:
	_restarting = false
	_film_by = 0
	DialogueLibrary.reread_changed(_began)
	var stale: PackedStringArray = PackedStringArray()
	for folder: String in ["res://scripts", "res://ui", "res://addons"]:
		_find_newer(folder, _began, stale)
	var restarted: bool = not refused and (hub == null or hub.scene_changed)
	var old: Array = [] if hub == null else Array(hub.stale_files)
	# A conversation with mistakes in it plays as far as it can be read.
	old.append_array(DialogueLibrary.broken())
	send.call(LinkMessages.RESTART, [{"restarted": restarted,
			"refreshed": restarted and old.is_empty() and stale.is_empty(), "stale_files": old,
			"stale_scripts": Array(stale)}])


## Tells the editor a moment is up.
func moment_started(moment: StringName) -> void:
	send.call(LinkMessages.STARTED, [LinkMessages.started(moment)])
	if not _restarting:
		return
	if _film_to_come():
		_film_by = Time.get_ticks_msec() + FILM_PATIENCE
	else:
		restarted()


## Tells the editor about something that couldn't be done.
func report(text: String) -> void:
	send.call(LinkMessages.ERROR, [LinkMessages.problem(text)])


## Sends each error or warning logged since the last call, once each.
func send_problems() -> void:
	if _logger == null:
		return
	for found: Dictionary in _logger.drain():
		send_problem(found)


# Once, when the game has got past booting: a moment asked for while the first
# scene is still loading is lost.
func _say_ready() -> void:
	if _said_ready or not _registered:
		return
	var scene: Node = get_tree().current_scene
	if scene == null or scene is Boot \
			or (scene is OpeningFlow and (scene as OpeningFlow).current == &""):
		return
	_said_ready = true
	send.call(LinkMessages.READY, [])


# Whether the moment just started is one that plays a film which isn't up yet:
# the island starts its own a little after it is ready.
func _film_to_come() -> bool:
	if hub == null or hub.last_beat == null \
			or not BeatStarter.opens_with_film(hub.last_beat, hub.last_request):
		return false
	return not _talking()


func _talking() -> bool:
	var conversation: Conversation = get_tree().get_first_node_in_group(Conversation.GROUP) \
			as Conversation if is_inside_tree() else null
	return conversation != null and conversation.is_active()


func _answer_when_the_film_is_up() -> void:
	if _film_by == 0:
		return
	if not _talking():
		if Time.get_ticks_msec() < _film_by:
			return
		report("Restarted, but the moment's film hasn't begun.")
	restarted()


## Sends what is playing, if it is not what was last sent.
func send_now() -> void:
	var snapshot: Dictionary = now_snapshot()
	var said: String = LinkMessages.signature(snapshot)
	if said == _sent:
		return
	_sent = said
	send.call(LinkMessages.NOW, [snapshot])


## Sends [param found] (see [method LinkMessages.problem]), unless it has been
## sent before.
func send_problem(found: Dictionary) -> void:
	var key: String = "%s|%s|%s|%s" % [found["kind"], found["text"], found["file"], found["line"]]
	if _seen_problems.has(key) or _seen_problems.size() >= PROBLEM_LIMIT:
		return
	_seen_problems[key] = true
	send.call(LinkMessages.ERROR, [found])


## What is playing now, as a [constant LinkMessages.NOW] message carries it.
func now_snapshot() -> Dictionary:
	var conversation: Conversation = get_tree().get_first_node_in_group(Conversation.GROUP) \
			as Conversation
	var talking: bool = conversation != null and conversation.is_active()
	var audio: Dictionary = _audio_now()
	var music: Dictionary = audio.get("music", {})
	var sounds: Array = audio.get("sounds", [])
	var names: PackedStringArray = PackedStringArray(sounds)
	if not talking:
		return _with_paused(LinkMessages.now("", "", 0, "", "", "", false, _clips(), music, names))
	return _with_paused(LinkMessages.now(String(conversation.talking), String(conversation.section()),
			conversation.line_number(), conversation.written_text(),
			String(conversation.shown_speaker()), _shot,
			conversation.is_waiting_for_player() or _waiting_cue, _clips(), music, names,
			_scenes_around(_shot)))


func _with_paused(snapshot: Dictionary) -> Dictionary:
	snapshot["paused"] = get_tree().paused
	return _with_edited(snapshot)


# Names the shots whose cameras are not as their files have them.
func _with_edited(snapshot: Dictionary) -> Dictionary:
	if hub != null and hub.preview != null and not hub.preview.edited().is_empty():
		snapshot["edited"] = Array(hub.preview.edited())
	if hub != null and not hub.stale_files.is_empty():
		snapshot["stale_files"] = Array(hub.stale_files)
	return snapshot


# The scene files the held shot is inside, innermost first. The editor shows it
# only from one of these: another location may have a shot of the same name.
func _scenes_around(shot_name: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if shot_name.is_empty():
		return found
	var at: Node = ShotCues.shot_in(get_tree(), shot_name)
	while at != null:
		if not at.scene_file_path.is_empty():
			found.append(at.scene_file_path)
		at = at.get_parent()
	return found


func _idle() -> Dictionary:
	var nothing: Array[Dictionary] = []
	return LinkMessages.now("", "", 0, "", "", "", false, nothing, {}, PackedStringArray())


func _clips() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for node: Node in get_tree().get_nodes_in_group(ClipCues.GROUP):
		var player: AnimationPlayer = node as AnimationPlayer
		if player != null and player.is_playing() and not player.current_animation.is_empty():
			found.append(LinkMessages.clip(player.current_animation,
					player.current_animation_position, player.current_animation_length))
	return found


# What's playing, music and one-off sounds: the library's, which [AudioService]
# knows, and the scene's own, which are players under its [SoundCues].
func _audio_now() -> Dictionary:
	var audio: Dictionary = Audio.now_playing()
	var sounds: Array = audio.get("sounds", [])
	for cues: Node in get_tree().get_nodes_in_group(SoundCues.GROUP):
		for child: Node in cues.get_children():
			var player: AudioStreamPlayer = child as AudioStreamPlayer
			if player != null and player.playing:
				sounds.append(String(child.name).to_snake_case())
	return {"music": audio.get("music", {}), "sounds": sounds}


func _on_talk_changed(_tree_id: StringName) -> void:
	_shot = ""
	_waiting_cue = false


func _on_line_said(_speaker: Person) -> void:
	_waiting_cue = false


func _on_advanced() -> void:
	_waiting_cue = false


func _on_cue(cue_name: StringName, args: PackedStringArray) -> void:
	_waiting_cue = cue_name == &"wait_for"
	if cue_name == &"shot":
		_shot = "" if args.is_empty() or args[0] in [ShotCues.FREE, ShotCues.BEHIND] else args[0]


static func _find_newer(folder: String, than: int, into: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file)
		if file.get_extension() == "gd" and FileAccess.get_modified_time(path) > than:
			into.append(path)
	for inner: String in DirAccess.get_directories_at(folder):
		_find_newer(folder.path_join(inner), than, into)


## Collects errors and warnings from any thread, for the main thread to send.
class ProblemLogger extends Logger:
	const KINDS: PackedStringArray = ["error", "warning", "script", "shader"]
	## The most kept before they are taken.
	const KEPT: int = 200

	var _mutex: Mutex = Mutex.new()
	var _found: Array[Dictionary] = []


	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			script_backtraces: Array[ScriptBacktrace]) -> void:
		var text: String = rationale if not rationale.is_empty() else code
		var kind: String = KINDS[clampi(error_type, 0, KINDS.size() - 1)]
		var at_file: String = file
		var at_line: int = line
		for backtrace: ScriptBacktrace in script_backtraces:
			if backtrace.get_frame_count() > 0:
				at_file = backtrace.get_frame_file(0)
				at_line = backtrace.get_frame_line(0)
				break
		_mutex.lock()
		if _found.size() < KEPT:
			_found.append(LinkMessages.problem(text, kind, at_file, at_line))
		_mutex.unlock()


	## What has been logged since the last call.
	func drain() -> Array[Dictionary]:
		_mutex.lock()
		var taken: Array[Dictionary] = _found
		_found = []
		_mutex.unlock()
		return taken
