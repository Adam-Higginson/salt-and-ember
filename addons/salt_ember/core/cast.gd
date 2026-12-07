@tool
class_name SeCast
extends RefCounted
## The cast as the World area's Cast page sees it (#422): who there is, what art is here for
## each, and what the character tool says about them. It makes no decisions of its own:
## which candidates may be approved, the history and the exact revision all come from
## [code]tools/character/character.py status[/code], and approving is that tool's [code]approve[/code]
## (it sets the old character aside and puts it back on any failure). This only runs them
## and reads their answers. Creative feedback is a plain file beside the candidate.
##
## Programs run through [SeJobs] once [method use_jobs] has been called, so tests that build
## the services never start one; a test that wants to see what would run sets [member runner].

## A character's status arrived, or an approval ended.
signal changed
## An approval finished well: the model on disk changed.
signal approved(who: String)
## Something to tell the user: the text, and whether it went wrong.
signal told(text: String, bad: bool)

const RECIPES: String = "res://data/characters/recipes"
const STORE: String = "res://assets/third_party/characters"
const CAST_FILES: String = "res://data/characters/cast"
const TOOL: String = "res://tools/character/character.py"
const STATUS_KIND: StringName = &"cast_status"
const APPROVE_KIND: StringName = &"cast_approve"
## The rehearsal room, which can be played to watch characters move.
const ROOM: String = "res://scenes/tools/character_compare.tscn"
## The pictures a candidate has (its comparison sheets), in the order they are offered.
const SHEETS: PackedStringArray = ["look", "join", "faces", "motion"]
const FEEDBACK_FILE: String = "feedback.md"

## Runs a program: [code]func(kind: StringName, path: String, arguments: PackedStringArray,
## finish_first: bool, done: Callable)[/code]; [code]done[/code] takes a [SeJobs.Result].
var runner: Callable
## The program that runs the tool.
var python: String = "python"
## Where recipes and the art are (tests point them at a folder of their own).
var recipes_dir: String = RECIPES
var store_dir: String = STORE
var cast_dir: String = CAST_FILES

## The last status read for each character.
var statuses: Dictionary[String, Character] = {}
## What went wrong reading a character's status, by name.
var problems: Dictionary[String, String] = {}
## The character whose approval is under way, or "".
var approving: String = ""

var _jobs_holder: SeJobs


## One candidate, as the tool describes it.
class Candidate extends RefCounted:
	var number: String = ""
	## What the model is, exactly: approval is only of this.
	var revision: String = ""
	var built: String = ""
	## "ok", "warn", "fail" or "none" (no checks).
	var worst: String = "none"
	var checks: Array[Dictionary] = []
	## Why it can't be approved, or "".
	var blocked: String = ""
	var feedback: String = ""
	## It is the one the game uses.
	var approved: bool = false


## One character, as the tool describes it.
class Character extends RefCounted:
	var name: String = ""
	var art: bool = false
	## The reference artwork's project-relative path, or "".
	var reference: String = ""
	## {candidate, approved, replaced, revision}, or empty when nothing is approved.
	var approved: Dictionary = {}
	var history: Array[Dictionary] = []
	var candidates: Array[Candidate] = []

	func candidate(number: String) -> Candidate:
		for each: Candidate in candidates:
			if each.number == number:
				return each
		return null

	func newest() -> Candidate:
		return candidates.back() if not candidates.is_empty() else null


func _init() -> void:
	runner = _run_with_jobs


## Uses [param jobs] to run programs.
func use_jobs(jobs: SeJobs) -> void:
	_jobs_holder = jobs


## The characters the project has recipes for, by name. Needs no art.
func names() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(recipes_dir):
		if file.ends_with(".json"):
			found.append(file.get_basename())
	found.sort()
	return found


## Whether the art for [param who] has been cloned to this PC.
func art_here(who: String) -> bool:
	return DirAccess.dir_exists_absolute(_global(store_dir.path_join(who)))


## The character's own cast file (what scenes name), or "".
func cast_file(who: String) -> String:
	var path: String = cast_dir.path_join(who + ".tres")
	return path if FileAccess.file_exists(path) else ""


## Where a candidate's folder is.
func candidate_dir(who: String, number: String) -> String:
	return store_dir.path_join(who).path_join("candidates").path_join(number)


## The approved character's folder.
func approved_dir(who: String) -> String:
	return store_dir.path_join(who).path_join("approved")


## The parts file to show for a candidate, or "".
func candidate_parts(who: String, number: String) -> String:
	var path: String = candidate_dir(who, number).path_join(who + ".tres")
	return path if FileAccess.file_exists(path) else ""


## The picture of [param sheet] for a candidate or (number "approved") the approved character,
## or null. The sheets are in folders Godot ignores, so they are read as files.
func sheet(who: String, number: String, called: String) -> Texture2D:
	var folder: String = approved_dir(who) if number == "approved" else candidate_dir(who, number)
	return load_picture(folder.path_join("evidence").path_join(called + ".png"))


## The reference artwork of [param who], or null.
func reference_picture(who: String) -> Texture2D:
	var found: Character = statuses.get(who)
	if found == null or found.reference.is_empty():
		return null
	return load_picture("res://" + found.reference)


## The reference artwork the recipe names (a project-relative path), or "". Read from the
## recipe file itself, so the pictures along the top need no call to the tool.
func reference_of(who: String) -> String:
	var path: String = recipes_dir.path_join(who + ".json")
	if not FileAccess.file_exists(path):
		return ""
	var json: JSON = JSON.new()
	var data: Variant = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	var recipe: Dictionary = data if data is Dictionary else {}
	var named: String = str(recipe.get("reference", ""))
	return named if not named.is_empty() and FileAccess.file_exists("res://" + named) else ""


