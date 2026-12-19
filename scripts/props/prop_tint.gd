class_name PropTint
extends Node3D
## Tints every mesh under this prop by multiplying its final colour, so a generated model
## whose baked textures are too light (pale pine, say) can be darkened per room.
## Put it on the instanced prop and set the tint: white leaves it unchanged.

const OVERLAY: Shader = preload("res://assets/placeholder/materials/tint_overlay.gdshader")

## The colour the prop is multiplied by. Darker means darker wood.
@export var tint: Color = Color(0.7, 0.6, 0.5)


func _ready() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = OVERLAY
	material.set_shader_parameter("tint", tint)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = material
