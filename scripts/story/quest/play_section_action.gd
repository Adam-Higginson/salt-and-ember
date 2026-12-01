@tool
class_name PlaySectionAction
extends QuestAction
## Plays a cutscene section ([code]data/dialogue/<cutscene>.dlg[/code]), the
## way a StoryTrigger does. If a conversation is on when it runs, it waits
## for that to end first.

## The cutscene: a file in data/dialogue.
@export var cutscene: StringName = &""
## The section to play, or empty for the file's start.
@export var section: StringName = &""


func perform(context: QuestContext) -> void:
	var conversation: Conversation = context.conversation()
	var who: Player3D = context.player()
	if conversation == null or who == null:
		context.warn(self, "no conversation or player in the scene")
		return
	# A moment later: the action may run from inside a conversation's own
	# clean-up (a stage that is done by a talk counter), which must finish first.
	_play_when_free.call_deferred(conversation, who)


func describe() -> String:
	return "play %s.%s" % [cutscene, section] if section != &"" else "play %s" % cutscene


func problems(_quest: Quest, _registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if cutscene == &"":
		found.append("PlaySectionAction has no cutscene")
		return found
	var tree: DialogueTree = DialogueLibrary.find(cutscene)
	if tree == null:
		found.append("PlaySectionAction: there's no cutscene called '%s'" % cutscene)
	elif section != &"" and not tree.has_section(section):
		found.append("PlaySectionAction: %s.dlg has no section '%s'" % [cutscene, section])
	return found


func _play_when_free(conversation: Conversation, who: Player3D) -> void:
	if conversation.is_active():
		conversation.ended.connect(_on_ended.bind(conversation, who), CONNECT_ONE_SHOT)
		return
	var start: StringName = section if section != &"" else DialogueTree.START
	conversation.play(cutscene, who, start)


# The conversation that was on has ended: try again (another might have begun).
func _on_ended(_tree_id: StringName, conversation: Conversation, who: Player3D) -> void:
	if is_instance_valid(conversation) and is_instance_valid(who):
		_play_when_free.call_deferred(conversation, who)
