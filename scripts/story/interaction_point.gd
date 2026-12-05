@tool
class_name InteractionPoint
extends Node3D
## A "press E here" spot you put in a location (#354): look in a crate, ring a
## thing, ask for a hand. Make one from the Quest panel, which puts it on what
## you have selected, or drag in [code]scenes/story/interaction_point.tscn[/code].
##
## While the player faces it and [member requires] holds, Interact does what it
## says (a point with nothing else to do can still be used, so that a quest can
## wait for it): plays [member cutscene] (a conversation, from [member section]), sets
## [member done], and runs [member actions] (the same ones a quest does). Once,
## unless [member repeat]. Used or not is remembered in its own flag
## [code]once.<id>[/code] (see [StoryEntityId]), so a quest stage can wait for
## any point without a flag of your own.
##
## Its child [code]Reach[/code] is the [Interactable3D] the player's detector
## finds; [member reach_size] sizes it as the game starts. In the editor it
## draws that box and its prompt, so you can see where it is.

## Emitted when it has been used.
signal used(point: InteractionPoint)

## How often it looks again whether it can be used: a fact (an item you hold, say) changes
## without anything telling it.
const CHECK_SECONDS: float = 0.25
const EDITOR_LINE: Color = Color(0.91, 0.54, 0.24, 0.9)

## This entity's name, filled in when you drop it into a scene.
@export_custom(PROPERTY_HINT_NONE, "story:id")
var id: StringName = &"":
	set(value):
		id = value
		if value == &"" and Engine.is_editor_hint() and is_inside_tree():
			_fill_id.call_deferred()
		update_configuration_warnings()
## What the prompt says: "Look in the crate".
@export var prompt: String = "Look":
	set(value):
		prompt = value
		_redraw()
## Off: it works once. On: every time.
@export var repeat: bool = false

## The conversation to play: a file in [code]data/dialogue[/code]. Empty plays none.
@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
var cutscene: StringName = &"":
	set(value):
		cutscene = value
		update_configuration_warnings()
## A section of that file to play instead of its start.
@export_custom(PROPERTY_HINT_NONE, "story:section@cutscene")
var section: StringName = &"":
	set(value):
		section = value
		update_configuration_warnings()
## Only works while this holds: a flag or fact, or several joined by [code]and[/code].
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var requires: StringName = &"":
	set(value):
		requires = value
		update_configuration_warnings()
## The flag set when it is used (the story's record, which quest stages can wait for).
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var done: StringName = &"":
	set(value):
		done = value
		update_configuration_warnings()
## What it does besides: give an item, set a flag, the lantern says something.
@export var actions: Array[QuestAction] = []:
	set(value):
		actions = value
		update_configuration_warnings()

## The box, in metres, you face to use it, centred on this node.
@export var reach_size: Vector3 = Vector3(1.4, 1.6, 1.4):
	set(value):
		reach_size = value
		_redraw()
## How high above this node the focus arrow floats, in metres.
@export var arrow_height: float = 1.0:
	set(value):
		arrow_height = value
		_redraw()

var _fired: bool = false
var _check_in: float = 0.0
var _reach: Interactable3D = null
# What the editor draws: not part of the scene, never saved.
var _editor_look: Node3D = null


func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		_fill_id.call_deferred()
		_redraw()
		return
	_reach = $Reach as Interactable3D
	_apply_reach()
	_reach.interacted.connect(use_for)
	_reach.describe_interact = func(_player: Player3D) -> String: return prompt_for()
	_reach.enabled = is_ready_to_use()


func _physics_process(delta: float) -> void:
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = CHECK_SECONDS
		_reach.enabled = is_ready_to_use()


## For [StoryEntityId]: this entity's id.
func story_id() -> StringName:
	return id


## Whether it has been used already, even if it is a [member repeat].
func has_fired() -> bool:
	if _fired:
		return true
	if id != &"" and Game.dialogue.is_set(StoryEntityId.once_flag(id)):
		return true
	return done != &"" and Game.dialogue.is_set(done)


