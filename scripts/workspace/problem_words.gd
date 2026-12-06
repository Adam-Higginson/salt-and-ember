@tool
class_name ProblemWords
extends RefCounted
## What a story check finding says in the workspace's words (design.md,
## "Words"), and where to go to fix it (#350). The check's own message, with its
## ids and paths, stays as the tooltip.

## What opening a finding does.
enum Target {
	NONE,
	## A line of a conversation.
	CONVERSATION,
	## A location, with a node selected.
	SCENE,
	## A game script (for Claude).
	SCRIPT,
	## A moment, quest, track or sound: shown in the Inspector.
	RESOURCE,
	## A plain text file, such as the story's list of flags.
	TEXT_FILE,
	## An interaction point: its location with it selected, and the Quest panel
	## on it.
	POINT,
}

const DIALOGUE: String = "res://data/dialogue"


## A finding as the user reads it.
class Said extends RefCounted:
	## One plain sentence.
	var sentence: String = ""
	## Where, in a few words: "Workshop conversation, line 4".
	var where: String = ""
	var target: Target = Target.NONE
	## The file to open.
	var path: String = ""
	var conversation: StringName = &""
	var section: StringName = &"start"
	var line: int = 0
	## The node to select in the scene, as a path from its root, or "".
	var node: String = ""


## What [param finding] says. [param read] gives a file's text
## ([code]func(path: String) -> String[/code]); left out, the file system does.
static func describe(finding: StoryReport.Finding, read: Callable = Callable()) -> Said:
	var reader: Callable = read if read.is_valid() else _file_text
	var said: Said = Said.new()
	_place(said, finding, reader)
	said.sentence = _sentence(finding.category, finding.message)
	return said


## The section [param line] of [param text] is in.
static func section_at(text: String, line: int) -> StringName:
	var section: StringName = &"start"
	var number: int = 0
	for raw: String in text.split("\n"):
		number += 1
		var stripped: String = raw.strip_edges()
		if stripped.begins_with("~"):
			var named: String = stripped.substr(1).strip_edges()
			if not named.is_empty():
				section = StringName(named)
		if number >= line:
			break
	return section


# ---- where ------------------------------------------------------------------

static func _place(said: Said, finding: StoryReport.Finding, reader: Callable) -> void:
	var place: String = finding.place
	var dialogue: RegExMatch = _regex("^([a-z0-9_]+)\\.dlg(?: line (\\d+)|, ~ (\\S+))?$") \
			.search(place)
	if dialogue != null:
		_conversation(said, StringName(dialogue.get_string(1)), dialogue.get_string(2).to_int(),
				StringName(dialogue.get_string(3)), finding.message, reader)
		return
	# "res://x.tscn, node Foo (field)", "..., AnimationPlayer Foo", "res://x.gd (field)".
	var found: RegExMatch = _regex(
			"^(res://[^,(]+?)(?:, node (.+?)(?: \\(\\w+\\))?|, AnimationPlayer (.+?)| \\(\\w+\\))?$") \
			.search(place)
	if found == null:
		said.where = place
		return
	said.path = found.get_string(1).strip_edges()
	var node_name: String = found.get_string(2) + found.get_string(3)
	var extension: String = said.path.get_extension()
	var name: String = WorkspaceNames.words(said.path.get_file().get_basename())
	if extension == "tscn":
		# A point's list of actions, whatever is wrong in it.
		said.target = Target.POINT if finding.category == "action" \
				or place.ends_with(" (actions)") else Target.SCENE
		said.where = _location_name(said.path, reader)
		if not node_name.is_empty():
			said.node = _node_path(said.path, node_name, reader)
			# A path ("Marks/Crate/Point") is said as the part and what it's on.
			var named: PackedStringArray = PackedStringArray()
			for part: String in node_name.split("/").slice(-2):
				named.append(WorkspaceNames.words(part))
			said.where += ", %s" % " › ".join(named)
	elif extension == "gd":
		said.target = Target.SCRIPT
		said.where = "Game code: %s" % name
	elif extension == "txt":
		said.target = Target.TEXT_FILE
		said.where = "The story's list of flags"
	elif extension == "tres":
		said.target = Target.RESOURCE
		said.where = _resource_where(said.path, reader)
	elif extension == "dlg":
		_conversation(said, StringName(said.path.get_file().get_basename()), 0, &"",
				finding.message, reader)
	else:
		said.where = name


