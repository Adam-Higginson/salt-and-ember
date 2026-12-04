@tool
class_name LaunchRequest
extends RefCounted
## "Start the game here": a one-shot note the editor workspace (#350) leaves
## just before it plays a scene, saying which moment to start, and optionally
## a conversation section to run or a quest stage to be at. The game's debug
## hub takes it as it starts, so the moment is up in one load.
##
## The note is written to [constant PATH] (inside [code].godot[/code], so each
## project folder has its own and it is never in git). It counts only for
## [constant MAX_AGE_SECONDS] and only in a game with a debugger attached (one
## the editor started): test runs and headless checks never act on it.
##
## From the dock:
## [codeblock]
## LaunchRequest.make(&"home_stew").write()
## EditorInterface.play_custom_scene(preset.scene)
## [/codeblock]

## Where the note goes.
const PATH: String = "res://.godot/salt_ember/launch.cfg"
## How old a note may be and still count.
const MAX_AGE_SECONDS: float = 30.0
const _SECTION: String = "launch"
# A clock that disagrees by this much is still the same clock.
const _SKEW_SECONDS: float = 5.0

## The moment's id (its file name in data/beats). Required.
var moment: StringName = &""
## A conversation to run instead of the moment's own: "file" or
## "file.section". Empty keeps the moment's.
var run: String = ""
## A quest and stage to be at instead of the moment's own. Both or neither.
var quest: StringName = &""
var stage: StringName = &""


static func make(moment_id: StringName, run_target: String = "", quest_id: StringName = &"",
		stage_id: StringName = &"") -> LaunchRequest:
	var request: LaunchRequest = LaunchRequest.new()
	request.moment = moment_id
	request.run = run_target
	request.quest = quest_id
	request.stage = stage_id
	return request


## The request as plain values, as the link's [code]start[/code] message
## carries it.
func to_dict() -> Dictionary:
	return {"moment": String(moment), "run": run, "quest": String(quest), "stage": String(stage)}


## The request in [param data] (see [method to_dict]), or null if it names no
## moment.
static func from_dict(data: Dictionary) -> LaunchRequest:
	var named: String = str(data.get("moment", ""))
	if named.is_empty():
		return null
	return make(StringName(named), str(data.get("run", "")),
			StringName(str(data.get("quest", ""))), StringName(str(data.get("stage", ""))))


## Writes the note, stamped with [param now] (Unix seconds; the clock if not
## given). Makes the folder.
func write(path: String = PATH, now: float = -1.0) -> Error:
	var folder: String = ProjectSettings.globalize_path(path.get_base_dir())
	var made: Error = DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return made
	var file: ConfigFile = ConfigFile.new()
	var data: Dictionary = to_dict()
	for key: String in data:
		file.set_value(_SECTION, key, data[key])
	file.set_value(_SECTION, "written_at",
			now if now >= 0.0 else Time.get_unix_time_from_system())
	return file.save(path)


## The note at [param path], if it may be acted on: [param debugger_active]
## (see [method EngineDebugger.is_active]) and written less than
## [constant MAX_AGE_SECONDS] before [param now]. Otherwise null.
##
## It can be taken once: a game with a debugger removes it whatever it says.
## Without a debugger (a test run, the story check) a fresh note is left for
## the game it was meant for, which may still be loading; a stale or broken
## one is removed.
static func take(path: String, debugger_active: bool, now: float) -> LaunchRequest:
	if not FileAccess.file_exists(path):
		return null
	var file: ConfigFile = ConfigFile.new()
	var read: bool = file.load(path) == OK
	var written: float = 0.0
	if read:
		written = float(str(file.get_value(_SECTION, "written_at", 0.0)))
	var age: float = now - written
	var fresh: bool = read and age >= -_SKEW_SECONDS and age < MAX_AGE_SECONDS
	if debugger_active or not fresh:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not debugger_active or not fresh:
		return null
	var data: Dictionary = {}
	for key: String in ["moment", "run", "quest", "stage"]:
		data[key] = file.get_value(_SECTION, key, "")
	return from_dict(data)
