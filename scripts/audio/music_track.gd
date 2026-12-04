@tool
class_name MusicTrack
extends Resource
## One piece of music, as data: a file in [code]data/audio/music[/code] whose
## name is the track's id ([code]sunset_sit.tres[/code] is
## [code]@music sunset_sit[/code]). Make one in the editor with New Resource.
##
## The recording is a path, not a dragged-in stream, so a track whose file
## isn't on this machine (third-party music lives in the gitignored
## [code]assets/third_party[/code]) still loads and is simply silent.
##
## This is [code]@tool[/code] so the editor can read and audition it.

## What the library calls it.
@export var title: String = ""
## The recording: a [code]res://[/code] path, written in full.
@export_file_path("*.ogg", "*.wav", "*.mp3", "*.tres") var recording: String = ""
## Whether it goes round and round until something else is asked for.
@export var loop: bool = true
## How loud it is at its fullest, in decibels.
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## The audio bus it plays on.
@export var bus: StringName = &"Music"

@export_group("Under dialogue")
## Whether it drops while words are on screen.
@export var duck_under_dialogue: bool = false
## How much it drops by, in decibels.
@export_range(-30.0, 0.0, 0.5, "suffix:dB") var duck_db: float = -8.0


## Whether the recording is on this machine.
func has_recording() -> bool:
	return not recording.is_empty() and ResourceLoader.exists(recording)


## A copy of the recording that loops or not as [member loop] says, ready for
## an [AudioStreamPlayer], or null if the file isn't here.
func load_stream() -> AudioStream:
	if not has_recording():
		return null
	var loaded: AudioStream = load(recording) as AudioStream
	if loaded == null:
		return null
	var copy: AudioStream = loaded.duplicate() as AudioStream
	if copy is AudioStreamWAV:
		var wav: AudioStreamWAV = copy as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		if loop:
			wav.loop_begin = 0
			# Whatever the import compressed it to, the length in seconds times
			# the rate is the sample count the loop wants.
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	elif copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = loop
	elif copy is AudioStreamMP3:
		(copy as AudioStreamMP3).loop = loop
	return copy
