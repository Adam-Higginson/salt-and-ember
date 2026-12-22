extends Node3D
## The cellar under Nell's stairs, in plain greybox (#834): somewhere to go down
## to for the chocolate and the milk, with the kitchen floor for a ceiling. It
## stands apart from the cottage and is reached by a fade.

const NightStage = preload("res://scripts/night/night_stage.gd")
const FLOOR_LIGHT: Shader = preload("res://shaders/floor_light.gdshader")
const STEP: AudioStream = preload("res://assets/audio/combat/footstep02.ogg")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")

## From the cottage: well below it, so neither can be seen from the other.
const OFFSET: Vector3 = Vector3(0, -14, 0)
const HALF_WIDTH: float = 2.4
const DEPTH: float = 7.2
const HEAD_ROOM: float = 2.35
const START: Vector3 = Vector3(0, 0.62, 0.85)
const MILK: Vector3 = Vector3(-1.95, 0.72, -2.9)
const TIN: Vector3 = Vector3(0.35, 1.02, -6.72)
## Where the two upstairs are, along the gaps in the boards. The third comes in
## from the side the front door is on.
const CLEM_AT: float = -1.35
const OTIS_AT: float = -0.55
const THIRD_FROM: float = 2.6
const THIRD_AT: float = 1.0

var _gaps: Array[ShaderMaterial] = []
var _feet: Vector3 = Vector3(CLEM_AT, OTIS_AT, 50.0)
var _dust: CPUParticles3D


func _init() -> void:
	var stone: StandardMaterial3D = NightStage.paint(Color("5b5a5c"))
	var flags: StandardMaterial3D = NightStage.paint(Color("48474a"))
	var wood: StandardMaterial3D = NightStage.paint(Color("4a392c"))
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.add_to_group(&"walkable")
	add_child(body)
	var middle: float = -DEPTH * 0.5
	_block(body, Vector3(0, -0.1, middle + 1.2), Vector3(5.2, 0.2, DEPTH + 2.6), flags)
	_block(body, Vector3(-HALF_WIDTH - 0.15, 1.6, middle + 1.2),
			Vector3(0.3, 3.6, DEPTH + 2.6), stone)
	_block(body, Vector3(HALF_WIDTH + 0.15, 1.6, middle + 1.2),
			Vector3(0.3, 3.6, DEPTH + 2.6), stone)
	_block(body, Vector3(0, 1.6, -DEPTH - 0.1), Vector3(5.2, 3.6, 0.3), stone)
	_block(body, Vector3(0, HEAD_ROOM + 0.1, middle - 0.1), Vector3(5.2, 0.16, DEPTH), wood)
	_block(body, Vector3(0, 3.3, 1.2), Vector3(5.2, 0.2, 2.6), stone)
	_block(body, Vector3(-1.6, 1.6, 1.2), Vector3(1.6, 3.6, 2.2), stone)
	_block(body, Vector3(1.6, 1.6, 1.2), Vector3(1.6, 3.6, 2.2), stone)
	_block(body, Vector3(0, 2.95, -0.02), Vector3(5.2, 1.0, 0.2), stone)
	for i: int in 6:
		_block(body, Vector3(0, 0.1 + 0.1 * i, 0.4 + 0.3 * i), Vector3(1.6, 0.2 + 0.2 * i, 0.3), wood)
	_block(body, Vector3(0, 1.7, 2.35), Vector3(1.6, 3.4, 0.2), wood)
	# Joists, then two gaps between the boards for the light to come through.
	for i: int in 4:
		_block(null, Vector3(0, HEAD_ROOM - 0.06, -0.9 - 1.3 * i), Vector3(5.0, 0.17, 0.14), wood)
	for z: float in [-5.75, -6.2]:
		_gaps.append(_gap(z))
	_dress(body, wood)
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 26
	_dust.lifetime = 2.4
	_dust.explosiveness = 0.55
	_dust.direction = Vector3.DOWN
	_dust.spread = 14.0
	_dust.gravity = Vector3(0, -0.55, 0)
	_dust.initial_velocity_max = 0.2
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.14, 0.01, 0.2)
	var mote: SphereMesh = SphereMesh.new()
	mote.radius = 0.006
	mote.height = 0.012
	mote.radial_segments = 6
	mote.rings = 3
	mote.material = NightStage.paint(Color("cbb48c"), 0.5)
	_dust.mesh = mote
	add_child(_dust)


