@tool
class_name KitchenGarden
extends Node3D
## Paints whatever tools/props/tess_garden.py made that stands under it: Tess's rows, the clumps
## of wild flowers round about and the crops the supper walk puts out.

const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const GROWING: ShaderMaterial = preload("res://assets/placeholder/crops/tess/growing.tres")
const BLOOM: ShaderMaterial = preload("res://assets/placeholder/crops/tess/bloom.tres")
const CLOTH: ShaderMaterial = preload("res://assets/placeholder/crops/tess/cloth.tres")
const SOIL: Material = preload("res://assets/placeholder/crops/tess/soil.tres")
## Past this many metres the small things are left out: nobody can see them from the sea.
const SMALL: Dictionary[StringName, float] = {
	&"Low": 60.0, &"Stones": 45.0, &"Wattle": 90.0, &"Cloth": 90.0, &"Bloom": 60.0, &"Green": 60.0,
}


func _ready() -> void:
	paint(self)


static func paint(model: Node3D) -> void:
	PaintedProp.dress(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		var made: Material = _paint_for(part)
		if made == null:
			continue
		part.material_override = made
		if made == CLOTH:
			# Two thin tails that ripple through each other only speckle one another with shadow.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if made is ShaderMaterial and made != SOIL and not Engine.is_editor_hint():
			FoliageFade.track(made as ShaderMaterial)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var reach: float = SMALL.get(StringName(node.name), 0.0)
		if reach > 0.0:
			(node as MeshInstance3D).visibility_range_end = reach


static func _paint_for(part: MeshInstance3D) -> Material:
	var stuff: Material = part.mesh.surface_get_material(0) if part.mesh != null else null
	if stuff == null:
		return null
	match stuff.resource_name:
		"Soil":
			return SOIL
		"Cloth":
			# PaintedProp has a cloth too. This one is torn into strips and streams.
			return CLOTH
		"Bloom":
			return BLOOM
		"Beans", "Fruit", "Low", "Green":
			return GROWING
	return null
