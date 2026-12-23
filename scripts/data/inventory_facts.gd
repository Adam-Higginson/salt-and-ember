class_name InventoryFacts
## What there is to say about each thing in the inventory (#546). Every stat
## here is one the game really uses; the lore is written where the thing is
## defined (an [Item], [HandTool], [CharacterOutfit] or [Keepsake]).

const KEEPSAKES: Array[Keepsake] = [
	preload("res://data/keepsakes/shell.tres"),
	preload("res://data/keepsakes/voyage_journal.tres"),
	preload("res://data/keepsakes/brass_cap.tres"),
	preload("res://data/keepsakes/twins_flag.tres"),
]
## The everyday clothes are part of the kids' own models, so their names and
## pictures come from here.
const EVERYDAY_BOY: CharacterOutfit = preload("res://data/art/outfits/kid_boy_everyday.tres")
const EVERYDAY_GIRL: CharacterOutfit = preload("res://data/art/outfits/kid_girl_everyday.tres")
const UNDRESSED_TITLE: String = "Vest and shorts"
const UNDRESSED_LORE: String = "What you had on when the sea took you. It's not much."
const BARE_TITLE: String = "Bare feet"
const BARE_LORE: String = "Your boots are somewhere at the bottom of the Grave."


## What the frames show: [param outfit] as worn, or the everyday clothes of
## [param look] when there's no separate outfit, or null when [param undressed].
static func worn(
		outfit: CharacterOutfit, undressed: bool, look: PlayerLook.Body
) -> CharacterOutfit:
	if undressed:
		return null
	if outfit != null:
		return outfit
	return EVERYDAY_GIRL if look == PlayerLook.Body.GIRL else EVERYDAY_BOY


static func for_item(piece: ItemInstance) -> InventoryNote:
	var item: Item = piece.item
	var stats: PackedStringArray = PackedStringArray()
	if item.id == Duellist.PAN_ID:
		stats.append("Parry: %.2f s" % item.parry_seconds)
		stats.append("Perfect parry: %.2f s" % item.perfect_parry_seconds)
		stats.append("Golden moment: %.1f s" % item.golden_window)
	if piece.is_vessel():
		var inside: PackedStringArray = PackedStringArray()
		for food: ItemInstance in piece.contents.get_contents():
			inside.append(food.item.display_name)
		stats.append("Holds %d" % item.capacity if inside.is_empty()
				else "In it: %s" % ", ".join(inside))
	else:
		stats.append("Quality %s" % "★".repeat(piece.quality))
	if item.storage == Item.StorageKind.FRIDGE:
		stats.append("Keeps in the fridge")
	elif item.storage == Item.StorageKind.CUPBOARD:
		stats.append("Keeps in the cupboard")
	return InventoryNote.new(item.display_name, stats, item.lore)


static func for_tool(tool: HandTool) -> InventoryNote:
	var stats: PackedStringArray = PackedStringArray()
	if tool.is_recipe_book:
		stats.append("Read it anywhere")
	elif tool.placed_by_scene:
		stats.append("No hand free for another tool")
	elif tool.id == &"cleaning_bag":
		stats.append("Wash windows and scrub floors")
		stats.append("Equip to find dirty spots")
	else:
		stats.append("%s with it" % tool.verb)
		stats.append("Damage ×%s" % String.num(tool.damage, 1).trim_suffix(".0"))
		stats.append("Perfect cut: %d%% of the meter" % roundi(tool.sweet_spot * 100.0))
	return InventoryNote.new(tool.display_name, stats, tool.lore)


## The clothes of [param outfit], or what's left without one (null).
static func for_outfit(outfit: CharacterOutfit) -> InventoryNote:
	if outfit == null:
		return InventoryNote.new(UNDRESSED_TITLE, PackedStringArray(), UNDRESSED_LORE)
	return InventoryNote.new(outfit.title, PackedStringArray(), outfit.lore)


static func for_boots(outfit: CharacterOutfit) -> InventoryNote:
	if outfit == null:
		return InventoryNote.new(BARE_TITLE, PackedStringArray(), BARE_LORE)
	return InventoryNote.new(outfit.boots_title, PackedStringArray(), outfit.boots_lore)


## The keepsake [param id], or null if there's nothing written about it.
static func keepsake(id: StringName) -> Keepsake:
	for kept: Keepsake in KEEPSAKES:
		if kept.id == id:
			return kept
	return null


## [param ids] are the keepsakes in the order they were kept; the latest is
## the one in the frame, and the others are named on its card.
static func for_keepsakes(ids: Array[StringName]) -> InventoryNote:
	if ids.is_empty():
		return InventoryNote.new("Keepsake", PackedStringArray(),
				"Something worth keeping. The sea can't take what's in your pockets.")
	var latest: Keepsake = keepsake(ids[ids.size() - 1])
	var stats: PackedStringArray = PackedStringArray(["Kept for good"])
	for i: int in ids.size() - 1:
		stats.append("Also: %s" % name_of(ids[i]))
	return InventoryNote.new(name_of(ids[ids.size() - 1]), stats,
			"" if latest == null else latest.lore)


static func name_of(id: StringName) -> String:
	var kept: Keepsake = keepsake(id)
	return String(id).capitalize() if kept == null else kept.display_name


## The off hand holding [param pan] on your back, or empty (null): then
## [param carrying_one] says the pan is in one of the boxes below.
static func for_off_hand(pan: ItemInstance, carrying_one: bool = false) -> InventoryNote:
	if pan == null:
		return InventoryNote.new("Off hand", PackedStringArray(),
				"Your pan is among what you're carrying. Empty, it goes back on your back."
				if carrying_one
				else "For something to put between you and whatever's swinging.")
	var note: InventoryNote = for_item(pan)
	note.stats.insert(0, "On your back")
	return note
