class_name ReefKit
extends RefCounted
## The reef's own pieces (#1143): the models in assets/placeholder/reef and what they're painted
## with. Everything in the reef shares one shader and a handful of materials.

const FOLDER: String = "res://assets/placeholder/reef/%s.glb"
const SHADER: Shader = preload("res://shaders/reef/reef_kit.gdshader")
## Pieces that sway, and how far their tips go in metres. Any other is stone or coral.
const SWAYS: Dictionary[String, float] = {
	"kelp_tall": 0.55, "kelp_low": 0.22, "eelgrass": 0.16, "ribbon_weed": 0.12,
	"coral_fan": 0.07, "anemone": 0.05,
}
## Pieces only a camera looks at: the reef's roof map and its shadows leave them out.
const GROWTH_LAYER: int = 1 << 18

static var _meshes: Dictionary[String, Mesh] = {}
static var _paints: Dictionary[String, ShaderMaterial] = {}


## The model called [param piece], such as "rock_arch".
static func mesh(piece: String) -> Mesh:
	if not _meshes.has(piece):
		var found: Mesh = null
		if ResourceLoader.exists(FOLDER % piece):
			var scene: Node = (load(FOLDER % piece) as PackedScene).instantiate()
			for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
				found = (node as MeshInstance3D).mesh
			scene.free()
		if found == null:
			push_warning("ReefKit: there's no piece called '%s'." % piece)
		_meshes[piece] = found
	return _meshes[piece]


static func paint(piece: String) -> ShaderMaterial:
	var kind: String = piece if SWAYS.has(piece) else ("rock" if piece.begins_with("rock_") else "stone")
	if piece.begins_with("chain_"):
		kind = "iron"
	if not _paints.has(kind):
		var made: ShaderMaterial = ShaderMaterial.new()
		made.shader = SHADER
		made.set_shader_parameter(&"brush", _brush())
		made.set_shader_parameter(&"rock", 1.0 if kind == "rock" else 0.0)
		if kind == "iron":
			# Seen across a long way of bright water, only its darkness shows.
			made.set_shader_parameter(&"shade", 0.42)
		if SWAYS.has(piece):
			made.set_shader_parameter(&"sway", SWAYS[piece])
			made.set_shader_parameter(&"lets_light_through", 0.55)
			made.set_shader_parameter(&"brush_depth", 0.15)
		_paints[kind] = made
	return _paints[kind]


## Tells the reef where the swimmer is: weed leans aside, and nothing hides them.
static func part_for(swimmer_at: Vector3, flow: Vector3) -> void:
	for kind: String in _paints:
		_paints[kind].set_shader_parameter(&"swimmer_at", swimmer_at)
		if SWAYS.has(kind):
			_paints[kind].set_shader_parameter(&"swimmer_flow", flow)


static func _brush() -> Texture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 40.0
	var made: NoiseTexture2D = NoiseTexture2D.new()
	made.width = 256
	made.height = 256
	made.seamless = true
	made.generate_mipmaps = true
	made.noise = noise
	return made
