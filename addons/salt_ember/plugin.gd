@tool
extends EditorPlugin
## The Salt & Ember workspace: our dock in the editor, and the services its
## areas share. Everything is in [code]SeHost[/code]; this is only Godot's way
## in. Run without a screen (CI, the headless checks, a command-line export) it
## does nothing at all.
##
## Nothing here names [code]SeHost[/code]: Godot would compile it, and all it
## names, before this script runs, and the start-up timer would miss that.

const HOST: String = "res://addons/salt_ember/core/host.gd"

# The SeHost, or null.
var _host: RefCounted


func _enter_tree() -> void:
	var started: int = SePerf.start()
	var script: GDScript = load(HOST) as GDScript
	_host = script.call(&"start", self, DisplayServer.get_name(), started)


func _exit_tree() -> void:
	if _host != null:
		_host.call(&"stop")
		_host = null


func _get_unsaved_status(for_scene: String) -> String:
	if _host == null:
		return ""
	var said: String = _host.call(&"unsaved_status", for_scene)
	return said


func _apply_changes() -> void:
	if _host != null:
		_host.call(&"apply_changes")


func _save_external_data() -> void:
	if _host != null:
		_host.call(&"save_all")


## Every game the editor runs (F5 and F6 too) is told there's a dock to hear it.
func _run_scene(scene: String, args: PackedStringArray) -> PackedStringArray:
	if _host == null:
		return args
	var changed: PackedStringArray = _host.call(&"run_arguments", scene, args)
	return changed


func _shortcut_input(event: InputEvent) -> void:
	if _host == null:
		return
	var ran: bool = _host.call(&"handle_key", event)
	if ran:
		get_viewport().set_input_as_handled()
