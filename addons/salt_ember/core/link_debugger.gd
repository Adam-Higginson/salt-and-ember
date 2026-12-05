@tool
class_name SeLinkDebugger
extends EditorDebuggerPlugin
## Godot's way in for [SeLink]: captures the game's [code]salt_ember[/code]
## messages, follows the debug sessions and sends back to the one that is
## active. It has its own capture, so godot-ai's carries on beside it.

var _link: SeLink


func _init(link: SeLink) -> void:
	_link = link
	_link.send = _send


func _has_capture(capture: String) -> bool:
	return capture == LinkMessages.CAPTURE


func _capture(message: String, data: Array, _session_id: int) -> bool:
	return _link.receive(message, data)


func _setup_session(session_id: int) -> void:
	var session: EditorDebuggerSession = get_session(session_id)
	session.started.connect(_link.session_started)
	session.stopped.connect(_link.session_stopped)
	session.breaked.connect(func(_can_debug: bool) -> void: _link.session_broken(true))
	session.continued.connect(_link.session_broken.bind(false))


func _send(message: String, data: Array) -> bool:
	for session: EditorDebuggerSession in get_sessions():
		if session.is_active():
			session.send_message(message, data)
			return true
	return false
