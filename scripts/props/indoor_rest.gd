class_name IndoorRest
extends Node
## Lets the island rest while you're inside a house that's built out of sight.
##
## Indoors, almost nobody outside can be seen, but every islander's body, face
## and hair is still animated each frame, and that costs more than drawing the
## whole house. While the camera is in the room this stops what is only drawn:
## people's bodies and the birds, leaves and lights listed in [member outdoors].
## Anything seen through a window goes on moving, and everything wakes the moment
## the camera leaves the room.
##
## Only the drawing rests. A person's routine, their walk and their place in the
## story carry on, so they are where they should be when you come out. Anything
## with a sound or a collision in it is never stopped: only the parts beside it.
##
## [member scenery] names kinds of thing to rest wherever they stand: ships, lamp
## flicker, sea life and the like (#1060). Those are only rested while you have the
## controls, so nothing a cutscene moves is held still. A thing that goes somewhere as
## time passes has `catch_up(seconds)`, and is told how long it was stopped when it
## wakes, so it is where it would have been.
##
## It also stops things that swing or sparkle in the room from casting shadows,
## since each one would make every lamp near it redraw its shadow every frame.

const GROUP: StringName = &"indoor_rest"

## The fewest things to look at each frame, so checking stays cheap; with more of them,
## enough that each is looked at again within [constant FRAMES_PER_ROUND].
const LOOKS_PER_FRAME: int = 4
const FRAMES_PER_ROUND: int = 12

## The house, hidden until you go in.
@export var room: Node3D
## The inside of the house, in the room's own space.
@export var bounds: AABB = AABB(Vector3(-5, -1, -5), Vector3(10, 10, 12))
## Scenery to rest as well as the people: birds, leaves, moths.
@export var outdoors: Array[Node3D] = []
## Kinds of scenery to rest wherever in the world (this node's parent) they stand.
@export var scenery: Array[Script] = []

var _units: Array[Node3D] = []
var _windows: Array[PortalWindow] = []
var _next: int = 0
## How many windows were being looked through last frame.
var _eyes_open: int = 0
## How each resting thing ran before, by instance id, to put back.
var _resting: Dictionary[int, ProcessMode] = {}
## When each of those stopped, on [member _clock].
var _since: Dictionary[int, float] = {}
var _clock: float = 0.0
## What in each resting thing has to be moved on as time passes, by instance id.
var _movers: Dictionary[int, Array] = {}
## The units found by their [member scenery] script, by instance id.
var _found: Dictionary[int, bool] = {}
## What each resting one of those draws, listed when first looked at in its rest: going
## through them all each time cost much of what resting them saved. Awake, a thing may
## gain parts (a splash, a wake), so it is listed afresh.
var _drawn: Dictionary[int, Array] = {}


func _ready() -> void:
	add_to_group(GROUP)
	# After the windows, so they know whether they're being looked through.
	process_priority = 1001
	if room != null:
		_still_the_shadows(room)


func _exit_tree() -> void:
	wake_all()


func _process(delta: float) -> void:
	_clock += delta
	if not indoors():
		if not _units.is_empty():
			wake_all()
		return
	if _units.is_empty():
		_gather()
	var eyes: Array[Camera3D] = []
	for window: PortalWindow in _windows:
		if is_instance_valid(window) and window.drawing():
			eyes.append(window.view_camera())
	# Somebody brought into the house is up and about at once.
	for unit: Node3D in _units:
		if is_instance_valid(unit) and is_resting(unit) and not may_rest(unit):
			_wake(unit)
	# A window just come into view shows nobody frozen: look at everything now.
	var looks: int = maxi(LOOKS_PER_FRAME, ceili(_units.size() / float(FRAMES_PER_ROUND)))
	if eyes.size() > _eyes_open:
		looks = _units.size()
	_eyes_open = eyes.size()
	for look: int in mini(looks, _units.size()):
		_next = (_next + 1) % _units.size()
		if not is_instance_valid(_units[_next]):
			continue
		var unit: Node3D = _units[_next]
		# Where it has got to by now, or it could never drift into a window's view.
		_catch_up(unit)
		if may_rest(unit) and not seen_from(unit, eyes):
			_rest(unit)
		else:
			_wake(unit)


## Whether the camera is in any house with one of these, which sees to people while it is.
static func is_anyone_indoors(tree: SceneTree) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		if (node as IndoorRest).indoors():
			return true
	return false


## Whether the camera is in the house.
func indoors() -> bool:
	if room == null or not room.is_visible_in_tree():
		return false
	var eye: Camera3D = get_viewport().get_camera_3d()
	return eye != null and bounds.has_point(room.to_local(eye.global_position))


func is_resting(unit: Node3D) -> bool:
	return _resting.has(unit.get_instance_id())


## Everything that can rest, found when you came in: empty outdoors.
func units() -> Array[Node3D]:
	return _units


