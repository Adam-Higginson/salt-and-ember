class_name Find
extends Node3D
## An optional find (#301): something worth stopping for that nobody sends
## you to. Interact either takes it (a shell from a rock pool, which goes in
## your [member Game.pockets]) or only looks at it (a carving on a beam).
## Built to be dropped into any island.
##
## Either way the first time sets the flag [code]find_<id>[/code], so
## conversations can ask about it ([code]? find_carving[/code]), and emits
## [signal found]. Then the narrator's lines play: the section [member lines]
## of [code]data/dialogue/look.dlg[/code].
##
## Scene: a child [Interactable3D] called [code]Reach[/code] (where you stand
## to use it). With [member keepsake], [member taken_node] (the shell) goes
## away once taken and the find can't be used again.

## Emitted the first time it's found.
signal found(player: Player3D)

## The file the narrator's lines are in.
const CUTSCENE: StringName = &"look"
## The prefix of the flag set when it's found.
const FLAG_PREFIX: String = "find_"

## What it's called in pockets and flags: [code]shell[/code].
@export var id: StringName = &""
## What it is, after the verb: [code]the carving[/code].
@export var what: String = "this"
## What Interact says before [member what]: "Take" or "Look at".
@export var verb: String = "Look at"
## The section of look.dlg that plays. Empty for none.
@export_custom(PROPERTY_HINT_NONE, "story:section:look")
var lines: StringName = &""
## Whether it goes in your pockets (and is gone from here), or can only be
## looked at, as often as you like.
@export var keepsake: bool = false
## What's hidden once a keepsake is taken: the shell lying there.
@export var taken_node: Node3D

## Optional first inspection. Return true to take over until calling complete().
var inspect_first: Callable
## Optional: returns true while there's nothing to see yet, so nothing is offered.
var not_yet: Callable

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	_reach.interacted.connect(use)
	_reach.describe_interact = func(_player: Player3D) -> String: return prompt()
	if keepsake and is_found():
		_hide_taken()


## The flag that says it's been found.
func flag() -> StringName:
	return StringName(FLAG_PREFIX + String(id))


## Whether it's been found (a keepsake: taken).
func is_found() -> bool:
	return Game.dialogue.is_set(flag())


## What Interact says: "Take the shell", or "" once a keepsake is taken.
func prompt() -> String:
	if (keepsake and is_found()) or (not_yet.is_valid() and not_yet.call()):
		return ""
	return "%s %s" % [verb, what]


## What Interact does for [param player]: finds it, and plays its lines.
func use(player: Player3D) -> void:
	if keepsake and is_found():
		return
	if not is_found() and inspect_first.is_valid() and inspect_first.call(player):
		return
	complete(player)


## Finish an inspection once the player has actually found the object.
func complete(player: Player3D, first_lines: StringName = &"") -> void:
	if keepsake and is_found():
		return
	var first: bool = not is_found()
	if first:
		Game.dialogue.set_flag(flag())
		if keepsake:
			Game.pockets.keep(id)
			_hide_taken()
		found.emit(player)
	_play(player, first_lines if first and first_lines != &"" else lines)


func _hide_taken() -> void:
	_reach.enabled = false
	if taken_node != null:
		taken_node.visible = false


func _play(player: Player3D, section: StringName) -> void:
	if section == &"":
		return
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and not conversation.is_active():
		conversation.play(CUTSCENE, player, section)
