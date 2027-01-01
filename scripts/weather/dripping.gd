class_name Dripping
extends Node3D
## Water still coming off someone who has just come in out of a downpour (#834):
## drops from the brim, the sleeves and the hem, and a wet patch where they
## stand. It goes on for as long as they are streaming ([member Soaking.streaming])
## and dries up with it. A child of the character's body.

const BROOK: float = 26.0
const PATCH: float = 0.36

var soaking: Soaking
## Whether a wet patch spreads where they stand: only on a flat floor indoors.
var puddles: bool = true
var _falling: CPUParticles3D
var _patch: MeshInstance3D
var _coat: StandardMaterial3D
var _stood: Vector3
var _spread: float = 0.0


## Sets [param who] streaming, from drenched.
static func start(body: Node3D, who: Soaking) -> Dripping:
	var drips: Dripping = Dripping.new()
	drips.soaking = who
	who.soaked = 1.0
	who.streaming = 1.0
	body.add_child(drips)
	return drips


## Drips off [param who] as far up as the water came, for as long as it takes (#1210).
static func off(body: Node3D, who: Soaking) -> Dripping:
	var drips: Dripping = Dripping.new()
	drips.soaking = who
	drips.puddles = false
	body.add_child(drips)
	return drips


## How hard it's dripping, [param dipped] wet from the water: fast at first, and soon only
## now and then, long before they're dry.
static func flow_of(dipped: float) -> float:
	return smoothstep(0.72, 1.0, dipped)


func _ready() -> void:
	_falling = CPUParticles3D.new()
	_falling.amount = int(BROOK)
	_falling.lifetime = 0.42
	_falling.local_coords = false
	_falling.gravity = Vector3(0, -9.8, 0)
	_falling.initial_velocity_max = 0.05
	_falling.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_falling.emission_ring_axis = Vector3.UP
	_falling.emission_ring_radius = 0.16
	_falling.emission_ring_inner_radius = 0.1
	_falling.emission_ring_height = 0.3
	_falling.scale_amount_min = 0.6
	_falling.scale_amount_max = 1.2
	var drop: SphereMesh = SphereMesh.new()
	drop.radius = 0.0026
	drop.height = 0.02
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = _water(Color(0.7, 0.8, 0.95, 0.75))
	_falling.mesh = drop
	add_child(_falling)
	_falling.position.y = 0.6
	if not puddles:
		return
	_patch = MeshInstance3D.new()
	_patch.top_level = true
	_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE
	_coat = _water(Color(0.03, 0.035, 0.05, 0.62))
	_coat.albedo_texture = _blot()
	sheet.material = _coat
	_patch.mesh = sheet
	add_child(_patch)
	_stood = global_position


func _process(delta: float) -> void:
	if not puddles:
		_drip_off()
		return
	var flow: float = soaking.streaming
	_falling.emitting = flow > 0.12
	_falling.speed_scale = 0.7 + 0.3 * flow
	# The patch starts again wherever they stop.
	if global_position.distance_to(_stood) > 0.25:
		_stood = global_position
		_spread = 0.12
	_spread = minf(1.0, _spread + delta * 0.09 * flow)
	_patch.global_position = _stood + Vector3.UP * 0.012
	_patch.scale = Vector3.ONE * lerpf(0.2, PATCH * 2.4, _spread)


# From the wet part only: the hem and the legs after a paddle, all of them after a swim.
func _drip_off() -> void:
	if soaking.dipped <= 0.0:
		queue_free()
		return
	var flow: float = flow_of(soaking.dipped)
	var high: float = soaking.waterline / maxf(global_basis.y.length(), 0.01)
	# Fewer and fewer, never all at once.
	_falling.emitting = is_visible_in_tree() and randf() < flow
	_falling.position.y = high * 0.5
	_falling.emission_ring_height = high * 0.8
	_falling.emission_ring_radius = minf(0.16, soaking.tall * 0.13)
	_falling.emission_ring_inner_radius = _falling.emission_ring_radius * 0.6


func _water(colour: Color) -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = colour
	coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coat.roughness = 0.06
	coat.metallic_specular = 0.9
	return coat


# A ragged blot, darkest in the middle.
func _blot() -> ImageTexture:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.045
	var picture: Image = Image.create_empty(96, 96, true, Image.FORMAT_RGBA8)
	for y: int in 96:
		for x: int in 96:
			var out: float = Vector2(x - 47.5, y - 47.5).length() / 47.5
			var edge: float = 0.72 + 0.3 * noise.get_noise_2d(x, y)
			picture.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(edge - 0.14, edge, out)))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)
