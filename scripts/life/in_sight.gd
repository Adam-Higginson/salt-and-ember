class_name InSight
extends RefCounted
## How much of the picture a wild thing takes up, so that life nobody can see keeps still and
## life too small to make out moves fewer times a second (#1215).
##
## Each flock or creature asks [method share] before it does its work. It goes by the size on the
## screen and not by metres, so a telescope or a close-up gets everything it is pointed at.

## Nobody this near a camera rests, in metres: you can hear it, see its shadow, or turn to it.
const NEAR: float = 22.0
## Smaller than this share of the picture's height, it is posed [constant SMALL_GAP] seconds apart,
## and smaller than the next, [constant TINY_GAP].
const SMALL: float = 0.03
const TINY: float = 0.012
const SMALL_GAP: float = 1.0 / 30.0
const TINY_GAP: float = 1.0 / 15.0
## Allowed for a camera that turns after it was asked about, in metres at the edge of the picture.
const SLACK: float = 2.0

## Turned off only to measure what resting saves.
static var is_resting_allowed: bool = true

static var _asked_at: int = -1
static var _asked_of: int = 0
static var _eyes: PackedVector3Array = []
static var _spreads: PackedFloat32Array = []
static var _frustums: Array[Array] = []


## How much of the picture's height something [param across] metres big at [param at] takes up, in
## whichever camera sees it best. 0 is out of sight. INF is near by, or no camera to go by.
## [param near] is how near always counts: 0 for what has no shadow and makes no sound, which
## only has to be right while it's in the picture.
static func share(asker: Node3D, at: Vector3, across: float, near: float = NEAR) -> float:
	if not is_resting_allowed or Engine.is_editor_hint() or not asker.is_inside_tree():
		return INF
	_look(asker)
	if _eyes.is_empty():
		return INF
	var best: float = 0.0
	for i: int in _eyes.size():
		var away: float = _eyes[i].distance_to(at)
		if away - across * 0.5 < near:
			return INF
		if _holds(_frustums[i], at, across * 0.5 + SLACK):
			best = maxf(best, across / (away * _spreads[i]))
	return best


## How long something taking up [param seen] of the picture may go between poses, in seconds.
static func gap(seen: float) -> float:
	if seen < TINY:
		return TINY_GAP
	return SMALL_GAP if seen < SMALL else 0.0


# Once a frame for everybody. The camera is in the question for a cut, and for a test that makes one.
static func _look(asker: Node3D) -> void:
	var main: Camera3D = asker.get_viewport().get_camera_3d()
	var whose: int = main.get_instance_id() if main != null else 0
	if _asked_at == Engine.get_process_frames() and _asked_of == whose:
		return
	_asked_at = Engine.get_process_frames()
	_asked_of = whose
	_eyes.clear()
	_spreads.clear()
	_frustums.clear()
	for camera: Camera3D in SmallShadows.cameras_of(asker):
		_eyes.append(camera.global_position)
		_frustums.append(camera.get_frustum())
		# The height of the picture a metre off. One with no perspective is taken as it comes.
		var size: Vector2 = camera.get_viewport().get_visible_rect().size
		var upright: float = CameraRig.vertical_fov(camera, size.x / maxf(size.y, 1.0))
		_spreads.append(2.0 * tan(deg_to_rad(upright) * 0.5)
				if camera.projection == Camera3D.PROJECTION_PERSPECTIVE else 0.001)


static func _holds(frustum: Array, at: Vector3, room: float) -> bool:
	for side: Plane in frustum:
		if side.distance_to(at) > room:
			return false
	return true