static func _conversation(said: Said, id: StringName, line: int, section: StringName,
		message: String, reader: Callable) -> void:
	said.target = Target.CONVERSATION
	said.conversation = id
	said.path = "%s/%s.dlg" % [DIALOGUE, id]
	var at: int = line
	# The reader's own messages carry the line: "line 4: ...".
	var said_line: RegExMatch = _regex("^line (\\d+): ").search(message)
	if at == 0 and said_line != null:
		at = said_line.get_string(1).to_int()
	said.line = at
	if section != &"":
		said.section = section
	elif at > 0:
		var text: String = reader.call(said.path)
		said.section = section_at(text, at)
	said.where = "%s conversation" % WorkspaceNames.words(String(id))
	if said.section != &"start":
		said.where += " › %s" % WorkspaceNames.words(String(said.section))
	if at > 0:
		said.where += ", line %d" % at


static func _location_name(path: String, reader: Callable) -> String:
	var text: String = reader.call(path)
	if not text.is_empty():
		var index: WorkspaceSceneIndex = WorkspaceSceneIndex.parse(text)
		if not index.location_name.is_empty():
			return index.location_name
	return WorkspaceNames.words(path.get_file().get_basename())


static func _node_path(path: String, node_name: String, reader: Callable) -> String:
	var text: String = reader.call(path)
	if text.is_empty():
		return ""
	for node: SceneText.SceneNode in SceneText.parse(text).nodes:
		if node.path == node_name or node.name == node_name:
			return node.path
	return ""


static func _resource_where(path: String, reader: Callable) -> String:
	var name: String = WorkspaceNames.words(path.get_file().get_basename())
	if path.begins_with("res://data/beats/"):
		var text: String = reader.call(path)
		var title: RegExMatch = _regex("(?m)^title = \"(.*)\"$").search(text)
		return "Moment: %s" % (title.get_string(1) if title != null else name)
	if path.begins_with("res://data/quests/"):
		return "Quest: %s" % name
	if path.begins_with("res://data/audio/music/"):
		return "Music: %s" % name
	if path.begins_with("res://data/audio/sounds/"):
		return "Sound: %s" % name
	return name


# ---- the sentence -----------------------------------------------------------

static func _sentence(category: String, message: String) -> String:
	var text: String = message
	var meant: String = ""
	var suggestion: RegExMatch = _regex("\\. Did you mean '([^']+)'\\?").search(text)
	if suggestion != null:
		meant = " Did you mean “%s”?" % suggestion.get_string(1)
		text = text.substr(0, suggestion.get_start())
	var said: String = ""
	match category:
		"clip":
			said = _fill(text, "^@\\w+ (\\S+):", "A move called “%s” is played, but no location has it.")
		"shot":
			said = _fill(text, "^@shot (\\S+):",
					"The camera goes to a shot called “%s”, but no location has it.")
		"mark":
			said = _mark_sentence(text)
		"actor":
			said = _fill(text, "nobody is called '([^']+)'", "Nobody is called “%s”.")
		"anim":
			var anim: RegExMatch = _regex("^@anim (\\S+) (\\S+):").search(text)
			if anim != null:
				said = "%s has no performance called “%s”." % [
						WorkspaceNames.person(StringName(anim.get_string(1))), anim.get_string(2)]
		"face":
			said = "The lantern has no face to move: his eyes are set with “look”."
		"music":
			said = _audio_sentence(text, "music", "@music .*?(\\S+): there's no track")
		"sound":
			said = _audio_sentence(text, "sound", "^@sound (\\S+):")
		"quest":
			said = _quest_sentence(text)
		"action":
			said = _action_sentence(text)
		"flag":
			said = _flag_sentence(text)
		"section":
			said = _section_sentence(text)
		"cutscene":
			said = _fill(text, "data/dialogue/([^.]+)\\.", "There's no conversation called “%s”.")
		"track":
			said = _fill(text, "a track points at '([^']+)'",
					"A move in this location moves a part that isn't there: “%s”.")
		"person":
			said = _fill(text, "data/people/([^.]+)\\.", "There's no person called “%s”.")
		"mesh":
			said = "A 3D model is saved inside this file, which mustn't be in the public game. " \
					+ "Tell Claude."
		"id":
			said = _fill(text, "the id '[^']*' is also on ([^:]+):",
					"Two things share an id (the other is %s). Clear one so it gets a new one.")
		"activity":
			said = _fill(text, "activity '([^']+)'",
					"Someone's day includes “%s”, but no spot offers it.")
		"unused":
			said = _unused_sentence(text)
		"moment":
			said = _moment_sentence(text)
		"registry":
			said = _fill(text, "^the flag '([^']+)' doesn't start",
					"The flag “%s” needs its place at the front, such as home_.")
	if said.is_empty():
		said = _plain(text)
	return said + meant


