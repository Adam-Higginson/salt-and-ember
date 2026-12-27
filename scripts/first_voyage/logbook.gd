extends RefCounted
## A self-contained voyage. The hull is the sole authority on what was fitted.
## Never point the game's title, quests or campaign keeper at this slot.

const PREFIX: String = "user://first_voyage_gulls_rest"
const MATERIALS: Array[String] = ["wax", "pitch", "resin"]

var stores: Array[String] = []
var rowed: bool = false
var unread: bool = false
var beach_done: bool = false
var lens_found: bool = false
var lens_fitted: bool = false
var homecoming: bool = false
var visited: bool = false
var berries: bool = false
var prefix: String = PREFIX


func collect(item: String) -> bool:
	if item not in MATERIALS or item in stores:
		return false
	stores.append(item)
	return true


func take_oars() -> void:
	if not rowed:
		rowed = true
		unread = true


func keep(hull: Dictionary, rowing: Dictionary, feet: Vector3) -> bool:
	var data: Dictionary = {
		"version": SaveGame.VERSION, "island": 1, "stores": stores,
		"rowed": rowed, "unread": unread, "visited": visited, "beach_done": beach_done, "berries": berries,
		"lens_found": lens_found, "lens_fitted": lens_fitted, "homecoming": homecoming,
		"hull": hull, "rowing": rowing, "feet": [feet.x, feet.y, feet.z],
	}
	# Scope the shared writer to this call. No campaign slot is opened or selected.
	var previous: String = VoyageSlots.prefix
	VoyageSlots.prefix = prefix
	var ok: bool = VoyageSlots.keep(VoyageSlots.Kind.QUICK, data, &"")
	VoyageSlots.prefix = previous
	return ok


func resume() -> Dictionary:
	var data: Dictionary = SaveGame.read("%s_%d.save" % [prefix, VoyageSlots.current])
	if data.get("island") != 1:
		return {}
	stores.clear()
	for item: String in data.get("stores", []):
		collect(item)
	rowed = data.get("rowed", false)
	unread = data.get("unread", false)
	beach_done = data.get("beach_done", false)
	lens_fitted = data.get("lens_fitted", false)
	lens_found = lens_fitted or data.get("lens_found", false)
	homecoming = data.get("homecoming", false)
	visited = data.get("visited", false)
	berries = data.get("berries", false)
	return data
