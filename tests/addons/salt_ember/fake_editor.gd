class_name SeFakeEditor
extends SeEditor
## A stand-in for the editor, so the workspace's services and dock can be
## tested without one. It records what it was asked to do.

var root: Node = null
var root_path: String = ""
var unsaved_scenes: bool = false
var opened: Array[String] = []
var screens: Array[String] = []
var selected: Node = null
var playing: bool = false
var played: Array[String] = []
var stops: int = 0
var scene_saves: int = 0
var unsaved_paths: PackedStringArray = PackedStringArray()
## Scenes that saving everything leaves unsaved.
var unsaveable_paths: PackedStringArray = PackedStringArray()
var shortcuts: Dictionary[String, Array] = {}
var settings: Dictionary[String, Variant] = {}
var game_menu: PopupMenu = null
var opened_scripts: Array[String] = []
var shown_files: Array[String] = []


func unsaved_scene_paths() -> PackedStringArray:
	return unsaved_paths


func save_all_scenes() -> void:
	scene_saves += 1
	unsaved_paths = unsaveable_paths.duplicate()
	unsaved_scenes = not unsaveable_paths.is_empty()


func play_scene(path: String) -> void:
	played.append(path)
	playing = true


func stop_playing() -> void:
	stops += 1
	playing = false


func is_playing() -> bool:
	return playing


func edit_script_at(path: String, line: int) -> void:
	opened_scripts.append("%s:%d" % [path, line])


func edit_resource(_path: String) -> void:
	pass


func show_file(path: String) -> void:
	shown_files.append(path)


func has_shortcut(path: String) -> bool:
	return shortcuts.has(path)


func shortcut_events(path: String) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	var kept: Array = shortcuts.get(path, [])
	found.assign(kept)
	return found


func set_shortcut_events(path: String, events: Array[InputEvent]) -> void:
	shortcuts[path] = events


func editor_setting(name: String) -> Variant:
	return settings.get(name)


func game_window_menu() -> PopupMenu:
	return game_menu


func theme() -> Theme:
	return Theme.new()


func scale() -> float:
	return 1.0


func icon(_icon_name: StringName) -> Texture2D:
	return null


func edited_root() -> Node:
	return root


func edited_scene_path() -> String:
	return root_path


func open_scene(path: String) -> void:
	opened.append(path)


func show_main_screen(screen: String) -> void:
	screens.append(screen)


func selected_nodes() -> Array[Node]:
	var found: Array[Node] = []
	if selected != null:
		found.append(selected)
	return found


func select_node(node: Node) -> void:
	selected = node


func has_unsaved_scenes() -> bool:
	return unsaved_scenes
