@tool
extends EditorPlugin
## The Salt & Ember workspace: our dock in the editor, and the services its
## areas share. Everything is in [SeHost]; this is only Godot's way in. Run
## without a screen (CI, the headless checks, a command-line export) it does
## nothing at all.

var _host: SeHost


func _enter_tree() -> void:
	_host = SeHost.start(self, DisplayServer.get_name())


func _exit_tree() -> void:
	if _host != null:
		_host.stop()
		_host = null


func _get_unsaved_status(for_scene: String) -> String:
	return _host.unsaved_status(for_scene) if _host != null else ""


func _apply_changes() -> void:
	if _host != null:
		_host.apply_changes()


func _save_external_data() -> void:
	if _host != null:
		_host.save_all()


## Every game the editor runs (F5 and F6 too) is told there's a dock to hear it.
func _run_scene(scene: String, args: PackedStringArray) -> PackedStringArray:
	return _host.run_arguments(scene, args) if _host != null else args


func _shortcut_input(event: InputEvent) -> void:
	if _host != null and _host.handle_key(event):
		get_viewport().set_input_as_handled()
