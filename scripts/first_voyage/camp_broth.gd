extends RefCounted
## One fish stays on the board or in the pot even when the twins walk away.
## Only this rehearsal accepts a whole catch, partly cut fish or a fillet.

enum Dish { STOCK, SOUP, STEW }

const RECIPE: Recipe = preload("res://data/recipes/grans_broth.tres")
const CUTS: Reaction = preload("res://data/reactions/fillet_herring.tres")
const STOCK: Reaction = preload("res://data/reactions/fish_stock.tres")
const PAN: Item = preload("res://data/items/saucepan.tres")
const WATER: Item = preload("res://data/items/boiling_water.tres")

const HERB_CUTS: int = 2

var fish_added: bool = false
var herb_cuts: int = 0
var board: VesselContents
var pan: VesselContents
var cuts: int = 0
var water: float = 0.0
var seasoned: bool = false
var heating: bool = false
var quality: int = 1
var stars: int = 0
var caught_gold: bool = false
var portion: ItemInstance
var before_supper: bool = true


func _init(fish_quality: int = 1) -> void:
	quality = fish_quality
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


func prepared() -> bool:
	return cuts >= CUTS.amount


func cut() -> void:
	if not fish_added and not prepared() and board.add_element(CUTS.driving_element(), 3):
		cuts += 1


func chop_thyme() -> void:
	if not seasoned:
		herb_cuts = mini(HERB_CUTS, herb_cuts + 1)


func add_thyme() -> void:
	seasoned = true


func pour(amount: float) -> void:
	if amount <= 0.0 or water >= 1.0:
		return
	water = minf(1.0, water + amount)
	if water >= 1.0:
		pan.add_item(ItemInstance.new(WATER))
		_start_simmer()


func slide_in() -> void:
	if fish_added:
		return
	var catch_item: ItemInstance = board.get_contents()[0]
	board.remove_item(catch_item)
	pan.add_item(catch_item)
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
	return heating and pan.get_contents().size() == 1


func golden() -> bool:
	return not pan.get_golden_moments().is_empty()


func progress() -> float:
	if not heating:
		return 0.0
	return 1.0 if ready() else pan.get_active_reactions()[0].get_fraction()


func serve() -> int:
	if not ready():
		return 0
	portion = pan.get_contents()[0]
	caught_gold = golden()
	pan.remove_item(portion)
	heating = false
	stars = portion.quality
	portion.preparation = preparation()
	portion.strength = strength()
	return stars


func snapshot() -> Dictionary:
	return {"fish_added": fish_added, "herb_cuts": herb_cuts,
			"cuts": cuts, "quality": quality, "water": water, "seasoned": seasoned,
			"heating": heating, "pot": pan.to_dict()}


func restore(data: Dictionary) -> void:
	for i: int in clampi(str(data.get("cuts", 0)).to_int(), 0, int(CUTS.amount)):
		cut()
	pour(str(data.get("water", 0.0)).to_float())
	herb_cuts = clampi(str(data.get("herb_cuts", 0)).to_int(), 0, HERB_CUTS)
	seasoned = data.get("seasoned", false)
	if data.get("fish_added", data.get("heating", false)):
		slide_in()
		var saved: Dictionary = data.get("pot", {})
		if heating and not saved.is_empty():
			pan.restore(saved)
