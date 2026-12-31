class_name ReefSurfSpray
extends Node3D
## The spray off the reef's shore waves (#1143). On the beach it follows each crest, a narrow
## strip at a time, and as the crest falls drops and torn mist lift off it, more from a taller
## wave. Where the swell meets a rock face, it slaps up it and falls back. Two sets of particles
## serve the whole shore, and nothing is made for a camera too far off to see it.

const SPRAY: Shader = preload("res://shaders/reef/reef_surf_spray.gdshader")
## The open beach: the stretch of x the crests are followed along, in this many strips.
const BEACH_FROM: float = -20.0
const BEACH_TO: float = -8.0
const STRIPS: int = 20
## A crest is picked up out here and followed in as far as here, by z.
const OUT_Z: float = -9.0
const IN_Z: float = 3.0
## How many strips are looked at in a frame.
const EACH_FRAME: int = 5
## A wave no taller than this throws nothing, and one this tall all there is, in metres.
const LEAST_TALL: float = 0.2
const FULL_TALL: float = 0.55
## A crest is falling once it is this broken.
const FALLING: float = 0.45
## What a strip throws in a second, at its most.
const DROPS: float = 75.0
const PUFFS: float = 24.0
## Where the swell slaps rock: a place on the face at the waterline, and the way out from it.
const ROCKS: Array[Vector2] = [Vector2(-30.0, 12.8), Vector2(-22.0, 0.0), Vector2(-18.0, 2.4),
		Vector2(-4.0, 6.2), Vector2(10.0, -1.7), Vector2(20.0, 6.3), Vector2(38.0, 12.8)]
## The way out to sea from a face, x and z: the swell comes straight in at all of them.
const OUT: Vector2 = Vector2(0.0, -1.0)
## A slap goes on for about this long, in seconds.
const SLAP: float = 0.35
## Nothing is thrown for a camera further off than this, in metres.
const FAR: float = 70.0

@export var sea: ReefSea
@export var optics: ReefOptics


## One strip of the beach's crest, or one rock face.
class Place:
	extends RefCounted

	var spot: Vector2
	## The wave it last threw for, and the one it has seen all the way in.
	var thrown: int = -1
	var done: int = -1
	## How much is left to throw, 0 to 1.
	var left: float = 0.0
	var behind: float = 99.0
	## How tall the wave that is slapping a rock was.
	var tall: float = 0.0
	var looked: float = 0.0
	## Drops and puffs owed, in parts of one.
	var drops: float = 0.0
	var puffs: float = 0.0


# One windward shelf, with its own rise and fall in the swell.
class Ledge:
	extends RefCounted

	var spot: Vector2
	var spill: float
	var burst := 0.0
	var sent := 0
	var force := 0.0
	var drained := false

	func _init(at: Vector2, direction: float) -> void:
		spot = at
		spill = direction


var _ledges: Array[Ledge] = []

var _strips: Array[Place] = []
var _rocks: Array[Place] = []
var _drops: GPUParticles3D
var _spindrift: GPUParticles3D
var _mist: GPUParticles3D
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0
var _next: int = 0
var _next_rock: int = 0
var _lit_in: float = 0.0


func _ready() -> void:
	process_priority = 60
	_drops = _particles(&"Drops", 1100, 1.3, 0.0, 5, _falling())
	_mist = _particles(&"Mist", 360, 1.9, 1.0, 4, _drifting())
	for i: int in STRIPS:
		var strip: Place = Place.new()
		strip.spot = Vector2(lerpf(BEACH_FROM, BEACH_TO, (i + 0.5) / STRIPS), OUT_Z)
		_strips.append(strip)
	for spot: Vector2 in ROCKS:
		var rock: Place = Place.new()
		rock.spot = spot
		_rocks.append(rock)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if sea == null or optics == null or optics.look == null or camera == null:
		return
	_time += delta
	_lit_in -= delta
	if _lit_in <= 0.0:
		_lit_in = 0.5
		_light()
	var eye: Vector3 = camera.global_position
	for ledge: Ledge in _ledges:
		_break_over_ledge(ledge, eye, delta)
	var middle: Vector2 = Vector2((BEACH_FROM + BEACH_TO) * 0.5, 0.0)
	if Vector2(eye.x, eye.z).distance_to(middle) < FAR:
		for i: int in EACH_FRAME:
			_follow(_strips[_next])
			_next = (_next + 1) % _strips.size()
	# One rock a frame is looked at, and every slap under way goes on.
	var seen: Place = _rocks[_next_rock]
	_next_rock = (_next_rock + 1) % _rocks.size()
	if Vector2(eye.x, eye.z).distance_to(seen.spot) < FAR:
		_watch(seen)
	for rock: Place in _rocks:
		if rock.left > 0.04:
			_slap(rock, delta)


