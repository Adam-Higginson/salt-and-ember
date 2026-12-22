class_name Beehive
extends Node3D
## One of the headland hives (#792). You can look at it any time. Once Nell has
## told you to ask the bees, Interact asks them, and a string of them sets off
## along this hive's own [BeeLine]: the only answer you'll get.
##
## Its child [code]Reach[/code] (an [Interactable3D]) is where you stand.

## Emitted when you've asked and the bees have set off.
signal answered

const GROUP: StringName = &"beehives"
const WORDS: StringName = &"look"

## Which hive: its [BeeLine] in the quest's scene is found by this.
@export var hive: StringName = &"green"
## The section of look.dlg for just looking, and for asking.
@export_custom(PROPERTY_HINT_NONE, "story:section:look")
var looked: StringName = &""
@export_custom(PROPERTY_HINT_NONE, "story:section:look")
var asked: StringName = &""

## The line this hive's bees fly, set by whoever owns it.
var bees: BeeLine = null

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	add_to_group(GROUP)
	_reach.interacted.connect(ask)
	_reach.describe_interact = func(_player: Player3D) -> String: return prompt()


## What Interact says.
func prompt() -> String:
	return "Ask the bees" if can_ask() else "Look at the %s hive" % hive


## Whether Nell has told you about them.
func can_ask() -> bool:
	return Game.dialogue.is_set(&"home_bees_told") and bees != null and bees.visible


## Asks (or looks), for [param player]. The bees set off as the words close.
func ask(player: Player3D) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return
	var asking: bool = can_ask()
	if not talk.play(WORDS, player, asked if asking else looked) or not asking:
		return
	await talk.ended
	if is_instance_valid(bees):
		bees.send_off()
		answered.emit()
