@tool
class_name Quest
extends Resource
## A quest, as a file you edit in the Inspector (#327): "your twin sends you to
## the fisherman". Make one in [code]data/quests[/code] (right-click in the
## FileSystem > New Resource > Quest), name it [code]my_quest.tres[/code] and
## set [member id] to [code]my_quest[/code]. The game finds every quest in that
## folder.
##
## A quest has [member stages] (objectives, each with a condition that says
## when it's done and what happens then) and [member on_complete] (what
## happens when the last is done). It starts when something sets the flag
## [code]quest.<id>.started[/code]: a dialogue's [code]@quest start <id>[/code],
## or [member starts_when] holding. Progress is flags too
## ([code]quest.<id>.<stage>[/code], [code]quest.<id>.done[/code]), so it is
## saved with the voyage and any dialogue or trigger can read it. The
## [QuestBook] does the work.

## The flag family quests keep their progress in.
const FLAG_FAMILY: String = "quest"

## The name of the quest's file without its ending ([code]home_errand[/code]).
@export var id: StringName = &""
## What a journal would call it.
@export var title: String = ""
## What the player remembers in the journal after finishing this quest.
@export_multiline var journal: String = ""
## When several quests are going, the lantern follows the highest number.
@export var priority: int = 0
## Whether the boat waits for this quest (#465): every stage must be done before
## you can row out. A stage with no condition is skipped, so it can't lock you in.
@export var holds_the_boat: bool = false
## Starts the quest by itself when this holds (a flag or fact condition).
## Empty means only [code]@quest start[/code] or the started flag starts it.
@export var starts_when: String = ""
## The file in data/dialogue with the lantern's lines for this quest
## ([code][on nudge_fish][/code] and so on).
@export var remarks: StringName = &""
## The objectives. The current one is the first not done.
@export var stages: Array[QuestStage] = []
## What happens when every stage is done.
@export var on_complete: Array[QuestAction] = []


## The flag that says [param quest_id] has started.
static func started_flag(quest_id: StringName) -> StringName:
	return StringName("%s.%s.started" % [FLAG_FAMILY, quest_id])


## The flag that says stage [param stage_id] of [param quest_id] is done.
static func stage_flag(quest_id: StringName, stage_id: StringName) -> StringName:
	return StringName("%s.%s.%s" % [FLAG_FAMILY, quest_id, stage_id])


## The flag that says [param quest_id] is finished.
static func done_flag(quest_id: StringName) -> StringName:
	return StringName("%s.%s.done" % [FLAG_FAMILY, quest_id])


## Whether the remarks file [param file] has lines for [param moment].
static func has_lines(file: StringName, moment: StringName) -> bool:
	for remark: Remark in DialogueLibrary.remarks(file):
		if remark.moment == moment:
			return true
	return false


## The stage called [param stage_id], or null.
func stage(stage_id: StringName) -> QuestStage:
	for found: QuestStage in stages:
		if found.id == stage_id:
			return found
	return null


## The stages ahead of [param stage_id], in order. All of them if there's no
## such stage, so a mistyped name can only make a gate harder, never open it.
func stages_before(stage_id: StringName) -> Array[QuestStage]:
	var before: Array[QuestStage] = []
	for found: QuestStage in stages:
		if found.id == stage_id:
			break
		before.append(found)
	return before


## The flag for this quest's start.
func started_flag_name() -> StringName:
	return started_flag(id)


## Everything wrong with this quest, one sentence each: an id that isn't the
## file's name, two stages with one name, a condition that can't be read or
## names a flag that isn't in [param registry], a lantern moment with no lines,
## a hint target that is no person or mark, and anything wrong in an action.
## [param has_mark] (optional) says whether a name is a mark in some scene; when
## it's missing, a target that is no person isn't checked.
func problems(registry: StoryRegistry, has_mark: Callable = Callable()) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if resource_path != "" and String(id) != resource_path.get_file().get_basename():
		found.append("id '%s' must be the file's name '%s'"
				% [id, resource_path.get_file().get_basename()])
	if id == &"" or not _is_name(String(id)):
		found.append("id '%s' must be lower case with underscores" % id)
	if stages.is_empty():
		found.append("it has no stages")
	if remarks != &"":
		if not FileAccess.file_exists("%s/%s%s" % [DialogueLibrary.FOLDER, remarks,
				DialogueLibrary.ENDING]):
			found.append("remarks: there's no file data/dialogue/%s.dlg" % remarks)
		elif not DialogueLibrary.is_remarks(remarks):
			found.append("remarks: '%s' must be listed in DialogueLibrary.REMARK_FILES" % remarks)
	_condition_problems(starts_when, "starts_when", registry, found)
	var seen: Dictionary[StringName, bool] = {}
	for each: QuestStage in stages:
		if each == null:
			found.append("a stage slot is empty")
			continue
		_stage_problems(each, seen, registry, has_mark, found)
	_action_problems(on_complete, "on_complete", registry, found)
	return found


