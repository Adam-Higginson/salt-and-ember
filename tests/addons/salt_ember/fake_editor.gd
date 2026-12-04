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
## The undo history [method commit] performs on.
var history: UndoRedo = UndoRedo.new()
## The 3D view: its camera (a test makes one) and size.
var camera: Camera3D = null
var size_of_view: Vector2 = Vector2(1280, 720)
## The view's overlay panel and Preview box, if a test gives them.
var panel: Control = null
var preview: CheckBox = null
## Where a look into the open location comes down, or null.
var hit: Variant = null
## The nodes the last [method ground_hit] was told to look through.
var looked_through: Array[Node] = []
## The animations opened, as "player:animation".
var animations: Array[String] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		history.free()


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


func commit(change: SceneChange) -> void:
	change.apply_to(history)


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
	return preview


func ground_hit(_from: Vector3, _direction: Vector3, through: Array[Node] = []) -> Variant:
	looked_through = through
	return hit


func open_animation(player: AnimationPlayer, animation: StringName) -> void:
	animations.append("%s:%s" % [player.name, animation])
	selected = player
