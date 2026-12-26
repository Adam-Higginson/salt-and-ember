extends Node3D
## The island cottage is shallower than the rooms. Each frame pairs with its own
## opening so walking across it gives the correct parallax on both sides.

const DOOR: PackedScene = preload("res://scenes/prototype/dressing/nells_front_door.tscn")
const Openings = preload("res://scripts/intro/cottage_openings.gd")
const WindDoor = preload("res://scripts/night/wind_door.gd")
const LOFT_SCALE: float = 0.85
const DOOR_AT: Vector3 = Vector3(-0.98, -0.35, 1.56)
const GLASS_AT: Vector3 = Vector3(1.27, 0.43, 1.59)
const DOOR_SIZE: Vector2 = Vector2(1.15, 2.1)
const RANGE: float = 18.0
## How far off the camera is when the door left open for you shuts, in metres.
const HELD_FROM: float = 10.5
## The stone steps outside the front door, going down: how far out each point is
## (z) and how high (y), in the room's space. Its last point is in the grass.
const STEPS_DOWN: Array[Vector2] = [Vector2(-3.5, 0.02), Vector2(-4.6, -0.02),
		Vector2(-4.85, -0.28), Vector2(-5.05, -0.3), Vector2(-5.25, -0.58),
		Vector2(-5.45, -0.7)]
## How far the steps reach from side to side, in the room's space (x).
const STEPS_FROM: float = 0.0
const STEPS_TO: float = 1.4
## A layer nothing else is on or looks for: a walker's look down sees every one.
const STEPS_LAYER: int = 1 << 31

var _display: Node3D
# Whether the door stands open for the player to follow their twin in.
var _held: bool = false
var _outer_leaf: Node3D
var _hinge: Tween
## The wind has the front door, or null.
var wind: WindDoor
var _doors: Array[PortalWindow] = []
var _preview_leaf: Node3D
var _pivot: Node3D
var _leaf_rest: Vector3
var _knock: Tween
var _oak: Material
var _warming: bool = false

@onready var _house: Node3D = $"../Island/Cottage3"
@onready var _room: Node3D = $"../NellsCottage"
@onready var _leaf: Node3D = $"../NellsCottage/ClosedDoor/Leaf"
@onready var _talk: Conversation = Conversation.find(self)


func _ready() -> void:
	# Match the stand-in walls to the fitted stone shell in art-free builds.
	var model: Node3D = (_house.get_node(^"Model") as ThirdPartyModel).model
	var kitchen: PortalWindow = _room.get_node(^"Window") as PortalWindow
	var cuts: Array[AABB] = [
		_opening(DOOR_AT, DOOR_SIZE),
		_opening(GLASS_AT, kitchen.size),
	]
	var cutter: Openings = Openings.new()
	if model:
		for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
			cutter.fit(mesh as MeshInstance3D, _house, cuts)
		cutter.fit(_house.get_node(^"Joinery").get_child(0) as MeshInstance3D, _house, cuts)
	else:
		var body: MeshInstance3D = _house.get_node(^"Body") as MeshInstance3D
		body.scale.z = 0.78
		body.position.z = -0.25
		cutter.fit(body, _house, cuts)
		(_house.get_node(^"WindowUpper") as Node3D).hide()
		(_house.get_node(^"WindowLower") as Node3D).hide()
	_oak = (_leaf.get_node(^"Plank1") as MeshInstance3D).material_override
	# The joinery also seals a hole in the stone gable. Keep its boards and cap
	# the single old casement with one common head, centre post and sill.
	(_house.get_node(^"Joinery/Glass") as Node3D).hide()
	_rail(_house, Vector3(0.11, 3.03, 1.94), Vector3(0.47, 1.05, 0.40))
	_rail(_house, Vector3(0.11, 3.56, 1.96), Vector3(2.41, 0.15, 0.45))
	_rail(_house, Vector3(0.11, 3.70, 1.89), Vector3(2.19, 0.16, 0.35))
	_rail(_house, Vector3(0.11, 2.50, 1.96), Vector3(2.45, 0.15, 0.47))
	_window($Window as Marker3D, kitchen, GLASS_AT, 1.0)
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


