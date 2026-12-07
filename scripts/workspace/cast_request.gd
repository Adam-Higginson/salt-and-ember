@tool
class_name CastRequest
extends RefCounted
## "Watch these characters move": a one-shot note the Cast browser (World, #422) leaves just
## before it plays the rehearsal room, saying whom to put on the stage. It is the same
## hand-over as [LaunchRequest]: a file inside [code].godot[/code] (never in git), valid for
## [constant MAX_AGE_SECONDS], and only in a game the editor started. The rehearsal room
## ([code]character_compare.gd[/code]) takes it and, if there is one, runs in its watching
## mode instead of taking pictures.

## Where the note goes.
const PATH: String = "res://.godot/salt_ember/cast_watch.cfg"
const MAX_AGE_SECONDS: float = 30.0
const _SECTION: String = "watch"
const _SKEW_SECONDS: float = 5.0

## The characters to stand in a row, as paths of [CharacterParts] files.
var parts: PackedStringArray = PackedStringArray()
## What to call each, in the same order ("Approved 012", "Candidate 017").
var labels: PackedStringArray = PackedStringArray()
## A picture to hang beside them (the artwork they should look like), or "".
var reference: String = ""


## Whom to show: [param files] and their [param names]. Empty means nothing to watch.
static func make(files: PackedStringArray, names: PackedStringArray,
		artwork: String = "") -> CastRequest:
	var request: CastRequest = CastRequest.new()
	request.parts = files
	request.labels = names
	request.reference = artwork
	return request


func is_empty() -> bool:
	return parts.is_empty()


## Writes the note. Makes the folder.
func write(path: String = PATH, now: float = -1.0) -> Error:
	var made: Error = DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(path.get_base_dir()))
	if made != OK:
		return made
	var file: ConfigFile = ConfigFile.new()
	file.set_value(_SECTION, "parts", parts)
	file.set_value(_SECTION, "labels", labels)
	file.set_value(_SECTION, "reference", reference)
	file.set_value(_SECTION, "written_at",
			now if now >= 0.0 else Time.get_unix_time_from_system())
	return file.save(path)


## The note at [param path], if it may be acted on: [param debugger_active] and fresh.
## Otherwise null. Looking at the note removes it, whatever the answer.
static func take(path: String, debugger_active: bool, now: float) -> CastRequest:
	if not FileAccess.file_exists(path):
		return null
	var file: ConfigFile = ConfigFile.new()
	var read: bool = file.load(path) == OK
	var written: float = float(str(file.get_value(_SECTION, "written_at", 0.0))) if read else 0.0
	var age: float = now - written
	var fresh: bool = read and age >= -_SKEW_SECONDS and age < MAX_AGE_SECONDS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not debugger_active or not fresh:
		return null
	var request: CastRequest = CastRequest.new()
	var files: PackedStringArray = file.get_value(_SECTION, "parts", PackedStringArray())
	var called: PackedStringArray = file.get_value(_SECTION, "labels", PackedStringArray())
	request.parts = files
	request.labels = called
	request.reference = str(file.get_value(_SECTION, "reference", ""))
	return null if request.is_empty() else request
