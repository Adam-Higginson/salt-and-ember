@tool
extends RefCounted
## Props modelled by the scripts in tools/props. Their colours, worn edges and
## dark corners are in their vertex colours; the brush strokes over those are
## painted pictures, chosen here by what each part is made of.

const SHADER: Shader = preload("res://shaders/painted_prop.gdshader")
const STONE: Texture2D = preload("res://assets/placeholder/night/paint/stone.webp")
const WOOD: Texture2D = preload("res://assets/placeholder/night/paint/wood.webp")
const CLOTH: Texture2D = preload("res://assets/placeholder/night/paint/cloth.webp")
const ENAMEL: Texture2D = preload("res://assets/placeholder/night/paint/enamel.webp")


## A part's material by its name in the model. One not listed keeps its own
## picture, like the mug's glaze. One stuff in two colours is Cloth and Cloth2.
static func coat(made_of: String) -> ShaderMaterial:
	match made_of.rstrip("0123456789"):
		"Stone":
			return strokes(STONE, 1.3)
		"Flag":
			return strokes(STONE, 1.1, 0.62)
		"Plaster":
			return strokes(STONE, 0.7, 0.97, 0.55)
		"Wood", "WoodPale":
			return strokes(WOOD, 1.5)
		"Ember":
			var coals: ShaderMaterial = strokes(STONE, 3.0)
			coals.set_shader_parameter(&"glow", 1.3)
			coals.set_shader_parameter(&"glow_colour", Color("ff6a1e"))
			return coals
		"Cloth", "Rag", "Leaf":
			return strokes(CLOTH, 2.4)
		"Rope":
			return strokes(WOOD, 7.0)
		"Hide":
			return strokes(WOOD, 9.0, 0.75)
		"Glaze":
			return strokes(ENAMEL, 3.5, 0.5)
		"Glass":
			return strokes(ENAMEL, 5.0, 0.35, 0.8)
		"Iron", "Tin":
			return strokes(ENAMEL, 4.0, 0.7, 1.2, 0.15)
		"Steel":
			return strokes(ENAMEL, 4.0, 0.42, 1.0, 0.45)
		"Brass":
			return strokes(ENAMEL, 7.0, 0.5, 1.1, 0.35)
		"GripRing":
			# Worn gold with a little light of its own, to be found at dusk (#904).
			var ring: ShaderMaterial = strokes(ENAMEL, 6.0, 0.55, 0.9, 0.1)
			ring.set_shader_parameter(&"glow", 0.25)
			ring.set_shader_parameter(&"glow_colour", Color("ffb45a"))
			return ring
	return null


static func strokes(picture: Texture2D, repeats: float, rough: float = 0.95,
		strength: float = 1.0, metal: float = 0.0) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"strokes", picture)
	paint.set_shader_parameter(&"repeats", repeats)
	paint.set_shader_parameter(&"roughness", rough)
	paint.set_shader_parameter(&"strength", strength)
	paint.set_shader_parameter(&"metal", metal)
	return paint


## The same coat, blown by the island's shared wind where its model hangs loose.
static func windblown(paint: ShaderMaterial, scale: float) -> ShaderMaterial:
	var loose: ShaderMaterial = paint.duplicate() as ShaderMaterial
	loose.set_shader_parameter(&"wind_scale", scale)
	return loose


static func make(from: PackedScene) -> Node3D:
	var prop: Node3D = from.instantiate() as Node3D
	dress(prop)
	return prop


## Paints every part of a prop already in a scene.
static func dress(prop: Node3D) -> void:
	var coats: Dictionary[String, ShaderMaterial] = {}
	for node: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var was: BaseMaterial3D = part.mesh.surface_get_material(i) as BaseMaterial3D
			if was == null:
				continue
			if not coats.has(was.resource_name):
				coats[was.resource_name] = coat(was.resource_name)
			if coats[was.resource_name] != null:
				part.set_surface_override_material(i, coats[was.resource_name])
			else:
				# Godot's importer forgets this for the first material in a file.
				was.vertex_color_use_as_albedo = true
				was.vertex_color_is_srgb = true
