class_name IslandLeaves
extends RefCounted
## The one look for the island's plants: swaps the Quaternius kit's own
## materials for the island leaf shader ([code]shaders/island_leaf.gdshader[/code]).
## Its leaf "colour masks" (flat red blobs, files ending [code]_C.png[/code])
## are drawn olive; the green leaf and grass textures are tinted towards the
## same olive; bark, flowers and rock keep their own colours. Materials are
## shared: every plant with the same texture and height uses the same one.

const SHADER: Shader = preload("res://shaders/island_leaf.gdshader")
## What the green leaf and grass textures are multiplied by.
const GREEN_TINT: Color = Color(0.98, 0.96, 0.62)

static var _made: Dictionary[String, ShaderMaterial] = {}


## The island material for [param source], a kit material, on a model
## [param height] tall.
static func material_for(source: BaseMaterial3D, height: float) -> ShaderMaterial:
	var texture: Texture2D = source.albedo_texture
	var file: String = texture.resource_path.get_file() if texture != null else ""
	var key: String = "%s %.2f %s" % [file, height, source.albedo_color.to_html()]
	var made: ShaderMaterial = _made.get(key, null)
	if made != null:
		return made
	made = ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter(&"albedo_texture", texture)
	made.set_shader_parameter(&"flat_leaf", file.ends_with("_C.png"))
	made.set_shader_parameter(&"mono", tint_for(file) != Color.WHITE)
	made.set_shader_parameter(&"tint", tint_for(file) * source.albedo_color)
	made.set_shader_parameter(&"cut",
			source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	made.set_shader_parameter(&"cutoff", source.alpha_scissor_threshold)
	made.set_shader_parameter(&"model_height", height)
	_made[key] = made
	return made


## What a texture's colours are multiplied by: the olive for leaf and grass
## textures, nothing for the rest.
static func tint_for(file: String) -> Color:
	if file.begins_with("Grass") or (file.begins_with("Leaves") and not file.ends_with("_C.png")):
		return GREEN_TINT
	return Color.WHITE
