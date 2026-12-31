class_name VoyageHullRepair
extends Node3D
## Mount at the Rowboat origin. The caller owns proximity, input and inventory.

const SEALS: Dictionary[String, Color] = {
	"wax": Color("#ffdf84"),
	"resin": Color("#db6821"),
	"pitch": Color("#241f2e"),
}

const Repairs = preload("res://scripts/first_voyage/repair/three_repairs.gd")
var repairs: Repairs:
	set(value):
		if repairs != null:
			repairs.changed.disconnect(_refresh)
		repairs = value
		if repairs != null:
			repairs.changed.connect(_refresh)
		_refresh()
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
	if repairs != null or not _found or is_repaired() or not SEALS.has(material):
		return false
	_seal = material
	_refresh()
	return true


func is_discovered() -> bool:
	return _found


func is_repaired() -> bool:
	return repairs.ready() if repairs != null else not _seal.is_empty()


func patch_material() -> String:
	return _seal


func snapshot() -> Dictionary:
	var state: Dictionary = {"discovered": _found, "patch": _seal}
	if repairs != null:
		state["repairs"] = repairs.snapshot()
	return state


func restore(data: Dictionary) -> void:
	if repairs == null and data.get("repairs") is Dictionary:
		repairs = Repairs.new()
	if repairs != null:
		var parts: Dictionary = data.get("repairs", {}) if data.get("repairs") is Dictionary else {}
		repairs.restore(parts)
	var saved: Variant = data.get("patch", "")
	_seal = str(saved) if saved is String and SEALS.has(saved) else ""
	_found = is_repaired() or data.get("discovered", false) == true
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	_leak.visible = not is_repaired() if repairs == null else (repairs.fitted & 2) == 0
	_water.emitting = _leak.visible
	_patch.visible = is_repaired() and repairs == null
	if _patch.visible:
		var finish: StandardMaterial3D = _patch.material_override as StandardMaterial3D
		finish.albedo_color = SEALS[_seal]
