class_name DuelView
extends Node
## Keeps the view of a story duel clear (#902). Locked on, you stand to one side of the picture and
## what you're facing has the middle; the lantern keeps to your shoulder instead of hovering over
## its head; and the lock holds right across the ground the duel is fought on.

## How far the lens moves over while you're locked on, and how far back it stands at least.
const SIDESTEP: float = 0.5
const BACK: float = 4.7
## How far it looks down: less than usual, so the trunks and boughs stay in the picture.
const TILT: float = -13.0

var _player: Player3D
var _spirit: LanternSpirit
var _shoulder: Marker3D = Marker3D.new()
var _reach_was: Vector2
var _zoom_was: float
var _tilt_was: float


func _ready() -> void:
	add_child(_shoulder)
	set_process(false)


func start(player: Player3D) -> void:
	if is_processing():
		return
	_player = player
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	_reach_was = Vector2(lock.reach, lock.release_distance)
	lock.reach = 16.0
	lock.release_distance = 24.0
	_zoom_was = _player.camera_rig.zoom
	_player.camera_rig.zoom = maxf(_zoom_was, BACK)
	_tilt_was = _player.camera_rig.lock_pitch_degrees
	_player.camera_rig.lock_pitch_degrees = TILT
	_place()
	_spirit = _player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if _spirit != null:
		_spirit.hold_at(_shoulder)
	set_process(true)


func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	if is_instance_valid(_player):
		var lock: LockOn = _player.get_node(^"LockOn") as LockOn
		lock.reach = _reach_was.x
		lock.release_distance = _reach_was.y
		_player.camera_rig.camera.h_offset = 0.0
		_player.camera_rig.zoom = _zoom_was
		_player.camera_rig.lock_pitch_degrees = _tilt_was
	if is_instance_valid(_spirit):
		_spirit.let_go()


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	_place()
	var lens: Camera3D = _player.camera_rig.camera
	var over: float = SIDESTEP if _player.lock_target != null else 0.0
	lens.h_offset = lerpf(lens.h_offset, over, 1.0 - exp(-delta * 4.0))


func _place() -> void:
	var facing: Vector3 = _player.facing
	_shoulder.global_position = _player.global_position + Vector3.UP * 1.4 \
			- facing.cross(Vector3.UP) * 0.9 - facing * 0.2
