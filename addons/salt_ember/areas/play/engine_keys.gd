@tool
class_name SeEngineKeys
extends RefCounted
## F7 and F8 are Godot's own Pause and Stop, so F8 closes the game. Moving
## Godot's two shortcuts to Shift+F7 and Shift+F8 frees both for the game's
## Restart and Replay (the #350 spike). It is an editor-wide setting, so it is
## only changed by [method move] and [method restore], which only the user's
## own button press may call.

const PAUSE: String = "editor/pause_running_project"
const STOP: String = "editor/stop_running_project"

var _editor: SeEditor


func _init(editor: SeEditor) -> void:
	_editor = editor


## Whether F7 and F8 are free for the game. False if the editor can't say.
func are_free() -> bool:
	return _editor.has_shortcut(PAUSE) and _editor.has_shortcut(STOP) \
			and not _holds(PAUSE, KEY_F7, false) and not _holds(STOP, KEY_F8, false)


## Whether they are free because we moved Godot's keys, as [method move] does.
func are_ours() -> bool:
	return _is_exactly(PAUSE, KEY_F7) and _is_exactly(STOP, KEY_F8)


## Moves Godot's Pause and Stop to Shift+F7 and Shift+F8.
func move() -> void:
	_put(PAUSE, KEY_F7, true)
	_put(STOP, KEY_F8, true)


## Puts Godot's Pause and Stop back on F7 and F8.
func restore() -> void:
	_put(PAUSE, KEY_F7, false)
	_put(STOP, KEY_F8, false)


func _put(path: String, code: Key, shift: bool) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.shift_pressed = shift
	var events: Array[InputEvent] = [key]
	_editor.set_shortcut_events(path, events)


# Whether the shortcut has exactly Shift+[param code] and nothing else.
func _is_exactly(path: String, code: Key) -> bool:
	return _editor.shortcut_events(path).size() == 1 and _holds(path, code, true)


func _holds(path: String, code: Key, shift: bool) -> bool:
	for event: InputEvent in _editor.shortcut_events(path):
		var key: InputEventKey = event as InputEventKey
		if key == null or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
			continue
		var held: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
		if held == code and key.shift_pressed == shift:
			return true
	return false
