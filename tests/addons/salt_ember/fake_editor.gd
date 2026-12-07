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
## The changes made, so a test can undo and redo them.
var history: UndoRedo = UndoRedo.new()
## The 3D view: its camera (a test makes one) and size.
var camera: Camera3D = null
var size_of_view: Vector2 = Vector2(1280, 720)
## The view's overlay panel and Preview box, if a test gives them.
var panel: Control = null
var preview_tick: CheckBox = null
## Where a look into the open location comes down, or null.
var hit: Variant = null
## The nodes the last [method ground_hit] was told to look through.
var looked_through: Array[Node] = []
var cameras: Array[Camera3D] = []
var shown_files: Array[String] = []
var previews_asked: Array[String] = []
var added: Array[String] = []
var changed: Array[String] = []
var played: Array[String] = []
var shown_in_file_manager: Array[String] = []
var playing: bool = false
var stops: int = 0
var closes: int = 0
var scene_saves: int = 0
var unsaved_paths: PackedStringArray = PackedStringArray()
## Scenes that saving everything leaves unsaved.
var unsaveable_paths: PackedStringArray = PackedStringArray()
var shortcuts: Dictionary[String, Array] = {}
var settings: Dictionary[String, Variant] = {}
var game_menu: PopupMenu = null
var opened_scripts: Array[String] = []
var scripts_edited: Array[String] = []
var resources_edited: Array[String] = []
var text_files: Array[String] = []
var animations_shown: Array[StringName] = []
## Each [label, target, do method, undo method, args] put in the undo history.
var undoables: Array[Array] = []
var files_updated: Array[String] = []


func record_undoable(label: String, target: Object, do_method: StringName,
		undo_method: StringName, args: Array[String]) -> void:
	undoables.append([label, target, do_method, undo_method, args])


var rescans: int = 0


func rescan() -> void:
	rescans += 1


func file_changed(path: String) -> void:
	files_updated.append(path)


func unsaved_scene_paths() -> PackedStringArray:
	return unsaved_paths


func save_all_scenes() -> void:
	scene_saves += 1
	unsaved_paths = unsaveable_paths.duplicate()
	unsaved_scenes = not unsaveable_paths.is_empty()


func play_scene(path: String) -> void:
	played.append(path)
	playing = true


func close_editor() -> void:
	closes += 1


func stop_playing() -> void:
	stops += 1
	playing = false


func is_playing() -> bool:
	return playing


func edit_script_at(path: String, line: int) -> void:
	opened_scripts.append("%s:%d" % [path, line])


func show_in_file_manager(path: String) -> void:
	shown_in_file_manager.append(path)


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


func when_settled(then: Callable) -> void:
	then.call()


func show_main_screen(screen: String) -> void:
	screens.append(screen)


func selected_nodes() -> Array[Node]:
	var found: Array[Node] = []
	if selected != null:
		found.append(selected)
	return found


func select_node(node: Node) -> void:
	selected = node


func edit_script(path: String) -> bool:
	scripts_edited.append(path)
	return true


func edit_resource(path: String) -> bool:
	resources_edited.append(path)
	return true


func open_text_file(path: String) -> bool:
	text_files.append(path)
	return true


func show_animation(player: AnimationPlayer, move: StringName) -> void:
	animations_shown.append(move)
	if player.has_animation(move):
		player.assigned_animation = move
	selected = player


func has_unsaved_scenes() -> bool:
	return unsaved_scenes


func commit_scene(change: SceneChange) -> void:
	change.apply_to(_history())


func view_camera() -> Camera3D:
	return camera


func view_size() -> Vector2:
	return size_of_view


func view_panel() -> Control:
	return panel


func add_over_view(over: Control) -> bool:
	if panel == null:
		return false
	panel.add_child(over)
	return true


func preview_box() -> CheckBox:
	return preview_tick


func ground_hit(_from: Vector3, _direction: Vector3, through: Array[Node] = []) -> Variant:
	looked_through = through
	return hit


func view_cameras() -> Array[Camera3D]:
	return cameras


func view_hit(_from: Vector3, _to: Vector3) -> Variant:
	return hit


func add_node_undoably(label: String, parent: Node, node: Node, owner_root: Node,
		editable: bool) -> void:
	added.append(label)
	_history().create_action(label)
	history.add_do_method(parent.add_child.bind(node, true))
	history.add_do_property(node, &"owner", owner_root)
	if editable:
		history.add_do_method(owner_root.set_editable_instance.bind(node, true))
	history.add_do_reference(node)
	history.add_undo_method(parent.remove_child.bind(node))
	history.commit_action()


func set_undoably(label: String, _owner_root: Node, changes: Array[Array]) -> void:
	changed.append(label)
	_history().create_action(label)
	for change: Array in changes:
		var object: Object = change[0]
		var property: StringName = change[1]
		history.add_do_property(object, property, change[2])
		history.add_undo_property(object, property, object.get(property))
	history.commit_action()


func show_file(path: String) -> void:
	shown_files.append(path)


func preview(path: String, _done: Callable) -> void:
	previews_asked.append(path)


func commit(label: String, _context: Object, make: Callable, unmake: Callable) -> void:
	_history().create_action(label)
	history.add_do_method(make)
	history.add_undo_method(unmake)
	history.commit_action()


## Drops the changes. Their steps hold what made them, which holds this
## editor: a suite calls this after each test so that all of it goes.
func forget_history() -> void:
	if history != null:
		history.free()
		history = null


func _history() -> UndoRedo:
	if history == null:
		history = UndoRedo.new()
	return history


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and history != null:
		history.free()
