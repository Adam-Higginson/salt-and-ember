@tool
class_name SeEditor
extends RefCounted
## The one place the workspace talks to [EditorInterface]. Everything else
## asks this, so tests can give it a stand-in and run outside the editor.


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


## Does a change a panel makes, on the editor's undo history, so Ctrl+Z takes
## it back. [param context] says which history: the resource being edited.
func commit(label: String, context: Object, make: Callable, unmake: Callable) -> void:
	var history: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	history.create_action(label, UndoRedo.MERGE_DISABLE, context)
	history.add_do_method(self, &"_run_change", make)
	history.add_undo_method(self, &"_run_change", unmake)
	history.commit_action()


## Sets a property of a node in the open scene, on that scene's undo history.
func set_node_value(label: String, node: Node, property: StringName, value: Variant) -> void:
	var history: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	history.create_action(label, UndoRedo.MERGE_DISABLE, node)
	history.add_do_property(node, property, value)
	history.add_undo_property(node, property, node.get(property))
	history.commit_action()


## Sets several properties of a node in the open scene as one change.
func set_node_values(label: String, node: Node, values: Dictionary[StringName, Variant]) -> void:
	var history: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	history.create_action(label, UndoRedo.MERGE_DISABLE, node)
	for property: StringName in values:
		history.add_do_property(node, property, values[property])
		history.add_undo_property(node, property, node.get(property))
	history.commit_action()


## Adds [param child] under [param parent] in the open scene, undoably.
func add_node(label: String, parent: Node, child: Node) -> void:
	var history: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	var root: Node = edited_root()
	history.create_action(label, UndoRedo.MERGE_DISABLE, parent)
	history.add_do_method(parent, &"add_child", child, true)
	history.add_do_method(child, &"set_owner", root)
	history.add_do_reference(child)
	history.add_undo_method(parent, &"remove_child", child)
	history.commit_action()


## Tells the editor a file was written, so the FileSystem dock shows it.
func file_made(path: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(path)


func _run_change(change: Callable) -> void:
	change.call()
