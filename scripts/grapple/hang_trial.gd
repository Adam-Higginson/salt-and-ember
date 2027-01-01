class_name HangTrial
extends Node3D
## Two rings and a cargo line, for trying the launchers with a weight on the chain
## (#1141): hang, swing, and hand over from one to the other. Open
## [code]scenes/prototype/islands/hang_trial.tscn[/code] and press F6.

@export var player: Player3D


func _ready() -> void:
	player.toolbar.select(0)
