@tool
class_name PaintedModel
extends Node3D
## Shows one of our own models from tools/props with its brush strokes laid on
## (see painted_prop.gd), in the game and in the editor. The model is added as
## a child when the scene starts and is never saved into the scene.

const PaintedProp = preload("res://scripts/art/painted_prop.gd")
## How far a loose part may blow out of the box Godot thinks it fills, in metres.
const BLOWN_MARGIN: float = 0.7

## The model, from assets/placeholder/.
@export var model: PackedScene:
	set(value):
		model = value
		if is_node_ready():
			_dress()
## Materials to use for a part instead of the painted one, by the name its
## material has in the model: clear glass, say.
@export var instead: Dictionary[String, Material] = {}
## One material for the whole of it: pigment.tres shows the colours of the older
## models in assets/placeholder/households.
@export var all_over: Material
## Whether it casts a shadow. Off for small things nobody would miss it from.
@export var casts_shadow: bool = true
## How much of the island's wind its loose parts take, for a net or a cloth: 0
## indoors, 1 out in the open. It follows the storm by itself.
@export_range(0.0, 1.5, 0.05) var wind: float = 0.0
## How far away it stops being drawn, in metres. Zero is always drawn.
@export var seen_from: float = 0.0

## The painted coats, shared by every model that shows them.
static var _coats: Dictionary[String, ShaderMaterial] = {}

var _shown: Node3D


func _ready() -> void:
	_dress()


func _dress() -> void:
	if _shown != null:
		_shown.free()
		_shown = null
	if model == null:
		return
	_shown = model.instantiate() as Node3D
	for node: Node in _shown.find_children("*", "MeshInstance3D", true, false):
		_coat(node as MeshInstance3D)
	add_child(_shown)


func _coat(part: MeshInstance3D) -> void:
	if not casts_shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if seen_from > 0.0:
		part.visibility_range_end = seen_from
	if wind > 0.0:
		part.extra_cull_margin = BLOWN_MARGIN
	if all_over != null:
		part.material_override = all_over
		return
	for i: int in part.mesh.get_surface_count():
		var was: BaseMaterial3D = part.mesh.surface_get_material(i) as BaseMaterial3D
		if was == null:
			continue
		var made_of: String = was.resource_name
		if instead.has(made_of):
			part.set_surface_override_material(i, instead[made_of])
			continue
		var coat: String = made_of if wind <= 0.0 else "%s in the wind %.2f" % [made_of, wind]
		if not _coats.has(coat):
			var paint: ShaderMaterial = PaintedProp.coat(made_of)
			if paint != null and wind > 0.0:
				paint = PaintedProp.windblown(paint, wind)
			_coats[coat] = paint
		if _coats[coat] != null:
			part.set_surface_override_material(i, _coats[coat])
		else:
			# Godot's importer forgets this for the first material in a file.
			was.vertex_color_use_as_albedo = true
			was.vertex_color_is_srgb = true
