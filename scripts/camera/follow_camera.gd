class_name FollowCamera
extends Camera3D
## A camera that follows behind something as it moves and turns, like a
## chase camera: it stays [member distance] behind and [member height] above,
## swinging round after it a little late so turns feel smooth. It never rolls
## or pitches with what it follows, so a boat rocking on the swell doesn't
## rock the picture.
##
## The player can look around it: the mouse (while it's captured) and the
## right stick orbit the camera about the point it looks at, by a yaw and a
## pitch kept apart from the chase (see [member look_yaw] and
## [member look_pitch]). A moment after the player stops looking, the look
## eases back to zero, so the camera ends up behind the target again, which
## is the way it is steered. The mouse wheel zooms between [member zoom_min]
## and [member zoom_max], keeping the same angle by scaling the height with
## the distance.
##
## While it is the camera on screen it thins out the foliage between itself
## and the target, and right in front of itself ([FoliageFade], #635), so a
## wood never fills the view with leaves. Turn that off with
## [member fade_foliage].
##
## It also keeps out of the world's solid geometry (#636): where terrain, a
## cliff, a rock, a wall or a tree trunk would come between the camera and the
## target, or contain the camera, it pulls in towards the target (quickly, so
## the inside of a wall is never on screen) and eases back out when clear. Only
## the solid layers count ([member collision_mask]); leaves have no collision,
## so they are [FoliageFade]'s business. Turn it off with
## [member avoid_geometry].

## How far the camera can tilt down, in degrees. Matches [CameraRig].
const PITCH_MIN_DEGREES: float = CameraRig.PITCH_MIN_DEGREES
## How far the camera can tilt up, in degrees. Matches [CameraRig].
const PITCH_MAX_DEGREES: float = CameraRig.PITCH_MAX_DEGREES
## The steepest the camera may look down from above, in radians, so it never
## looks straight down (where "up" on screen has no meaning).
const MAX_ELEVATION: float = 1.5
## How far past the clear distance, in metres, the camera may lag while it
## pulls in. Less than [member clearance], so it never reaches the surface.
const LAG_METRES: float = 0.15

## What it follows.
@export var target: Node3D
## How far behind, in metres. The mouse wheel changes this.
@export var distance: float = 6.5
## How high above, in metres, at the starting [member distance]. It scales with
## the distance when zooming.
@export var height: float = 2.6
## How high above the target's origin it looks, in metres.
@export var look_height: float = 0.6
## How quickly it swings round after the target: higher keeps up sooner.
@export var follow_response: float = 2.5
## Degrees turned per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.2
## Degrees per second turned with the right stick pushed all the way.
@export var stick_speed: float = 150.0
## Seconds after the last look input before the camera eases back behind.
@export var return_delay: float = 1.5
## How quickly the look eases back to behind the target: higher is snappier.
@export var return_response: float = 2.0
## While true the look stays where the player left it and never eases back.
## For when you aim by looking (on the buoy, #228).
@export var hold_look: bool = false
## The closest the camera zooms in, in metres.
@export var zoom_min: float = 3.0
## The furthest the camera zooms out, in metres.
@export var zoom_max: float = 14.0
## How far one notch of the mouse wheel zooms, in metres.
@export var zoom_step: float = 1.0
## How quickly the distance eases to a new zoom: higher is snappier.
@export var zoom_ease: float = 10.0
## Whether leaves between the camera and the target (and just in front of the
## camera) fade out while this is the current camera.
@export var fade_foliage: bool = true
## Whether the camera pulls in when solid geometry is in its way.
@export var avoid_geometry: bool = true
## What counts as solid: the world (layer 1: terrain, level geometry) and the
## island's solid pieces (layer 4: cliffs, rocks, walls, trunks).
@export_flags_3d_physics var collision_mask: int = 1 | IslandPiece.SOLID_LAYER
## How far the camera keeps from what it would touch, in metres.
@export var clearance: float = 0.2
## The closest it will be pulled in to the target, in metres.
@export var min_distance: float = 1.0
## How quickly it pulls in when blocked: high, so a wall is never seen from
## inside.
@export var pull_in_response: float = 20.0
## How quickly it eases back out once clear: gentle, so it never jitters.
@export var ease_out_response: float = 2.0
## How wide, in metres, the cleared tube between camera and target is at its
## widest.
@export var fade_tube: float = FoliageFade.TUBE
## How far in front of the camera everything fades, in metres.
@export var fade_near: float = FoliageFade.NEAR

