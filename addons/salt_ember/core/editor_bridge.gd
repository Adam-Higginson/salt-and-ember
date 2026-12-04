@tool
class_name SeEditor
extends RefCounted
## The one place the workspace talks to [EditorInterface]. Everything else
## asks this, so tests can give it a stand-in and run outside the editor.

## How the Game tab's embed tick box starts its text.
const GAME_EMBED_ITEM: String = "Embed Game"

var _game_menu: PopupMenu


## The editor's own theme: the kit builds its look from it.
func theme() -> Theme:
	return EditorInterface.get_editor_theme()


## The editor's display scale (1.5 on a 150% screen).
func scale() -> float:
	return EditorInterface.get_editor_scale()


## An editor icon by name, such as [code]Camera3D[/code], or null.
func icon(icon_name: StringName) -> Texture2D:
	var current: Theme = theme()
	if current == null or not current.has_icon(icon_name, &"EditorIcons"):
		return null
	return current.get_icon(icon_name, &"EditorIcons")


## The root of the scene being edited, or null.
func edited_root() -> Node:
	return EditorInterface.get_edited_scene_root()


## The path of the scene being edited, or "" (none, or never saved).
func edited_scene_path() -> String:
	var root: Node = edited_root()
	return root.scene_file_path if root != null else ""


func open_scene(path: String) -> void:
	EditorInterface.open_scene_from_path(path)


## Switches the main screen: "2D", "3D", "Script" or "Game".
func show_main_screen(screen: String) -> void:
	EditorInterface.set_main_screen_editor(screen)


## What's selected in the Scene dock.
func selected_nodes() -> Array[Node]:
	return EditorInterface.get_selection().get_selected_nodes()


## Selects just [param node] and shows it in the Inspector.
func select_node(node: Node) -> void:
	var selection: EditorSelection = EditorInterface.get_selection()
	selection.clear()
	selection.add_node(node)
	EditorInterface.edit_node(node)


## Whether any open scene has changes not yet saved.
func has_unsaved_scenes() -> bool:
	return not EditorInterface.get_unsaved_scenes().is_empty()


## The open scenes with changes not yet saved ("" for one never saved).
func unsaved_scene_paths() -> PackedStringArray:
	return EditorInterface.get_unsaved_scenes()


func save_all_scenes() -> void:
	EditorInterface.save_all_scenes()


## Plays the scene at [param path], as F6 does for the open one.
func play_scene(path: String) -> void:
	EditorInterface.play_custom_scene(path)


func stop_playing() -> void:
	EditorInterface.stop_playing_scene()


## Whether a game is running or starting.
func is_playing() -> bool:
	return EditorInterface.is_playing_scene()


## Opens the script at [param path] at line [param line] (1 and up).
func edit_script_at(path: String, line: int) -> void:
	var script: Script = load(path) as Script
	if script != null:
		EditorInterface.edit_script(script, maxi(line, 1))
		EditorInterface.set_main_screen_editor("Script")


## Shows the resource at [param path] in the Inspector.
func edit_resource(path: String) -> void:
	var found: Resource = load(path)
	if found != null:
		EditorInterface.edit_resource(found)


## Shows the file at [param path] in the computer's file browser.
func show_file(path: String) -> void:
	OS.shell_show_in_file_manager(path)


## Whether the editor knows the shortcut [param path] ("editor/stop...").
func has_shortcut(path: String) -> bool:
	return EditorInterface.get_editor_settings().get_shortcut(path) != null


## The keys of the editor's shortcut [param path].
func shortcut_events(path: String) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	var shortcut: Shortcut = EditorInterface.get_editor_settings().get_shortcut(path)
	if shortcut != null:
		found.assign(shortcut.events)
	return found


## Changes an editor shortcut, for every project: only ever because the user
## pressed a button that says so.
func set_shortcut_events(path: String, events: Array[InputEvent]) -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	var shortcut: Shortcut = settings.get_shortcut(path)
	if shortcut == null:
		return
	# As Godot's own settings dialog does it: change the registered shortcut, which
	# keeps its default, so Godot saves the difference.
	shortcut.events = events
	settings.mark_setting_changed("shortcuts")


## The editor's own setting [param name], or null.
func editor_setting(name: String) -> Variant:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	return settings.get_setting(name) if settings.has_setting(name) else null


## The menu of the Game tab that holds "Embed Game on Next Play", or null.
func game_window_menu() -> PopupMenu:
	# Kept once found: looking for it walks the whole editor, and Play asks often.
	if is_instance_valid(_game_menu):
		return _game_menu
	for view: Node in EditorInterface.get_base_control().find_children("*", "GameView", true,
			false):
		for node: Node in view.find_children("*", "PopupMenu", true, false):
			var popup: PopupMenu = node as PopupMenu
			for index: int in popup.item_count:
				if popup.get_item_text(index).begins_with(GAME_EMBED_ITEM):
					_game_menu = popup
					return popup
	return null
