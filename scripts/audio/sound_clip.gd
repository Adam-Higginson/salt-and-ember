@tool
class_name SoundClip
extends Resource
## One short sound, as data: a file in [code]data/audio/sounds[/code] whose name
## is what [code]@sound[/code] calls it. It's what plays a [code]@sound[/code]
## in a scene that has no [SoundCues] node of its own with that sound.
##
## As with [MusicTrack], the recording is a path, so a missing third-party file
## is silent rather than an error. [code]@tool[/code] so the editor can read it.

## What the library calls it.
@export var title: String = ""
## The recording: a [code]res://[/code] path, written in full.
@export_file_path("*.ogg", "*.wav", "*.mp3", "*.tres") var recording: String = ""
## How loud, in decibels.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## 1 is as recorded; lower is deeper and slower.
@export_range(0.1, 3.0, 0.01) var pitch_scale: float = 1.0
## The audio bus it plays on.
@export var bus: StringName = &"Master"


## Whether the recording is on this machine.
func has_recording() -> bool:
	return not recording.is_empty() and ResourceLoader.exists(recording)


## The recording, or null if the file isn't here.
func load_stream() -> AudioStream:
	if not has_recording():
		return null
	return load(recording) as AudioStream
