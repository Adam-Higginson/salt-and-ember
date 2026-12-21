class_name FoleyPreview
extends RefCounted
## Local audition recordings. These free-plan takes cannot ship commercially.
## ExportList keeps them out of builds. Scenes retain their public defaults.

const FOLDER: String = "res://assets/third_party/elevenlabs/foley_preview/"


static func recording(id: String, fallback: AudioStream = null) -> AudioStream:
	var path: String = FOLDER + id + ".wav"
	if OS.has_feature("editor") and ResourceLoader.exists(path):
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
