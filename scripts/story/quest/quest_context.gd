class_name QuestContext
extends RefCounted
## What a [QuestAction] works on while it runs (#327): the flags, the player,
## the lantern and the scene's conversation. Built fresh for every run, and
## looked for in the scene tree by group, so an action never needs a path into
## a scene. A piece that isn't there (another scene has no player) is null, and
## the action says so with [method warn] instead of crashing.
##
## Tests fill the fields in themselves.

## The flags the quest's progress is kept in.
var dialogue: DialogueState = null
## The quest the action belongs to (its [member Quest.remarks] file is the
## lantern's).
var quest: Quest = null
## The scene tree to look in. Null in a test that fills the fields instead.
var tree: SceneTree = null

var _player: Player3D = null
var _spirit: LanternSpirit = null
var _conversation: Conversation = null


## A context for [param quest_to_run]'s actions, looking in [param scene_tree].
static func make(quest_to_run: Quest, state: DialogueState,
		scene_tree: SceneTree) -> QuestContext:
	var context: QuestContext = QuestContext.new()
	context.quest = quest_to_run
	context.dialogue = state
	context.tree = scene_tree
	return context


## Gives the context a player (and so its lantern), without looking.
func set_player(who: Player3D) -> void:
	_player = who


## Gives the context a lantern, without looking.
func set_spirit(spirit_node: LanternSpirit) -> void:
	_spirit = spirit_node


## Gives the context a conversation, without looking.
func set_conversation(conversation_node: Conversation) -> void:
	_conversation = conversation_node


## The player, or null when the scene has none.
func player() -> Player3D:
	if is_instance_valid(_player):
		return _player
	if tree == null:
		return null
	return tree.get_first_node_in_group(Player3D.GROUP) as Player3D


## The player's lantern spirit, or null.
func spirit() -> LanternSpirit:
	if is_instance_valid(_spirit):
		return _spirit
	var who: Player3D = player()
	if who == null:
		return null
	return who.get_node_or_null(^"LanternSpirit") as LanternSpirit


## The scene's conversation, or null.
func conversation() -> Conversation:
	if is_instance_valid(_conversation):
		return _conversation
	if tree == null:
		return null
	return tree.get_first_node_in_group(Conversation.GROUP) as Conversation


## Says what went wrong with [param action], naming the quest.
func warn(action: QuestAction, message: String) -> void:
	var name_of_quest: String = String(quest.id) if quest != null else "?"
	push_warning("Quest %s: %s: %s" % [name_of_quest, action.describe(), message])
