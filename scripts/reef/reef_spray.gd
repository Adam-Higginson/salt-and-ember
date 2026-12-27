class_name ReefSpray
extends Node
## What the water does when somebody is in it (#1143): crowns of splash, rings and a wake on top,
## plumes of bubbles, breath, sand kicked up off the bed, the specks that hang in the deep, and the
## water left on your eyes as you come up. It listens to the [ReefSwimmer] and moves nothing itself.

const BUBBLE: Shader = preload("res://shaders/reef/reef_bubble.gdshader")
const SPECKS: Shader = preload("res://shaders/reef/reef_specks.gdshader")
const PUFF: Shader = preload("res://shaders/reef/reef_puff.gdshader")
const ON_THE_LENS: Shader = preload("res://shaders/reef/reef_drops.gdshader")
## How long the water takes to run off the lens, in seconds.
const RUNS_OFF: float = 2.6
## How near the bed a kick lifts the sand, in metres.
const STIRS: float = 1.5

@export var swimmer: ReefSwimmer
@export var optics: ReefOptics
@export var splashes: SeaSplashes
## How many specks hang in the water: the quality setting.
@export_range(0, 4000) var specks: int = 1500:
	set(value):
		specks = value
		if _cloud != null:
			_cloud.multimesh.visible_instance_count = clampi(value, 0, 4000)

var _bubbles: GPUParticles3D
var _sand: GPUParticles3D
var _cloud: MultiMeshInstance3D
var _cloud_paint: ShaderMaterial = ShaderMaterial.new()
var _glass: ColorRect
var _glass_paint: ShaderMaterial = ShaderMaterial.new()
var _wet: float = 0.0
var _was_under: bool = false
var _wake: float = 0.0
var _breath: float = 1.5
var _stir: float = 0.0
var _drift: Vector3 = Vector3.ZERO
var _plume: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_priority = 60
	_bubbles = _particles(&"Bubbles", 1100, 3.4, BUBBLE, _rising())
	_sand = _particles(&"Sand", 90, 2.6, PUFF, _settling())
	_add_specks()
	_add_glass()
	swimmer.entered.connect(_went_in)
	swimmer.dived.connect(_ducked)
	swimmer.surfaced.connect(_came_up)
	swimmer.stroked.connect(_stroked)
	swimmer.pushed_off.connect(_pushed_off)
	swimmer.leapt.connect(_leapt)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var deep: float = optics.camera_depth
	_cloud.visible = deep > -0.3 and specks > 0
	_drift += (swimmer.current * 0.8 + Vector3(0.03, -0.035, 0.02)) * delta
	if _cloud.visible:
		_cloud.global_position = camera.global_position
		_cloud_paint.set_shader_parameter(&"middle", camera.global_position)
		_cloud_paint.set_shader_parameter(&"drift", _drift)
		_cloud_paint.set_shader_parameter(&"deep", deep)
	_run_off(delta, deep)
	_make_wake(delta)
	_breathe_out(delta)
	_stir_sand(delta)
	# The plume a body drags down with it goes on for a moment after the splash.
	if _plume > 0.0 and swimmer.is_under():
		_plume -= delta
		_fizz(swimmer.middle(), int(180.0 * delta) + 1, 0.35, swimmer.flow * 0.35)


## Bubbles from something that isn't the swimmer: a vent, a creature.
func bubble(at: Vector3, many: int, wide: float, along: Vector3) -> void:
	_fizz(at, many, wide, along)


## A cloud of bubbles round [param at]: [param many] of them within [param wide] metres.
func _fizz(at: Vector3, many: int, wide: float, along: Vector3) -> void:
	for i: int in many:
		var off: Vector3 = _any() * wide
		_puff(_bubbles, at + off, along * _random.randf_range(0.5, 1.2) + _any() * 0.5
				+ Vector3.UP * _random.randf_range(0.2, 0.9))


func _went_in(at: Vector3, speed: Vector3, headfirst: bool) -> void:
	var hard: float = clampf(-speed.y / 11.0, 0.05, 1.0)
	var way: Vector2 = Vector2(speed.x, speed.z).normalized()
	# Hands first, a body makes a neat hole. Feet first, it makes a mess.
	var grow: float = lerpf(0.75, 1.35, hard) * (0.72 if headfirst else 1.0)
	# A dive goes in through a hole its own size: a small crown, however fast.
	_throw_up(at, SeaSplashes.Shape.CROWN, way, hard * (0.42 if headfirst else 0.75), grow)
	if hard > 0.3 and not headfirst and swimmer.is_under():
		for i: int in 3:
			var out: Vector2 = Vector2.from_angle(TAU * float(i) / 3.0 + _random.randf())
			_throw_up(at + Vector3(out.x, 0.0, out.y) * 0.5, SeaSplashes.Shape.SHEET, out, hard,
					grow * 0.8)
	optics.ring(at, 0.9 + hard)
	get_tree().create_timer(0.35).timeout.connect(optics.ring.bind(at, 0.6 + hard * 0.6))
	_fizz(at + Vector3.DOWN * 0.5, int(lerpf(30.0, 220.0, hard)), 0.42, speed * 0.22)
	_plume = lerpf(0.1, 0.65, hard)


