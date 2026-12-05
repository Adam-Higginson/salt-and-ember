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


## Plays the scene at [param path], as the editor's Play Custom Scene does.
func play_scene(path: String) -> void:
	EditorInterface.play_custom_scene(path)


## Calls [param then] once Godot has finished changing scenes. Selecting or
## showing a move while it's still restoring the new scene's panels crashes it.
func when_settled(then: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.create_timer(0.3).timeout.connect(then)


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
