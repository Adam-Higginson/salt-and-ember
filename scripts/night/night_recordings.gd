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


static func clip(path: String, fallback: AudioStream = null) -> AudioStream:
	if ResourceLoader.exists(path):
		var take: AudioStream = load(path) as AudioStream
		if take != null:
			return take
	return fallback