func wake_all() -> void:
	for unit: Node3D in _units:
		if is_instance_valid(unit):
			_wake(unit)
	_resting.clear()
	_since.clear()
	_movers.clear()
	_found.clear()
	_drawn.clear()
	_units.clear()
	_windows.clear()
	_eyes_open = 0


## Somebody in the house, or being directed by a cutscene, stays awake, and so does the
## [member scenery] found in the world whenever you don't have the controls.
func may_rest(unit: Node3D) -> bool:
	if _found.has(unit.get_instance_id()) and _held():
		return false
	var person: Crewmate = unit.get_parent() as Crewmate
	if person != null and person.directed:
		return false
	return not bounds.has_point(room.to_local(unit.global_position))


## Whether any of what [param unit] draws is in view of one of [param eyes].
func seen_from(unit: Node3D, eyes: Array[Camera3D]) -> bool:
	if eyes.is_empty() or not unit.is_visible_in_tree():
		return false
	var drawn: Array = _drawn.get(unit.get_instance_id(), [])
	if drawn.is_empty():
		drawn = unit.find_children("*", "VisualInstance3D", true, false)
		drawn.append(unit)
		if _found.has(unit.get_instance_id()) and is_resting(unit):
			_drawn[unit.get_instance_id()] = drawn
	for eye: Camera3D in eyes:
		var planes: Array[Plane] = eye.get_frustum()
		for i: int in drawn.size():
			if not is_instance_valid(drawn[i]):
				continue
			var node: Node = drawn[i]
			var shape: VisualInstance3D = node as VisualInstance3D
			if shape != null and shape.is_visible_in_tree() \
					and _in_view(shape.global_transform * shape.get_aabb(), planes):
				return true
	return false


func _gather() -> void:
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		if node is PortalWindow:
			_windows.append(node as PortalWindow)
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		if node is Crewmate:
			_add(node.get_node_or_null(^"Model") as Node3D)
	for listed: Node3D in outdoors:
		_add(listed)
	if scenery.is_empty():
		return
	for node: Node in get_parent().find_children("*", "Node3D", true, false):
		var script: Script = node.get_script()
		if script == null or script not in scenery:
			continue
		var had: int = _units.size()
		_add(node as Node3D)
		for i: int in range(had, _units.size()):
			_found[_units[i].get_instance_id()] = true


# Whether a cutscene, a talk or the like has the controls.
func _held() -> bool:
	var player: Node = get_tree().get_first_node_in_group(Player3D.GROUP)
	return player != null and not (player as Player3D).controls_enabled


# A thing that makes a sound or can be bumped into goes on: look inside it instead.
func _add(node: Node3D) -> void:
	if node == null or node is Crewmate or node in _units:
		return
	if not _must_go_on(node):
		_units.append(node)
		return
	for child: Node in node.get_children():
		_add(child as Node3D)


func _must_go_on(node: Node) -> bool:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is CollisionObject3D:
		return true
	for child: Node in node.get_children():
		if _must_go_on(child):
			return true
	return false


func _rest(unit: Node3D) -> void:
	if is_resting(unit) or unit.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_resting[unit.get_instance_id()] = unit.process_mode
	unit.process_mode = Node.PROCESS_MODE_DISABLED
	_since[unit.get_instance_id()] = _clock
	var movers: Array[Node] = unit.find_children("*", "Node3D", true, false)
	movers.append(unit)
	_movers[unit.get_instance_id()] = movers.filter(
			func(node: Node) -> bool: return node.has_method(&"catch_up"))


func _wake(unit: Node3D) -> void:
	if not is_resting(unit):
		return
	_catch_up(unit)
	# Something else may have set it going again since.
	if unit.process_mode == Node.PROCESS_MODE_DISABLED:
		unit.process_mode = _resting[unit.get_instance_id()]
	_resting.erase(unit.get_instance_id())
	_since.erase(unit.get_instance_id())
	_drawn.erase(unit.get_instance_id())


# Moves on whatever in a resting [param unit] goes somewhere as time passes.
func _catch_up(unit: Node3D) -> void:
	var id: int = unit.get_instance_id()
	if not _since.has(id):
		return
	var seconds: float = _clock - _since[id]
	_since[id] = _clock
	for node: Node in _movers[id]:
		if is_instance_valid(node):
			node.call(&"catch_up", seconds)


# Out of view only if the whole box is beyond one side of the view.
func _in_view(box: AABB, planes: Array[Plane]) -> bool:
	for plane: Plane in planes:
		var reach: float = plane.normal.abs().dot(box.size) * 0.5
		if plane.distance_to(box.get_center()) > reach:
			return false
	return true


func _still_the_shadows(node: Node, moving: bool = false) -> void:
	moving = moving or node is Swinging or node is CPUParticles3D or node is GPUParticles3D
	if moving and node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_still_the_shadows(child, moving)
