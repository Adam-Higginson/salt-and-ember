extends Node3D
## What the briarthorn throws up out of the ground (#902): dust off its feet, clods and
## leaves where it lands a blow, bark where it runs into something.

const PUFF: Shader = preload("res://scripts/combat/briar_puff.gdshader")
const LEAF: Mesh = preload("res://assets/placeholder/shrine_wood/copper_leaf.res")
const EARTH: Color = Color("6b5536")
const TURF: Color = Color("4a3520")
const BARK: Color = Color("6d4526")

var _trail: CPUParticles3D


func _ready() -> void:
	_trail = _cloud(44, 0.85, 0.75)
	_trail.one_shot = false
	_trail.explosiveness = 0.0
	_trail.emitting = false
	_trail.direction = Vector3(0, 0.7, -1)
	_trail.initial_velocity_min = 0.7
	_trail.initial_velocity_max = 2.0
	_trail.emission_box_extents = Vector3(0.38, 0.05, 0.2)
	add_child(_trail)


## Dust streaming out behind it as it runs.
func trail(on: bool) -> void:
	_trail.emitting = on


func is_trailing() -> bool:
	return _trail.emitting


## A foot or a fist hitting the turf at [param at], [param weight] from 0 to 1.
func thump(at: Vector3, weight: float) -> void:
	var cloud: CPUParticles3D = _cloud(roundi(lerpf(6, 20, weight)), lerpf(0.55, 1.0, weight),
			lerpf(0.6, 1.15, weight))
	cloud.initial_velocity_min = lerpf(0.6, 1.3, weight)
	cloud.initial_velocity_max = lerpf(1.1, 3.4, weight)
	_throw(cloud, at)
	_throw(_bits(roundi(lerpf(5, 18, weight)), TURF, lerpf(1.8, 4.6, weight)), at)
	if weight > 0.6:
		_throw(_leaves(roundi(16 * weight), 3.2), at)


## Head first into a stump or a stone at [param at], thrown back along [param out].
func crash(at: Vector3, out: Vector3) -> void:
	var cloud: CPUParticles3D = _cloud(30, 1.15, 1.3)
	cloud.initial_velocity_min = 1.2
	cloud.initial_velocity_max = 4.2
	_throw(cloud, at)
	var bark: CPUParticles3D = _bits(40, BARK, 6.4)
	bark.direction = (out + Vector3.UP * 0.8).normalized()
	bark.spread = 62.0
	_throw(bark, at)
	_throw(_leaves(46, 5.2), at + Vector3.UP * 0.4)


func _throw(what: CPUParticles3D, at: Vector3) -> void:
	add_child(what)
	what.top_level = true
	what.global_position = at
	what.emitting = true
	what.finished.connect(what.queue_free)


func _cloud(count: int, seconds: float, size: float) -> CPUParticles3D:
	var cloud: CPUParticles3D = _spray(count, seconds)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	var veil: ShaderMaterial = ShaderMaterial.new()
	veil.shader = PUFF
	quad.material = veil
	cloud.mesh = quad
	cloud.direction = Vector3.UP
	cloud.spread = 86.0
	cloud.gravity = Vector3(0, 0.35, 0)
	cloud.damping_min = 2.4
	cloud.damping_max = 4.0
	cloud.color = EARTH
	cloud.scale_amount_curve = _curve([0.45, 1.0, 1.25])
	cloud.color_ramp = _fade(0.4)
	return cloud


func _bits(count: int, colour: Color, speed: float) -> CPUParticles3D:
	var bits: CPUParticles3D = _spray(count, 0.9)
	var lump: BoxMesh = BoxMesh.new()
	lump.size = Vector3(0.05, 0.035, 0.09)
	var mud: StandardMaterial3D = StandardMaterial3D.new()
	mud.vertex_color_use_as_albedo = true
	mud.roughness = 1.0
	lump.material = mud
	bits.mesh = lump
	bits.color = colour
	bits.direction = Vector3.UP
	bits.spread = 58.0
	bits.initial_velocity_min = speed * 0.4
	bits.initial_velocity_max = speed
	bits.gravity = Vector3(0, -11.0, 0)
	bits.particle_flag_rotate_y = true
	bits.angular_velocity_min = -500.0
	bits.angular_velocity_max = 500.0
	bits.scale_amount_min = 0.5
	bits.scale_amount_max = 1.7
	bits.scale_amount_curve = _curve([1.0, 1.0, 0.0])
	return bits


func _leaves(count: int, speed: float) -> CPUParticles3D:
	var leaves: CPUParticles3D = _spray(count, 1.9)
	leaves.mesh = LEAF
	leaves.direction = Vector3.UP
	leaves.spread = 75.0
	leaves.initial_velocity_min = speed * 0.35
	leaves.initial_velocity_max = speed
	leaves.damping_min = 1.6
	leaves.damping_max = 3.0
	leaves.gravity = Vector3(0, -2.6, 0)
	leaves.particle_flag_rotate_y = true
	leaves.angle_min = -180.0
	leaves.angle_max = 180.0
	leaves.angular_velocity_min = -420.0
	leaves.angular_velocity_max = 420.0
	leaves.scale_amount_min = 0.12
	leaves.scale_amount_max = 0.24
	leaves.scale_amount_curve = _curve([0.8, 1.0, 0.0])
	return leaves


func _spray(count: int, seconds: float) -> CPUParticles3D:
	var spray: CPUParticles3D = CPUParticles3D.new()
	spray.amount = maxi(1, count)
	spray.lifetime = seconds
	spray.one_shot = true
	spray.explosiveness = 0.94
	spray.lifetime_randomness = 0.35
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.22, 0.06, 0.22)
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return spray


func _curve(heights: Array[float]) -> Curve:
	var curve: Curve = Curve.new()
	curve.max_value = 2.0
	for i: int in heights.size():
		curve.add_point(Vector2(float(i) / (heights.size() - 1), heights[i]))
	return curve


func _fade(strength: float) -> Gradient:
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, strength))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.35, Color(1, 1, 1, strength * 0.7))
	return fade
