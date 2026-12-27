@tool
class_name FurredStyle
extends CharacterStyle
## The look of one of the island's creature folk (#1146): fur, linen, brass, whiskers
## and living eyes, on the surfaces that ask for them by their material's name. Every
## other surface is drawn like anybody else's.
##
## A model made by [code]tools/character/nell_otter[/code] names its materials
## [code]Fur head[/code], [code]Cloth scarf[/code] and so on: the first word says what it is
## made of, the second which of [member maps] goes with it. A new furred person needs a
## model with such names, their own maps, and no new code.

const COAT: Shader = preload("res://shaders/fur_coat.gdshader")
const SHELL: Shader = preload("res://shaders/fur_shell.gdshader")
const CLOTH: Shader = preload("res://shaders/sewn_cloth.gdshader")
const EYE: Shader = preload("res://shaders/kind_eye.gdshader")
const WHISKER: Shader = preload("res://shaders/whisker.gdshader")
const BRASS: Shader = preload("res://shaders/old_brass.gdshader")

@export_group("Fur")
## The pictures the fur is grown from: [code]head_coat[/code] (which way it lies, how long,
## how tall each lock) and [code]head_form[/code] (its small shapes), by surface name. By path,
## so this still loads where the private art isn't: a missing one is passed over.
@export var maps: Dictionary[StringName, String] = {}
## How many see-through layers the coat is grown in. More is softer and costs more.
@export_range(0, 16) var layers: int = 9
## How far the longest fur reaches, in metres.
@export var fur_length: float = 0.0095
## Whether something is worn over the part of the head marked for it (Nell's scarf).
@export var covered: bool = true


func make_material(source: BaseMaterial3D) -> ShaderMaterial:
	var words: PackedStringArray = source.resource_name.split(" ") if source != null \
			else PackedStringArray()
	if words.size() < 2:
		return super.make_material(source)
	match words[0]:
		"Fur":
			return _fur(source, words[1])
		"Cloth":
			return _made(CLOTH, source, words[1])
		"Eye":
			return _made(EYE, source, words[1])
		"Whisker":
			var whisker: ShaderMaterial = _made(WHISKER, source, words[1])
			# After the coat, whose layers would otherwise be painted over it.
			whisker.render_priority = layers + 1
			return whisker
		"Brass":
			return _made(BRASS, source, words[1])
	return super.make_material(source)


## Only the plain surfaces take the stylised settings: the rest have looks of their own,
## and a coat's layers hang where an outline would.
func apply(material: ShaderMaterial) -> void:
	if material.shader == SHADER:
		super.apply(material)


## Whether [param material] is one of the layers of a coat this style grew.
static func is_fur(material: Material) -> bool:
	var made: ShaderMaterial = material as ShaderMaterial
	return made != null and made.shader == COAT


## The layers grown on [param coat], from the skin out.
static func layers_of(coat: ShaderMaterial) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	var next: ShaderMaterial = coat.next_pass as ShaderMaterial
	while next != null:
		found.append(next)
		next = next.next_pass as ShaderMaterial
	return found


## Draws [param coat] with only the first [param count] of [param grown] (what
## [method layers_of] gave when it was whole), spread over the same depth of fur.
static func thin(coat: ShaderMaterial, grown: Array[ShaderMaterial], count: int) -> void:
	var kept: int = clampi(count, 0, grown.size())
	var last: ShaderMaterial = coat
	for i: int in kept:
		grown[i].set_shader_parameter(&"height", float(i + 1) / float(kept))
		last.next_pass = grown[i]
		last = grown[i]
	last.next_pass = null


func _fur(source: BaseMaterial3D, part: String) -> ShaderMaterial:
	var base: ShaderMaterial = _made(COAT, source, part)
	var last: ShaderMaterial = base
	for i: int in layers:
		var layer: ShaderMaterial = _made(SHELL, source, part)
		layer.set_shader_parameter(&"height", float(i + 1) / float(layers))
		layer.render_priority = i + 1
		last.next_pass = layer
		last = layer
	return base


func _made(shader: Shader, source: BaseMaterial3D, part: String) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	if source.albedo_texture != null:
		material.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	for kind: String in ["coat", "form"]:
		var called: StringName = StringName("%s_%s" % [part, kind])
		var file: String = maps.get(called, "")
		if not file.is_empty() and ResourceLoader.exists(file):
			material.set_shader_parameter(StringName(kind + "_map"), load(file) as Texture2D)
	material.set_shader_parameter(&"shadow_color", shadow_color)
	material.set_shader_parameter(&"ambient_strength", ambient_strength)
	material.set_shader_parameter(&"fur_length", fur_length)
	material.set_shader_parameter(&"covered", 1.0 if covered else 0.0)
	return material