func _process(delta: float) -> void:
	if wind != null:
		wind.advance(delta)
		_pivot.rotation.y = wind.angle
		_preview_leaf.rotation.y = wind.angle
	var eye: Camera3D = get_viewport().get_camera_3d()
	# Walk off instead, and it shuts before the view through it stops being drawn.
	if _held and eye and eye.global_position.distance_to(
			($Window as Node3D).global_position) > HELD_FROM:
		_held = false
		_swing(false)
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


# Stop short of the flowers on the outside. The frame overlaps the cut edge.
func _opening(at: Vector3, extent: Vector2) -> AABB:
	return AABB(Vector3(at.x - extent.x / 2, at.y - extent.y / 2, 1.25),
			Vector3(extent.x, extent.y, 0.58))


func _window(mark: Marker3D, inside: PortalWindow, at: Vector3,
		factor: float = LOFT_SCALE) -> void:
	mark.global_position = _house.to_global(at)
	# Build both directions together. Export drops overrides on the windows
	# nested inside the upstairs scene, leaving cameras at the world origin.
	inside.outside = mark
	inside.house_walls = [_house]
	inside.blocker = _room.get_node(^"Room/CeilingShape") as CollisionShape3D
	inside.layers = 1 << (PortalWindow.HOUSE_LAYER - 1)
	var target: Node3D = Node3D.new()
	inside.add_child(target)
	target.rotation.y = PI
	var extent: Vector2 = inside.size * factor
	var pane: PortalWindow = _pane(mark, target, extent)
	pane.rotation.y = PI
	var depth: float = 0.18 * factor if factor < 1.0 else 0.43
	for side: int in [-1, 1]:
		_rail(pane, Vector3(side * extent.x / 2, 0, 0),
				Vector3(0.11 * factor, extent.y, depth))
		_rail(pane, Vector3(0, side * extent.y / 2, 0),
				Vector3(extent.x + 0.24 * factor, 0.12 * factor, depth + 0.03))
	_rail(pane, Vector3.ZERO, Vector3(0.045 * factor, extent.y, 0.075))
	_rail(pane, Vector3.ZERO, Vector3(extent.x, 0.045 * factor, 0.075))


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
	step.position = DOOR_AT
	var entry: Node3D = Node3D.new()
	_room.add_child(entry)
	entry.position = Vector3(0.7, 1.025, -4.04)
	var inward: Node3D = Node3D.new()
	entry.add_child(inward)
	inward.rotation.y = PI
	var outward: Node3D = Node3D.new()
	step.add_child(outward)
	outward.rotation.y = PI
	var extent: Vector2 = DOOR_SIZE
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
	_leaf_rest = _leaf.position
	# The swinging outside face is drawn on the room side of the portal.
	# A leaf swinging in island space would disappear into the solid stone model.
	_preview_leaf = DOOR.instantiate() as Node3D
	add_child(_preview_leaf)
	_preview_leaf.hide()
	_preview_leaf.global_position = _room.to_global(Vector3(1.275, -0.025, -3.89))
	_preview_leaf.scale.x = -1.15
	for part: Node in _preview_leaf.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).visibility_range_end = 40
	for side: int in [-1, 1]:
		_rail(step, Vector3(side * 0.615, 0, 0), Vector3(0.12, 2.2, 0.49))
	_rail(step, Vector3(0, 1.085, 0), Vector3(1.35, 0.12, 0.49))
	_rail(step, Vector3(0, -1.04, 0.05), Vector3(1.27, 0.105, 0.51))
	_steps_underfoot()


