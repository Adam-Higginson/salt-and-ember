@tool
extends "res://scripts/great_mooring/blockout.gd"

@export var restored_preview: bool = false

@onready var _rotor: Node3D = $Rotor


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if restored_preview and OS.is_debug_build():
		_rotor.rotate_z(-delta * 0.19)


func build() -> void:
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3.BACK * side * 6.25
		for i: int in 9:
			var width: float = 2.7 + i * 0.36
			block(foot + Vector3.DOWN * (1.54 + i * 1.36),
					Vector3(width, 1.31, width * 0.73), STONE)
		for x: float in [-1.0, 1.0]:
			block(foot + Vector3.RIGHT * x * 1.17, Vector3(0.52, 1.82, 1.66), STONE)
		block(foot + Vector3.UP * 1.04, Vector3(2.82, 0.32, 1.76), STONE)