func _ducked(at: Vector3) -> void:
	optics.ring(at, 0.9)
	_throw_up(at, SeaSplashes.Shape.CROWN, Vector2.ZERO, 0.1, 0.9)
	_plume = 0.3


func _came_up(at: Vector3, speed: float) -> void:
	optics.ring(at, 0.6 + clampf(speed * 0.2, 0.0, 1.0))
	if speed > 1.2:
		_throw_up(at, SeaSplashes.Shape.CROWN, Vector2.ZERO, clampf(speed / 7.0, 0.0, 1.0), 0.8)


func _leapt(at: Vector3, speed: float) -> void:
	optics.ring(at, 0.8 + speed * 0.12)
	_throw_up(at, SeaSplashes.Shape.CROWN, Vector2.ZERO, clampf(speed / 8.0, 0.0, 1.0),
			0.8 + speed * 0.12)


func _pushed_off(at: Vector3) -> void:
	_fizz(at - swimmer.facing * 0.7, 26, 0.25, -swimmer.facing * 1.4)
	_kick_up(at, 1.0)


func _stroked(at: Vector3, strength: float) -> void:
	if swimmer.is_under():
		_fizz(at + swimmer.facing * 0.1, int(2.0 + strength * 9.0), 0.4, -swimmer.facing * 0.6)
	elif strength > 0.35:
		var ahead: Vector3 = swimmer.facing.slide(Vector3.UP).normalized() * 0.7
		var top: Vector3 = Vector3(at.x, swimmer.surface(), at.z)
		optics.ring(top + ahead, 0.35 + strength * 0.3)
		_fizz(top + ahead + Vector3.DOWN * 0.25, 7, 0.2, Vector3.DOWN * 0.8)
		if strength > 0.6:
			_throw_up(top - ahead * 1.1, SeaSplashes.Shape.CROWN, Vector2.ZERO, 0.0, 0.62)


func _throw_up(at: Vector3, shape: SeaSplashes.Shape, way: Vector2, power: float,
		grow: float) -> void:
	if splashes != null:
		splashes.splash(at, shape, way, power, grow)


# Whoever swims on top trails rings; whoever treads water sits in the middle of slow ones.
func _make_wake(delta: float) -> void:
	if swimmer.state != ReefSwimmer.State.SURFACE:
		_wade(delta)
		return
	var pace: float = swimmer.flow.slide(Vector3.UP).length()
	_wake -= delta * (0.75 + pace * 0.9)
	if _wake <= 0.0:
		_wake = 1.0
		var at: Vector3 = swimmer.middle()
		optics.ring(Vector3(at.x, 0.0, at.z), 0.22 + minf(pace * 0.16, 0.6))


# And whoever walks in the shallows makes a ring at each step.
func _wade(delta: float) -> void:
	if swimmer.state != ReefSwimmer.State.LAND or not swimmer.player.is_on_floor():
		return
	var feet: Vector3 = swimmer.player.global_position
	var wet: float = swimmer.surface() - feet.y
	var pace: float = swimmer.player.velocity.slide(Vector3.UP).length()
	if wet < 0.04 or pace < 0.4:
		return
	_wake -= delta * pace
	if _wake <= 0.0:
		_wake = 0.8
		optics.ring(feet, 0.3 + minf(wet, 0.8) * 0.5)
		if pace > 3.0 and wet < 0.6:
			_throw_up(Vector3(feet.x, swimmer.surface(), feet.z), SeaSplashes.Shape.CROWN,
					Vector2.ZERO, 0.0, 0.3 + wet * 0.3)


func _breathe_out(delta: float) -> void:
	if not swimmer.is_under():
		_breath = 1.2
		return
	_breath -= delta * (1.0 + swimmer.need() * 1.5)
	if _breath > 0.0:
		return
	_breath = _random.randf_range(2.2, 4.4)
	var mouth: Vector3 = swimmer.middle() + swimmer.facing * 0.55
	_fizz(mouth, _random.randi_range(5, 11), 0.07, swimmer.flow * 0.6)


# A kick close over the sand lifts it, and it hangs there a while.
func _stir_sand(delta: float) -> void:
	_stir -= delta
	if _stir > 0.0 or not swimmer.is_under() or swimmer.flow.length() < 1.0:
		return
	var at: Vector3 = swimmer.middle()
	var bed: float = ReefBed.at(Vector2(at.x, at.z)).x
	if at.y - bed < STIRS:
		_stir = 0.16
		_kick_up(Vector3(at.x, bed + 0.1, at.z) - swimmer.facing.slide(Vector3.UP) * 0.7,
				(1.0 - (at.y - bed) / STIRS) * 0.4)


