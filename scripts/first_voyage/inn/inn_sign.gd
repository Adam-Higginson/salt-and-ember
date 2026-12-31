extends Node3D
## The Needle & Net's sign. It hangs from two hooks along its arm, so it can only swing out and
## back, never sideways: about its own X, which runs through the hooks.

## How far the usual breeze swings it, in degrees, and seconds for one swing out and back.
@export var swing_degrees: float = 3.2
@export var period: float = 2.9

var _time: float = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	rotation.x = angle_at(_time)


## Its lean at [param time]: one swing over a slower one, so it never looks wound up.
func angle_at(time: float) -> float:
	var swell: float = 0.6 + 0.4 * sin(time * TAU / (period * 4.3))
	return deg_to_rad(swing_degrees) * swell * sin(time * TAU / period) \
			+ deg_to_rad(0.8) * sin(time * TAU / (period * 2.7))
