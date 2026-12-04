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
## The files the workspace said it had written.
var made_files: Array[String] = []


func commit(label: String, _context: Object, make: Callable, unmake: Callable) -> void:
	_history().create_action(label)
	history.add_do_method(make)
	history.add_undo_method(unmake)
	history.commit_action()


func set_node_value(label: String, node: Node, property: StringName, value: Variant) -> void:
	_history().create_action(label)
	history.add_do_property(node, property, value)
	history.add_undo_property(node, property, node.get(property))
	history.commit_action()


func set_node_values(label: String, node: Node, values: Dictionary[StringName, Variant]) -> void:
	_history().create_action(label)
	for property: StringName in values:
		history.add_do_property(node, property, values[property])
		history.add_undo_property(node, property, node.get(property))
	history.commit_action()


func add_node(label: String, parent: Node, child: Node) -> void:
	_history().create_action(label)
	history.add_do_method(parent.add_child.bind(child, true))
	history.add_do_method(child.set_owner.bind(root))
	history.add_do_reference(child)
	history.add_undo_method(parent.remove_child.bind(child))
	history.commit_action()


func file_made(path: String) -> void:
	made_files.append(path)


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
