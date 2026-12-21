extends Camera3D
## Two shots on the meal clock. The rig takes this lens's focus as well as its framing.
const INSERT: float = 5.45
const RETURN: float = 8.05
const SCOOP_SPEED: float = 0.50

var _focus: CameraAttributesPractical = CameraAttributesPractical.new()
var _close: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	attributes = _focus
	_focus.dof_blur_far_enabled = true


## Linger over the scoop without slowing down the world or the input handling.
func meal_time(seconds: float) -> float:
	return seconds - clampf(seconds - INSERT, 0.0, RETURN - INSERT) * (1.0 - SCOOP_SPEED)


func frame(seconds: float, bowl: Vector3, spoon: Vector3) -> void:
	var close_up: bool = seconds >= INSERT and seconds < RETURN
	_focus.dof_blur_near_enabled = close_up
	if close_up:
		var travel: float = ease((seconds - INSERT) / (RETURN - INSERT), -2.0)
		var rise: float = smoothstep(0.008, 0.11, spoon.y - bowl.y - 0.078)
		position = bowl + Vector3(0.093, 0.261, 0.302).lerp(Vector3(0.021, 0.227, 0.29), travel)
		var centre: Vector3 = bowl + Vector3(0.0, 0.082, 0.0)
		var aim: Vector3 = centre.lerp(spoon, 0.67 * rise)
		basis = Basis.looking_at(aim - position)
		fov = lerpf(31.0, 27.5, travel)
		var focus: float = position.distance_to(centre.lerp(spoon, rise))
		_focus.dof_blur_near_distance = focus - 0.047
		_focus.dof_blur_near_transition = 0.16
		_focus.dof_blur_far_distance = focus + 0.022
		_focus.dof_blur_far_transition = 0.15
		_focus.dof_blur_amount = 0.16
	else:
		var travel: float = ease(clampf(seconds / INSERT, 0.0, 1.0), -2.0)
		position = Vector3(0.68, 1.30, 1.565).lerp(Vector3(0.48, 1.235, 1.39), travel)
		position.x += 0.045 * sin(PI * travel)
		var aim: Vector3 = Vector3(0.45, 1.066, -0.48)
		basis = Basis.looking_at(aim - position)
		fov = lerpf(35.0, 34.0, travel)
		_focus.dof_blur_far_distance = position.distance_to(aim) + 0.29
		_focus.dof_blur_far_transition = 1.6
		_focus.dof_blur_amount = lerpf(0.035, 0.065, travel)
	# Keep all three seats in frame on narrower displays.
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = screen.x / maxf(screen.y, 1.0)
	if aspect < 1.65:
		fov = CameraRig.upright_fov(fov, Camera3D.KEEP_WIDTH, aspect / 1.65)
	if close_up != _close:
		_close = close_up
		reset_physics_interpolation()
