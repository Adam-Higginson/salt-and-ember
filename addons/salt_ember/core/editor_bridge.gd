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


## Plays the scene at [param path], as the editor's Play Custom Scene does.
func play_scene(path: String) -> void:
	EditorInterface.play_custom_scene(path)


## Calls [param then] once Godot has finished changing scenes. Selecting or
## showing a move while it's still restoring the new scene's panels crashes it.
func when_settled(then: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.create_timer(0.3).timeout.connect(then)


## Closes Godot the way its close button does, so it asks about anything unsaved.
func close_editor() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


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


## Shows the script at [param path] in Godot's script editor.
func edit_script(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	EditorInterface.edit_script(load(path) as Script)
	EditorInterface.set_main_screen_editor("Script")
	return true


## Shows the resource at [param path] (a moment, a quest...) in the Inspector.
func edit_resource(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	EditorInterface.edit_resource(load(path))
	return true


## Opens the text file at [param path] in Notepad (elsewhere, in whatever opens
## it): Godot's script editor can't open a conversation from here.
func open_text_file(path: String) -> bool:
	var full: String = ProjectSettings.globalize_path(path)
	if OS.get_name() == "Windows":
		return OS.create_process("notepad.exe", PackedStringArray([full])) > 0
	return OS.shell_open(full) == OK


## Shows [param move] of [param player] in the Animation panel.
func show_animation(player: AnimationPlayer, move: StringName) -> void:
	# Which move is assigned isn't saved with the scene, so nothing is changed.
	if player.has_animation(move):
		player.assigned_animation = move
	select_node(player)


## Whether any open scene has changes not yet saved.
func has_unsaved_scenes() -> bool:
	return not EditorInterface.get_unsaved_scenes().is_empty()


## Does a change a panel makes, on the editor's undo history, so Ctrl+Z takes
## it back. [param context] says which history: the resource being edited.
func commit(label: String, context: Object, make: Callable, unmake: Callable) -> void:
	var history: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	history.create_action(label, UndoRedo.MERGE_DISABLE, context)
	history.add_do_method(self, &"_run_change", make)
	history.add_undo_method(self, &"_run_change", unmake)
	history.commit_action()


## The 3D views' cameras (the editor has up to four), first view first.
func view_cameras() -> Array[Camera3D]:
	var found: Array[Camera3D] = []
	for index: int in 4:
		var camera: Camera3D = EditorInterface.get_editor_viewport_3d(index).get_camera_3d()
		if camera != null:
			found.append(camera)
	return found


## Where a ray from [param from] to [param to] first meets something solid in
## the open location, or null.
func view_hit(from: Vector3, to: Vector3) -> Variant:
	var root: Node3D = edited_root() as Node3D
	if root == null:
		return null
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	return hit.get("position")


## Adds [param node] under [param parent], owned by [param root], as one step
## to undo. [param editable] keeps changes made inside it when it's an instance.
func add_node_undoably(label: String, parent: Node, node: Node, root: Node,
		editable: bool) -> void:
	var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	undo.create_action(label, UndoRedo.MERGE_DISABLE, root)
	undo.add_do_method(parent, &"add_child", node, true)
	undo.add_do_property(node, &"owner", root)
	if editable:
		undo.add_do_method(root, &"set_editable_instance", node, true)
	undo.add_do_reference(node)
	undo.add_undo_method(parent, &"remove_child", node)
	undo.commit_action()


## Makes every change ([code][object, property, value][/code]) as one step to
## undo.
func set_undoably(label: String, root: Node, changes: Array[Array]) -> void:
	var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	undo.create_action(label, UndoRedo.MERGE_DISABLE, root)
	for change: Array in changes:
		var object: Object = change[0]
		var property: StringName = change[1]
		undo.add_do_property(object, property, change[2])
		undo.add_undo_property(object, property, object.get(property))
	undo.commit_action()


## Adds something already done and on disk to Godot's undo history (not any
## scene's): undo calls [param undo_method] on [param target] with [param args],
## redo [param do_method] with them. Nothing is marked unsaved, or quitting
## would ask to save what is saved already.
func record_undoable(label: String, target: Object, do_method: StringName,
		undo_method: StringName, args: Array[String]) -> void:
	var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	undo.create_action(label, UndoRedo.MERGE_DISABLE, target, false, false)
	undo.add_do_method(target, do_method, args[0], args[1])
	undo.add_undo_method(target, undo_method, args[0], args[1])
	undo.commit_action(false)


## Tells Godot the file at [param path] was written or removed, so the
## FileSystem dock shows it as it is.
func file_changed(path: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(path)


## Shows the file at [param path] in the FileSystem dock.
func show_file(path: String) -> void:
	EditorInterface.get_file_system_dock().navigate_to_path(path)


## Godot's picture of the file at [param path], handed to [param done] when
## it's ready. Nothing arrives for a file Godot has no picture of.
func preview(path: String, done: Callable) -> void:
	EditorInterface.get_resource_previewer().queue_resource_preview(
			path, self, &"_on_preview", done)


func _on_preview(_path: String, picture: Texture2D, _small: Texture2D, done: Variant) -> void:
	var call: Callable = done
	if picture != null and call.is_valid():
		call.call(picture)


## The open scenes with changes not yet saved ("" for one never saved).
func unsaved_scene_paths() -> PackedStringArray:
	return EditorInterface.get_unsaved_scenes()


func save_all_scenes() -> void:
	EditorInterface.save_all_scenes()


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


## Shows the file at [param path], which may be outside the project, in the
## computer's file browser.
func show_in_file_manager(path: String) -> void:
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


func _run_change(change: Callable) -> void:
	change.call()
