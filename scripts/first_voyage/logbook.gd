extends RefCounted
## A self-contained voyage. The hull is the sole authority on what was fitted.
## Direct scene runs stay separate. The title opts into campaign saves explicitly.
var campaign: bool = false

const PREFIX: String = "user://first_voyage_needle_net"
const MATERIALS: Array[String] = ["wax", "pitch", "resin"]
const LEFT_OVER: Dictionary[String, String] = {
	"wax": "A lump of wax.",
	"pitch": "A tin of pitch, still soft.",
	"resin": "A little pine resin.",
}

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
## What everything else in the voyage remembers, a section each by name. They are written and read
## together, so a find can never be in the hut and back where it was found. A section nobody here
## knows is carried through untouched, so a branch without it doesn't lose it.
var sections: Dictionary[String, Dictionary] = {}
## Whether the boat still wants sealing: what's gathered is for her until she's mended.
var boat_leaks: Callable = func() -> bool: return true
## Until the twins find the leak, a find is just a find. The hull remembers on load.
var leak_seen: Callable = func() -> bool: return false


func collect(item: String) -> bool:
	if item not in MATERIALS or item in stores:
		return false
	stores.append(item)
	return true


## The twins can gather [param item] before they know what it might be good for.
func kept_words(item: String) -> String:
	if not leak_seen.call():
		return LEFT_OVER[item]
	if boat_leaks.call():
		return "Kept a little %s for the boat." % item
	return "%s There’s always something that wants sealing." % LEFT_OVER[item]


## The section called [param title], or an empty one from a voyage kept before it existed.
func section(title: String) -> Dictionary:
	return sections.get(title, {})


func take_oars() -> void:
	if not rowed:
		rowed = true
		unread = true


func keep(hull: Dictionary, rowing: Dictionary, feet: Vector3) -> bool:
	return write(snapshot(hull, rowing, feet))


func snapshot(hull: Dictionary, rowing: Dictionary, feet: Vector3) -> Dictionary:
	var data: Dictionary = {
		"version": SaveGame.VERSION, "island": 1, "stores": stores,
		"rowed": rowed, "unread": unread, "visited": visited, "beach_done": beach_done, "berries": berries,
		"lens_found": lens_found, "lens_fitted": lens_fitted, "homecoming": homecoming,
		"hull": hull, "rowing": rowing, "feet": [feet.x, feet.y, feet.z],
		"sections": sections,
	}
	if campaign:
		data["name"] = Game.hero_name
		data["look"] = PlayerLook.to_text(Game.look)
	return data


func write(data: Dictionary) -> bool:
	if campaign:
		return VoyageSlots.keep(VoyageSlots.Kind.AUTO, data, SaveGame.FIRST_VOYAGE)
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
	sections.clear()
	var kept: Dictionary = _dictionary(data.get("sections"))
	for title: Variant in kept:
		sections[str(title)] = _dictionary(kept[title])
	return data


static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
