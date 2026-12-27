class_name VoyageHullRepair
extends Node3D
## Mount at the Rowboat origin. The caller owns proximity, input and inventory.

const SEALS: Dictionary[String, Color] = {
	"wax": Color("#ffdf84"),
	"resin": Color("#db6821"),
	"pitch": Color("#241f2e"),
}

var _found: bool = false
var _seal: String = ""

@onready var _split: Node3D = $Split
@onready var _leak: Node3D = $Split/Leak
@onready var _water: CPUParticles3D = $Split/Leak/Water
@onready var _patch: MeshInstance3D = $Split/Patch


func _ready() -> void:
	_refresh()


func leak_position() -> Vector3:
	return _split.global_position


func discover() -> bool:
	if _found:
		return false
	_found = true
	return true


## Spend the held material only when this returns true.
func apply_patch(material: String) -> bool:
	if not _found or is_repaired() or not SEALS.has(material):
		return false
	_seal = material
	_refresh()
	return true


func is_discovered() -> bool:
	return _found


func is_repaired() -> bool:
	return not _seal.is_empty()


func patch_material() -> String:
	return _seal


func snapshot() -> Dictionary:
	return {"discovered": _found, "patch": _seal}


func restore(data: Dictionary) -> void:
	var saved: Variant = data.get("patch", "")
	_seal = str(saved) if saved is String and SEALS.has(saved) else ""
	_found = is_repaired() or data.get("discovered", false) == true
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	_leak.visible = not is_repaired()
	_water.emitting = _leak.visible
	_patch.visible = is_repaired()
	if _patch.visible:
		var finish: StandardMaterial3D = _patch.material_override as StandardMaterial3D
		finish.albedo_color = SEALS[_seal]
