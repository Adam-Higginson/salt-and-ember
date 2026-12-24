class_name OptionalSound3D
extends AudioStreamPlayer3D
## An [OptionalSound] with a place in the world: it plays a recording if the file is there
## and stays silent if it isn't (it lives in assets/third_party/, which a fresh clone and CI
## don't have). It never starts by itself: whoever owns it plays it.

## The recording to play, if it's there.
@export_file("*.ogg") var recording: String = ""
## Whether it plays round and round once it has started.
@export var loop: bool = false


func _ready() -> void:
	if recording.is_empty() or not ResourceLoader.exists(recording):
		return
	var loaded: AudioStreamOggVorbis = load(recording) as AudioStreamOggVorbis
	if loaded != null:
		loaded.loop = loop
		stream = loaded
