@tool
class_name StoryTrigger
extends Area3D
## A place that starts a cutscene when you walk into it, when the story is ready
## for it (#187): the deck talk as you first come up on deck after the lantern's
## soup. A prefab you drag in and fill in (#326): `scenes/story/story_trigger.tscn`.
##
## It plays [member cutscene] when the player enters, if [member requires]
## holds (or is empty) and it hasn't gone off already. Once, unless
## [member repeat]: it remembers in its own flag, [code]once.<id>[/code] (see
## [StoryEntityId]), and in [member done] if you set one. With no cutscene it
## just sets [member done].
##
## In the editor a name that leads nowhere (a cutscene with no file, a flag
## that isn't in [code]data/story/registry.txt[/code]) shows a yellow triangle
## beside the node, with what's wrong (#324).

## Emitted when the trigger plays its cutscene, with the cutscene's name.
signal played(cutscene: StringName)

## Emitted when it goes off, with what it did (the cutscene, or the flag set).
## A debug log can listen to this.
signal fired(trigger: StoryTrigger, what: StringName)

## This entity's name, filled in when you drop it into a scene. Its once-flag is
## named after it, so no two in a scene may share one.
@export_custom(PROPERTY_HINT_NONE, "story:id")
var id: StringName = &"":
	set(value):
		id = value
		if value == &"" and Engine.is_editor_hint() and is_inside_tree():
			_fill_id.call_deferred()
		update_configuration_warnings()
## Off: goes off once. On: every time you walk in (the once-flag is not used).
@export var repeat: bool = false

## The cutscene to play: a file in [code]data/dialogue[/code].
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var cutscene: StringName = &"":
	set(value):
		cutscene = value
		update_configuration_warnings()
## A section of the cutscene's file to play instead of its start. Empty plays it
## from the top.
@export_custom(PROPERTY_HINT_NONE, "story:section@cutscene")
var section: StringName = &"":
	set(value):
		section = value
		update_configuration_warnings()
## Only goes off if this holds: a flag or fact ([code]ship_warmed_lantern[/code]),
## or several joined by [code]and[/code] ([code]night and not home_fish[/code],
## [code]visits >= 2[/code]). Empty goes off any time.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var requires: StringName = &"":
	set(value):
		requires = value
		update_configuration_warnings()
## The flag set when it goes off (the story's own record, which scripts and
## conditions can read).
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var done: StringName = &"":
	set(value):
		done = value
		update_configuration_warnings()

var _fired: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		_fill_id.call_deferred()
		return
	body_entered.connect(_on_body_entered)


## For [StoryEntityId]: this entity's id.
func story_id() -> StringName:
	return id


## Whether it has gone off already (and isn't a [member repeat]).
func has_fired() -> bool:
	if _fired:
		return true
	if id != &"" and Game.dialogue.is_set(StoryEntityId.once_flag(id)):
		return true
	return done != &"" and Game.dialogue.is_set(done)


## Whether walking in now would make it go off.
func is_ready_to_play() -> bool:
	if cutscene == &"" and done == &"":
		return false
	if not DialogueCondition.holds(String(requires), Game.dialogue):
		return false
	return repeat or not has_fired()


## Plays it for [param player], if the story's ready. Returns whether it
## went off.
func play_for(player: Player3D) -> bool:
	if not is_ready_to_play():
		return false
	if cutscene != &"":
		var conversation: Conversation = Conversation.find(self)
		if conversation == null or conversation.is_active():
			return false
		var start: StringName = section if section != &"" else DialogueTree.START
		if not conversation.play(cutscene, player, start):
			return false
	if not repeat:
		_fired = true
		if id != &"":
			Game.dialogue.set_flag(StoryEntityId.once_flag(id))
	if done != &"":
		Game.dialogue.set_flag(done)
	if cutscene != &"":
		played.emit(cutscene)
	fired.emit(self, cutscene if cutscene != &"" else done)
	return true


## What the editor shows beside the node: a line for each name that leads
## nowhere.
func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = StoryEntityId.warnings_for(self, id)
	if cutscene == &"" and done == &"":
		warnings.append("cutscene and done are both empty: this trigger does nothing.")
	elif cutscene != &"" and not FileAccess.file_exists(
			"res://data/dialogue/%s.dlg" % cutscene):
		warnings.append("There's no file data/dialogue/%s.dlg for the cutscene." % cutscene)
	var registry: StoryRegistry = StoryRegistry.load_default()
	var problem: String = StoryEntityId.condition_problem(registry, String(requires))
	if not problem.is_empty():
		warnings.append("requires: %s." % problem)
	if done != &"":
		problem = registry.flag_problem(done)
		if not problem.is_empty():
			warnings.append("done: %s." % problem)
	return warnings


func _on_body_entered(body: Node3D) -> void:
	var player: Player3D = body as Player3D
	if player != null:
		play_for(player)


# Only assigns when there is a new id: assigning an empty one again would run the
# setter, which schedules this again, for ever (a prefab root has no owner).
func _fill_id() -> void:
	var made: StringName = StoryEntityId.filled(self, id)
	if made != id:
		id = made
