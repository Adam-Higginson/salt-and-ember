@tool
class_name IslandLeaves
extends RefCounted
## The one look for the island's plants and rock. Swaps the Quaternius kit's
## own materials for the island leaf shader ([code]shaders/island_leaf.gdshader[/code]):
## its leaf "colour masks" (flat red blobs, files ending [code]_C.png[/code])
## are drawn olive, the green leaf and grass textures are tinted towards the
## same olive, and bark, flowers and rock keep their own colours. The Meshy
## cliff pieces get the island rock shader, in the same palette as the
## terrain's rock texture ([constant ROCK_SHADE] to [constant ROCK_LIT], which
## [code]tools/terrain/paint_terrain_textures.gd[/code] paints with too), and
## the Meshy wind-bent tree gets its leaves drawn in the foliage olive.
## Materials are shared: every plant with the same texture and height uses the
## same one.

const SHADER: Shader = preload("res://shaders/island_leaf.gdshader")
const ROCK_SHADER: Shader = preload("res://shaders/island_rock.gdshader")
## What the green leaf and grass textures are multiplied by.
const GREEN_TINT: Color = Color(0.86, 0.86, 0.66)
## What the kit's stone textures (loose rocks, pebbles) are multiplied by
## (#281): its pale grey taken down to the island's warm rock, so pebbles by
## the path don't glare white at dusk.
const STONE_TINT: Color = Color(0.74, 0.69, 0.63)

## The island's rock (#260, pass 4): a warm neutral grey, darkest to lightest.
## The light does the rest (warm on the lit planes, purple only in shadow),
## so mesh rock and terrain rock are both painted from these.
const ROCK_SHADE: Color = Color(0.39, 0.37, 0.37)
const ROCK_MID: Color = Color(0.55, 0.51, 0.46)
const ROCK_LIT: Color = Color(0.7, 0.65, 0.57)
## Damp rock at the waterline.
const ROCK_DAMP: Color = Color(0.24, 0.25, 0.25)

## The foliage, from shaded to lit: a little darker and cooler than the grass.
const LEAF_DARK: Color = Color(0.26, 0.33, 0.23)
const LEAF_LIGHT: Color = Color(0.56, 0.6, 0.32)
## The grass the rock pieces carry on their tops, from shaded to lit: the
## terrain's grass.
const GRASS_DARK: Color = Color(0.36, 0.4, 0.22)
const GRASS_LIGHT: Color = Color(0.62, 0.61, 0.34)

## How far the wind-bent tree leans per metre of its height (see
## [constant IslandWind.BEND]): less than a bush, it is a big old tree.
const LANDMARK_BEND: float = 0.03

static var _made: Dictionary[String, ShaderMaterial] = {}


## The island material for [param source], a kit material, on a model
## [param height] tall.
static func material_for(source: BaseMaterial3D, height: float) -> ShaderMaterial:
	var texture: Texture2D = source.albedo_texture
	var file: String = texture.resource_path.get_file() if texture != null else ""
	var key: String = "%s %s %.2f %s" % [texture == null, file, height,
			source.albedo_color.to_html()]
	var made: ShaderMaterial = _made.get(key, null)
	if made != null:
		return made
	made = ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter(&"albedo_texture", texture)
	# Our own plants have no picture: their colours are in their vertices.
	var painted: bool = texture == null
	made.set_shader_parameter(&"painted", painted)
	made.set_shader_parameter(&"flat_leaf", file.ends_with("_C.png"))
	made.set_shader_parameter(&"mono", tint_for(file) == GREEN_TINT)
	made.set_shader_parameter(&"tint", tint_for(file) * source.albedo_color)
	made.set_shader_parameter(&"cut",
			source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	made.set_shader_parameter(&"cutoff", source.alpha_scissor_threshold)
	made.set_shader_parameter(&"model_height", height)
	made.set_shader_parameter(&"leaf_dark", LEAF_DARK)
	made.set_shader_parameter(&"leaf_light", LEAF_LIGHT)
	# Leaves and grass thin out in front of the follow camera (#635); bark,
	# stone and flowers don't.
	var leafy: bool = painted or file.ends_with("_C.png") or tint_for(file) == GREEN_TINT
	made.set_shader_parameter(&"fades", leafy)
	if leafy:
		FoliageFade.track(made)
	if is_stone(file):
		# Stones don't blow in the wind.
		for still: StringName in [&"bend", &"gust_bend", &"swing", &"flutter"]:
			made.set_shader_parameter(still, 0.0)
	_made[key] = made
	return made


## Whether [param file] is one of the kit's stone textures (rocks, pebbles).
static func is_stone(file: String) -> bool:
	return file.begins_with("Rocks") or file.begins_with("PathRocks")


## The island's cliff-rock material for [param source], a Meshy cliff
## material: the same texture, drawn in the island's rock palette (see the
## shader).
static func rock_material_for(source: BaseMaterial3D) -> ShaderMaterial:
	var texture: Texture2D = source.albedo_texture
	var key: String = "rock %s" % (texture.resource_path if texture != null else "")
	var made: ShaderMaterial = _made.get(key, null)
	if made != null:
		return made
	made = ShaderMaterial.new()
	made.shader = ROCK_SHADER
	made.set_shader_parameter(&"albedo_texture", texture)
	made.set_shader_parameter(&"shade_rock", ROCK_SHADE)
	made.set_shader_parameter(&"lit_rock", ROCK_LIT)
	made.set_shader_parameter(&"damp_rock", ROCK_DAMP)
	made.set_shader_parameter(&"grass_dark", GRASS_DARK)
	made.set_shader_parameter(&"grass_light", GRASS_LIGHT)
	_made[key] = made
	return made


## The material for the Meshy wind-bent tree, whose one texture holds both its
## bark and its leaves: the leaves (the green in it) are drawn in the foliage
## olive, the bark keeps its colour, and it sways in the shared wind.
static func landmark_material_for(source: BaseMaterial3D, height: float) -> ShaderMaterial:
	var made: ShaderMaterial = material_for(source, height).duplicate() as ShaderMaterial
	made.set_shader_parameter(&"mono", false)
	made.set_shader_parameter(&"green_leaves", true)
	made.set_shader_parameter(&"tint", Color.WHITE)
	# A big tree's trunk is stiffer than a bush: it bends less per metre.
	made.set_shader_parameter(&"bend", LANDMARK_BEND)
	# Its painted canopy gives way to leafy cards ([TreeCrowns], #306): only
	# its trunk and branches are drawn.
	made.set_shader_parameter(&"drop_leaves", true)
	# Only bark is drawn, and trunks keep occluding.
	made.set_shader_parameter(&"fades", false)
	return made


## What a texture's colours are multiplied by: the olive for leaf and grass
## textures, nothing for the rest.
static func tint_for(file: String) -> Color:
	if file.begins_with("Grass") or (file.begins_with("Leaves") and not file.ends_with("_C.png")):
		return GREEN_TINT
	if is_stone(file):
		return STONE_TINT
	return Color.WHITE
