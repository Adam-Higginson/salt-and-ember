class_name BedLayers
extends RefCounted
## Names and buses for the sound bed's layers and places (#630).
##
## A layer is named by its node's name, by its own [code]layer[/code] tag, or by
## a group name below, so a zone can say "sea" and mean every wave and swell
## layer of the home waters without anyone editing them. Buses for a layer's
## muffle and a place's reverb are made when first asked for, so the project's
## bus layout stays as it is.

## Group names for the home waters' layers: what a zone says, and the layers it
## reaches. The names are the nodes of [code]sound_bed.tscn[/code].
const GROUPS: Dictionary = {
	"sea": ["JettyWaves", "HullWaves", "OpenSwell"],
	"wind": ["Wind"],
	"gulls": ["Gulls", "DistantGulls"],
	"village": ["CottageLife"],
	"island": ["JettyWaves", "HullWaves", "OpenSwell", "Wind", "Gulls", "DistantGulls",
			"ChainCreak", "BuoyBell", "CottageLife"],
}
## A bus's lowest cutoff means "not muffled": at or above this it is open.
const OPEN_HZ: float = 20000.0
## The reverbs a zone can ask for, by name: room size, damping, and how much is
## heard. A zone's [code]reverb_amount[/code] scales how strongly it is routed.
const REVERBS: Dictionary = {
	"meadow": {"room_size": 0.12, "damping": 0.75, "wet": 0.04},
	"wood": {"room_size": 0.35, "damping": 0.55, "wet": 0.18},
	"clearing": {"room_size": 0.5, "damping": 0.45, "wet": 0.24},
}
const LAYER_BUS_PREFIX: String = "Bed_"
const REVERB_BUS_PREFIX: String = "Reverb_"


## Whether a layer called any of [param names] is what [param wanted] means
## (its own name, a tag, or a group in [constant GROUPS]).
static func matches(names: PackedStringArray, wanted: String) -> bool:
	if wanted.is_empty():
		return false
	if wanted in names:
		return true
	var members: Array = GROUPS.get(wanted, [])
	for one: String in names:
		if one in members:
			return true
	return false


## The bus for one layer's own muffling: a low-pass filter, sent to Ambience.
## Made on first use. Returns its name.
static func layer_bus(layer: String) -> StringName:
	var bus_name: StringName = StringName(LAYER_BUS_PREFIX + layer)
	if AudioServer.get_bus_index(bus_name) >= 0:
		return bus_name
	var index: int = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, Ambience.BUS if AudioServer.get_bus_index(Ambience.BUS) >= 0
			else &"Master")
	var filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	filter.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(index, filter)
	return bus_name


## Sets [param layer]'s muffle: the cutoff its bus lets through, in Hz.
static func set_layer_cutoff(layer: String, hertz: float) -> void:
	var index: int = AudioServer.get_bus_index(layer_bus(layer))
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(index, 0) \
			as AudioEffectLowPassFilter
	if filter != null:
		filter.cutoff_hz = clampf(hertz, 200.0, OPEN_HZ)


## The reverb bus for a place called [param preset] (one of [constant REVERBS],
## or a plain name for the default wood). Made on first use. Returns its name.
static func reverb_bus(preset: String) -> StringName:
	var bus_name: StringName = StringName(REVERB_BUS_PREFIX + preset)
	if AudioServer.get_bus_index(bus_name) >= 0:
		return bus_name
	var settings: Dictionary = REVERBS.get(preset, REVERBS["wood"])
	var index: int = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, bus_name)
	# A sound in a reverb area is sent to the area's bus instead of its own, so
	# the reverb goes on to the Ambience bus: the hush and the shelter's muffle
	# must still reach it.
	AudioServer.set_bus_send(index, Ambience.BUS if AudioServer.get_bus_index(Ambience.BUS) >= 0
			else &"Master")
	var reverb: AudioEffectReverb = AudioEffectReverb.new()
	reverb.room_size = settings["room_size"]
	reverb.damping = settings["damping"]
	reverb.wet = settings["wet"]
	reverb.dry = 1.0
	AudioServer.add_bus_effect(index, reverb)
	return bus_name