static func _mark_sentence(text: String) -> String:
	var found: RegExMatch = _regex("^@(\\w+) (\\S+) (\\S+):").search(text)
	if found == null:
		return ""
	var who: String = WorkspaceNames.person(StringName(found.get_string(2)))
	var mark: String = found.get_string(3)
	if found.get_string(1) == "gaze":
		return "%s is told to look at “%s”, but there's no mark or person called that." % [who, mark]
	if found.get_string(1) == "face":
		return "%s is told to face “%s”, but there's no mark or person called that." % [who, mark]
	return "%s is sent to a mark called “%s”, but no location has it." % [who, mark]


static func _audio_sentence(text: String, kind: String, used: String) -> String:
	var found: RegExMatch = _regex(used).search(text)
	if found != null:
		return "There's no %s called “%s”." % [kind, found.get_string(1)]
	if text == "has no recording":
		return "This %s has no recording yet." % kind
	if text.begins_with("there's no file "):
		return "This %s's recording isn't there." % kind
	if text.begins_with("its recording must be"):
		return "This %s's recording has to be a file inside the game." % kind
	if text.begins_with("isn't a "):
		return "This %s file isn't set up properly." % kind
	return ""


# What a [QuestAction] says is wrong with it, without its class name: an
# interaction point's, or one in a quest.
static func _action_sentence(text: String) -> String:
	var whole: Dictionary[String, String] = {
		"an action slot is empty": "One of the things it does is an empty slot.",
		"SetFlagAction has no flag": "It sets a flag, but no flag is chosen.",
		"GiveItemAction has no item": "It hands over an item, but none is chosen.",
		"LanternSaysAction has no moment":
				"The lantern is to say something, but no line is chosen.",
		"PlaySectionAction has no cutscene": "It plays a conversation, but none is chosen.",
	}
	if whole.has(text):
		return whole[text]
	var section: RegExMatch = _regex("^PlaySectionAction: (\\w+)\\.dlg has no section '([^']+)'") \
			.search(text)
	if section != null:
		return "It plays the section “%s” of %s, which doesn't exist." % [
				section.get_string(2), WorkspaceNames.words(section.get_string(1))]
	var checks: Array[PackedStringArray] = [
		["^SetFlagAction flag: '([^']+)' isn't in the registry",
				"It sets the flag “%s”, which isn't in the story's list."],
		["^SetFlagAction flag: '([^']+)' is a fact",
				"It sets “%s”, which the game works out, so it can't be set."],
		["^GiveItemAction: there's no item called '([^']+)'",
				"It hands over an item called “%s”, which doesn't exist."],
		["^GiveItemAction '([^']+)': count", "It hands over no “%s”: the count must be 1 or more."],
		["^LanternSaysAction '([^']+)': the quest has no Remarks",
				"The lantern is to say “%s”, but no file of lines is chosen for it."],
		["^LanternSaysAction: \\S+ has no \\[on ([^\\]]+)\\] lines",
				"The lantern is to say “%s”, but there are no lines for that."],
		["^PlaySectionAction: there's no cutscene called '([^']+)'",
				"It plays a conversation called “%s”, which doesn't exist."],
	]
	for check: PackedStringArray in checks:
		var said: String = _fill(text, check[0], check[1])
		if not said.is_empty():
			return said
	return ""


