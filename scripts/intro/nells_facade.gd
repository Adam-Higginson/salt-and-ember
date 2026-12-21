extends Node3D
## The island cottage is shallower than the rooms. Each frame pairs with its own
## opening so walking across it gives the correct parallax on both sides.

const DOOR: PackedScene = preload("res://scenes/prototype/dressing/nells_front_door.tscn")
const RANGE: float = 18.0

var _display: Node3D
var _outer_leaf: Node3D
var _hinge: Tween
var _doors: Array[PortalWindow] = []
var _preview_leaf: Node3D
var _pivot: Node3D
var _oak: Material
var _warming: bool = false

@onready var _house: Node3D = $"../Island/Cottage3"
@onready var _room: Node3D = $"../NellsCottage"
@onready var _leaf: Node3D = $"../NellsCottage/ClosedDoor/Leaf"
@onready var _talk: Conversation = Conversation.find(self)


func _ready() -> void:
	# Match the stand-in walls to the fitted stone shell in art-free builds.
	if not (_house.get_node(^"Model") as ThirdPartyModel).model:
		var body: MeshInstance3D = _house.get_node(^"Body") as MeshInstance3D
		body.scale.z = 0.78
		body.position.z = -0.25
		(_house.get_node(^"WindowUpper") as Node3D).hide()
		(_house.get_node(^"WindowLower") as Node3D).hide()
	_oak = (_leaf.get_node(^"Plank1") as MeshInstance3D).material_override
	# The joinery also seals a hole in the stone gable. Keep its boards and cap
	# the single old casement with one common head, centre post and sill.
	(_house.get_node(^"Joinery/Glass") as Node3D).hide()
	_rail(_house, Vector3(0.11, 3.06, 2.01), Vector3(0.32, 1.29, 0.32))
	_rail(_house, Vector3(0.11, 3.67, 2.01), Vector3(2.61, 0.17, 0.34))
	_rail(_house, Vector3(0.11, 2.43, 2.01), Vector3(2.65, 0.17, 0.36))
	_window($Window as Marker3D, _room.get_node(^"Window") as PortalWindow,
			Vector3(1.27, 0.43, 1.82))
	var loft: Node = _room.get_node(^"Upstairs/Windows")
	_window($FrontWindow0 as Marker3D, loft.get_node(^"FrontWindow0") as PortalWindow,
			Vector3(0.78, 3.01, 2.05))
	_window($FrontWindow1 as Marker3D, loft.get_node(^"FrontWindow1") as PortalWindow,
			Vector3(-0.56, 3.01, 2.05))
	_window($RearWindow0 as Marker3D, loft.get_node(^"RearWindow0") as PortalWindow,
			Vector3(0.84, 3, -2.27))
	_window($RearWindow1 as Marker3D, loft.get_node(^"RearWindow1") as PortalWindow,
			Vector3(-0.65, 3, -2.27))
	_doors_setup()
	_room.visibility_changed.connect(_closed)
	_talk.started.connect(_started)
	_talk.ended.connect(_ended)
	_talk.set_aside.connect(_ended)
	_talk.cue.connect(_cue)


