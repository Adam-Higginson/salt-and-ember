@tool
class_name SetFlagAction
extends QuestAction
## Sets a story flag (or clears it, with 0) when it runs.

## The flag. It must be listed in data/story/registry.txt.
@export var flag: StringName = &""
## What it's set to. 1 sets it, 0 clears it.
@export var value: int = 1


func perform(context: QuestContext) -> void:
	if flag == &"" or context.dialogue == null:
		return
	context.dialogue.set_flag(flag, value)


func describe() -> String:
	return "set %s" % flag if value != 0 else "clear %s" % flag


func problems(_quest: Quest, registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if flag == &"":
		found.append("SetFlagAction has no flag")
		return found
	var why: String = registry.flag_problem(flag)
	if not why.is_empty():
		found.append("SetFlagAction flag: %s" % why)
	return found
