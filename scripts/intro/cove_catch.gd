class_name CoveCatch
extends Node
## What becomes of a catch at the fishing cove (#905). The first herring in the net is
## Nell's, if she's still waiting for one: it's put by for her then and there, so
## nobody can grill the supper. The rest go in the player's bag.

const Shopping = preload("res://scripts/intro/shopping.gd")
## Set once anything's been caught here, so Tom can say something about it.
const FISHED: StringName = &"home_fished"

@export var net: NetFishing


func _ready() -> void:
	net.put_by = _put_by


## Whether Nell is still waiting for a fish.
static func is_wanted(state: DialogueState) -> bool:
	return state.is_set(LentTool.FROM) and not Shopping.has_herring(state)


# How many of [param caught] don't go in the bag.
func _put_by(caught: int) -> int:
	if caught <= 0:
		return 0
	Game.dialogue.set_flag(FISHED)
	if not is_wanted(Game.dialogue):
		return 0
	Game.dialogue.set_flag(Shopping.HERRING)
	var talk: Conversation = Conversation.find(self)
	if talk != null and not talk.is_active():
		talk.play(LentTool.SCRIPT, net.player, &"herring_netted")
	return 1
