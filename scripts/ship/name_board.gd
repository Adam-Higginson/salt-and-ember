class_name NameBoard
extends Node3D
## The Salt and Ember's name, cut into two old planks strapped to her side. The board
## is built by tools/ship/make_name_board.py in her own paints, so it has to be
## somewhere under [ShipState] for the great lantern's light to reach it.

@onready var _board: MeshInstance3D = $Model/Board


## How bright a flash of lightning is now, on what's left of the gold: 0 to 1.
func set_lightning(brightness: float) -> void:
	_board.set_instance_shader_parameter(&"flash", clampf(brightness, 0.0, 1.0))
