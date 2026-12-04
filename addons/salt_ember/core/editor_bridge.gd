@tool
class_name SeEditor
extends RefCounted
## The one place the workspace talks to [EditorInterface]. Everything else
## asks this, so tests can give it a stand-in and run outside the editor.

## The least a surface's normal points up to be something to stand on.
const FLOOR_NORMAL: float = 0.7
## How far back from a wall [method ground_hit] looks down, metres.
const STEP_BACK: float = 0.4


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


## Performs [param change] on the open scene as one step of Godot's own undo,
## so Ctrl+Z, the unsaved mark and Save work as for anything done by hand.
func commit(change: SceneChange) -> void:
	var undo: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	undo.create_action(change.title, UndoRedo.MERGE_DISABLE, edited_root())
	for step: SceneChange.Step in change.does:
		match step.kind:
			SceneChange.Step.Kind.PROPERTY:
				undo.add_do_property(step.object, step.name, step.args[0])
			SceneChange.Step.Kind.METHOD:
				undo.callv(&"add_do_method", [step.object, step.name] + step.args)
			SceneChange.Step.Kind.REFERENCE:
				undo.add_do_reference(step.object)
	for step: SceneChange.Step in change.undoes:
		match step.kind:
			SceneChange.Step.Kind.PROPERTY:
				undo.add_undo_property(step.object, step.name, step.args[0])
			SceneChange.Step.Kind.METHOD:
				undo.callv(&"add_undo_method", [step.object, step.name] + step.args)
			SceneChange.Step.Kind.REFERENCE:
				undo.add_undo_reference(step.object)
	undo.commit_action()


## The camera of the first 3D view: what you're looking from. Null if none.
func view_camera() -> Camera3D:
	return EditorInterface.get_editor_viewport_3d(0).get_camera_3d()


## The first 3D view's size.
func view_size() -> Vector2:
	return Vector2(EditorInterface.get_editor_viewport_3d(0).size)


## The control the first 3D view is drawn in, for something drawn over it. Null
## if the editor isn't laid out as expected.
func view_panel() -> Control:
	var container: Node = EditorInterface.get_editor_viewport_3d(0).get_parent()
	return container.get_parent() as Control if container != null else null


## Draws [param over] on the first 3D view, under Godot's own buttons on it.
## False if there's no view to put it on.
func add_over_view(over: Control) -> bool:
	var panel: Control = view_panel()
	if panel == null:
		return false
	# The buttons (Perspective, Preview) sit in a plain control over the
	# picture: first in that, [param over] is drawn above the picture only.
	var holder: Node = preview_box()
	while holder != null and holder.get_parent() != panel:
		holder = holder.get_parent()
	if holder != null and holder.get_class() == "Control":
		holder.add_child(over)
		holder.move_child(over, 0)
	else:
		panel.add_child(over)
	return true


## The view's own "Preview" tick box, shown while a camera is selected: looking
## through it is ticking this. Null if it can't be found (Godot's insides, so a
## new version may move it).
func preview_box() -> CheckBox:
	var panel: Control = view_panel()
	if panel == null:
		return null
	for node: Node in panel.find_children("*", "CheckBox", true, false):
		var box: CheckBox = node as CheckBox
		if box.text == "Preview":
			return box
	return null


## Where someone could stand along a line from [param from] towards [param
## direction] in the open location, or null: the first solid thing it meets, or
## the ground below it if that is a wall or a side. The bodies of [param
## through] (people) are looked through.
func ground_hit(from: Vector3, direction: Vector3, through: Array[Node] = []) -> Variant:
	var root: Node3D = edited_root() as Node3D
	if root == null:
		return null
	var skip: Array[RID] = []
	for node: Node in through:
		var inside: Array[Node] = node.find_children("*", "CollisionObject3D", true, false)
		inside.append(node)
		for body: Node in inside:
			if body is CollisionObject3D:
				skip.append((body as CollisionObject3D).get_rid())
	var along: Vector3 = direction.normalized()
	var met: Dictionary = _ray(root, from, from + along * 100.0, skip)
	if met.is_empty():
		return null
	var normal: Vector3 = met["normal"]
	if normal.y >= FLOOR_NORMAL:
		return met["position"]
	# Step back towards the viewer, clear of the side, and look down.
	var at: Vector3 = met["position"]
	var above: Vector3 = at - along * STEP_BACK
	return _ray(root, above, above + Vector3.DOWN * 100.0, skip).get("position")


## Opens [param animation] of [param player] in the Animation panel.
func open_animation(player: AnimationPlayer, animation: StringName) -> void:
	player.assigned_animation = animation
	select_node(player)


# What the segment from [param from] to [param to] meets first, as
# [method PhysicsDirectSpaceState3D.intersect_ray] says it.
static func _ray(root: Node3D, from: Vector3, to: Vector3, skip: Array[RID]) -> Dictionary:
	return root.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, skip))
