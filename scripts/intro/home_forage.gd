extends Node3D
## The blackberries and lost coins about the home island (#840).
##
## Berries that are neither sold, carried nor lying about when a voyage is loaded
## are gone, and with them coins you may need. So as many bushes grow back, last
## picked first in the order they stand here.

const STORE: StringName = &"general_store"

@onready var _player: Player3D = get_node_or_null(^"../Player") as Player3D


func _ready() -> void:
	Game.dialogue.restored.connect(_grow_back)
	_grow_back.call_deferred()


func _grow_back() -> void:
	# It waits a moment, and the island may be gone by then.
	if not is_inside_tree():
		return
	var picked: Array[Gatherable3D] = []
	for child: Node in $Bushes.get_children():
		var bush: Gatherable3D = child as Gatherable3D
		if bush != null and Game.dialogue.is_set(bush.picked_flag):
			picked.append(bush)
	var kept: int = Game.dialogue.value(Shop.bought_flag(STORE, &"blackberries")) + _carried()
	for index: int in range(kept, picked.size()):
		picked[index].grow_back()


func _carried() -> int:
	var count: int = 0
	if _player == null:
		return count
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = _player.toolbar.get_item(index)
		if held != null and held.item.id == &"blackberries":
			count += _player.toolbar.count(index)
	for node: Node in get_tree().get_nodes_in_group(Pickup3D.GROUP):
		var lying: Pickup3D = node as Pickup3D
		if lying != null and lying.item != null and lying.item.item.id == &"blackberries":
			count += 1
	return count
