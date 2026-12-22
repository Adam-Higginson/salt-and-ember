extends RainEffect
## Rain on one spot, wherever the camera is (#834). The rain that falls round
## the camera can't be seen through the windows and door of a room built out of
## sight, so this one stands on the island in front of them.

const SEEN: Color = Color(0.72, 0.82, 0.95, 0.4)
const LIT: Color = Color(1.0, 1.0, 1.0, 0.95)

## What it rains round.
var on: Node3D


func _ready() -> void:
	super()
	set_lightning(0.0)


func followed() -> Node3D:
	return on


func set_lightning(brightness: float) -> void:
	var coat: StandardMaterial3D = streaks().draw_pass_1.surface_get_material(0) as StandardMaterial3D
	coat.albedo_color = SEEN.lerp(LIT, clampf(brightness, 0.0, 1.0))
