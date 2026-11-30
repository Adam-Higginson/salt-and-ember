@tool
class_name StoryTrigger
extends Area3D
## A place that starts a cutscene when you walk into it, once, when the story
## is ready for it (#187): the deck talk as you first come up on deck after
## the lantern's soup.
##
## It plays [member cutscene] when the player enters, if [member requires] is
## set (or empty) and [member done] isn't. The cutscene's script should set
## [member done] itself; the trigger sets it too, so it never plays twice.
##
## In the editor a name that leads nowhere (a cutscene with no file, a flag
## that isn't in [code]data/story/registry.txt[/code]) shows a yellow triangle
## beside the node, with what's wrong (#324).

## Emitted when the trigger plays its cutscene, with the cutscene's name.
signal played(cutscene: StringName)

## The cutscene to play: a file in [code]data/dialogue[/code].
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var cutscene: StringName = &"":
	set(value):
		cutscene = value
		update_configuration_warnings()
## The flag that must be set before it plays. Empty plays it any time.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var requires: StringName = &"":
	set(value):
		requires = value
		update_configuration_warnings()
## The flag set once it's played, so it never plays again.
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var done: StringName = &"":
	set(value):
		done = value
		update_configuration_warnings()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)


## Whether walking in now would play it.
func is_ready_to_play() -> bool:
	if cutscene == &"":
		return false
	if requires != &"" and not Game.dialogue.is_set(requires):
		return false
	return done == &"" or not Game.dialogue.is_set(done)


## Plays it for [param player], if the story's ready. Returns whether it
## started.
func play_for(player: Player3D) -> bool:
	if not is_ready_to_play():
		return false
	var conversation: Conversation = Conversation.find(self)
	if conversation == null or conversation.is_active():
		return false
	if not conversation.play(cutscene, player):
		return false
	if done != &"":
		Game.dialogue.set_flag(done)
	played.emit(cutscene)
	return true


## What the editor shows beside the node: a line for each name that leads
## nowhere.
func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	if cutscene == &"":
		warnings.append("cutscene is empty: this trigger has nothing to play.")
	elif not FileAccess.file_exists("res://data/dialogue/%s.dlg" % cutscene):
		warnings.append("There's no file data/dialogue/%s.dlg for the cutscene." % cutscene)
	var registry: StoryRegistry = StoryRegistry.load_default()
	var problem: String = _read_problem(registry, requires)
	if not problem.is_empty():
		warnings.append("requires: %s." % problem)
	problem = registry.flag_problem(done)
	if not problem.is_empty():
		warnings.append("done: %s." % problem)
	return warnings


func _on_body_entered(body: Node3D) -> void:
	var player: Player3D = body as Player3D
	if player != null:
		play_for(player)


# What's wrong with [param flag] as one that's asked about: a fact is fine.
func _read_problem(registry: StoryRegistry, flag: StringName) -> String:
	if flag == &"" or registry.knows_name(flag):
		return ""
	return registry.unknown_name(flag)