## A picture from a file anywhere, or null.
static func load_picture(path: String) -> Texture2D:
	var global: String = ProjectSettings.globalize_path(path) if path.begins_with("res://") \
			or path.begins_with("user://") else path
	if not FileAccess.file_exists(global):
		return null
	var image: Image = Image.load_from_file(global)
	return ImageTexture.create_from_image(image) if image != null else null


## Asks the tool about [param who]; [member statuses] has the answer when [signal changed]
## comes. A character with no art isn't asked.
func refresh(who: String) -> void:
	problems.erase(who)
	if not art_here(who):
		statuses.erase(who)
		changed.emit()
		return
	run(STATUS_KIND, ["status", who], false, _on_status.bind(who))


## What the tool is asked to do to approve [param number] of [param who]: exactly the
## revision that was reviewed, replacing only when [param replace] (the user said so).
func approve_arguments(who: String, number: String, revision: String,
		replace: bool) -> PackedStringArray:
	var arguments: PackedStringArray = PackedStringArray(["approve", who, number])
	if not revision.is_empty():
		arguments.append("--expect=" + revision)
	if replace:
		arguments.append("--replace")
	return arguments


## Approves. The tool's own rules decide; its words come back in [signal told]. Never
## runs while another approval is going.
func approve(who: String, number: String, revision: String, replace: bool) -> bool:
	if not approving.is_empty():
		return false
	approving = who
	changed.emit()
	run(APPROVE_KIND, approve_arguments(who, number, revision, replace), true,
			_on_approved.bind(who, number))
	return true


## Starts the tool with [param arguments]. [param done] gets a [SeJobs.Result].
func run(kind: StringName, arguments: PackedStringArray, finish_first: bool, done: Callable) \
		-> void:
	if not runner.is_valid():
		return
	var all: PackedStringArray = PackedStringArray([ProjectSettings.globalize_path(TOOL)])
	all.append_array(arguments)
	runner.call(kind, python, all, finish_first, done)


## The notes saved beside a candidate, or "".
func feedback(who: String, number: String) -> String:
	var path: String = candidate_dir(who, number).path_join(FEEDBACK_FILE)
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


## Saves [param text] as the feedback on a candidate: a plain file the character artist reads.
## Empty text removes the file. False if it couldn't be written.
func save_feedback(who: String, number: String, text: String) -> bool:
	var path: String = candidate_dir(who, number).path_join(FEEDBACK_FILE)
	if text.strip_edges().is_empty():
		if FileAccess.file_exists(path):
			return DirAccess.remove_absolute(_global(path)) == OK
		return true
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text.strip_edges() + "\n")
	return true


## Reads the tool's [code]status[/code] answer. Null if it isn't one.
static func parse(text: String) -> Character:
	var json: JSON = JSON.new()
	var data: Variant = json.data if json.parse(text) == OK else null
	var found: Dictionary = data if data is Dictionary else {}
	if found.is_empty() or not found.has("name"):
		return null
	var who: Character = Character.new()
	who.name = str(found["name"])
	who.art = found.get("art", false) == true
	who.reference = str(found.get("reference", ""))
	var approved: Variant = found.get("approved")
	who.approved = approved if approved is Dictionary else {}
	for entry: Variant in found.get("history", []):
		if entry is Dictionary:
			who.history.append(entry)
	for entry: Variant in found.get("candidates", []):
		var data_of: Dictionary = entry if entry is Dictionary else {}
		var each: Candidate = Candidate.new()
		each.number = str(data_of.get("number", ""))
		each.revision = str(data_of.get("revision", ""))
		each.built = str(data_of.get("built", ""))
		each.worst = str(data_of.get("worst", "none"))
		each.blocked = str(data_of.get("blocked", ""))
		each.feedback = str(data_of.get("feedback", ""))
		each.approved = data_of.get("approved", false) == true
		for check: Variant in data_of.get("checks", []):
			if check is Dictionary:
				each.checks.append(check)
		if not each.number.is_empty():
			who.candidates.append(each)
	return who


func _on_status(result: SeJobs.Result, who: String) -> void:
	if result.exit_code != 0:
		problems[who] = _words(result, "The character tool couldn't be run (is Python installed?).")
		statuses.erase(who)
	else:
		var read: Character = parse(result.output)
		if read == null:
			problems[who] = "The character tool gave an answer this page can't read."
			statuses.erase(who)
		else:
			statuses[who] = read
	changed.emit()


func _on_approved(result: SeJobs.Result, who: String, number: String) -> void:
	approving = ""
	var said: String = _words(result, "")
	if result.exit_code == 0:
		told.emit("Candidate %s is now the approved %s." % [number, who.replace("_", " ")], false)
		approved.emit(who)
	else:
		told.emit(said if not said.is_empty() else "Approving failed. Nothing was changed.", true)
	refresh(who)


# The tool's own words: its STOPPED line, or else the last line it said.
static func _words(result: SeJobs.Result, otherwise: String) -> String:
	var lines: PackedStringArray = (result.output + "\n" + result.errors).split("\n", false)
	for line: String in lines:
		if line.begins_with("STOPPED: "):
			return line.trim_prefix("STOPPED: ")
	return lines[lines.size() - 1].strip_edges() if not lines.is_empty() else otherwise


func _run_with_jobs(kind: StringName, path: String, arguments: PackedStringArray,
		finish_first: bool, done: Callable) -> void:
	if _jobs_holder != null:
		_jobs_holder.run_process(kind, path, arguments, done, finish_first)


static func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") \
			or path.begins_with("user://") else path
