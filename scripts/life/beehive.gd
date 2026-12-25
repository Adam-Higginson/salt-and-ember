class_name Beehive
extends Node3D
## One of the headland hives (#792). You can look at it any time. Once Nell has
## told you to ask the bees, Interact asks them, and a string of them sets off
## along this hive's own [BeeLine]: the only answer you'll get.
##
## Its child [code]Reach[/code] (an [Interactable3D]) is where you stand.

## Emitted when you've asked and the bees set off.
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

var _is_answering: bool = false

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	add_to_group(GROUP)
	_reach.interacted.connect(ask)
	_reach.describe_interact = func(_player: Player3D) -> String: return prompt()


## What Interact says.
func prompt() -> String:
	return "Ask the bees" if can_ask() else "Look at the %s hive" % hive


## Whether Nell has told you about them, and you still want telling.
func can_ask() -> bool:
	return Game.dialogue.is_set(&"home_bees_told") \
			and not Game.dialogue.is_set(&"home_thyme_found") \
			and bees != null and bees.visible


## Asks (or looks), for [param player]. The bees set off as the camera turns to
## watch them, and you're left looking the way they went.
func ask(player: Player3D) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return
	var asking: bool = can_ask()
	if asking:
		talk.cue.connect(_on_cue)
	var began: bool = talk.play(WORDS, player, asked if asking else looked)
	if began and asking:
		await talk.ended
	if talk.cue.is_connected(_on_cue):
		talk.cue.disconnect(_on_cue)
	if not began or not asking or not is_instance_valid(bees):
		return
	if not _is_answering:
		_answer()
	_is_answering = false
	if is_instance_valid(player):
		var way: Vector3 = bees.flowers() - player.global_position
		player.face_towards(bees.flowers())
		player.camera_rig.look_along(way)


func _on_cue(cue: StringName, _args: PackedStringArray) -> void:
	if cue == ShotCues.CUE and is_instance_valid(bees) and not _is_answering:
		_answer()


func _answer() -> void:
	_is_answering = true
	bees.send_off()
	answered.emit()
