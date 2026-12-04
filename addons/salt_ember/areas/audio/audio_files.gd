@tool
class_name SeAudioFiles
extends RefCounted
## Makes music tracks and sounds: the small data files that give a recording a
## name the game can ask for.

## How loud, in words, and the decibels each means.
const LOUDNESS_WORDS: PackedStringArray = [
	"As recorded", "A little quieter", "Quieter", "Quiet", "Louder",
]
const LOUDNESS_DB: PackedFloat32Array = [0.0, -6.0, -12.0, -18.0, 4.0]


## A file made, or why not.
class Made extends RefCounted:
	var id: StringName
	var path: String
	## Why nothing was made, in words, or "".
	var error: String = ""


## Makes a music track called [param title] in [param folder] from the
## recording at [param recording]. [param taken] are the names already used.
static func make_track(folder: String, title: String, recording: String, loop: bool,
		volume_db: float, duck: bool, taken: Array[StringName]) -> Made:
	var track: MusicTrack = MusicTrack.new()
	track.title = title.strip_edges()
	track.recording = recording
	track.loop = loop
	track.volume_db = volume_db
	track.duck_under_dialogue = duck
	return _save(folder, track, track.title, recording, taken, "track")


## Makes a sound called [param title] in [param folder].
static func make_sound(folder: String, title: String, recording: String, volume_db: float,
		pitch_scale: float, taken: Array[StringName]) -> Made:
	var clip: SoundClip = SoundClip.new()
	clip.title = title.strip_edges()
	clip.recording = recording
	clip.volume_db = volume_db
	clip.pitch_scale = pitch_scale
	return _save(folder, clip, clip.title, recording, taken, "sound")


## Why a track or sound can't be made like this yet, or "".
static func problem(title: String, recording: String) -> String:
	if recording.is_empty():
		return "Choose a sound file."
	if not recording.begins_with("res://"):
		return "The file has to be inside the project."
	if not ResourceLoader.exists(recording):
		return "That sound file isn't here."
	if title.strip_edges().is_empty():
		return "Give it a name."
	return ""


static func _save(folder: String, data: Resource, title: String, recording: String,
		taken: Array[StringName], fallback: String) -> Made:
	var made: Made = Made.new()
	made.error = problem(title, recording)
	if not made.error.is_empty():
		return made
	made.id = WorkspaceAudioCues.id_for(title, taken, fallback)
	made.path = "%s/%s.tres" % [folder, made.id]
	if FileAccess.file_exists(made.path):
		made.error = "There's already a file called %s." % made.path.get_file()
		return made
	DirAccess.make_dir_recursive_absolute(folder)
	var result: Error = ResourceSaver.save(data, made.path)
	if result != OK:
		made.error = "Couldn't save it (%s)." % error_string(result)
	return made
