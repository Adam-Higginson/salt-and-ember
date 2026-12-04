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

## The hub whose functions the editor's messages call.
var hub: DebugHub = null
## Sends a message to the editor: ([param message], [code][data][/code]).
## Tests replace it to see what would be sent.
var send: Callable = func(message: String, data: Array) -> void:
	if EngineDebugger.is_active():
		EngineDebugger.send_message(message, data)

static var _logger: ProblemLogger = null

var _registered: bool = false
var _since: float = 0.0
## The signature of the last "now" sent (see [method LinkMessages.signature]).
var _sent: String = LinkMessages.signature(_idle())
## The last @shot still held, and whether a @wait_for is waiting for a press.
var _shot: String = ""
var _waiting_cue: bool = false
var _sound_cues: Array[SoundCues] = []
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
	_since += delta
	if _since < LinkMessages.NOW_INTERVAL:
		return
	_since = 0.0
	send_problems()
	send_now()


## Acts on a message from the editor, named without its "salt_ember:" start.
## Returns whether it was one of ours.
func receive(message: String, data: Array) -> bool:
	var full: String = "%s:%s" % [LinkMessages.CAPTURE, message]
	if full == LinkMessages.REPLAY:
		hub.replay_cutscene()
	elif full == LinkMessages.RESTART:
		hub.restart_beat()
	elif full == LinkMessages.START:
		var first: Variant = data[0] if not data.is_empty() else null
		var request: LaunchRequest = null
		if first is Dictionary:
			var asked: Dictionary = first
			request = LaunchRequest.from_dict(asked)
		if request == null:
			report("The editor asked to start a moment without naming one.")
		else:
			hub.start_launch(request)
	else:
		return false
	return true


## Notes what the link needs to follow as it joins the scene.
func watch(node: Node) -> void:
	var conversation: Conversation = node as Conversation
	if conversation != null:
		conversation.started.connect(_on_talk_changed)
		conversation.ended.connect(_on_talk_changed)
		conversation.line_said.connect(_on_line_said)
		conversation.advanced.connect(_on_advanced)
		conversation.cue.connect(_on_cue)
		return
	var sounds: SoundCues = node as SoundCues
	if sounds != null:
		_sound_cues.append(sounds)


## Tells the editor a moment is up.
func moment_started(moment: StringName) -> void:
	send.call(LinkMessages.STARTED, [LinkMessages.started(moment)])


## Tells the editor about something that couldn't be done.
func report(text: String) -> void:
	send.call(LinkMessages.ERROR, [LinkMessages.problem(text)])


## Sends each error or warning logged since the last call, once each.
func send_problems() -> void:
	if _logger == null:
		return
	for found: Dictionary in _logger.drain():
		send_problem(found)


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
		return LinkMessages.now("", "", 0, "", "", "", false, _clips(), music, names)
	return LinkMessages.now(String(conversation.talking), String(conversation.section()),
			conversation.line_number(), conversation.shown_text(),
			String(conversation.shown_speaker()), _shot,
			conversation.is_waiting_for_player() or _waiting_cue, _clips(), music, names)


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


# What's playing, music and one-off sounds. The Audio autoload (#353) says,
# where it exists; otherwise the cutscene's sounds are found by their players.
func _audio_now() -> Dictionary:
	var audio: Node = get_tree().root.get_node_or_null(^"Audio")
	if audio != null and audio.has_method(&"now_playing"):
		var said: Variant = audio.call(&"now_playing")
		if said is Dictionary:
			return said
	var sounds: Array = []
	for cues: SoundCues in _sound_cues.duplicate():
		if not is_instance_valid(cues):
			_sound_cues.erase(cues)
			continue
		for child: Node in cues.get_children():
			var player: AudioStreamPlayer = child as AudioStreamPlayer
			if player != null and player.playing:
				sounds.append(String(child.name).to_snake_case())
	return {"music": {}, "sounds": sounds}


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
		_shot = "" if args.is_empty() or args[0] == ShotCues.FREE else args[0]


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
