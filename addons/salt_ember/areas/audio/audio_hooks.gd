@tool
class_name SeAudioHooks
extends RefCounted
## What the Audio area asks of Godot beyond the shared [SeEditor]: the
## Inspector, the FileSystem dock, the editor's undo and the Animation panel.
## A test gives the area its own.

var _undo: SeAudioUndo = null


## The editor's undo, so Ctrl+Z works.
func undo_history() -> SeAudioUndo:
	if _undo == null:
		_undo = SeAudioEditorUndo.new(EditorInterface.get_editor_undo_redo())
	return _undo


## Shows the data file at [param path] in the Inspector.
func edit_resource(path: String) -> void:
	var resource: Resource = load(path)
	if resource != null:
		EditorInterface.edit_resource(resource)


## Shows the file at [param path] in the FileSystem dock.
func show_in_files(path: String) -> void:
	EditorInterface.get_file_system_dock().navigate_to_path(path)


## Tells Godot a file was just written.
func file_added(path: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(path)


## Opens the Animation panel on [param player]'s clip [param animation].
func show_timeline(player: AnimationPlayer, animation: StringName) -> void:
	if animation != &"" and player.has_animation(animation):
		player.assigned_animation = animation
	var selection: EditorSelection = EditorInterface.get_selection()
	selection.clear()
	selection.add_node(player)
	EditorInterface.edit_node(player)
