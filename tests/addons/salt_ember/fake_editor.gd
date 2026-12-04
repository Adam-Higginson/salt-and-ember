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


## The changes made through [method commit], so a test can undo and redo them.
var history: UndoRedo = null


func commit(label: String, _context: Object, make: Callable, unmake: Callable) -> void:
	if history == null:
		history = UndoRedo.new()
	history.create_action(label)
	history.add_do_method(make)
	history.add_undo_method(unmake)
	history.commit_action()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and history != null:
		history.free()
