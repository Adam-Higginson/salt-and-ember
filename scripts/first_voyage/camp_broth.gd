extends "res://scripts/cooking/cooking_session.gd"
## One fish stays on the board or in the pot even when the twins walk away.
## Only this rehearsal accepts a whole catch, partly cut fish or a fillet.

enum Dish { STOCK, SOUP, STEW }

const RECIPE: Recipe = preload("res://data/recipes/grans_broth.tres")
const CUTS: Reaction = preload("res://data/reactions/fillet_herring.tres")
const STOCK: Reaction = preload("res://data/reactions/fish_stock.tres")
const PAN: Item = preload("res://data/items/saucepan.tres")
const WATER: Item = preload("res://data/items/boiling_water.tres")

const THYME: Item = preload("res://data/items/thyme.tres")
const HERB_CUTS: int = 2

var fish_added: bool = false
var herb_cuts: int = 0
var board: VesselContents
var cuts: int = 0
var seasoned: bool = false
var quality: int = 1
var committed: bool = true


func _init(fish_quality: int = 1) -> void:
	quality = fish_quality
	solids = [NetFishing.HERRING, THYME]
	liquid = WATER
	board = VesselContents.new(CUTS.requires[0], [CUTS], 1)
	board.add_item(ItemInstance.new(NetFishing.HERRING, quality))
	pan = VesselContents.new(PAN, [_whole_broth(), _fillet_broth()], 2)


func _whole_broth() -> Reaction:
	var broth: Reaction = STOCK.duplicate() as Reaction
	broth.id = &"bay_whole_broth"
	return broth


func _fillet_broth() -> Reaction:
	var broth: Reaction = STOCK.duplicate() as Reaction
	broth.consumes = [WATER, CUTS.result]
	return broth


func use_inventory(gear: Toolbar) -> void:
	inventory = gear
	committed = false
	board = VesselContents.new(CUTS.requires[0], [CUTS], 1)


func _commit() -> bool:
	if committed:
		return true
	var slot: int = source_slot(NetFishing.HERRING)
	if slot < 0:
		return false
	var catch_item: ItemInstance = inventory.take_item(slot)
	quality = catch_item.quality
	board.add_item(catch_item)
	committed = true
	return true


func has_pieces() -> bool:
	return cuts > 0


func has_herbs() -> bool:
	return seasoned


func label(item: Item) -> String:
	if item == NetFishing.HERRING:
		return ["Fresh herring", "Scored herring", "Split herring", "Herring fillet"][cuts]
	return ["Wild thyme", "Cut thyme", "Finely chopped thyme"][herb_cuts]


func strokes(item: Item) -> int:
	return cuts if item == NetFishing.HERRING else herb_cuts


func available(item: Item) -> bool:
	if item == NetFishing.HERRING:
		return not fish_added and (committed or source_slot(item) >= 0)
	if item == THYME:
		return not seasoned
	if item == WATER:
		return water < 1.0
	return item == SALT and salt_on == &""


func accepts(item: Item, destination: StringName) -> bool:
	if item == null or not available(item):
		return false
	match destination:
		&"pot":
			return true
		&"board":
			return item.choppable and not item.liquid and on_board == null
		&"tray":
			return item == on_board
		&"herring", &"thyme":
			return item.seasoning and available(THYME if destination == &"thyme" else NetFishing.HERRING)
	return false


func place(item: Item, destination: StringName) -> bool:
	if not accepts(item, destination):
		return false
	if (item == NetFishing.HERRING or destination == &"herring") and not _commit():
		return false
	if item.seasoning:
		salt_on = destination
	elif destination == &"board":
		on_board = item
	elif destination == &"tray":
		on_board = null
	elif item == THYME:
		add_thyme()
	elif item == NetFishing.HERRING:
		slide_in()
	else:
		# Water is poured over time by the pitcher.
		return false
	return true


func can_slice(item: Item) -> bool:
	return item != null and item == on_board and available(item) and (
			(item == NetFishing.HERRING and not prepared()) or (item == THYME and herb_cuts < HERB_CUTS))


func slice(item: Item) -> void:
	if not can_slice(item):
		return
	if item == THYME:
		chop_thyme()
	else:
		cut()


func salted() -> bool:
	return salt_on == &"pot" or (salt_on == &"herring" and fish_added) or (salt_on == &"thyme" and seasoned)


func prepared() -> bool:
	return cuts >= CUTS.amount


func cut() -> void:
	if not fish_added and not prepared() and board.add_element(CUTS.driving_element(), 3):
		cuts += 1


func chop_thyme() -> void:
	if not seasoned:
		herb_cuts = mini(HERB_CUTS, herb_cuts + 1)


func add_thyme() -> void:
	if on_board == THYME:
		on_board = null
	seasoned = true


func pour(amount: float, gentle: bool = false) -> void:
	if amount <= 0.0 or water >= 1.0:
		return
	if gentle:
		slow_water += minf(amount, 1.0 - water)
	water = minf(1.0, water + amount)
	if water >= 1.0:
		pan.add_item(ItemInstance.new(WATER))
		_start_simmer()


