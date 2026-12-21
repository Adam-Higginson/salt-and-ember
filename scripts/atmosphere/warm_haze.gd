@tool
class_name WarmHaze
extends MeshInstance3D
## A local pool of warm, luminous haze (#631), for a place that should feel
## deeper than it is: far trees dissolve into light. It is a box of haze that
## is thickest in its middle and fades to nothing towards its sides, so it has
## no visible edge. This node's position is the middle of the box.
##
## It is not the chapter's grey fog: that is cold, flat and hostile; this is
## pearl-grey with a faint green-gold, and glows. It needs nothing from the
## world's environment, and trees and ground in front of it hide it as they
## should. Don't scale the node: set [member extents] instead.

## Half the box's size (x, y, z) in metres.
@export var extents: Vector3 = Vector3(12.0, 4.0, 12.0):
	set(value):
		extents = value.max(Vector3(0.1, 0.1, 0.1))
		_apply()
## The haze's colour. Pearl-grey with a green-gold tint by default.
@export var color: Color = Color(0.93, 0.9, 0.76, 1.0):
	set(value):
		color = value
		_apply()
## How thick it is per metre of view, in the middle. About 0.02 is a thin
## veil, 0.08 a heavy one.
@export_range(0.0, 0.5, 0.001) var density: float = 0.045:
	set(value):
		density = value
		_apply()
## How many metres in from a side it takes to reach full thickness.
@export_range(0.1, 40.0, 0.1) var edge_falloff: float = 5.0:
	set(value):
		edge_falloff = value
		_apply()
## 0: the same at every height. 1: thick low down, none at the top.
@export_range(0.0, 1.0, 0.01) var height_falloff: float = 0.5:
	set(value):
		height_falloff = value
		_apply()
## How much it glows: above 1, the colour is brighter than white and blooms.
@export_range(0.0, 4.0, 0.01) var luminosity: float = 1.2:
	set(value):
		luminosity = value
		_apply()
## The most it can hide what's behind it, 0 to 1.
@export_range(0.0, 1.0, 0.01) var max_opacity: float = 0.8:
	set(value):
		max_opacity = value
		_apply()

## Slow, broken ribbons of mist for shallow pools along the woodland floor.
@export var wisps: bool = false:
	set(value):
		wisps = value
		_apply()

var _material: ShaderMaterial = null


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/warm_haze.gdshader")
	material_override = _material
	mesh = BoxMesh.new()
	_apply()


func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"mesh", &"material_override"])


## The shader's settings: what it was last told, for tests.
func shader_value(parameter: StringName) -> Variant:
	return _material.get_shader_parameter(parameter) if _material != null else null


func _apply() -> void:
	if _material == null:
		return
	(mesh as BoxMesh).size = extents * 2.0
	_material.set_shader_parameter(&"wisps", wisps)
	_material.set_shader_parameter(&"half_extents", extents)
	_material.set_shader_parameter(&"haze_color", color)
	_material.set_shader_parameter(&"density", density)
	_material.set_shader_parameter(&"edge_falloff", edge_falloff)
	_material.set_shader_parameter(&"height_falloff", height_falloff)
	_material.set_shader_parameter(&"luminosity", luminosity)
	_material.set_shader_parameter(&"max_opacity", max_opacity)
