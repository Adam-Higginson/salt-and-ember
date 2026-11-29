class_name PocketKeepsake
extends Node3D
## Shows only if the keepsake [member id] is in your [member Game.pockets]
## (#301): the shell by your bunk is the one you took from the rock pool at
## home, and is only there if you did. Put it on the thing that stands for
## the keepsake.

## The keepsake in [Pockets] that makes this show.
@export var id: StringName = &""


func _ready() -> void:
	Game.pockets.kept.connect(_refresh)
	_refresh()


func _refresh(_id: StringName = &"") -> void:
	visible = Game.pockets.has(id)
