class_name InventoryNote
extends RefCounted
## What the inventory screen's card says about one thing: its name, the plain
## facts about it, and a line or two of lore.

var title: String
var stats: PackedStringArray
var lore: String


func _init(
		new_title: String, new_stats: PackedStringArray = PackedStringArray(),
		new_lore: String = ""
) -> void:
	title = new_title
	stats = new_stats
	lore = new_lore
