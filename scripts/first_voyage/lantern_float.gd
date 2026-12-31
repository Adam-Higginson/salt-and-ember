extends RigidBody3D
## A sealed lamp carried broadside by the wash. Only the two rims touch stone.
## Constrain drift to the narrow channel in the telescope's plane.
const LEDGE := 1 << 30
const RIM := 0.209
const SPAN := 0.118

var sea: Sea
var shelf: Vector3
var seconds: float = 0.0
var surge: float = 0.0
var landed: bool = false
var touched: bool = false
var _quiet: float = 0.0
var swing: float = 0.0
var _swing_speed: float = 0.0


func _init() -> void:
	freeze = true
	can_sleep = false
	continuous_cd = true
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	collision_layer = 0
	collision_mask = LEDGE
	max_contacts_reported = 4
	angular_damp = 1.8
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.14
	physics_material_override.friction = 0.87
	# The brass foot is narrower than the cap. Fit collision to the shell
	# independently of the two samples used for displaced water.
	for profile: Vector2 in [Vector2(-0.208, 0.178), Vector2(0.110, 0.216)]:
		var shape := SphereShape3D.new()
		shape.radius = profile.y
		var rim := CollisionShape3D.new()
		rim.shape = shape
		rim.position.y = profile.x
		add_child(rim)


func launch() -> void:
	swing = 0.0
	_swing_speed = 0.0
	seconds = 0.0
	surge = 0.0
	_quiet = 0.0
	landed = false
	touched = false
	var start := shelf + Vector3.LEFT * 4.65
	start.y = sea.height_at(Vector2(start.x, start.z)) + 0.11
	global_transform = Transform3D(Basis(Vector3.BACK, -1.31), start)
	reset_physics_interpolation()
	freeze = false
	linear_velocity = Vector3.RIGHT * 0.54
	angular_velocity = Vector3.ZERO
	sleeping = false


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if landed:
		return
	seconds += state.step
	var centre := state.transform.origin
	var gap := shelf.x - centre.x
	var recede := smoothstep(3.05, 3.6, seconds) * (1.0 - smoothstep(4.25, 4.95, seconds))
	surge = smoothstep(4.85, 5.72, seconds) * (1.0 - smoothstep(6.57, 7.45, seconds))
	var current := lerpf(0.92 * smoothstep(1.65, 2.26, gap), -0.55, recede)
	current = lerpf(current, 1.86 * smoothstep(-0.16, 0.95, gap), surge)
	for side: float in [-1.0, 1.0]:
		var arm := state.transform.basis.y * (SPAN * side)
		var point := centre + arm
		var surface := sea.height_at(Vector2(point.x, point.z))
		var flood := surge * (1.0 - smoothstep(2.4, 3.33, shelf.x - point.x))
		surface = lerpf(surface, 0.93 + (point.x - centre.x) * 0.20, flood)
		var immersion := surface + RIM - point.y
		if immersion <= 0.0:
			continue
		var speed := state.linear_velocity + state.angular_velocity.cross(arm)
		var wet := smoothstep(0.0, 0.085, immersion)
		var lift := clampf(immersion * 91.0 - speed.y * 10.5, 0, 34)
		var drag := (current - speed.x) * 6.2
		state.apply_force(Vector3(drag, lift, 0) * (0.5 * wet * mass), arm)
	# The trough ahead of the breaker rolls the heavier end under.
	var undertow := smoothstep(1.82, 2.09, seconds) * (1.0 - smoothstep(2.12, 2.36, seconds))
	state.apply_force(Vector3.DOWN * (undertow * 13.0 * mass), state.transform.basis.y * 0.06)
	var supported := state.get_contact_count() > 0 and centre.y > 0.59
	# A loose bail on two pins. Sidewash loads the hinge and the frame
	# jolts it free again at impact. Integrate a damped torsion spring.
	if supported and not touched:
		_swing_speed -= 4.2
	var pressure := (surge - recede * 0.6) * 24.0
	_swing_speed += (pressure - 52.0 * swing - 5.8 * _swing_speed) * state.step
	swing = clampf(swing + _swing_speed * state.step, -0.84, 0.84)
	touched = touched or supported
	if supported and surge < 0.08 and state.linear_velocity.length() < 0.06 \
			and state.angular_velocity.length() < 0.16:
		_quiet += state.step
	else:
		_quiet = 0.0
	landed = _quiet >= 0.32
