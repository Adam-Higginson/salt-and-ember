extends Node3D
## Standalone bench. Interact to press the selected supply into the split.

@export_enum("wax", "resin", "pitch") var supply: String = "wax"

## Capture several outcomes in one run using capture.gd --vary .:preview=leak,wax,resin,pitch.
var preview: String = "leak":
	set(value):
		preview = value
		_hull.restore({"patch": value})

@onready var _hull: VoyageHullRepair = $Rowboat/HullRepair


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		_hull.discover()
		_hull.apply_patch(supply)
