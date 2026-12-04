@tool
class_name WorkspaceRunProblems
extends RefCounted
## Plain words for the problems the running game reports ([method
## LinkMessages.problem]), and which of them are known noise (#350). Noise is
## fixed where it comes from when it can be; what is listed here can't be, and
## is only hidden, never thrown away.

## Messages to hide, each by a piece of its text and why it doesn't matter.
## Both come from the island's opening.
const NOISE: Array[Dictionary] = [
	{
		"has": "Change collision mode to a non-editor mode for releases",
		"why": "The island's ground is solid in the editor too. It only matters for a release.",
	},
	{
		"has": "Interpolated Camera3D triggered from outside physics process",
		"why": "Godot's own “possibly benign” note about a cutscene camera on the move.",
	},
]

# The most of Godot's own sentence shown when we have no better one.
const _LONGEST: int = 160

# What Godot says, and what to say instead. "%s" takes what the pattern caught.
const _PLAIN: Array[Array] = [
	["^Cannot call method '(.+?)' on a null value",
			"Something the game needed wasn't there (it tried to use '%s' on nothing)."],
	["^Invalid call\\. Nonexistent function '(.+?)' in base 'Nil'",
			"Something the game needed wasn't there (it tried to use '%s' on nothing)."],
	["^Invalid access to property or key '(.+?)' on a base object of type 'Nil'",
			"Something the game needed wasn't there (it tried to read '%s' from nothing)."],
	["^Node not found: \"(.+?)\"", "A part of the scene is missing: %s."],
	["^(?:Failed loading resource|Resource file not found|Cannot open file):? '?(res://[^'\\s]+)",
			"A file couldn't be loaded: %s."],
	["invalid UID: uid://\\w+ - using text path instead: (res://\\S+)",
			"%s has a new id, so Godot found it by its name. Nothing is broken."],
]


## Whether [param problem] is only a warning.
static func is_warning(problem: Dictionary) -> bool:
	return str(problem.get("kind", "")) == "warning"


## Whether [param problem] is known noise (see [constant NOISE]).
static func is_noise(problem: Dictionary, noise: Array[Dictionary] = NOISE) -> bool:
	return not why_noise(problem, noise).is_empty()


## Why [param problem] doesn't matter, or "" if it isn't known noise.
static func why_noise(problem: Dictionary, noise: Array[Dictionary] = NOISE) -> String:
	var text: String = str(problem.get("text", ""))
	for known: Dictionary in noise:
		if text.contains(str(known["has"])):
			return str(known["why"])
	return ""


## [param problem] in a sentence.
static func plain(problem: Dictionary) -> String:
	var text: String = str(problem.get("text", "")).strip_edges()
	var kind: String = str(problem.get("kind", ""))
	if kind == "workspace":
		return text
	for entry: Array in _PLAIN:
		var pattern: String = entry[0]
		var found: RegExMatch = RegEx.create_from_string(pattern).search(text)
		if found != null:
			# Godot's own sentence often ends the path with a full stop.
			var caught: String = found.get_string(1).trim_suffix(".")
			if caught.begins_with("res://"):
				caught = caught.get_file()
			var sentence: String = entry[1]
			return sentence % caught
	var first: String = text.get_slice("\n", 0)
	if first.length() > _LONGEST:
		first = first.left(_LONGEST - 1) + "…"
	if kind == "shader":
		return "A look didn't work (a shader): %s" % first
	return first


## Where [param problem] came from, as "file, line 12", or "". A file inside
## Godot itself is no help to anyone, so where Godot reports one, the file its
## message starts with is given instead, if it names one.
static func place(problem: Dictionary) -> String:
	var file: String = str(problem.get("file", ""))
	var line: int = problem.get("line", 0)
	if not file.begins_with("res://"):
		var named: RegExMatch = RegEx.create_from_string("^(res://[^:]+):(\\d+) ") \
				.search(str(problem.get("text", "")))
		if named == null:
			return ""
		file = named.get_string(1)
		line = named.get_string(2).to_int()
	var name: String = file.get_file()
	return "%s, line %d" % [name, line] if line > 0 else name


## Whether [param problem] points at a script of ours that can be opened.
static func opens_a_script(problem: Dictionary) -> bool:
	var file: String = str(problem.get("file", ""))
	return file.begins_with("res://") and file.ends_with(".gd")