## Whether Interact would do something now.
func is_ready_to_use() -> bool:
	if not _does_something():
		return false
	if not DialogueCondition.holds(String(requires), Game.dialogue):
		return false
	return repeat or not has_fired()


## What the HUD says: the prompt, or "" while there is nothing to do.
func prompt_for() -> String:
	return prompt if is_ready_to_use() else ""


## Does it for [param player]. Returns whether it did: not if it isn't ready,
## or a conversation is already on.
func use_for(player: Player3D) -> bool:
	if not is_ready_to_use():
		return false
	if cutscene != &"":
		var conversation: Conversation = Conversation.find(self)
		if conversation == null or conversation.is_active():
			return false
		var start: StringName = section if section != &"" else DialogueTree.START
		if not conversation.play(cutscene, player, start):
			return false
	# Remembered even when it repeats: quests wait for this.
	if id != &"":
		Game.dialogue.set_flag(StoryEntityId.once_flag(id))
	if not repeat:
		_fired = true
	if done != &"":
		Game.dialogue.set_flag(done)
	_run_actions(player)
	if _reach != null:
		_reach.enabled = is_ready_to_use()
	used.emit(self)
	return true


## What the editor shows beside the node: a line for each name that leads nowhere.
func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = StoryEntityId.warnings_for(self, id)
	if not _does_something():
		warnings.append("no id, cutscene, done or actions: this point does nothing.")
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
	for action: QuestAction in actions:
		if action == null:
			warnings.append("actions: a slot is empty.")
			continue
		for why: String in action.problems(null, registry):
			warnings.append("actions: %s." % why)
	return warnings


# With an id, being used is itself something: [code]once.<id>[/code] is set.
func _does_something() -> bool:
	return id != &"" or cutscene != &"" or done != &"" or not actions.is_empty()


func _run_actions(player: Player3D) -> void:
	if actions.is_empty():
		return
	var context: QuestContext = QuestContext.make(null, Game.dialogue, get_tree())
	context.set_player(player)
	for action: QuestAction in actions:
		if action != null:
			action.perform(context)


# A box of its own, so a copy of a point doesn't share one.
func _apply_reach() -> void:
	var holder: CollisionShape3D = get_node_or_null(^"Reach/Shape") as CollisionShape3D
	if holder != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = reach_size
		holder.shape = box
	_reach.focus_height = arrow_height


# Only assigns when there is a new id: assigning an empty one again would run the
# setter, which schedules this again, for ever.
func _fill_id() -> void:
	var made: StringName = StoryEntityId.filled(self, id)
	if made != id:
		id = made


# The box and prompt, drawn in the editor only, as an internal child that is
# never saved into the scene.
func _redraw() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _editor_look != null:
		_editor_look.queue_free()
	_editor_look = Node3D.new()
	add_child(_editor_look, false, Node.INTERNAL_MODE_BACK)
	var lines: ImmediateMesh = ImmediateMesh.new()
	var half: Vector3 = reach_size * 0.5
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = EDITOR_LINE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lines.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for axis: int in 3:
		for first: int in [-1, 1]:
			for second: int in [-1, 1]:
				var from: Vector3 = Vector3.ZERO
				from[axis] = -half[axis]
				from[(axis + 1) % 3] = half[(axis + 1) % 3] * first
				from[(axis + 2) % 3] = half[(axis + 2) % 3] * second
				var to: Vector3 = from
				to[axis] = half[axis]
				lines.surface_add_vertex(from)
				lines.surface_add_vertex(to)
	lines.surface_end()
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = lines
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_editor_look.add_child(box)
	var label: Label3D = Label3D.new()
	label.text = "E · %s" % prompt
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 32
	label.outline_size = 8
	label.pixel_size = 0.004
	label.modulate = EDITOR_LINE
	label.position = Vector3(0, arrow_height, 0)
	_editor_look.add_child(label)
