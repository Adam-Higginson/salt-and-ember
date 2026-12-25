class_name Inspectable
extends Node3D
## Something you can look at, and nothing more (#185): Interact says
## "Look at the chart" and plays a few lines about it, from the section
## [member lines] of [code]data/dialogue/look.dlg[/code]. The first is the
## navigation room's chart; the galley's stove and shelves can follow.
##
## Its first child of its own called [code]Reach[/code] (an [Interactable3D])
## is where you stand to look.

## The file of things to look at.
const CUTSCENE: StringName = &"look"

## What you do to it, first in the prompt: "Look at", or "Taste" for a jar.
@export var verb: String = "Look at"
## What it is, after the verb: [code]the chart[/code].
@export var what: String = "the chart"
## The section of look.dlg it plays.
@export_custom(PROPERTY_HINT_NONE, "story:section:look")
var lines: StringName = &""
## Once this flag is set there's nothing left to do to it but look.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var spent_flag: StringName = &""

## Set by whoever wants more to happen here than looking: a function taking a [Player3D]
## that returns whether it dealt with it.
var instead: Callable = Callable()

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	_reach.interacted.connect(func(player: Player3D) -> void:
		if not instead.is_valid() or not instead.call(player):
			look(player))
	_reach.describe_interact = func(_player: Player3D) -> String: return prompt()


## What Interact says: "Look at the chart".
func prompt() -> String:
	var spent: bool = not spent_flag.is_empty() and Game.dialogue.is_set(spent_flag)
	return "%s %s" % ["Look at" if spent else verb, what]


## Plays its lines for [param player]. Returns whether they started (not if
## a conversation is already on).
func look(player: Player3D) -> bool:
	var conversation: Conversation = Conversation.find(self)
	if conversation == null or conversation.is_active():
		return false
	return conversation.play(CUTSCENE, player, lines)