static func _quest_sentence(text: String) -> String:
	var acting: RegExMatch = _regex("^(?:stage '([^']*)' on_done|on_complete): (.+)$").search(text)
	if acting != null:
		var wrong: String = _action_sentence(acting.get_string(2))
		if not wrong.is_empty():
			if acting.get_string(1).is_empty():
				return "When the quest is done: %s" % wrong
			return "After the stage “%s”: %s" % [
					WorkspaceNames.words(acting.get_string(1)), wrong]
	var missing: String = _fill(text, "there's no quest called '([^']+)'",
			"There's no quest called “%s”.")
	if not missing.is_empty():
		return missing
	var stage: RegExMatch = _regex("quest (\\w+) has no stage '([^']+)'").search(text)
	if stage != null:
		return "The quest “%s” has no stage called “%s”." % [
				WorkspaceNames.words(stage.get_string(1)), stage.get_string(2)]
	return _fill(text, "data/quests/([^.]+)\\.", "There's no quest called “%s”.")


static func _flag_sentence(text: String) -> String:
	var unlisted: String = _fill(text, "^'([^']+)' isn't in the registry",
			"The story flag “%s” isn't in the story's list.")
	if not unlisted.is_empty():
		return unlisted
	var fact: String = _fill(text, "^'([^']+)' is a fact",
			"“%s” is something the game works out, so it can't be set.")
	if not fact.is_empty():
		return fact
	return _fill(text, "^can't read the condition '([^']+)'",
			"The condition “%s” can't be read.")


static func _section_sentence(text: String) -> String:
	var found: RegExMatch = _regex("^(?:entry '[^']+': )?(\\w+)\\.dlg has no section '~ ([^']+)'") \
			.search(text)
	if found != null:
		return "The %s conversation has no section called “%s”." % [
				WorkspaceNames.words(found.get_string(1)), found.get_string(2)]
	return _fill(text, "no dialogue file called '([^']+)'",
			"There's no conversation called “%s”.")


static func _unused_sentence(text: String) -> String:
	var unread: String = _fill(text, "^'([^']+)' is set but nothing reads it",
			"The flag “%s” is set, but nothing checks it.")
	if not unread.is_empty():
		return unread
	var unused: String = _fill(text, "^'([^']+)' is registered but",
			"The flag “%s” is in the story's list, but nothing uses it.")
	if not unused.is_empty():
		return unused
	return _fill(text, "activity '([^']+)'", "No one's day uses the “%s” spot.")


static func _moment_sentence(text: String) -> String:
	var checks: Array[PackedStringArray] = [
		["^scene: (\\S+) isn't there", "Its location isn't there (%s)."],
		["^run: there's no cutscene called '([^']+)'",
				"It runs a conversation called “%s”, which doesn't exist."],
		["^spawn: no node called '([^']+)'",
				"It starts you at “%s”, which isn't in the location."],
		["^quest: there's no quest called '([^']+)'",
				"It's about a quest called “%s”, which doesn't exist."],
		["^stage: quest '[^']+' has no stage '([^']+)'",
				"It starts at a quest stage called “%s”, which doesn't exist."],
		["^can't be read as a (moment)", "This %s's file can't be read."],
	]
	for check: PackedStringArray in checks:
		var said: String = _fill(text, check[0], check[1])
		if not said.is_empty():
			return said
	var section: RegExMatch = _regex("^run: '([^']+)' has no section '([^']+)'").search(text)
	if section != null:
		return "It runs the section “%s” of %s, which doesn't exist." % [
				section.get_string(2), WorkspaceNames.words(section.get_string(1))]
	if text.begins_with("flag: "):
		return _flag_sentence(text.trim_prefix("flag: "))
	return ""


# [param sentence] with the first group of [param pattern], or "" if it
# doesn't match [param text].
static func _fill(text: String, pattern: String, sentence: String) -> String:
	var found: RegExMatch = _regex(pattern).search(text)
	return sentence % found.get_string(1) if found != null else ""


# The check's own words, as a sentence.
static func _plain(text: String) -> String:
	var plain: String = _regex("^line \\d+: ").sub(text, "").strip_edges()
	if plain.is_empty():
		return "Something is wrong here."
	plain = plain[0].to_upper() + plain.substr(1)
	if not plain.ends_with(".") and not plain.ends_with("?") and not plain.ends_with("!"):
		plain += "."
	return plain


static func _regex(pattern: String) -> RegEx:
	return SceneText.regex("problem:" + pattern, pattern)


static func _file_text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
