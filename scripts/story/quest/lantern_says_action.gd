@tool
class_name LanternSaysAction
extends QuestAction
## The lantern spirit says something: a moment from the quest's remarks file
## ([member Quest.remarks], or [member file] if you give one), in speech
## bubbles beside him.

## The moment, the name in a remark's [code][on moment][/code] line.
@export var moment: StringName = &""
## The file of remarks to pick from. Empty means the quest's own.
@export var file: StringName = &""


func perform(context: QuestContext) -> void:
	var spirit: LanternSpirit = context.spirit()
	if spirit == null:
		context.warn(self, "no lantern spirit in the scene")
		return
	spirit.remark(moment, _file_for(context.quest))


func describe() -> String:
	return "lantern says %s" % moment


func problems(quest: Quest, _registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if moment == &"":
		found.append("LanternSaysAction has no moment")
		return found
	var from: StringName = _file_for(quest)
	if from == &"":
		found.append("LanternSaysAction '%s': the quest has no Remarks file and this has no File"
				% moment)
	elif not Quest.has_lines(from, moment):
		found.append("LanternSaysAction: %s.dlg has no [on %s] lines" % [from, moment])
	return found


func _file_for(quest: Quest) -> StringName:
	if file != &"":
		return file
	return quest.remarks if quest != null else &""
