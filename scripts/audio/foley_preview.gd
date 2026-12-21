class_name FoleyPreview
extends RefCounted
## Noncommercial playtest audio. Scenes retain public defaults for checkouts
## without the private recordings.

const FOLDER: String = "res://assets/third_party/elevenlabs/foley_preview/"
## Only finished mixes go into playtest builds. The folder also holds source layers.
const MIXES: PackedStringArray = [
	"text1", "text2", "text3", "text4", "advance", "choice", "confirm", "close",
	"chest", "treasure",
	"knife1", "knife2", "knife3", "cleave", "spin", "hit", "deflect", "pan", "dodge",
]


static func path_for(id: String) -> String:
	return FOLDER + id + ".wav"


static func recording(id: String, fallback: AudioStream = null) -> AudioStream:
	var path: String = path_for(id)
	if ResourceLoader.exists(path):
		var stream: AudioStream = load(path) as AudioStream
		if stream != null:
			return stream
	return fallback


## Only replace a varied sound when the whole set is available.
static func variations(ids: Array[String]) -> AudioStreamRandomizer:
	var pool: AudioStreamRandomizer = AudioStreamRandomizer.new()
	pool.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	for id: String in ids:
		var take: AudioStream = recording(id)
		if take == null:
			return null
		pool.add_stream(-1, take)
	return pool