func _kick_up(at: Vector3, much: float) -> void:
	var bed: float = ReefBed.at(Vector2(at.x, at.z)).x
	if at.y - bed > STIRS:
		return
	(_sand.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter(
			&"lit", _light_at(bed))
	for i: int in int(1.0 + much * 6.0):
		_puff(_sand, Vector3(at.x, bed + 0.12, at.z) + _any() * 0.25,
				(Vector3.UP * 0.35 + _any() * 0.4 - swimmer.facing.slide(Vector3.UP) * 0.3))


# How the day looks at a depth, for see-through things the lens can't shade.
func _light_at(height: float) -> Color:
	var look: ReefLook = optics.look
	var deep: float = maxf(-height, 0.0)
	var left: Vector3 = Vector3(exp(-look.soak.x * deep), exp(-look.soak.y * deep),
			exp(-look.soak.z * deep)) * (0.75 * look.daylight * optics.eyes)
	return Color(left.x * lerpf(look.sunlight.r, 1.0, 0.5), left.y * lerpf(look.sunlight.g, 1.0, 0.5),
			left.z * lerpf(look.sunlight.b, 1.0, 0.5))


func _run_off(delta: float, deep: float) -> void:
	var under: bool = deep > 0.0
	if _was_under and not under:
		_wet = 1.0
	_was_under = under
	_wet = 0.0 if under else maxf(_wet - delta / RUNS_OFF, 0.0)
	_glass.visible = _wet > 0.0
	if _glass.visible:
		_glass_paint.set_shader_parameter(&"wet", _wet)


# --- Making them -----------------------------------------------------------------------

func _any() -> Vector3:
	return Vector3(_random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0),
			_random.randf_range(-1.0, 1.0))


func _puff(from: GPUParticles3D, at: Vector3, way: Vector3) -> void:
	from.emit_particle(Transform3D(Basis.IDENTITY, at), way, Color.WHITE, Color.WHITE,
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)


func _particles(called: StringName, many: int, seconds: float, shader: Shader,
		moves: ParticleProcessMaterial) -> GPUParticles3D:
	var made: GPUParticles3D = GPUParticles3D.new()
	made.name = called
	made.amount = many
	made.lifetime = seconds
	made.local_coords = false
	made.emitting = false
	made.process_material = moves
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visibility_aabb = AABB(Vector3(-200, -80, -200), Vector3(400, 100, 400))
	var quad: QuadMesh = QuadMesh.new()
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = shader
	quad.material = paint
	made.draw_pass_1 = quad
	add_child(made)
	return made


static func _rising() -> ParticleProcessMaterial:
	var moves: ParticleProcessMaterial = ParticleProcessMaterial.new()
	moves.gravity = Vector3(0.0, 1.9, 0.0)
	moves.damping_min = 1.0
	moves.damping_max = 2.0
	moves.scale_min = 0.005
	moves.scale_max = 0.032
	moves.lifetime_randomness = 0.6
	moves.turbulence_enabled = true
	moves.turbulence_noise_strength = 0.7
	moves.turbulence_noise_scale = 1.4
	moves.turbulence_influence_min = 0.04
	moves.turbulence_influence_max = 0.12
	return moves


static func _settling() -> ParticleProcessMaterial:
	var moves: ParticleProcessMaterial = ParticleProcessMaterial.new()
	moves.gravity = Vector3(0.0, -0.10, 0.0)
	moves.damping_min = 0.6
	moves.damping_max = 1.0
	moves.scale_min = 0.5
	moves.scale_max = 1.2
	moves.angle_min = -180.0
	moves.angle_max = 180.0
	return moves


func _add_specks() -> void:
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = QuadMesh.new()
	many.instance_count = 4000
	many.visible_instance_count = specks
	_random.seed = 7
	for i: int in many.instance_count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(_random.randf(), _random.randf(), _random.randf(),
				_random.randf()))
	_cloud_paint.shader = SPECKS
	_cloud = MultiMeshInstance3D.new()
	_cloud.name = "Specks"
	_cloud.multimesh = many
	_cloud.material_override = _cloud_paint
	_cloud.custom_aabb = AABB(Vector3.ONE * -14.0, Vector3.ONE * 28.0)
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cloud)


func _add_glass() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "OnTheLens"
	layer.layer = -10
	_glass = ColorRect.new()
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass_paint.shader = ON_THE_LENS
	_glass.material = _glass_paint
	_glass.visible = false
	layer.add_child(_glass)
	add_child(layer)
