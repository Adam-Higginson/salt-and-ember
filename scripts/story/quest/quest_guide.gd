@tool
class_name QuestGuide
extends Node
## Points the lantern at what a quest wants next (#327): drag one into a scene
## and give it a [member lead] marker (a Marker3D, its own child is fine).
## While [member enabled] it picks the quest the lantern follows (the highest
## [member Quest.priority] of those going whose current stage has a
## [member QuestStage.hint_target] that is here, the most recently started of
## equals), moves [member lead] to that target and keeps it in the lantern's
## [constant LanternSpirit.LEADS_TO_GROUP], so his flame leans that way. If
## nothing has happened for [member nudge_seconds] he says the stage's
## [member QuestStage.nudge] too, gently pointed.
##
## A target is found by name: a person's id (an islander, a [Crewmate]) or a
## mark (a Marker3D in the group [code]marks[/code], its node name in lower
## case with underscores). It does nothing for a stage with no target (the
## bells you wait for) or no nudge.
##
## In the editor the Scene dock shows a yellow triangle if any quest has a
## problem (a Resource can't show one itself).

## Emitted when the lantern starts leaning to a different target: the quest and
## the target's name, or null and "" when he stops. A debug log can listen.
signal led_to(quest: Quest, target: StringName)
## Emitted when the lantern nudges.
signal nudged(quest: Quest, moment: StringName)

## Where the flame leans: moved to the target, in the group only while there is
## one.
@export var lead: Marker3D
## Seconds with nothing done for a quest before the lantern nudges.
@export var nudge_seconds: float = 75.0
## Whether it leans and nudges now. A scene's script turns it on while the
## player is free to follow (not on a boat, not in a cutscene).
@export var enabled: bool = false

## The quests. The game's by default; tests give their own.
var book: QuestBook = null

var _idle: float = 0.0
var _last_quest: Quest = null
var _last_target: StringName = &""


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if book == null:
		book = Game.quests
	book.progressed.connect(_on_progressed)


func _exit_tree() -> void:
	if book != null and book.progressed.is_connected(_on_progressed):
		book.progressed.disconnect(_on_progressed)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or book == null:
		return
	var quest: Quest = null
	var target: Node3D = null
	if enabled:
		quest = book.lead_quest(func(wanted: StringName) -> bool:
				return find_target(get_tree(), wanted) != null)
		if quest != null:
			target = find_target(get_tree(), book.current_stage(quest.id).hint_target)
	_place(quest, target)
	if quest == null or not enabled or _is_busy():
		return
	_idle += delta
	if _idle >= nudge_seconds:
		_idle = 0.0
		_nudge(quest)


## The node a target name means in [param tree]: the islander whose person's id
## it is, else the mark of that name. Null if neither is here.
static func find_target(tree: SceneTree, target_name: StringName) -> Node3D:
	if tree == null or target_name == &"":
		return null
	for node: Node in tree.get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate != null and crewmate.person != null and crewmate.person.id == target_name:
			return crewmate
	for node: Node in tree.get_nodes_in_group(&"marks"):
		if String(node.name).to_snake_case() == String(target_name):
			return node as Marker3D
	return null


## Seconds the player has done nothing for the quest.
func idle_seconds() -> float:
	return _idle


## What the editor shows: no lead marker, and every quest's problems.
func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	if lead == null:
		warnings.append("lead is empty: give it a Marker3D for the lantern to lean towards.")
	var registry: StoryRegistry = StoryRegistry.load_default()
	for quest: Quest in QuestBook.load_all():
		for problem: String in quest.problems(registry):
			warnings.append("quest %s: %s" % [quest.id, problem])
	return warnings


# Moves [member lead] to the target and into the group, or out of it.
func _place(quest: Quest, target: Node3D) -> void:
	var target_name: StringName = &""
	if quest != null and target != null:
		target_name = book.current_stage(quest.id).hint_target
	if target_name != _last_target or quest != _last_quest:
		_last_target = target_name
		_last_quest = quest
		led_to.emit(quest, target_name)
	if lead == null:
		return
	if target == null:
		if lead.is_in_group(LanternSpirit.LEADS_TO_GROUP):
			lead.remove_from_group(LanternSpirit.LEADS_TO_GROUP)
		return
	lead.global_position = target.global_position
	if not lead.is_in_group(LanternSpirit.LEADS_TO_GROUP):
		lead.add_to_group(LanternSpirit.LEADS_TO_GROUP)


# The lantern's gentle point at what's next, after a while doing nothing.
func _nudge(quest: Quest) -> void:
	var stage: QuestStage = book.current_stage(quest.id)
	if stage == null or stage.nudge == &"":
		return
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	var spirit: LanternSpirit = null
	if player != null:
		spirit = player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if spirit == null or not spirit.visible:
		return
	spirit.remark(stage.nudge, quest.remarks)
	nudged.emit(quest, stage.nudge)


# Not over somebody's words.
func _is_busy() -> bool:
	var conversation: Conversation = Conversation.find(self)
	return conversation != null and conversation.is_active()


func _on_progressed(_quest: Quest, _count: int) -> void:
	_idle = 0.0