func slide_in() -> void:
	if fish_added or not _commit():
		return
	var catch_item: ItemInstance = board.get_contents()[0]
	board.remove_item(catch_item)
	pan.add_item(catch_item)
	if on_board == NetFishing.HERRING:
		on_board = null
	fish_added = true
	_start_simmer()


func _start_simmer() -> void:
	if fish_added and water >= 1.0 and not heating:
		pan.add_element(STOCK.driving_element())
		heating = true


func dish() -> Dish:
	if cuts == 0:
		return Dish.STOCK
	return Dish.STEW if prepared() else Dish.SOUP


func dish_name() -> String:
	return ItemInstance.PREPARATIONS[preparation()]


func preparation() -> StringName:
	return [&"stock", &"soup", &"stew"][dish()]


static func recipes(discovered: Array[StringName]) -> Array[Recipe]:
	var known: Array[Recipe] = [RECIPE]
	for key: StringName in discovered:
		var variant := RECIPE.duplicate() as Recipe
		variant.steps = RECIPE.steps.duplicate()
		variant.id = key
		variant.title = ItemInstance.PREPARATIONS[key]
		match key:
			&"stock":
				variant.steps[0] = "Water and whole fish"
				variant.note = "Faster stamina recovery"
			&"soup":
				variant.steps[0] = "Water and fish chunks"
				variant.note = "Restores missing hearts"
			&"stew":
				variant.steps[0] = "Water and filleted fish"
				variant.note = "Swim for less stamina"
		known.append(variant)
	return known


## Each step is ten percentage points, or one half-heart in the soup.
func strength() -> int:
	return 2 + int(seasoned) + int(caught_gold)


func recovery_bonus() -> int:
	return 10 * strength() if dish() == Dish.STOCK else 0


func swim_discount() -> int:
	return 10 * strength() if dish() == Dish.STEW else 0


func healing() -> int:
	return strength() if dish() == Dish.SOUP else 0


func taste() -> String:
	if progress() < 0.5:
		return "Still watery..."
	if not seasoned:
		return "Sweet fish. A little thyme would be lovely."
	if herb_cuts == 0:
		return "Just a hint of thyme."
	return "Full of thyme." if herb_cuts == HERB_CUTS else "Fresh and herby."


func ready() -> bool:
	return heating and pan.get_contents().size() == 1 and pan.get_contents()[0].item == STOCK.result


func serve() -> int:
	if not ready():
		return 0
	portion = pan.get_contents()[0]
	caught_gold = golden()
	pan.remove_item(portion)
	heating = false
	if salted() or careful():
		portion.quality = mini(ItemInstance.MAX_QUALITY, portion.quality + 1)
	stars = portion.quality
	portion.preparation = preparation()
	portion.strength = strength()
	return stars


func snapshot() -> Dictionary:
	var data: Dictionary = super.snapshot()
	data.merge({"committed": committed, "board": board.to_dict(),
			"fish_added": fish_added, "herb_cuts": herb_cuts,
			"cuts": cuts, "quality": quality, "water": water, "seasoned": seasoned,
			"heating": heating})
	return data


func restore(data: Dictionary) -> void:
	if data.has("board"):
		super.restore(data)
		committed = data.get("committed", true)
		fish_added = data.get("fish_added", false)
		seasoned = data.get("seasoned", false)
		quality = str(data.get("quality", 1)).to_int()
		cuts = clampi(str(data.get("cuts", 0)).to_int(), 0, int(CUTS.amount))
		herb_cuts = clampi(str(data.get("herb_cuts", 0)).to_int(), 0, HERB_CUTS)
		var stored: Dictionary = data["board"]
		board.restore(stored)
		return
	for i: int in clampi(str(data.get("cuts", 0)).to_int(), 0, int(CUTS.amount)):
		cut()
	pour(str(data.get("water", 0.0)).to_float())
	slow_water = clampf(str(data.get("slow_water", 0)).to_float(), 0, water)
	gentle_turn = clampf(str(data.get("gentle_turn", 0)).to_float(), 0, TAU)
	even_cut = data.get("even_cut", false)
	fuel = clampf(str(data.get("fuel", 0)).to_float(), 0, 1)
	draft = clampf(str(data.get("draft", 0)).to_float(), 0, 1)
	herb_cuts = clampi(str(data.get("herb_cuts", 0)).to_int(), 0, HERB_CUTS)
	seasoned = data.get("seasoned", false)
	if data.get("fish_added", data.get("heating", false)):
		slide_in()
		var saved: Dictionary = data.get("pot", {})
		if heating and not saved.is_empty():
			pan.restore(saved)
	for ingredient: Item in [NetFishing.HERRING, THYME]:
		if ingredient.id == StringName(str(data.get("board_item", ""))):
			place(ingredient, &"board")
	var target := StringName(str(data.get("salt_on", "")))
	if target in [&"pot", &"herring", &"thyme"]:
		salt_on = target
