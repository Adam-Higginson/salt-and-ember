class_name GulletLook
extends RefCounted
## The materials everything in the Gullet's cistern is made of (#1180), and the noise they share.

const STONE: Shader = preload("res://shaders/gullet/wet_stone.gdshader")
const EYE: Shader = preload("res://shaders/gullet/eye.gdshader")
const FEELER: Shader = preload("res://shaders/gullet/feeler.gdshader")
const THROAT: Shader = preload("res://shaders/gullet/throat.gdshader")
const FALLS: Shader = preload("res://shaders/gullet/shell_falls.gdshader")
const SPUME: Shader = preload("res://shaders/gullet/spume.gdshader")

## How high the water stands, on the map, for the stone that is wet by it. Set before any is made.
static var water: float = GulletArena.WATER
static var _grain: NoiseTexture2D
static var _cells: NoiseTexture2D


static func make(shader: Shader) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter(&"grain", grain())
	look.set_shader_parameter(&"cells", cells())
	return look


## Basalt. [param sculpt]: a model's own material, whose picture shows through.
static func stone(sculpt: BaseMaterial3D = null, moves: bool = false) -> ShaderMaterial:
	var look: ShaderMaterial = make(STONE)
	if sculpt != null and sculpt.albedo_texture != null:
		look.set_shader_parameter(&"has_sculpt", 1.0)
		look.set_shader_parameter(&"sculpt", sculpt.albedo_texture)
		look.set_shader_parameter(&"sculpt_normal", sculpt.normal_texture)
	look.set_shader_parameter(&"moves", 1.0 if moves else 0.0)
	look.set_shader_parameter(&"water_level", water)
	return look


static func grain() -> NoiseTexture2D:
	if _grain == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.frequency = 0.012
		noise.fractal_octaves = 5
		_grain = _sheet(noise)
	return _grain


## Dark along the edges between cells.
static func cells() -> NoiseTexture2D:
	if _cells == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.018
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 26.0
		noise.domain_warp_frequency = 0.014
		_cells = _sheet(noise)
	return _cells


static func _sheet(noise: FastNoiseLite) -> NoiseTexture2D:
	var sheet: NoiseTexture2D = NoiseTexture2D.new()
	sheet.width = 512
	sheet.height = 512
	sheet.seamless = true
	sheet.noise = noise
	return sheet


## Spray or mist. [param area] is half the box it comes from, and [param up] how fast it leaves.
static func spume(count: int, lasts: float, area: Vector3, up: Vector2, falls: float,
		size: Vector2, tint: Color, torn: float) -> GPUParticles3D:
	var puffs: GPUParticles3D = GPUParticles3D.new()
	puffs.amount = count
	puffs.lifetime = lasts
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var moves: ParticleProcessMaterial = ParticleProcessMaterial.new()
	moves.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	moves.emission_box_extents = area
	moves.direction = Vector3.UP
	moves.spread = 32.0
	moves.initial_velocity_min = up.x
	moves.initial_velocity_max = up.y
	moves.gravity = Vector3.DOWN * falls
	moves.scale_min = size.x
	moves.scale_max = size.y
	moves.color = tint
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = fade
	moves.color_ramp = ramp
	puffs.process_material = moves
	var card: QuadMesh = QuadMesh.new()
	card.material = make(SPUME)
	(card.material as ShaderMaterial).set_shader_parameter(&"torn", torn)
	puffs.draw_pass_1 = card
	puffs.visibility_aabb = AABB(-area - Vector3(8, 4, 8), (area + Vector3(8, 8, 8)) * 2)
	return puffs
