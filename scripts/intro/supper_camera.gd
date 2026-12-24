extends Camera3D
## Opening shots on the meal clock. The rig takes this lens's focus as well as its framing.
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
	_fit_screen()
	if close_up != _close:
		_close = close_up
		reset_physics_interpolation()


func _fit_screen() -> void:
	# Keep all three seats in frame on narrower displays.
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = screen.x / maxf(screen.y, 1.0)
	if aspect < 1.65:
		fov = CameraRig.upright_fov(fov, Camera3D.KEEP_WIDTH, aspect / 1.65)


## Each section has its own eased move. It comes to rest if the player lingers.
func story_frame(section: StringName, seconds: float, book: Vector3, clem: Vector3) -> void:
	var t: float = smoothstep(0.0, 5.0, seconds)
	var aim: Vector3
	var subject: Vector3
	var depth: float = 0.18
	match section:
		&"passage":
			position = Vector3(0.32, 1.67, 1.32).lerp(Vector3(0.49, 1.58, 1.23), t)
			aim = Vector3(0.47, 0.74, -0.31)
			subject = Vector3(0.54, 1.04, -0.47)
			fov = 36.0
		&"photograph":
			position = book + Vector3(0.014, 0.365, -0.132).lerp(Vector3(-0.042, 0.346, -0.12), t)
			subject = book + Vector3(-0.085, 0.026, 0.018)
			aim = book + Vector3(-0.035, 0.024, -0.013)
			fov = 39.0
			depth = 0.032
		&"remembers":
			position = Vector3(0.67, 1.11, 0.19).lerp(Vector3(0.58, 1.09, 0.125), t)
			aim = Vector3(0.475, 0.977, -0.52)
			subject = Vector3(0.45, 1.08, -0.48)
			fov = 35.0
			depth = 0.064
		&"question", &"bell":
			position = Vector3(0.66, 1.075, 0.207).lerp(Vector3(0.71, 1.07, 0.14), t)
			aim = Vector3(0.939, 0.997, -0.47)
			if section == &"bell":
				aim += Vector3(-0.055 * smoothstep(0.0, 1.25, seconds), -0.065, 0.0)
			else:
				# Clem has leaned in over the bowl: keep the whole face above the words.
				aim = Vector3(0.93, 0.918, -0.47)
			subject = Vector3(0.98, 1.066, -0.46)
			depth = 0.075
			fov = 34.0
		&"harbour":
			var move: float = smoothstep(0.0, 9.0, seconds)
			position = Vector3(0.24, 1.02, 0.43).lerp(Vector3(0.37, 1.04, 0.21), move)
			aim = Vector3(0.46, 0.994, -0.52)
			subject = Vector3(0.45, 1.07, -0.49)
			depth = 0.085
			fov = lerpf(34.0, 32.0, move)
		&"fog", &"remember_song":
			position = Vector3(0.46, 1.04, 1.15).lerp(Vector3(0.51, 1.01, 0.97), smoothstep(0.0, 14.0, seconds))
			aim = Vector3(0.45, 0.958, -0.48)
			subject = aim
			fov = 34.0
		&"song":
			position = Vector3(0.19, 1.042, 0.195).lerp(Vector3(0.235, 1.055, 0.13), t)
			aim = Vector3(0.43, 0.995, -0.51)
			subject = aim
			depth = 0.075
			fov = 32.0
		&"echo":
			position = Vector3(0.26, 1.1, 0.21).lerp(Vector3(0.20, 1.07, 0.14), t)
			aim = Vector3(-0.07, 0.966, -0.42)
			subject = aim
			depth = 0.075
			fov = 33.0
		&"together":
			position = Vector3(0.45, 1.06, 1.24 - 0.066 * seconds)
			aim = Vector3(0.45, 1.027, -0.48)
			subject = aim
			fov = 29.0
		&"draught":
			var pull: float = smoothstep(0.25, 1.95, seconds)
			position = Vector3(0.59, 1.87, 0.72).lerp(Vector3(0.42, 1.70, 0.34), t)
			var flame: Vector3 = Vector3(0.25, 1.423, -0.29)
			subject = Vector3(0.44, 1.04, -0.5).lerp(flame, pull)
			aim = flame + Vector3(0.26, -0.15, 0.0).lerp(Vector3(0.13, -0.045, 0), t)
			depth = lerpf(0.12, 0.052, pull)
			fov = lerpf(38.0, 32.0, t)
		&"to_window":
			var pan: float = smoothstep(0.0, 1.0, (1.48 - clem.x) / 3.08)
			position = Vector3(2.35, 1.33, 0.36).lerp(Vector3(0.02, 1.43, -0.79), pan)
			aim = Vector3(clem.x - 0.13, 0.97, clem.z - 0.21)
			subject = aim
			fov = 42.0
		&"window":
			position = Vector3(-2.56, 1.29, -1.83).lerp(Vector3(-2.44, 1.25, -2.08), t)
			aim = Vector3(-1.45, 1.19, -3.68)
			subject = Vector3(-1.6, 1.27, -4.01)
			fov = lerpf(32.0, 29.0, t)
			depth = 0.38
		&"before_dark":
			var turn: float = smoothstep(-1.6, 1.42, clem.x)
			position = Vector3(-0.38, 1.32, 1.02).lerp(Vector3(-0.49, 1.33, 0.68), turn)
			aim = Vector3(0.0, 0.86, -1.51).lerp(Vector3(0.47, 0.94, -1.56), turn)
			subject = Vector3(0.45, 1.03, -0.55).lerp(clem + Vector3.UP * 1.22, turn)
			depth = 0.43
			fov = 42.0
		_:
			frame(RETURN, Vector3.ZERO, Vector3.ZERO)
			return
	basis = Basis.looking_at(aim - position)
	var distance: float = position.distance_to(subject)
	_focus.dof_blur_near_enabled = true
	_focus.dof_blur_near_distance = distance - depth
	_focus.dof_blur_far_distance = distance + depth
	_focus.dof_blur_near_transition = depth * 4.0
	_focus.dof_blur_far_transition = depth * 5.0
	_focus.dof_blur_amount = 0.105
	_fit_screen()
