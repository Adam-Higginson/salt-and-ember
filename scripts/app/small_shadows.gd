class_name SmallShadows
extends Node
## Leaves out the shadows of things too small on the screen for theirs to be seen (#1215). On the
## opening beach the sun's shadows were over half the work of drawing, and a third of them were
## thrown by things a few pixels high.
##
## It hears of every shape coming into the game from [WindowToggle], and goes round them a few at a
## time, measuring each against its distance from the camera. A zoomed-in view (a telescope, a
## close-up) counts things as the size they look, and a second camera drawing the same world (the
## outside seen through a [PortalWindow]) keeps the shadows it needs too. Only the renderer is told: a node's own
## [member GeometryInstance3D.cast_shadow] is never touched, so whatever else sets it still has its way.

## The group it's in, for whoever else needs to know what can be seen ([method cameras_of]).
const GROUP: StringName = &"small_shadows"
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
# Where its node stood when it was measured: a quick way to see that it has gone somewhere.
var _stood: PackedVector3Array = []
var _sizes: PackedFloat32Array = []
var _dropped: PackedByteArray = []
# Whether it has ever been found somewhere else than it was.
var _moves: PackedByteArray = []
# The pictures of the world drawn beside the main one.
var _views: PackedInt64Array = []
var _next: int = 0
var _next_measured: int = 0
# Each camera drawing the world now, the player's first: which, where, and its reach.
var _cameras: PackedInt64Array = []
var _eyes: PackedVector3Array = []
var _reaches: PackedFloat32Array = []


func _ready() -> void:
	add_to_group(GROUP)
	# A paused game is still drawn, and can still cut to another camera.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After whatever moves the cameras, so a view just opened is never a frame behind.
	process_priority = 1000


func _process(_delta: float) -> void:
	_take_in()
	_measure_some()
	var cut: bool = _find_eyes()
	if _eyes.is_empty() or _ids.is_empty():
		return
	if cut:
		_look(0, _ids.size(), false)
		return
	var last: int = mini(_next + ceili(float(_ids.size()) / ROUND), _ids.size())
	_look(_next, last, true)
	_next = last if last < _ids.size() else 0


## A node has come into the game.
func meet(node: Node) -> void:
	if node is SubViewport:
		if not _views.has(node.get_instance_id()):
			_views.append(node.get_instance_id())
	elif node is GeometryInstance3D and not _known.has(node.get_instance_id()):
		_known[node.get_instance_id()] = true
		_waiting.append(node.get_instance_id())


## Whether [param shape]'s shadow is being left out now.
func leaves_out(shape: GeometryInstance3D) -> bool:
	var at: int = _ids.find(shape.get_instance_id())
	return at >= 0 and _dropped[at] == 1


## Every camera drawing the world that [param node] is in now, the player's first.
static func cameras_of(node: Node) -> Array[Camera3D]:
	var keeper: SmallShadows = node.get_tree().get_first_node_in_group(GROUP) as SmallShadows
	if keeper != null and keeper.get_viewport() == node.get_viewport():
		return keeper.cameras()
	var main: Camera3D = node.get_viewport().get_camera_3d()
	var only: Array[Camera3D] = []
	if main != null:
		only.append(main)
	return only


## Every camera drawing the world now, the player's first.
func cameras() -> Array[Camera3D]:
	var found: Array[Camera3D] = []
	var main: Camera3D = get_viewport().get_camera_3d()
	if main != null:
		found.append(main)
	for i: int in range(_views.size() - 1, -1, -1):
		var view: SubViewport = instance_from_id(_views[i]) as SubViewport
		if view == null:
			_views.remove_at(i)
			continue
		# One taken once is a measurement (the terrain's, [ReefRoof]'s), never shown to the player.
		if not view.is_inside_tree() or view.render_target_update_mode in \
				[SubViewport.UPDATE_DISABLED, SubViewport.UPDATE_ONCE] \
				or view.find_world_3d() != get_viewport().find_world_3d():
			continue
		var camera: Camera3D = view.get_camera_3d()
		if camera != null:
			found.append(camera)
	return found


## How far off something keeps its shadow through [param camera], in metres for each metre of its
## size. INF if distance makes nothing smaller.
static func reach_of(camera: Camera3D) -> float:
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return INF
	var seen: Vector2 = camera.get_viewport().get_visible_rect().size
	var upright: float = CameraRig.vertical_fov(camera, seen.x / maxf(seen.y, 1.0))
	return 0.5 + 1.0 / (SHARES[GameSettings.shadow_level()] * 2.0 * tan(deg_to_rad(upright) * 0.5))