func _stage_problems(each: QuestStage, seen: Dictionary[StringName, bool],
		registry: StoryRegistry, has_mark: Callable, found: PackedStringArray) -> void:
	var place: String = "stage '%s'" % each.id
	if each.id == &"" or not _is_name(String(each.id)):
		found.append("%s: its id must be lower case with underscores" % place)
	if each.id == &"started" or each.id == &"done":
		found.append("%s: 'started' and 'done' are the quest's own flags; use another id" % place)
	if seen.has(each.id):
		found.append("%s: two stages have this id" % place)
	seen[each.id] = true
	_condition_problems(each.done_when, "%s done_when" % place, registry, found)
	_target_problems(each, place, has_mark, found)
	if each.nudge != &"":
		if remarks == &"":
			found.append("%s: has a nudge but the quest has no remarks file" % place)
		elif not has_lines(remarks, each.nudge):
			found.append("%s: nudge '%s' has no [on %s] lines in %s.dlg"
					% [place, each.nudge, each.nudge, remarks])
	_action_problems(each.on_done, "%s on_done" % place, registry, found)


func _target_problems(each: QuestStage, place: String, has_mark: Callable,
		found: PackedStringArray) -> void:
	if each.hint_target == &"":
		return
	var is_person: bool = FileAccess.file_exists("res://data/people/%s.tres" % each.hint_target)
	if is_person:
		if has_mark.is_valid() and has_mark.call(String(each.hint_target)):
			found.append("%s: hint_target '%s' is both a person and a mark; the person wins"
					% [place, each.hint_target])
		return
	if has_mark.is_valid() and not has_mark.call(String(each.hint_target)):
		found.append("%s: hint_target '%s' is neither a person (data/people) nor a mark"
				% [place, each.hint_target])


func _condition_problems(condition: String, place: String, registry: StoryRegistry,
		found: PackedStringArray) -> void:
	if condition.strip_edges().is_empty():
		return
	var unreadable: String = DialogueCondition.error_in(condition)
	if not unreadable.is_empty():
		found.append("%s: %s" % [place, unreadable])
		return
	for name: StringName in DialogueCondition.names_in(condition):
		if not registry.knows_name(name):
			found.append("%s: %s" % [place, registry.unknown_name(name)])
		else:
			_name_problems(name, place, found)


# A family name that leads nowhere (an item or a conversation that isn't
# there) is registered, but would never come true.
func _name_problems(name: StringName, place: String, found: PackedStringArray) -> void:
	var parts: PackedStringArray = String(name).split(".")
	if parts[0] == "holds" and parts.size() == 2:
		if not FileAccess.file_exists("res://data/items/%s.tres" % parts[1]):
			found.append("%s: there's no item called '%s'" % [place, parts[1]])
	elif parts[0] == "talked" and (parts.size() == 2 or parts.size() == 3):
		# Looked for first: DialogueLibrary prints an error for a missing file.
		if not FileAccess.file_exists(
				"%s/%s%s" % [DialogueLibrary.FOLDER, parts[1], DialogueLibrary.ENDING]):
			found.append("%s: there's no conversation called '%s'" % [place, parts[1]])
			return
		var tree: DialogueTree = DialogueLibrary.find(StringName(parts[1]))
		if parts.size() == 3 and tree != null and not tree.has_section(StringName(parts[2])):
			found.append("%s: %s.dlg has no section '%s'" % [place, parts[1], parts[2]])


func _action_problems(actions: Array[QuestAction], place: String, registry: StoryRegistry,
		found: PackedStringArray) -> void:
	for action: QuestAction in actions:
		if action == null:
			found.append("%s: an action slot is empty" % place)
			continue
		for why: String in action.problems(self, registry):
			found.append("%s: %s" % [place, why])


static func _is_name(text: String) -> bool:
	return text.is_valid_identifier() and text == text.to_lower()
