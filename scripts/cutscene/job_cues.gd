class_name JobCues
extends CueHandler
## The cues of the side jobs (#300), for the giver's dialogue:
##
## [codeblock]
## @give vegetable_basket   put that item (an item id) in your hands
## @earn 6                  put that many coins in the purse
## @pay crabs               pay job crabs what it's owed, once, and take back
##                          what it asks for (see SideJob)
## [/codeblock]
##
## Put one in the scene beside the [Conversation]. The coins go in the purse
## ([member Game.pockets]); the [PurseChip] shows them.

## The player. Found in the scene if unset.
@export var player: Player3D
## What [code]@give[/code] can hand over, by each item's id. (Not the catalog:
## these are errand things, never cooked or stored.)
@export var items: Array[Item] = []


func cues() -> Array[StringName]:
	return [&"give", &"pay", &"earn"]


func _perform(cue: StringName, args: PackedStringArray) -> void:
	if args.is_empty():
		warn("@%s needs a name after it" % cue)
		return
	if cue == &"earn":
		Game.pockets.earn(args[0].to_int())
		return
	var target: Player3D = _the_player()
	if target == null:
		warn("@%s found no player" % cue)
		return
	if cue == &"give":
		give(target, StringName(args[0]))
	else:
		settle(target, StringName(args[0]))


## Puts the item with [param id] on [param who]'s toolbar. Returns whether
## it fitted. Somebody already carrying one isn't given a second.
func give(who: Player3D, id: StringName) -> bool:
	if who.toolbar.has_item(id):
		return true
	for item: Item in items:
		if item.id == id:
			return who.toolbar.add(ItemInstance.new(item))
	warn("@give: no item '%s'" % id)
	return false


## Pays job [param id] and takes back what it asks for. Returns the coins.
func settle(who: Player3D, id: StringName) -> int:
	var job: SideJob = SideJob.find(get_tree(), id)
	if job == null:
		warn("@pay: no job '%s'" % id)
		return 0
	var coins: int = job.pay()
	if coins > 0 and job.takes_item != &"":
		_take_back(who, job.takes_item)
	return coins


# Takes one of [param id] out of whichever slot holds it.
func _take_back(who: Player3D, id: StringName) -> void:
	for slot: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = who.toolbar.get_item(slot)
		if held != null and held.item.id == id:
			who.toolbar.take_item(slot)
			return


func _the_player() -> Player3D:
	if is_instance_valid(player):
		return player
	return get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
