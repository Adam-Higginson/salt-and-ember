class_name ShipWind
extends WindStreaks
## The wind on a ship that never moves: it blows from right astern, a breath while
## she's lost and a fair wind once the fog clears, and shows itself in the intro's
## white streaks. None of them blow below deck. For the workshop only.

## Where there's a roof over you: the galley and the cabin, in the ship's space.
const BELOW: Array[AABB] = [
	AABB(Vector3(-7.0, 0.0, -1.5), Vector3(14.0, 6.5, 14.0)),
	AABB(Vector3(-5.0, 6.5, 6.0), Vector3(10.0, 2.7, 7.0)),
]

## How hard it blows, 0 to 1.
var blowing: float = 0.0

var _angle_was: float = 0.0
var _target_was: float = 0.0


func _ready() -> void:
	super()
	_material.set_shader_parameter(&"width", 0.055)
	_angle_was = WindModel.shared.base_angle
	_target_was = WindModel.shared.target_strength
	WindModel.shared.base_angle = -PI / 2.0


func _exit_tree() -> void:
	WindModel.shared.base_angle = _angle_was
	WindModel.shared.set_target(_target_was)


func _process(delta: float) -> void:
	WindModel.shared.set_target(lerpf(0.3, 1.3, blowing))
	super(delta)


func spawn_rate(wind: WindModel) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		for room: AABB in BELOW:
			if room.has_point(camera.global_position):
				return 0.0
	return super(wind) * blowing