# Whether the world is suddenly seen from somewhere else, or through another lens.
func _find_eyes() -> bool:
	var ids: PackedInt64Array = []
	var eyes: PackedVector3Array = []
	var reaches: PackedFloat32Array = []
	var main: Camera3D = get_viewport().get_camera_3d()
	for camera: Camera3D in cameras():
		ids.append(camera.get_instance_id())
		eyes.append(camera.global_position)
		# An off-centre view is a piece cut from the main one ([PortalWindow]), at its scale.
		reaches.append(reaches[0] if main != null and camera != main
				and camera.projection == Camera3D.PROJECTION_FRUSTUM else reach_of(camera))
	var cut: bool = ids != _cameras or _reaches.size() != eyes.size()
	for i: int in eyes.size():
		cut = cut or eyes[i].distance_to(_eyes[i]) > LEAP \
				or not (reaches[i] == _reaches[i] or absf(reaches[i] - _reaches[i]) < _reaches[i] * 0.1)
	_cameras = ids
	_eyes = eyes
	# Kept until it has really changed, or a slow zoom would never add up to one.
	if cut:
		_reaches = reaches
	return cut


func _take_in() -> void:
	var count: int = mini(_waiting.size(), NEW_MEASURED)
	for i: int in count:
		var last: int = _waiting.size() - 1
		_ids.append(_waiting[last])
		_waiting.remove_at(last)
		_places.append(Vector3.ZERO)
		_stood.append(Vector3.ZERO)
		_sizes.append(INF)
		_dropped.append(0)
		_moves.append(0)
		_measure(_ids.size() - 1)
		_moves[_ids.size() - 1] = 0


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
		_stood[at] = shape.global_position
		var place: Vector3 = box.get_center()
		if not place.is_equal_approx(_places[at]):
			_moves[at] = 1
		_places[at] = place
		if box.size.length() > 0.0:
			_sizes[at] = box.size.length()
	return true


func _forget(at: int) -> void:
	_known.erase(_ids[at])
	var last: int = _ids.size() - 1
	_ids[at] = _ids[last]
	_places[at] = _places[last]
	_stood[at] = _stood[last]
	_sizes[at] = _sizes[last]
	_dropped[at] = _dropped[last]
	_moves[at] = _moves[last]
	_ids.resize(last)
	_places.resize(last)
	_stood.resize(last)
	_sizes.resize(last)
	_dropped.resize(last)
	_moves.resize(last)
	_next = mini(_next, last)


# Measures what it's about to change its mind on, and what may have come nearer: whatever has
# moved when there's time to ask each one, and on a cut what is known to move.
func _look(from: int, to: int, every: bool) -> void:
	var eye: Vector3 = _eyes[0]
	var reach: float = _reaches[0]
	for at: int in range(from, to):
		if _dropped[at] == 1:
			if _moves[at] == 1 or (every and _has_gone(at)):
				_measure(at)
			if _looks_big(at, 1.0):
				_drop(at, false)
		# The player's own camera first, as it settles most of them.
		elif eye.distance_to(_places[at]) > maxf(_sizes[at] * reach, ALWAYS) * SLACK \
				and not _looks_big(at, SLACK) and _measure(at) and not _looks_big(at, SLACK):
			_drop(at, true)


func _has_gone(at: int) -> bool:
	var shape: GeometryInstance3D = instance_from_id(_ids[at]) as GeometryInstance3D
	return shape != null and shape.is_inside_tree() and shape.global_position != _stood[at]


# Whether its shadow could be seen by any camera.
func _looks_big(at: int, slack: float) -> bool:
	for i: int in _eyes.size():
		if _eyes[i].distance_to(_places[at]) <= maxf(_sizes[at] * _reaches[i], ALWAYS) * slack:
			return true
	return false


func _drop(at: int, out: bool) -> void:
	var shape: GeometryInstance3D = instance_from_id(_ids[at]) as GeometryInstance3D
	if shape == null:
		return
	_dropped[at] = 1 if out else 0
	# The renderer's list of settings is the node's own, in the same order.
	var casts: int = RenderingServer.SHADOW_CASTING_SETTING_OFF if out else int(shape.cast_shadow)
	RenderingServer.instance_geometry_set_cast_shadows_setting(shape.get_instance(),
			casts as RenderingServer.ShadowCastingSetting)
