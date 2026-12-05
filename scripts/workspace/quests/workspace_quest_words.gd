@tool
class_name WorkspaceQuestWords
extends RefCounted
## Quest conditions, actions and problems in plain words, for the editor: a
## condition reads "Talked to Your twin", never [code]talked.workshop[/code],
## and a problem names the stage rather than a file. The names the words need
## come from a [Names] the editor fills.

## How a quest's own parts begin a message, in plain words.
const PLACES: Dictionary[String, String] = {
	"starts_when: ": "Starts when",
	"on_complete: ": "When finished",
	"remarks: ": "Lantern lines",
}


## What things are called, as the editor knows them. Anything missing is said
## from its id.
class Names extends RefCounted:
	## Conversation id to who it is with ("Your twin").
	var talkers: Dictionary[String, String] = {}
	## Item id to its name.
	var items: Dictionary[String, String] = {}
	## Flag to what sets it: "Used “Look in the crate”".
	var set_by: Dictionary[String, String] = {}
	## Quest id to its title.
	var quests: Dictionary[String, String] = {}


## The heading text for a part: "Talked to Your twin", "Holding Thyme".
static func part(check: WorkspaceCondition.Part, names: Names) -> String:
	match check.kind:
		WorkspaceCondition.TALKED:
			return _talked(check.name, names)
		WorkspaceCondition.SECTION:
			return "Heard “%s” in %s" % [WorkspaceNames.words(check.section),
					WorkspaceNames.words(check.name)]
		WorkspaceCondition.HOLDS:
			return "Holding %s" % _named(names.items, check.name)
		WorkspaceCondition.SET:
			return _flag(check.name, names)
		WorkspaceCondition.NOT:
			return "Not yet: %s" % _flag(check.name, names)
	return "Advanced: %s" % check.name


## A whole condition in one line ("Talked to Your twin, and holding Thyme"), or
## "Nothing: the story moves it on" for an empty one.
static func condition(text: String, names: Names) -> String:
	var said: PackedStringArray = PackedStringArray()
	for each: WorkspaceCondition.Part in WorkspaceCondition.parse(text):
		var words: String = part(each, names)
		if not said.is_empty():
			words = words.left(1).to_lower() + words.substr(1)
		said.append(words)
	if said.is_empty():
		return "Nothing: the story moves it on"
	return ", and ".join(said)


## What an action does: "Give 2 × Thyme", "Play Workshop › Again".
static func action(made: QuestAction, names: Names) -> String:
	if made is GiveItemAction:
		var give: GiveItemAction = made
		var many: String = "" if give.count == 1 else "%d × " % give.count
		return "%s %s%s" % ["Take back" if give.take else "Give", many,
				_named(names.items, String(give.item))]
	if made is SetFlagAction:
		var set_flag: SetFlagAction = made
		var verb: String = "Set" if set_flag.value != 0 else "Clear"
		return "%s the flag %s" % [verb, WorkspaceNames.words(String(set_flag.flag))]
	if made is PlaySectionAction:
		var play: PlaySectionAction = made
		var where: String = WorkspaceNames.words(String(play.cutscene))
		if play.section != &"":
			where = "%s › %s" % [where, WorkspaceNames.words(String(play.section))]
		return "Play %s" % where
	if made is LanternSaysAction:
		var says: LanternSaysAction = made
		return "The lantern says “%s”" % WorkspaceNames.words(String(says.moment))
	return "Do something" if made == null else "Do: %s" % made.describe()


## A message from [method Quest.problems] in plain words, such as "Stage Fish,
## complete when: there's no flag called “home_fsh”. Did you mean “home_fish”?".
## What it doesn't recognise is passed through without file paths.
static func problem(message: String, quest: Quest) -> String:
	var said: String = message
	var head: RegExMatch = RegEx.create_from_string(
			"^stage '([^']*)'(?: (done_when|on_done))?: (.*)$").search(said)
	var where: String = ""
	if head != null:
		where = "Stage %s" % _stage_name(quest, head.get_string(1))
		var field: String = head.get_string(2)
		if field == "done_when":
			where += ", complete when"
		elif field == "on_done":
			where += ", then"
		said = head.get_string(3)
	else:
		for start: String in PLACES:
			if said.begins_with(start):
				where = PLACES[start]
				said = said.substr(start.length())
				break
	said = RegEx.create_from_string("'([^']*)' isn't in the registry \\([^)]*\\)") \
			.sub(said, "there is no flag called '$1'")
	said = RegEx.create_from_string("res://data/[a-z_]+/").sub(said, "", true)
	# Quoted names get proper quotes; an apostrophe inside a word is not one.
	said = RegEx.create_from_string("(?<![A-Za-z])'([^']+)'(?![A-Za-z])").sub(said, "“$1”", true)
	said = said.replace("it has no stages", "this quest has no stages yet")
	said = said.strip_edges()
	if not said.ends_with(".") and not said.ends_with("?"):
		said += "."
	if where.is_empty():
		return said.left(1).to_upper() + said.substr(1)
	return "%s: %s" % [where, said]


static func _talked(conversation: String, names: Names) -> String:
	if names.talkers.has(conversation):
		return "Talked to %s" % names.talkers[conversation]
	return "Finished the conversation %s" % WorkspaceNames.words(conversation)


static func _flag(flag: String, names: Names) -> String:
	if names.set_by.has(flag):
		return names.set_by[flag]
	var pieces: PackedStringArray = flag.split(".")
	if pieces[0] == "once" and pieces.size() == 2:
		return "Used or reached something in another location"
	if pieces[0] == "quest" and pieces.size() == 3:
		var title: String = _named(names.quests, pieces[1])
		if pieces[2] == "done":
			return "Finished the quest %s" % title
		if pieces[2] == "started":
			return "Started the quest %s" % title
		return "Done %s in %s" % [WorkspaceNames.words(pieces[2]), title]
	return "Flag %s" % WorkspaceNames.words(flag)


static func _named(table: Dictionary[String, String], id: String) -> String:
	return table[id] if table.has(id) else WorkspaceNames.words(id)


static func _stage_name(quest: Quest, id: String) -> String:
	var stage: QuestStage = quest.stage(StringName(id)) if quest != null else null
	if stage != null and not stage.title.is_empty():
		return stage.title
	return WorkspaceNames.words(id)