func _process(_delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	var near_house: bool = eye and not _room.visible and (
			eye.global_position.distance_to(_house.global_position) < RANGE)
	if near_house and not _display:
		_display = Node3D.new()
		add_child(_display)
		_preview(_room)
	if _display:
		_display.visible = near_house
	# Keep the solid leaf in front until the portal has rendered its first frame.
	if _warming and (_doors[0].drawing() or _doors[1].drawing()):
		_warming = false
		_outer_leaf.hide()
		(_room.get_node(^"ClosedDoor/Backing") as Node3D).hide()


# Share the room's meshes and lamps without running its gameplay twice.
# Limit their draw distance so the island camera never sees the elevated set.
func _preview(node: Node) -> void:
	if node is PortalWindow or node == _pivot or node.name == &"ClosedDoor":
		return
	if node is Node3D and node != _room and not (node as Node3D).visible:
		return
	if node is MeshInstance3D:
		var source: MeshInstance3D = node as MeshInstance3D
		if source.mesh:
			var copy: MeshInstance3D = MeshInstance3D.new()
			copy.mesh = source.mesh
			copy.material_override = source.material_override
			for index: int in source.get_surface_override_material_count():
				copy.set_surface_override_material(index,
						source.get_surface_override_material(index))
			copy.visibility_range_end = 40.0
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_display.add_child(copy)
			copy.global_transform = source.global_transform
	elif node is Light3D:
		var light: Light3D = node.duplicate(0) as Light3D
		_display.add_child(light)
		light.global_transform = (node as Light3D).global_transform
	for child: Node in node.get_children():
		_preview(child)


func _window(mark: Marker3D, inside: PortalWindow, at: Vector3) -> void:
	mark.global_position = _house.to_global(at)
	inside.layers = 1 << (PortalWindow.HOUSE_LAYER - 1)
	var target: Node3D = Node3D.new()
	inside.add_child(target)
	target.rotation.y = PI
	var pane: PortalWindow = _pane(mark, target, inside.size)
	pane.rotation.y = PI
	var half: Vector2 = inside.size * 0.5
	for side: int in [-1, 1]:
		_rail(pane, Vector3(side * half.x, 0, 0), Vector3(0.11, inside.size.y, 0.18))
		_rail(pane, Vector3(0, side * half.y, 0), Vector3(inside.size.x + 0.24, 0.12, 0.21))
	_rail(pane, Vector3.ZERO, Vector3(0.045, inside.size.y, 0.075))
	_rail(pane, Vector3.ZERO, Vector3(inside.size.x, 0.045, 0.075))


func _rail(frame: Node3D, at: Vector3, extent: Vector3) -> void:
	var rail: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = extent
	rail.mesh = box
	rail.material_override = _oak
	frame.add_child(rail)
	rail.position = at


func _pane(frame: Node3D, target: Node3D, extent: Vector2,
		doorway: bool = false) -> PortalWindow:
	var pane: PortalWindow = PortalWindow.new()
	pane.name = "ViewInside" if not doorway else "DoorView"
	pane.size = extent
	if not _room.is_ancestor_of(frame):
		pane.view_depth = 12.0
	pane.outside = target
	if doorway:
		pane.glass_shader = preload("res://assets/placeholder/materials/portal_door.gdshader")
	pane.resolution = 0.65
	pane.max_distance = RANGE - 4.0
	pane.layers = 1 << (PortalWindow.HOUSE_LAYER - 1)
	frame.add_child(pane)
	return pane


func _doors_setup() -> void:
	var step: Node3D = Node3D.new()
	_house.add_child(step)
	step.position = Vector3(-0.98, -0.35, 1.82)
	var entry: Node3D = Node3D.new()
	_room.add_child(entry)
	entry.position = Vector3(0.7, 1.025, -4.04)
	var inward: Node3D = Node3D.new()
	entry.add_child(inward)
	inward.rotation.y = PI
	var outward: Node3D = Node3D.new()
	step.add_child(outward)
	outward.rotation.y = PI
	var extent: Vector2 = Vector2(1.15, 2.1)
	_doors.append(_pane(step, inward, extent, true))
	var exit: PortalWindow = _pane(entry, outward, extent, true)
	exit.house_walls.append(_house)
	_doors.append(exit)
	for pane: PortalWindow in _doors:
		pane.hide()
	_outer_leaf = DOOR.instantiate() as Node3D
	step.add_child(_outer_leaf)
	_outer_leaf.position = Vector3(-0.575, -1.05, 0.02)
	_outer_leaf.scale = Vector3(1.15, 1, -1)
	_pivot = Node3D.new()
	_room.add_child(_pivot)
	_pivot.position = _leaf.position
	_leaf.reparent(_pivot)
	# The swinging outside face is drawn on the room side of the portal.
	# A leaf swinging in island space would disappear into the solid stone model.
	_preview_leaf = DOOR.instantiate() as Node3D
	add_child(_preview_leaf)
	_preview_leaf.hide()
	_preview_leaf.global_position = _room.to_global(Vector3(1.275, -0.025, -3.89))
	_preview_leaf.scale.x = -1.15
	for part: Node in _preview_leaf.get_children():
		if part is GeometryInstance3D:
			(part as GeometryInstance3D).visibility_range_end = 40
	for side: int in [-1, 1]:
		_rail(step, Vector3(side * 0.615, 0, 0), Vector3(0.12, 2.2, 0.18))
	_rail(step, Vector3(0, 1.085, 0), Vector3(1.35, 0.12, 0.18))


func _started(tree: StringName) -> void:
	if tree in [&"into_nells", &"out_of_nells"]:
		_swing(true)


func _cue(command: StringName, args: PackedStringArray) -> void:
	if command == &"walk" and args.has("nells_door"):
		_swing(true)


func _ended(tree: StringName) -> void:
	if tree in [&"into_nells", &"out_of_nells", &"nells_door"]:
		_swing(false)


func _swing(open: bool) -> void:
	if _hinge:
		_hinge.kill()
	_warming = open
	if open:
		_preview_leaf.visible = not _room.visible
		_doors[0].show()
		_doors[1].show()
	_hinge = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_hinge.tween_property(_preview_leaf, ^"rotation:y", 1.45 if open else 0.0, 0.45)
	_hinge.tween_property(_pivot, ^"rotation:y", 1.45 if open else 0.0, 0.45)
	if not open:
		_hinge.chain().tween_callback(_closed)


func _closed() -> void:
	if _hinge and _hinge.is_running():
		_hinge.kill()
	_warming = false
	_pivot.rotation.y = 0.0
	_preview_leaf.rotation.y = 0.0
	_preview_leaf.hide()
	_outer_leaf.show()
	for pane: PortalWindow in _doors:
		pane.hide()
	(_room.get_node(^"ClosedDoor/Backing") as Node3D).show()