## How far the player has turned the camera round the target, in radians.
## Positive looks left, as in [CameraRig]. Zero is straight behind.
var look_yaw: float:
	get:
		return _look_yaw

## How far the player has tilted the camera, in radians. Positive looks up
## (the camera drops lower), negative looks down (it rises). Zero is the usual
## chase angle.
var look_pitch: float:
	get:
		return _look_pitch

var _yaw: float = 0.0
var _look_yaw: float = 0.0
var _look_pitch: float = 0.0
## Seconds since the player last looked around.
var _idle_seconds: float = 0.0
## The distance the zoom is easing to.
var _zoom_goal: float = 6.5
var _pull_back := 0.0
## Height per metre of distance, so zooming keeps the camera's angle.
var _height_ratio: float = 0.4
## Whether this camera has told [FoliageFade] what to fade.
var _fading: bool = false
## How much of the way from the target to where the camera wants to be it is
## allowed to go (1 is all of it), smoothed over frames.
var _reach: float = 1.0
## The reach the surroundings allow this frame, before smoothing.
var _wanted_reach: float = 1.0
## The bodies the camera looks through: the target's own, and people.
var _unseen: Array[RID] = []
var _unseen_age: float = 0.0
## Seconds this frame, for the smoothing in _place.
var _delta: float = 0.0


func _ready() -> void:
	# It places itself every rendered frame from where the target is drawn,
	# which is already smoothed between physics ticks. Smoothing it again
	# would make it lag a tick behind and jitter against the target.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_zoom_goal = clampf(distance, zoom_min, zoom_max)
	if distance > 0.0:
		_height_ratio = height / distance
	if target != null:
		_yaw = _yaw_of(target.global_basis)
		_place(1.0)
		_reach = _wanted_reach
		_place(1.0)
		_update_fade()


# On rendered frames, following where the target is drawn (it moves on
# physics ticks and is smoothed between them).
func _process(delta: float) -> void:
	if target == null:
		return
	_idle_seconds += delta
	_delta = delta
	var stick: Vector2 = Input.get_vector("camera_left", "camera_right", "camera_up",
			"camera_down")
	if not stick.is_zero_approx():
		# Right turns clockwise seen from above, which is a negative yaw.
		look(-stick.x * stick_speed * delta, -stick.y * stick_speed * delta)
	_ease_look_back(delta)
	# The same each frame however fast the game runs, because the step is
	# 1 - e^(-rate * delta).
	var ease := zoom_ease
	if _pull_back > 0.0:
		_pull_back = maxf(0.0, _pull_back - delta)
		ease *= 1.0 - smoothstep(0.0, 2.7, _pull_back)
	distance = lerpf(distance, _zoom_goal, 1.0 - exp(-ease * delta))
	_place(1.0 - exp(-follow_response * delta))
	_update_fade()


func _exit_tree() -> void:
	_stop_fading()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		zoom_to(distance - zoom_step if _pull_back > 0.0 else _zoom_goal - zoom_step)
	elif event.is_action_pressed("zoom_out"):
		zoom_to(distance + zoom_step if _pull_back > 0.0 else _zoom_goal + zoom_step)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: Vector2 = (event as InputEventMouseMotion).relative
		look(-motion.x * mouse_sensitivity, -motion.y * mouse_sensitivity)


## Eases the camera to [param metres] behind the target (within the zoom
## limits), as the mouse wheel would.
func zoom_to(metres: float) -> void:
	_pull_back = 0.0
	_zoom_goal = clampf(metres, zoom_min, zoom_max)


## Frame a new launch from the stern. Keep the player's zoom as the
## destination and leave steering, orbit, obstacles and zoom input live.
func open_from_stern() -> void:
	_yaw = _yaw_of(target.global_basis)
	look(12.0 - rad_to_deg(_look_yaw), 10.5 - rad_to_deg(_look_pitch))
	distance = clampf(4.9, zoom_min, zoom_max)
	# Boarding again at the same angle makes look() a no-op. Give that
	# launch the full pause before the normal chase resumes too.
	_idle_seconds = 0.0
	_pull_back = 4.0