func _dress(body: StaticBody3D, wood: StandardMaterial3D) -> void:
	# The pantry shelf at the far end.
	for y: float in [0.45, 0.98, 1.5]:
		_block(body, Vector3(0.2, y, -6.75), Vector3(3.4, 0.05, 0.5), wood)
	for x: float in [-1.5, 1.9]:
		_block(body, Vector3(x, 0.95, -6.75), Vector3(0.07, 1.9, 0.5), wood)
	var glass: Array[Color] = [Color("7a2b2b"), Color("a5632a"), Color("54602f"), Color("8b8376")]
	for i: int in 17:
		# Leave a space round the tin.
		var at: Vector3 = Vector3(-1.25 + 0.36 * (i % 9), 0.98 if i < 9 else 1.5, -6.72)
		if absf(at.x - TIN.x) < 0.24 and i < 9:
			continue
		var jar: MeshInstance3D = NightStage.round_part(0.06, 0.07, 0.17 + 0.03 * (i % 3),
				NightStage.paint(glass[(i * 5) % glass.size()]))
		add_child(jar)
		jar.position = at + Vector3.UP * 0.12
	# Hams and herbs on hooks. They hang at head height, about as wide as people.
	var meat: StandardMaterial3D = NightStage.paint(Color("58332b"))
	var cloth: StandardMaterial3D = NightStage.paint(Color("6e675a"))
	for hook: Vector3 in [Vector3(-1.7, 0, -1.5), Vector3(1.75, 0, -2.3), Vector3(-1.75, 0, -4.5),
			Vector3(1.55, 0, -4.1), Vector3(1.95, 0, -3.2)]:
		var ham: MeshInstance3D = MeshInstance3D.new()
		var shape: CapsuleMesh = CapsuleMesh.new()
		shape.radius = 0.17
		shape.height = 0.85
		shape.material = meat if hook.x > 0 else cloth
		ham.mesh = shape
		add_child(ham)
		ham.position = hook + Vector3.UP * 1.6
		var cord: MeshInstance3D = NightStage.round_part(0.008, 0.008, 0.4, wood)
		add_child(cord)
		cord.position = hook + Vector3.UP * 2.15
	_block(body, Vector3(-2.0, 0.34, -2.9), Vector3(0.75, 0.68, 0.9), wood)
	for at: Vector3 in [Vector3(1.9, 0.25, -1.2), Vector3(1.5, 0.22, -0.85), Vector3(-1.9, 0.24, -5.7)]:
		var sack: MeshInstance3D = MeshInstance3D.new()
		var round_sack: SphereMesh = SphereMesh.new()
		round_sack.radius = 0.32
		round_sack.height = 0.58
		round_sack.material = cloth
		sack.mesh = round_sack
		add_child(sack)
		sack.position = at


func _block(body: StaticBody3D, at: Vector3, size: Vector3, coat: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = coat
	part.mesh = box
	part.position = at
	add_child(part)
	if body == null:
		return
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	shape.position = at
	body.add_child(shape)


func _gap(z: float) -> ShaderMaterial:
	var light: ShaderMaterial = ShaderMaterial.new()
	light.shader = FLOOR_LIGHT
	light.set_shader_parameter(&"feet", _feet)
	var strip: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(HALF_WIDTH * 2.0 - 0.3, 0.01, 0.022)
	box.material = light
	strip.mesh = box
	strip.position = Vector3(0, HEAD_ROOM + 0.012, z)
	add_child(strip)
	return light


## Moves one pair of feet (0 Clem, 1 Otis, 2 the third) along the boards.
func tread(who: int, to: float, heavy: bool = false) -> void:
	_feet[who] = to
	for light: ShaderMaterial in _gaps:
		light.set_shader_parameter(&"feet", _feet)
	var spot: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	add_child(spot)
	spot.position = Vector3(to, HEAD_ROOM, -5.9)
	spot.stream = HEAVY if heavy else STEP
	spot.pitch_scale = 0.62 if heavy else 1.25
	spot.volume_db = 0.0 if heavy else -11.0
	spot.unit_size = 5.0
	spot.finished.connect(spot.queue_free)
	spot.play()


func dust(at: float) -> void:
	_dust.position = Vector3(at, HEAD_ROOM - 0.02, -5.95)
	_dust.restart()
