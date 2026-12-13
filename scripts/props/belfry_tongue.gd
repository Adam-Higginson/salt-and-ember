extends Node3D
## Visual only. The tongue hangs plumb until it meets the inside of the casting,
## then returns under gravity. BellTower remains the sole owner of timing and audio.

# 67 mm striker on a 523 mm arm, with clearance for the polygonal bore.
const LIMIT: float = 0.318

var _angle: float = 0.0
var _speed: float = 0.0

@onready var _bell: Node3D = get_parent_node_3d()


func _process(delta: float) -> void:
	var pivot: float = _bell.rotation.x
	if is_zero_approx(pivot) and absf(_angle) + absf(_speed) < 0.0005:
		_angle = 0.0
		_speed = 0.0
		rotation.x = 0.0
		return
	var step: float = minf(delta, 0.05)
	_speed -= (18.8 * sin(_angle) + 4.4 * _speed) * step
	_angle += _speed * step
	var relative: float = _angle - pivot
	rotation.x = clampf(relative, -LIMIT, LIMIT)
	if absf(relative) > LIMIT:
		_angle = pivot + rotation.x
		_speed = -0.22 * _speed
