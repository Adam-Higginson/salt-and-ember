class_name QuestCues
extends CueHandler
## The cue that gives a quest (#327), for a dialogue or cutscene:
##
## [codeblock]
## @quest start home_errand   start that quest (a file in data/quests)
## [/codeblock]
##
## It sets the quest's started flag, [code]quest.<quest>.started[/code], through
## [code]Game.quests[/code]: from there the [QuestBook] does the rest. Put one in
## the scene beside the [Conversation]. [StoryCheck] fails on a quest name that
## has no file.

## Emitted when a quest is started by a cue.
signal quest_started(quest_id: StringName)


func cues() -> Array[StringName]:
	return [&"quest"]


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	if args.size() != 2 or args[0] != "start":
		warn("@quest is written: @quest start <quest>")
		return
	var id: StringName = StringName(args[1])
	if Game.quests.start(id):
		quest_started.emit(id)
	else:
		warn("@quest start: no quest '%s'" % id)
