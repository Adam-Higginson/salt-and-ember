@tool
class_name GiveItemAction
extends QuestAction
## Gives the player an item (onto the toolbar, or at their feet if it's full),
## or takes one back (with [member take]).

## The item's id, from data/items.
@export var item: StringName = &""
## How many.
@export var count: int = 1
## Off gives; on takes the item off the toolbar.
@export var take: bool = false
## The quality (1 to 3) of what is given.
@export_range(1, 3) var quality: int = ItemInstance.MIN_QUALITY


func perform(context: QuestContext) -> void:
	var who: Player3D = context.player()
	if who == null:
		context.warn(self, "no player in the scene")
		return
	if take:
		_take_back(who)
		return
	var found: Item = Catalog.load_default().find_item(item)
	if found == null:
		context.warn(self, "there's no item called '%s'" % item)
		return
	for _i: int in count:
		var thing: ItemInstance = ItemInstance.new(found, quality)
		if not who.toolbar.add(thing):
			Pickup3D.spawn(who.get_parent(), who.global_position + who.facing * 0.6, thing)


func describe() -> String:
	return "%s %s" % ["take" if take else "give", item]


func problems(_quest: Quest, _registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if item == &"":
		found.append("GiveItemAction has no item")
	elif not _in_catalog():
		found.append("GiveItemAction: there's no item called '%s'" % item)
	if count < 1:
		found.append("GiveItemAction '%s': count must be at least 1" % item)
	return found


# Whether the catalog has the item. Reads its list directly: a script that
# isn't a tool can't be asked to do anything in the editor, but its properties
# can be read.
func _in_catalog() -> bool:
	for entry: Item in Catalog.load_default().items:
		if entry.id == item:
			return true
	return false


func _take_back(who: Player3D) -> void:
	var left: int = count
	for slot: int in Toolbar.SLOT_COUNT:
		if left <= 0:
			return
		while left > 0 and who.toolbar.get_item(slot) != null \
				and who.toolbar.get_item(slot).item.id == item:
			who.toolbar.take_item(slot)
			left -= 1
