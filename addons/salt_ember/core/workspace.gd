@tool
class_name SeWorkspace
extends RefCounted
## The current context: the open location, the selection, the moment, the
## conversation and section, and whether the game is running. Areas react to
## its signals; they don't poll the editor.

## Something below changed. The specific signal fires first.
signal changed
signal location_changed(path: String)
## [param thing] is null when nothing is selected.
signal selection_changed(thing: WorkspaceThing)
signal moment_changed(moment: StringName)
signal conversation_changed(conversation: StringName, section: StringName)
signal running_changed(running: bool)
## The open location was edited, undone or redone. Not part of [signal changed]:
## only what shows the location's contents needs it.
signal edited

## The open location's scene path, or "".
var location: String = ""
## What's selected, or null.
var selection: WorkspaceThing = null
## The current moment's id (a file in data/beats), or &"".
var moment: StringName = &""
## The current conversation's id (a file in data/dialogue), or &"".
var conversation: StringName = &""
## The current section of [member conversation].
var section: StringName = &""
var running: bool = false


func set_location(path: String) -> void:
	if path == location:
		return
	location = path
	if selection != null:
		selection = null
		selection_changed.emit(null)
	location_changed.emit(path)
	changed.emit()


func set_selection(thing: WorkspaceThing) -> void:
	if _same(selection, thing):
		return
	selection = thing
	selection_changed.emit(thing)
	changed.emit()


func set_moment(new_moment: StringName) -> void:
	if new_moment == moment:
		return
	moment = new_moment
	moment_changed.emit(moment)
	changed.emit()


func set_conversation(new_conversation: StringName, new_section: StringName = &"start") -> void:
	if new_conversation == conversation and new_section == section:
		return
	conversation = new_conversation
	section = new_section
	conversation_changed.emit(conversation, section)
	changed.emit()


func note_edit() -> void:
	edited.emit()


func set_running(value: bool) -> void:
	if value == running:
		return
	running = value
	running_changed.emit(running)
	changed.emit()


func _same(first: WorkspaceThing, second: WorkspaceThing) -> bool:
	if first == null or second == null:
		return first == second
	return first.kind == second.kind and first.node_path == second.node_path
