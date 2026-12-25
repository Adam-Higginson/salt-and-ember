class_name WarmStew
extends Node
## Gran's stew made just right keeps you warm: one more heart for the night (#1036). It
## lasts for as long as you're on the home island, and comes back with a save, because the
## flags say how the stew went.

const STARS: int = 3

@export var player: Player3D


func _ready() -> void:
	# Before HomeKeeper gives back the hearts a save had left.
	warm(player)


## Whether you've eaten a stew that good.
static func is_warm(state: DialogueState) -> bool:
	return state.is_set(&"home_supper_served") and state.value(&"home_stew_stars") >= STARS


## Gives [param who] the extra heart if the stew earned it and they haven't got it.
## Returns whether they have it.
static func warm(who: Player3D) -> bool:
	if not is_warm(Game.dialogue):
		return false
	var duellist: Duellist = who.get_node(^"Duellist") as Duellist
	duellist.hearts.widen(duellist.max_hearts + 1)
	return true
