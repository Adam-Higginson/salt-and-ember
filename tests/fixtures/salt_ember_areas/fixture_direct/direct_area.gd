@tool
extends SeArea
## A stand-in area with an entry point for Home to offer.

const ORDER: int = 30
const TITLE: String = "Direct"
const ICON: String = "Camera3D"
const ENTRIES: Array[Dictionary] = [{"label": "Compose a shot", "icon": "Camera3D"}]

## How often it has filled its controls.
var refreshed: int = 0


func _refresh() -> void:
	refreshed += 1