# The two feet of the arch break at different times. The spray falls
# to either side of the channel, leaving the opening clear.
func watch_arch(origin: Vector3) -> void:
	if not _spindrift:
		var spray := _falling()
		spray.scale_min = 0.09
		spray.scale_max = 0.18
		_spindrift = _particles(&"Spindrift", 580, 1.55, 0.0, 5, spray)
	var centre := Vector2(origin.x, origin.z)
	_ledges.assign([Ledge.new(centre + Vector2(10.16, -0.95), 1.0),
			Ledge.new(centre + Vector2(6.68, -1.65), -1.0)])


# A rising swell can strike once, then has to drain before the next break.
func _break_over_ledge(ledge: Ledge, eye: Vector3, delta: float) -> void:
	if Vector2(eye.x, eye.z).distance_squared_to(ledge.spot) > FAR * FAR:
		ledge.burst = 0.0
		ledge.drained = false
		return
	var level := sea.height_at(ledge.spot)
	if level < 0.02:
		ledge.drained = true
	if ledge.drained and level > 0.12 and ledge.burst <= 0.0:
		ledge.drained = false
		ledge.burst = 0.64
		ledge.sent = 0
		ledge.force = 0.0
	if ledge.burst <= 0.0:
		return
	ledge.burst = maxf(0.0, ledge.burst - delta)
	ledge.force = maxf(ledge.force, smoothstep(0.07, 0.34, level))
	var total := int(414.0 * ledge.force * (1.0 - smoothstep(0.0, 0.64, ledge.burst)))
	while ledge.sent < total:
		ledge.sent += 1
		var span := _random.randf_range(-1.0, 1.0)
		var at := Vector3(ledge.spot.x + 0.73 * span, level + 0.15, ledge.spot.y + 0.44 * span)
		var push := Vector3(0.68 * ledge.spill, 0.0, -1.04) * _random.randf_range(0.15, 1.0) \
				+ Vector3(1.49 * span, 0.0, 0.54 * span)
		var rise := (1.0 - 0.25 * absf(span)) * _random.randf_range(0.74, 1.01) \
				* lerpf(0.67, 1.0, ledge.force)
		if ledge.spill < 0.0:
			rise *= 0.89
		if ledge.sent % 3 == 0:
			_put(_mist, at, Vector3.UP * rise * 7.6 + push * 0.6)
		else:
			_put(_spindrift, at, Vector3.UP * rise * 11.1 + push)


# Moves a strip to where its crest is now, and throws what the crest owes since it was last seen.
func _follow(strip: Place) -> void:
	var since: float = minf(_time - strip.looked, 0.1)
	strip.looked = _time
	var wave: ReefSurf = sea.surf_at(strip.spot)
	if wave.number == strip.done or wave.tall <= 0.0:
		strip.spot.y = OUT_Z
		strip.left = 0.0
		return
	# The crest is as far on from here as it has gone by.
	var step: float = clampf(wave.behind * wave.way.y, -1.2, 1.2)
	strip.spot.y = clampf(strip.spot.y + step, OUT_Z, IN_Z)
	if strip.spot.y >= IN_Z or ReefBed.at(strip.spot).x > -0.12:
		strip.done = wave.number
		return
	strip.left *= exp(-since * 1.7)
	if absf(wave.behind) > 0.7:
		return
	if wave.broken >= FALLING and strip.thrown != wave.number:
		strip.thrown = wave.number
		# Some stretches of a crest go up more than others, and never the same ones twice.
		var own: float = _chance(int(strip.spot.x * 13.0) + wave.number * 101)
		strip.left = _size(wave.tall) * lerpf(0.25, 1.35, own * own)
	if strip.left < 0.04:
		return
	strip.drops += DROPS * strip.left * since
	strip.puffs += PUFFS * strip.left * since
	var top: float = sea.height_at(strip.spot)
	var half: float = (BEACH_TO - BEACH_FROM) / STRIPS * 1.2
	var along: Vector3 = Vector3(wave.way.x, 0.0, wave.way.y) * wave.pace
	var up: float = 0.9 + 1.7 * minf(strip.left, 1.0)
	while strip.drops >= 1.0:
		strip.drops -= 1.0
		var from: Vector3 = Vector3(strip.spot.x + _random.randf_range(-half, half),
				top + _random.randf_range(-0.04, 0.08),
				strip.spot.y + _random.randf_range(-0.3, 0.15))
		_put(_drops, from, along * _random.randf_range(0.35, 0.85) + Vector3(
				_random.randf_range(-0.4, 0.4), up * _random.randf_range(0.25, 1.15),
				_random.randf_range(-0.5, 0.2)))
	while strip.puffs >= 1.0:
		strip.puffs -= 1.0
		var from: Vector3 = Vector3(strip.spot.x + _random.randf_range(-half, half),
				top + _random.randf_range(0.02, 0.18),
				strip.spot.y + _random.randf_range(-0.35, 0.1))
		_put(_mist, from, along * _random.randf_range(0.75, 1.05) + Vector3(
				_random.randf_range(-0.2, 0.2), up * _random.randf_range(0.1, 0.38), 0.0))


