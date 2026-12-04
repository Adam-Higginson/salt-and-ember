@tool
class_name WorkspaceQuestIds
extends RefCounted
## Makes the names the user never types, from the titles they do: a quest's id
## (which is its file name), a stage's, and a flag's, with the prefix of the
## place it happens in. Made once; never renamed when a title changes, since
## saves, moments and dialogue may say them.

## The longest id a title makes, cut at a word.
const LONGEST: int = 40
## Stage ids that are the quest's own progress flags.
const RESERVED_STAGES: PackedStringArray = ["started", "done"]


## [param title] as an id: lower case words joined by underscores, starting with
## a letter. "" if nothing in it can be used.
static func slug(title: String) -> String:
	var made: String = ""
	var gap: bool = false
	for letter: String in title.to_lower():
		var usable: bool = (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9")
		if usable:
			if gap and not made.is_empty():
				made += "_"
			made += letter
			gap = false
		elif letter != "'":
			gap = true
	while not made.is_empty() and (made[0] >= "0" and made[0] <= "9" or made[0] == "_"):
		made = made.substr(1)
	if made.length() <= LONGEST:
		return made
	var cut: int = made.rfind("_", LONGEST)
	return made.left(cut if cut > 0 else LONGEST)


## [param base], or [param base]_2, _3 and so on: the first not in [param taken].
static func unique(base: String, taken: PackedStringArray) -> String:
	if not taken.has(base):
		return base
	var number: int = 2
	while taken.has("%s_%d" % [base, number]):
		number += 1
	return "%s_%d" % [base, number]


## A stage id from [param title], not one in [param taken] and not a word the
## quest uses itself. "stage" if the title has nothing to use.
static func stage_id(title: String, taken: PackedStringArray) -> String:
	var base: String = slug(title)
	if base.is_empty():
		base = "stage"
	var avoid: PackedStringArray = taken.duplicate()
	avoid.append_array(RESERVED_STAGES)
	return unique(base, avoid)


## The registry prefix, with its underscore, for something in the location at
## [param scene_path]: [code]home_[/code], [code]ship_[/code] or [code]cove_[/code]
## by where it is, and [code]home_workshop_[/code] in the workshop. Aboard is the
## default, since most scenes that aren't home or a cove are the ship's.
static func prefix_for(scene_path: String) -> String:
	var path: String = scene_path.to_lower()
	if path.contains("workshop"):
		return "home_workshop_"
	if path.contains("cove"):
		return "cove_"
	for home: String in ["home", "cottage", "/intro/"]:
		if path.contains(home):
			return "home_"
	return "ship_"


## A new flag for something called [param title] in the location at [param
## scene_path], not one of [param taken].
static func flag(title: String, scene_path: String, taken: PackedStringArray) -> String:
	var words: String = slug(title)
	if words.is_empty():
		words = "done"
	var prefix: String = prefix_for(scene_path)
	# A title already saying where ("workshop door") doesn't say it twice.
	for part: String in prefix.split("_", false):
		words = words.trim_prefix(part + "_")
	return unique(prefix + words, taken)