## Turns the camera round the target by [param yaw_degrees] (positive turns
## the view left) and tilts it by [param pitch_degrees] (positive looks up),
## keeping the tilt within its limits. Any turn restarts the wait before the
## camera eases back behind the target.
func look(yaw_degrees: float, pitch_degrees: float) -> void:
	if is_zero_approx(yaw_degrees) and is_zero_approx(pitch_degrees):
		return
	_idle_seconds = 0.0
	_look_yaw = wrapf(_look_yaw + deg_to_rad(yaw_degrees), -PI, PI)
	_look_pitch = clampf(_look_pitch + deg_to_rad(pitch_degrees),
			deg_to_rad(PITCH_MIN_DEGREES), deg_to_rad(PITCH_MAX_DEGREES))


# Once the player has stopped looking for return_delay, eases the look back
# to zero. lerp_angle takes the short way round.
func _ease_look_back(delta: float) -> void:
	if hold_look or _idle_seconds < return_delay:
		return
	var step: float = 1.0 - exp(-return_response * delta)
	_look_yaw = lerp_angle(_look_yaw, 0.0, step)
	_look_pitch = lerpf(_look_pitch, 0.0, step)


# Swings [param blend] of the way round to behind the target, and frames it.
func _place(blend: float) -> void:
	var at: Transform3D = target.get_global_transform_interpolated()
	_yaw = lerp_angle(_yaw, _yaw_of(at.basis), blend)
	var around: float = _yaw + _look_yaw
	var behind: Vector3 = Vector3(sin(around), 0.0, cos(around))
	var focus: Vector3 = at.origin + Vector3.UP * look_height
	# Orbit the focus: the usual chase puts the camera `rise` above it and
	# `distance` back, and looking up or down swings it along that circle.
	var rise: float = _height_ratio * distance - look_height
	var radius: float = Vector2(distance, rise).length()
	var elevation: float = minf(atan2(rise, distance) - _look_pitch, MAX_ELEVATION)
	var offset: Vector3 = (behind * cos(elevation) + Vector3.UP * sin(elevation)) * radius
	_wanted_reach = _reach_for(focus, offset)
	if _delta > 0.0:
		var response: float = pull_in_response if _wanted_reach < _reach else ease_out_response
		_reach = lerpf(_reach, _wanted_reach, 1.0 - exp(-response * _delta))
		# The smoothing may lag behind a wall, but never by more than the margin
		# the camera keeps from it, so it is never inside geometry.
		_reach = minf(_reach, _wanted_reach + LAG_METRES / maxf(offset.length(), 0.001))
	global_position = focus + offset * _reach
	look_at(focus, Vector3.UP)


# How much of [param offset] from [param focus] is free of solid geometry, 0
# to 1, never less than keeps the camera min_distance from the focus.
func _reach_for(focus: Vector3, offset: Vector3) -> float:
	var length: float = offset.length()
	if not avoid_geometry or length < 0.001 or not is_inside_tree():
		return 1.0
	var floor_reach: float = clampf(min_distance / length, 0.0, 1.0)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = clearance
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, focus)
	query.motion = offset
	query.collision_mask = collision_mask
	query.exclude = _bodies_to_ignore()
	var hit: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	if hit.is_empty():
		return 1.0
	return clampf(hit[0], floor_reach, 1.0)


# The target's own bodies and any people, which the camera sees through.
func _bodies_to_ignore() -> Array[RID]:
	if _unseen_age > 0.0 and _delta > 0.0 and _unseen_age < 1.0:
		_unseen_age += _delta
		return _unseen
	_unseen_age = 0.01
	_unseen.clear()
	var own: Array[Node] = [target]
	own.append_array(target.find_children("*", "CollisionObject3D", true, false))
	own.append_array(get_tree().get_nodes_in_group(Crewmate.GROUP))
	for node: Node in own:
		var body: CollisionObject3D = node as CollisionObject3D
		if body != null and not _unseen.has(body.get_rid()):
			_unseen.append(body.get_rid())
	return _unseen


# Tells the foliage where the camera and its target are, while this is the
# camera on screen; lets go of the fade otherwise.
func _update_fade() -> void:
	if not fade_foliage or not current or target == null:
		_stop_fading()
		return
	var at: Vector3 = target.get_global_transform_interpolated().origin
	FoliageFade.set_view(global_position, at + Vector3.UP * look_height, at.y,
			fade_tube, fade_near)
	_fading = true


func _stop_fading() -> void:
	if _fading:
		_fading = false
		FoliageFade.clear_view()


# Which way [param basis] faces, as radians about Y (0 faces -Z), ignoring
# any pitch or roll.
func _yaw_of(basis_now: Basis) -> float:
	var forward: Vector3 = -basis_now.z
	return atan2(-forward.x, -forward.z)
