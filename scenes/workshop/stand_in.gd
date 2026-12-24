class_name StandIn
extends AnimatableBody3D
## A plain figure for judging how crowded a grey-block scene feels. It walks
## along [member stops] and back again, resting at each end, and waits when the
## player is in its way. With fewer than two stops it stands still. It ignores
## walls, so keep its stops clear of them. For the workshop only.

const REACH: float = 0.05
const PERSONAL_SPACE: float = 1.15

## The places it walks between, in the ship's space. For stairs, put one stop at
## the foot and one at the top.
@export var stops: PackedVector3Array = PackedVector3Array()
## Walking speed in metres a second. The player walks at 3.5.
@export var speed: float = 1.4
## Seconds it rests at each end.
@export var rest: float = 2.0
@export var player: Node3D = null

var _next: int = 1
var _step: int = 1
var _resting: float = 0.0


func _physics_process(delta: float) -> void:
	if stops.size() < 2:
		return
	if _resting > 0.0:
		_resting -= delta
		return
	var way: Vector3 = stops[_next] - position
	if way.length() <= REACH:
		_choose_next()
		return
	if _is_blocked(way):
		return
	var flat: Vector3 = Vector3(way.x, 0.0, way.z)
	if not flat.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), minf(delta * 8.0, 1.0))
	position = position.move_toward(stops[_next], speed * delta)


func _choose_next() -> void:
	if _next + _step < 0 or _next + _step >= stops.size():
		_step = -_step
		_resting = rest
	_next += _step


func _is_blocked(way: Vector3) -> bool:
	if player == null:
		return false
	var apart: Vector3 = player.global_position - global_position
	return apart.length() < PERSONAL_SPACE and apart.normalized().dot(way.normalized()) > 0.6
