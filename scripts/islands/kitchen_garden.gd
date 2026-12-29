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
## How wide a way is kept clear through the vines from the player's camera to the player.
const CLEAR_WAY: float = 0.7
## Only what is this close to the lens thins out, or the fruit you came to look at turns to mesh.
const CLOSE: float = 1.8
## Nothing lower than this above the player's feet thins out: the lettuces stay.
const KEPT_BELOW: float = 0.5

static var _cleared_on: int = -1


func _ready() -> void:
	paint(self)
	set_process(not Engine.is_editor_hint())


# The island's camera doesn't drive FoliageFade, so the garden thins its own vines and rags out of
# the way, as BayPlanting does. One of them does it for all, since they share their paints.
func _process(_delta: float) -> void:
	if _cleared_on == Engine.get_process_frames():
		return
	_cleared_on = Engine.get_process_frames()
	var lens: Camera3D = get_viewport().get_camera_3d()
	var player: Player3D = _whose(lens)
	for made: ShaderMaterial in [GROWING, BLOOM, CLOTH]:
		made.set_shader_parameter(&"fade_tube", CLEAR_WAY if player != null else 0.0)
		if player != null:
			made.set_shader_parameter(&"fade_near", CLOSE)
			made.set_shader_parameter(&"fade_camera", lens.global_position)
			made.set_shader_parameter(&"fade_focus", player.global_position + Vector3.UP)
			made.set_shader_parameter(&"fade_floor", player.global_position.y + KEPT_BELOW)


# The player whose own camera this is, or null in a staged shot, which keeps everything it frames.
static func _whose(lens: Camera3D) -> Player3D:
	var up: Node = lens
	while up != null:
		if up is Player3D:
			return up as Player3D
		up = up.get_parent()
	return null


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
