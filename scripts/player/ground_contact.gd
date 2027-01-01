extends Node
## The shared player owns cadence. Sound, kicked-up material and the wake
## all start at the same contact, even when the deck is moving underneath.

signal sounded(surface: StringName, landing: bool, skid: bool)

const Surface = preload("res://scripts/player/step_surface.gd")
const Foley = preload("res://scripts/player/step_sound.gd")
const VOICES: int = 3

var _player: Player3D
var _model: CharacterModel
var _previous: Vector3 = Vector3.ZERO
var _phase: float = -1.0
var _distance: float = 0.0
var _left: bool = true
var _cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _takes: Dictionary[StringName, int] = {}
var _voices: Array[AudioStreamPlayer] = []
var _grains: Array[CPUParticles3D] = []
var _next: int = 0


func _ready() -> void:
	if Seeding.is_on():
		_rng.seed = Seeding.seed_for(self, &"ground_contact")
	process_physics_priority = 5
	_player = get_parent() as Player3D
	_model = _player.get_node_or_null("Model/Character") as CharacterModel
	_player.landed.connect(_land)
	_player.mantle_started.connect(_mantle)
	Foley.prepare()
	# Three reusable voices and emitters let the previous foot finish fading.
	# Made now, while the scene loads, rather than at the first step.
	for foot: int in VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		var dust: CPUParticles3D = _emitter()
		add_child(dust)
		_grains.append(dust)


func _exit_tree() -> void:
	Foley.finish()


func _mantle(seconds: float, _lip: Vector3) -> void:
	reset()
	_cooldown = seconds


func reset() -> void:
	_previous = Vector3.ZERO
	_phase = -1.0
	_distance = 0.0
	_cooldown = 0.0


func _physics_process(delta: float) -> void:
	if not _player.controls_enabled or not _player.is_on_floor() or _player.is_dodging() \
			or _player.is_stumbling() or not _player.is_visible_in_tree() or _player.jumping:
		reset()
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	var motion: Vector3 = _player.travel
	var speed: float = motion.length()
	var last: Vector3 = _previous
	_previous = motion
	var pivot: bool = not is_instance_valid(_player.lock_target) \
			and last.normalized().dot(_player.facing) < -0.6
	var braking: bool = last.length() >= 2.6 and (not _player.is_walking or pivot)
	if braking and _cooldown < 0.08:
		_previous = Vector3.ZERO
		_contact(_player.global_position, last, false, true)
		_cooldown = 0.18
	if speed < 0.18 or not _player.is_walking:
		_phase = -1.0
		_distance = 0.0
		return
	var cycle: float = _model.step_cycle() if _model != null else -1.0
	var plant: bool = false
	if cycle >= 0.0:
		# Measured heel plants in Walk and Jog_Fwd. Ignore jumps on clip changes.
		if _phase >= 0.0 and fposmod(cycle - _phase, 1.0) < 0.45:
			_left = cycle >= 0.25 and cycle < 0.75
			plant = _left != (_phase >= 0.25 and _phase < 0.75)
		_distance = 0.0
	elif _model == null or _model.skeleton == null:
		_distance += speed * delta
		if _distance >= lerpf(0.52, 1.18, smoothstep(0.0, 5.6, speed)):
			plant = true
			_distance = 0.0
			_left = not _left
	_phase = cycle
	if not plant or _cooldown > 0.0:
		return
	var point: Vector3 = _player.global_position
	if _model != null and _model.skeleton != null:
		point = _model.footprint(_left)
	else:
		point += motion.normalized().cross(Vector3.UP) * (-0.1 if _left else 0.1)
	_contact(point, motion, false, false)
	_cooldown = 0.105


## Sounds and scatters a landing from [param drop] metres up, for a flight the player's own
## [signal Player3D.landed] doesn't cover.
func land(drop: float) -> void:
	_land(drop, _player.global_position)


func _land(drop: float, _takeoff: Vector3) -> void:
	reset()
	if drop > 18.0 or not _player.controls_enabled or not _player.is_visible_in_tree():
		return
	_contact(_player.global_position, _player.travel, true, false, drop)
	_cooldown = 0.15


func _contact(point: Vector3, motion: Vector3, landing: bool, skid: bool,
		drop: float = 0.0) -> void:
	var surface: StringName = Surface.at(_player, point)
	var force: float = smoothstep(0.0, 5.6, motion.length())
	if landing:
		force = clampf(0.7 + drop * 0.06, 0.7, 1.0)
	var sound: AudioStreamPlayer = _voices[_next]
	var take: int = (_takes.get(surface, 0) + _rng.randi_range(1, Foley.TAKES - 1)) % Foley.TAKES
	_takes[surface] = take
	sound.stream = Foley.clip(surface, take)
	sound.volume_db = lerpf(-17.0, -9.0, force)
	sound.pitch_scale = _rng.randf_range(0.94, 1.06) * (0.72 if skid else 1.0)
	sound.play()
	if surface == &"water" and is_instance_valid(_player.shore) and _player.shore.in_shallows(point):
		_player.shore.splash_step(point, motion.length(), landing)
	elif landing or skid or (force > 0.28 and surface != &"wood") or surface == &"water":
		_scatter(_grains[_next], surface, point, motion, force, landing, skid)
	_next = (_next + 1) % VOICES
	if _model != null and _model.treads != null and _model.skeleton != null:
		if landing:
			_model.treads.land(force)
		elif skid:
			_model.treads.skid(motion)
		else:
			_model.treads.step(_left, motion.length())
	sounded.emit(surface, landing, skid)


func _emitter() -> CPUParticles3D:
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.local_coords = false
	dust.top_level = true
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.lifetime = 0.31
	dust.explosiveness = 1.0
	dust.spread = 54.0
	dust.gravity = Vector3.DOWN * 5.5
	dust.angle_max = 180.0
	dust.angular_velocity_max = 260.0
	dust.color_ramp = Gradient.new()
	var grain: SphereMesh = SphereMesh.new()
	grain.radial_segments = 5
	grain.rings = 2
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grain.material = material
	dust.mesh = grain
	return dust


func _scatter(dust: CPUParticles3D, surface: StringName, point: Vector3,
		motion: Vector3, force: float, landing: bool, skid: bool) -> void:
	var shade: Color = Color("c59b6b")
	var size: float = 0.064
	var grain: SphereMesh = dust.mesh as SphereMesh
	grain.height = 1.0
	match surface:
		&"grass":
			shade = Color("a3bc52")
			grain.height = 3.0
			size = 0.028
		&"shingle", &"stone":
			shade = Color("99928a")
			size = 0.035 if surface == &"shingle" else 0.019
		&"water", &"wet_rock":
			shade = Color("b9eeee")
			size = 0.046 if surface == &"water" else 0.024
		&"sand":
			shade = Color("eed1a0")
			size = 0.077
		&"wood":
			shade = Color("d5b584")
			size = 0.022
	var end: Color = shade.lightened(0.32)
	end.a = 0.0
	dust.color_ramp.colors = PackedColorArray([shade, end])
	dust.global_position = point + Vector3.UP * 0.038
	dust.direction = (Vector3.UP + motion.normalized() * (0.8 if skid else -0.52)).normalized()
	dust.initial_velocity_min = 0.44
	dust.initial_velocity_max = 0.85 + force * 0.82
	dust.scale_amount_min = size * 0.42
	dust.scale_amount_max = size
	dust.amount = 13 if landing else (8 if skid else 3 + int(3.0 * force))
	dust.restart()
	dust.emitting = true
