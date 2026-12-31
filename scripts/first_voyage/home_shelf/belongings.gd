extends RefCounted
## What the player owns, as sections of the voyage's one save (the logbook's). The purse, the
## toolbar and what the island remembers live outside the voyage, so without this a reload put a
## find back where it was and left the coins from selling it in the purse.

const Logbook = preload("res://scripts/first_voyage/logbook.gd")


static func pack(book: Logbook, player: Player3D, world: Node) -> void:
	book.sections["flags"] = Game.dialogue.to_dict()
	book.sections["pockets"] = Game.pockets.to_dict()
	book.sections["crafts"] = Game.crafts.to_dict()
	book.sections["toolbar"] = player.toolbar.to_dict()
	book.sections["loose"] = {"loose": HomeKeeper.loose_in(world)}


## Puts it all back. A voyage kept before there were sections starts with empty pockets, and
## keeps the tools it was given.
static func unpack(book: Logbook, player: Player3D, world: Node3D) -> void:
	for lying: Node in world.get_tree().get_nodes_in_group(Pickup3D.GROUP):
		if world.is_ancestor_of(lying):
			lying.get_parent().remove_child(lying)
			lying.queue_free()
	Game.dialogue.restore(book.section("flags"))
	Game.pockets.restore(book.section("pockets"))
	Game.crafts.restore(book.section("crafts"))
	if book.sections.has("toolbar"):
		player.toolbar.restore(book.section("toolbar"))
	HomeKeeper.lay_out(world, book.section("loose"))


## How many of [param item] the player is carrying.
static func carried(player: Player3D, item: StringName) -> int:
	var count: int = 0
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held != null and held.item.id == item:
			count += player.toolbar.count(index)
	return count


## Takes one [param item] off the toolbar. Returns whether there was one.
static func take(player: Player3D, item: StringName) -> bool:
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held != null and held.item.id == item:
			player.toolbar.take_item(index)
			return true
	return false


## Hands the player one [param item]. False, changing nothing, with no room for it.
static func give(player: Player3D, item: StringName) -> bool:
	var found: Item = load("res://data/items/%s.tres" % item) as Item
	return player.toolbar.add(ItemInstance.new(found))


## What's carried, in words: "Amber, Sea Glass ×3".
static func words(player: Player3D) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held == null:
			continue
		var count: int = player.toolbar.count(index)
		parts.append(held.item.display_name + (" ×%d" % count if count > 1 else ""))
	return ", ".join(parts)