# Watches the water just off a face for a crest to arrive.
func _watch(rock: Place) -> void:
	var wave: ReefSurf = sea.surf_at(rock.spot + OUT * 0.7)
	if wave.passed_since(rock.behind):
		rock.left = _size(wave.tall)
		rock.tall = wave.tall
	rock.behind = wave.behind


# Throws this frame's share of a slap up the face, to fall back.
func _slap(rock: Place, delta: float) -> void:
	var much: float = rock.left * minf(delta / SLAP * 2.0, 1.0)
	rock.left -= much
	var top: float = sea.height_at(rock.spot + OUT * 0.2)
	var tall: float = 2.4 + 2.6 * rock.tall / FULL_TALL
	var out: Vector3 = Vector3(OUT.x, 0.0, OUT.y)
	var side: Vector3 = out.cross(Vector3.UP)
	rock.drops += 220.0 * much
	rock.puffs += 40.0 * much
	while rock.drops >= 1.0:
		rock.drops -= 1.0
		var across: float = _random.randf_range(-0.9, 0.9)
		var from: Vector3 = Vector3(rock.spot.x, top, rock.spot.y) + side * across \
				+ out * _random.randf_range(0.05, 0.4)
		# Highest in the middle of the slap.
		var up: float = tall * _random.randf_range(0.3, 1.1) * (1.0 - 0.4 * absf(across))
		_put(_drops, from, Vector3.UP * up + out * _random.randf_range(0.0, 1.1)
				+ side * (across * 0.8 + _random.randf_range(-0.3, 0.3)))
	while rock.puffs >= 1.0:
		rock.puffs -= 1.0
		var from: Vector3 = Vector3(rock.spot.x, top + 0.1, rock.spot.y) \
				+ side * _random.randf_range(-0.8, 0.8) + out * 0.25
		_put(_mist, from, Vector3.UP * tall * _random.randf_range(0.15, 0.55)
				+ out * _random.randf_range(0.1, 0.6))


# How much of the most a wave this tall throws: the small ones of a set, next to nothing.
static func _size(tall: float) -> float:
	var much: float = clampf((tall - LEAST_TALL) / (FULL_TALL - LEAST_TALL), 0.0, 1.0)
	return much * much * (3.0 - 2.0 * much)


static func _chance(of: int) -> float:
	return fposmod(sin(of * 12.9898) * 43758.5453, 1.0)


func _put(into: GPUParticles3D, at: Vector3, way: Vector3) -> void:
	into.emit_particle(Transform3D(Basis.IDENTITY, at), way, Color.WHITE, Color.WHITE,
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)


# The day's own light on the water, as the swimmer's splashes take it, but never so dark: against
# a night sky, spray as dim as the sea looks like smoke.
func _light() -> void:
	var look: ReefLook = optics.look
	var bright: float = clampf(look.daylight * 0.75, 0.55, 1.0)
	var lit: Color = look.sunlight.lerp(Color.WHITE, 0.55) * minf(bright * 1.25, 1.0)
	var shade: Color = (look.sky_glow.lerp(look.water_glow, 0.5) * bright * 0.95).lerp(lit, 0.35)
	for set_of: GPUParticles3D in [_drops, _mist, _spindrift]:
		if not set_of:
			continue
		var paint: ShaderMaterial = set_of.draw_pass_1.surface_get_material(0) as ShaderMaterial
		var gain := 1.4 if set_of == _spindrift else 1.0
		paint.set_shader_parameter(&"lit", Color(lit.r * gain, lit.g * gain, lit.b * gain, 1.0))
		paint.set_shader_parameter(&"shade", Color(shade.r, shade.g, shade.b, 1.0))


func _particles(called: StringName, many: int, seconds: float, mist: float, over: int,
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
	paint.shader = SPRAY
	paint.set_shader_parameter(&"mist", mist)
	paint.set_shader_parameter(&"strength", 0.34 if mist > 0.5 else 0.78)
	# After the sea, which would otherwise paint over it.
	paint.render_priority = over
	quad.material = paint
	made.draw_pass_1 = quad
	add_child(made)
	optics.unseen_from_under(made)
	return made


static func _falling() -> ParticleProcessMaterial:
	var moves: ParticleProcessMaterial = ParticleProcessMaterial.new()
	moves.particle_flag_align_y = true
	moves.gravity = Vector3(0.0, -7.5, -0.5)
	moves.damping_min = 0.3
	moves.damping_max = 0.9
	moves.scale_min = 0.035
	moves.scale_max = 0.1
	moves.lifetime_randomness = 0.4
	return moves


# Mist hardly falls, soon loses the wave's push, and is blown back off the top.
static func _drifting() -> ParticleProcessMaterial:
	var moves: ParticleProcessMaterial = ParticleProcessMaterial.new()
	moves.particle_flag_align_y = true
	moves.gravity = Vector3(0.1, -0.9, -1.1)
	moves.damping_min = 0.5
	moves.damping_max = 1.0
	moves.scale_min = 0.4
	moves.scale_max = 0.95
	moves.lifetime_randomness = 0.4
	return moves
