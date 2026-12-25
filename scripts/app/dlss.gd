class_name Dlss
extends RefCounted
## NVIDIA DLSS, as the graphics settings offer it (#962): which mode the player
## chose, and handing it to the latency_upscaling addon that does the work.
##
## It is only offered where it can work: a Windows game drawing with Vulkan on a
## GeForce RTX card, with NVIDIA's own files beside it. Anywhere else the addon
## is missing or says no, and the game draws as it always did.
##
## The addon is reached through [Engine] and never by name, because a script that
## names it doesn't load on a computer it has no library for, such as CI's.

## The modes, in the order and with the names NVIDIA asks for.
const MODES: PackedStringArray = ["Off", "Auto", "Quality", "Balanced", "Performance",
		"Ultra Performance", "DLAA"]
const OFF: int = 0
const AUTO: int = 1
## Auto leaves DLSS off for a picture with fewer pixels than this, as NVIDIA advises.
const AUTO_FROM: int = 1920 * 1080

## The addon's own number for each of [constant MODES]. Off has none.
const _QUALITIES: PackedInt32Array = [0, 0, 2, 3, 4, 5, 1]
## How big each of [constant MODES] draws the world, as a share of the finished
## picture. NVIDIA's own figures; Auto picks for itself, and is taken as Quality.
const _SHARES: PackedFloat32Array = [1.0, 0.667, 0.667, 0.58, 0.5, 0.333, 1.0]
const _ADDON: StringName = &"LatencyUpscaling"

## Stands in for the addon in the tests, which run where there is none.
static var stand_in: Object = null

static var _mode: int = OFF


## Whether DLSS works here, so whether to offer it at all.
static func is_offered() -> bool:
	var addon: Object = _addon()
	if addon == null:
		return false
	var supported: bool = addon.call(&"is_dlss_supported")
	return supported


## The mode chosen, as a place in [constant MODES]. It is remembered on a
## computer that can't use it, in case the settings go back to one that can.
static func mode() -> int:
	return _mode


## Whether a mode is chosen and DLSS works here. Auto may still be resting.
static func is_on() -> bool:
	return _mode != OFF and is_offered()


## Whether Auto is leaving DLSS off, for a picture [param drawn] big.
static func is_resting(drawn: Vector2i) -> bool:
	return is_on() and _mode == AUTO and drawn.x * drawn.y < AUTO_FROM


## How big the mode chosen draws the world, as a share of the finished picture.
static func share() -> float:
	return _SHARES[_mode]


## Puts [param wanted] in force; anything that isn't a mode is Off.
static func put(wanted: int) -> void:
	_mode = wanted if wanted >= 0 and wanted < MODES.size() else OFF
	var addon: Object = _addon()
	if addon == null:
		return
	addon.set(&"dlss_quality", _QUALITIES[_mode])
	addon.set(&"dlss_enabled", _mode != OFF)


static func _addon() -> Object:
	if stand_in != null:
		return stand_in
	return Engine.get_singleton(_ADDON) if Engine.has_singleton(_ADDON) else null
