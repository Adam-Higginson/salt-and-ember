@tool
class_name PaintedPot
extends Node3D
## A clay flower pot with a painted band: one of the village's accent colours
## (rust red, dusty teal, mustard ochre, cream linen) as a small, repeated
## splash against the stone and wood. Pick the paint in the Inspector. The pot
## carries its own clump of flowers (a [FlowerCluster] child) so it is full the
## moment you place it; pick which flower with the clump's own Kind setting.

## The paint on the pot's band and lip.
@export var paint: Color = Color(0.25, 0.5, 0.5):
	set(value):
		paint = value
		_apply()

@onready var _band: MeshInstance3D = $Band
@onready var _lip: MeshInstance3D = $Lip


func _ready() -> void:
	_apply()


func _apply() -> void:
	if not is_node_ready():
		return
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = paint
	material.roughness = 0.85
	_band.material_override = material
	_lip.material_override = material
