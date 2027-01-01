class_name SmallShadows
extends Node
## Leaves out the shadows of things too small on the screen for theirs to be seen (#1215). On the
## opening beach the sun's shadows were over half the work of drawing, and a third of them were
## thrown by things a few pixels high.
##
## It hears of every shape coming into the game from [WindowToggle], and goes round them a few at a
## time, measuring each against its distance from the camera. A zoomed-in view (a telescope, a
## close-up) counts things as the size they look. Only the renderer is told: a node's own
## [member GeometryInstance3D.cast_shadow] is never touched, so whatever else sets it still has its way.

## How high a thing is on the screen when its shadow goes, as a share of the screen's height, for
## each of [constant GameSettings.SHADOW_LEVELS].
const SHARES: PackedFloat32Array = [0.013, 0.018, 0.026, 0.026]
## Nothing this near the camera loses its shadow, in metres, however small.
const ALWAYS: float = 12.0
## How much farther off than it comes back a shadow goes, so it never flickers at the edge.
const SLACK: float = 1.1
## How many frames it takes to go round everything.
const ROUND: int = 30
## The camera going this far in one frame, in metres, is a cut: everything is looked at at once.
const LEAP: float = 5.0
## How many shapes are measured each frame: new ones first, then the rest by turns.
const MEASURED: int = 24
const NEW_MEASURED: int = 200

var _waiting: PackedInt64Array = []
var _known: Dictionary[int, bool] = {}
# For each shape: which it is, where, how big across (INF for one to leave alone), whether its
# shadow is left out.
var _ids: PackedInt64Array = []
var _places: PackedVector3Array = []
var _sizes: PackedFloat32Array = []
var _dropped: PackedByteArray = []
var _next: int = 0
var _next_measured: int = 0
var _camera: int = 0
var _eye: Vector3 = Vector3.INF
var _reach: float = 0.0


func _ready() -> void:
	# A paused game is still drawn, and can still cut to another camera.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	_take_in()
	_measure_some()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _ids.is_empty():
		return
	var eye: Vector3 = camera.global_position
	var reach: float = reach_of(camera)
	var cut: bool = camera.get_instance_id() != _camera or eye.distance_to(_eye) > LEAP \
			or absf(reach - _reach) > _reach * 0.1
	_camera = camera.get_instance_id()
	_eye = eye
	if cut:
		_reach = reach
		_look(0, _ids.size())
		return
	var last: int = mini(_next + ceili(float(_ids.size()) / ROUND), _ids.size())
	_look(_next, last)
	_next = last if last < _ids.size() else 0


## A node has come into the game.
func meet(node: Node) -> void:
	if node is GeometryInstance3D and not _known.has(node.get_instance_id()):
		_known[node.get_instance_id()] = true
		_waiting.append(node.get_instance_id())


## Whether [param shape]'s shadow is being left out now.
func leaves_out(shape: GeometryInstance3D) -> bool:
	var at: int = _ids.find(shape.get_instance_id())
	return at >= 0 and _dropped[at] == 1


## How far off something keeps its shadow through [param camera], in metres for each metre of its
## size. INF if distance makes nothing smaller.
static func reach_of(camera: Camera3D) -> float:
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return INF
	var seen: Vector2 = camera.get_viewport().get_visible_rect().size
	var upright: float = CameraRig.vertical_fov(camera, seen.x / maxf(seen.y, 1.0))
	return 0.5 + 1.0 / (SHARES[GameSettings.shadow_level()] * 2.0 * tan(deg_to_rad(upright) * 0.5))


func _take_in() -> void:
	var count: int = mini(_waiting.size(), NEW_MEASURED)
	for i: int in count:
		var last: int = _waiting.size() - 1
		_ids.append(_waiting[last])
		_waiting.remove_at(last)
		_places.append(Vector3.ZERO)
		_sizes.append(INF)
		_dropped.append(0)
		_measure(_ids.size() - 1)


# Things move, grow and change what they're made of, and some are gone.
func _measure_some() -> void:
	for i: int in mini(MEASURED, _ids.size()):
		if _next_measured >= _ids.size():
			_next_measured = 0
		if _measure(_next_measured):
			_next_measured += 1
		else:
			_forget(_next_measured)


# Whether it's still there to measure.
func _measure(at: int) -> bool:
	var shape: GeometryInstance3D = instance_from_id(_ids[at]) as GeometryInstance3D
	if shape == null:
		return false
	_sizes[at] = INF
	# A view of its own (a picture in a menu) has a camera of its own.
	if shape.is_inside_tree() and shape.get_viewport() == get_viewport() \
			and shape.cast_shadow in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED]:
		var box: AABB = shape.global_transform * shape.get_aabb()
		_places[at] = box.get_center()
		if box.size.length() > 0.0:
			_sizes[at] = box.size.length()
	return true


func _forget(at: int) -> void:
	_known.erase(_ids[at])
	var last: int = _ids.size() - 1
	_ids[at] = _ids[last]
	_places[at] = _places[last]
	_sizes[at] = _sizes[last]
	_dropped[at] = _dropped[last]
	_ids.resize(last)
	_places.resize(last)
	_sizes.resize(last)
	_dropped.resize(last)
	_next = mini(_next, last)


func _look(from: int, to: int) -> void:
	for at: int in range(from, to):
		var keeps: float = maxf(_sizes[at] * _reach, ALWAYS)
		var off: float = _eye.distance_to(_places[at])
		if _dropped[at] == 0:
			# It may have been carried along since it was measured.
			if off > keeps * SLACK and _measure(at) and _eye.distance_to(_places[at]) \
					> maxf(_sizes[at] * _reach, ALWAYS) * SLACK:
				_drop(at, true)
		elif off < keeps:
			_drop(at, false)


func _drop(at: int, out: bool) -> void:
	var shape: GeometryInstance3D = instance_from_id(_ids[at]) as GeometryInstance3D
	if shape == null:
		return
	_dropped[at] = 1 if out else 0
	# The renderer's list of settings is the node's own, in the same order.
	var casts: int = RenderingServer.SHADOW_CASTING_SETTING_OFF if out else int(shape.cast_shadow)
	RenderingServer.instance_geometry_set_cast_shadows_setting(shape.get_instance(),
			casts as RenderingServer.ShadowCastingSetting)
