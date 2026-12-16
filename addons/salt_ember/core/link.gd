@tool
class_name SeLink
extends RefCounted
## The editor's end of the live link to the running game (#350). The debugger
## plugin ([SeLinkDebugger]) hands it what the game says and takes what to send
## (see [LinkMessages]); areas read it and react to its signals. Nothing here
## is saved, and nothing here writes to [SeWorkspace]'s conversation: what is
## playing mustn't overwrite where you left off.

## A game connected, or went away.
signal running_changed(running: bool)
## A moment was asked for or came up.
signal moment_changed(moment: StringName)
## What's playing changed (see [member now]).
signal now_changed
## This run's problems changed: one more, or a new run with none.
signal problems_changed
## The game stopped on an error or breakpoint, or went on again.
signal broken_changed(broken: bool)
## A picture asked for with [method picture] was saved ([param error] empty)
## or couldn't be.
signal picture_taken(path: String, error: String)

## The most problems kept from one run.
const PROBLEM_LIMIT: int = 200

## Whether a game is connected.
var running: bool = false
## Whether the game is frozen on an error or breakpoint.
var broken: bool = false
## The moment last asked for or reported up, or &"". Forgotten when the game
## goes away, so the next one isn't taken for it.
var moment: StringName = &""
## The last [constant LinkMessages.NOW], or empty when nothing is said to play.
var now: Dictionary = {}
## This run's problems (see [method LinkMessages.problem]), each once.
var problems: Array[Dictionary] = []
## When the game connected, when the moment last came up (a restart counts)
## and when [member now] arrived, from [method Time.get_ticks_msec].
var started_msec: int = 0
var moment_msec: int = 0
var now_msec: int = 0

## Sends ([param message], [param data]) to the running game and says whether
## there was one to hear it. The debugger plugin sets this.
var send: Callable = func(_message: String, _data: Array) -> bool: return false


## A game connected: a new run, with nothing playing and no problems yet.
func session_started() -> void:
	running = true
	broken = false
	now = {}
	started_msec = Time.get_ticks_msec()
	moment_msec = started_msec
	if not problems.is_empty():
		problems.clear()
	problems_changed.emit()
	now_changed.emit()
	running_changed.emit(true)


## The game went away. Its problems stay up until the next run.
func session_stopped() -> void:
	if not running:
		return
	running = false
	broken = false
	now = {}
	_set_moment(&"")
	now_changed.emit()
	broken_changed.emit(false)
	running_changed.emit(false)


func session_broken(value: bool) -> void:
	if broken == value:
		return
	broken = value
	broken_changed.emit(value)


## Takes a message from the game, named in full ([code]salt_ember:now[/code]).
## Returns whether it was one of ours.
func receive(message: String, data: Array) -> bool:
	if not message.begins_with(LinkMessages.CAPTURE + ":"):
		return false
	var said: Dictionary = {}
	if not data.is_empty() and data[0] is Dictionary:
		said = data[0]
	match message:
		LinkMessages.STARTED:
			moment_msec = Time.get_ticks_msec()
			_set_moment(StringName(str(said.get("moment", ""))))
		LinkMessages.NOW:
			now = said
			now_msec = Time.get_ticks_msec()
			now_changed.emit()
		# The ready and film messages are for tools/live, which drives a game
		# with no editor.
		LinkMessages.READY, LinkMessages.SHOT, LinkMessages.CAMERA, LinkMessages.TALK, LinkMessages.PROP:
			pass
		LinkMessages.ERROR:
			if problems.size() < PROBLEM_LIMIT:
				problems.append(said)
				problems_changed.emit()
		LinkMessages.PICTURE:
			picture_taken.emit(str(said.get("path", "")), str(said.get("error", "")))
		_:
			return false
	return true


## As F8 in the game: replays the last cutscene or conversation.
func replay() -> bool:
	return _send(LinkMessages.REPLAY, [])


## As F7 in the game: starts the moment again from clean.
func restart() -> bool:
	return _send(LinkMessages.RESTART, [])


## Starts [param request]'s moment in the running game.
func start(request: LaunchRequest) -> bool:
	if not _send(LinkMessages.START, [request.to_dict()]):
		return false
	expect(request.moment)
	return true


## Remembers the moment the next game is about to start with.
func expect(wanted: StringName) -> void:
	_set_moment(wanted)


## Asks the game to save a picture of what it shows to [param path].
func picture(path: String) -> bool:
	return _send(LinkMessages.PICTURE, [{"path": path}])


func _set_moment(wanted: StringName) -> void:
	if wanted == moment:
		return
	moment = wanted
	moment_changed.emit(moment)


func _send(message: String, data: Array) -> bool:
	if not running:
		return false
	return send.call(message, data) == true
