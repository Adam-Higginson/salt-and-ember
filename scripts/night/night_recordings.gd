extends RefCounted
## Private playtest takes. Keep paths literal for ExportList and let public
## builds run the same cues with their original sounds.

const ROOF: String = "res://assets/third_party/elevenlabs/night_fog/roof.res"
const SHUTTER: String = "res://assets/third_party/elevenlabs/night_fog/shutter.res"
const GALE: String = "res://assets/third_party/elevenlabs/night_fog/gale.res"
const SEA: String = "res://assets/third_party/elevenlabs/night_fog/breakers.res"
const CHAIN: String = "res://assets/third_party/elevenlabs/night_fog/strain.res"
const CRACK: String = "res://assets/third_party/elevenlabs/night_fog/crack.res"
const ROLL: String = "res://assets/third_party/elevenlabs/night_fog/roll.res"
const CRY: String = "res://assets/third_party/elevenlabs/night_fog/cry.res"
const SURGE: String = "res://assets/third_party/elevenlabs/night_fog/surge.res"
const PANT: String = "res://assets/third_party/elevenlabs/night_fog/pant.res"
const INHALE: String = "res://assets/third_party/elevenlabs/night_fog/inhale.res"
const RUSH: String = "res://assets/third_party/elevenlabs/night_fog/rush.res"
const TWIN: String = "res://assets/third_party/elevenlabs/night_fog/twin.res"
# The rescue at the stone.
const FLAME_CATCH: String = "res://assets/third_party/elevenlabs/rescue/flame_catch.ogg"
const GASP_GIRL: String = "res://assets/third_party/elevenlabs/rescue/gasp_girl.ogg"
const GASP_BOY: String = "res://assets/third_party/elevenlabs/rescue/gasp_boy.ogg"
const HOLDING: String = "res://assets/third_party/elevenlabs/rescue/strain.ogg"
const FOG_SNAP: String = "res://assets/third_party/elevenlabs/rescue/fog_snap.ogg"
const FOG_BURN: String = "res://assets/third_party/elevenlabs/rescue/fog_burn.ogg"


## A heavy stroke through rough water, three takes.
const OARS: PackedStringArray = [
	"res://assets/third_party/elevenlabs/sea/oar_1.ogg",
	"res://assets/third_party/elevenlabs/sea/oar_2.ogg",
	"res://assets/third_party/elevenlabs/sea/oar_3.ogg",
]


## Has [param boat] sound like hard work, never the same stroke twice running.
static func give_oars(boat: Rowboat) -> void:
	var strokes: AudioStreamRandomizer = AudioStreamRandomizer.new()
	for path: String in OARS:
		if ResourceLoader.exists(path):
			strokes.add_stream(-1, load(path) as AudioStream)
	if strokes.streams_count > 0:
		boat.catch_sound = strokes
		boat.catch_pitch = 1.0


static func clip(path: String, fallback: AudioStream = null) -> AudioStream:
	if ResourceLoader.exists(path):
		var take: AudioStream = load(path) as AudioStream
		if take != null:
			return take
	return fallback