# The stone steps are part of the house's model, with the ground well below
# them. This is what someone walking out stands on. On a layer of its own,
# only a walker's look for footing finds it, and the player and camera don't.
func _steps_underfoot() -> void:
	var faces: PackedVector3Array = PackedVector3Array()
	for i: int in STEPS_DOWN.size() - 1:
		var near: Vector2 = STEPS_DOWN[i]
		var far: Vector2 = STEPS_DOWN[i + 1]
		var corners: Array[Vector3] = []
		for corner: Vector3 in [Vector3(STEPS_FROM, near.y, near.x),
				Vector3(STEPS_TO, near.y, near.x), Vector3(STEPS_TO, far.y, far.x),
				Vector3(STEPS_FROM, far.y, far.x)]:
			corners.append(outdoors(_room.to_global(corner)))
		faces.append_array([corners[0], corners[1], corners[2],
				corners[0], corners[2], corners[3]])
	var slope: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	slope.backface_collision = true
	slope.set_faces(faces)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = slope
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StepsUnderfoot"
	body.collision_layer = STEPS_LAYER
	body.collision_mask = 0
	body.top_level = true
	body.add_to_group(GroundWalker.WALKABLE)
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D.IDENTITY


func _started(tree: StringName) -> void:
	if tree in [&"into_nells", &"out_of_nells"]:
		_swing(true)


func _cue(command: StringName, args: PackedStringArray) -> void:
	if command == &"walk" and args.has("nells_threshold"):
		_swing(true)


func _ended(tree: StringName) -> void:
	# After nells_door it stays open: your twin has just gone in, and you follow.
	if tree == &"nells_door":
		_held = true
	if tree in [&"into_nells", &"out_of_nells"]:
		_held = false
		_swing(false)


## The same interior hinge and island view when someone else comes in.
func swing_door(open: bool) -> void:
	_swing(open)


## Holds the front door at [param angle] radians open, for someone pulling it by hand.
func drag_door(angle: float) -> void:
	if wind == null and not _doors[0].visible:
		_swing(true)
	if _hinge:
		_hinge.kill()
	_pivot.rotation.y = angle
	_preview_leaf.rotation.y = angle


## The iron ring on the room side of the front door.
func door_ring() -> Node3D:
	return _pivot.find_child("Ring", true, false) as Node3D


## Where a place in the room, or just past its front door, really is on the
## island. The two doorways are one opening, seen from either side.
func outdoors(at: Vector3) -> Vector3:
	var pane: PortalWindow = _doors[1]
	return pane.outside.global_transform * (pane.global_transform.affine_inverse() * at)


## The other way: where a spot on the island by the front door falls in the house.
func indoors(at: Vector3) -> Vector3:
	var pane: PortalWindow = _doors[1]
	return pane.global_transform * (pane.outside.global_transform.affine_inverse() * at)


## The kitchen window as it is on the island, its -Z facing out to sea.
func outdoor_window() -> Transform3D:
	return ($Window as Node3D).global_transform.orthonormalized()


## Lets the wind have the door, from wherever it stands. It keeps it until the
## door is next opened or shut.
func blow_open() -> WindDoor:
	var from: float = _pivot.rotation.y
	_swing(true)
	_hinge.kill()
	_pivot.rotation.y = from
	_preview_leaf.rotation.y = from
	wind = WindDoor.new(from)
	return wind


## Somebody outside tries the latch: the leaf knocks against its frame.
func lift_latch() -> void:
	if _knock:
		_knock.kill()
	_knock = create_tween()
	_knock.tween_property(_leaf, "position", _leaf_rest + Vector3.BACK * 0.018, 0.07)
	_knock.tween_property(_leaf, "position", _leaf_rest, 0.05)
	_knock.tween_interval(0.12)
	_knock.tween_property(_leaf, "position", _leaf_rest + Vector3.BACK * 0.011, 0.06)
	_knock.tween_property(_leaf, "position", _leaf_rest, 0.06)


func _swing(open: bool) -> void:
	wind = null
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
	wind = null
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
