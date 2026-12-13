@tool
class_name PaintedCrop
extends Node3D
## Blender stores the leaf and soil colours on the vertices of the single mesh.

const FIELD: Material = preload("res://assets/placeholder/crops/field.tres")
const PIGMENT: Material = preload("res://assets/placeholder/households/pigment.tres")

@export var barley_sway: float = 0.0


func _ready() -> void:
	paint(self, FIELD)
	if barley_sway > 0.0:
		var mesh: MeshInstance3D = get_child(0) as MeshInstance3D
		mesh.set_instance_shader_parameter(&"barley_sway", barley_sway)


static func paint(model: Node3D, material: Material = PIGMENT) -> void:
	var mesh: MeshInstance3D = model.get_child(0) as MeshInstance3D
	mesh.material_override = material
