extends RefCounted
## One fish stays on the board or in the pot even when the twins walk away.
## The beach uses the whole catch, cut up first. Leave Nell's stock recipe alone.

const CUTS: Reaction = preload("res://data/reactions/fillet_herring.tres")
const STOCK: Reaction = preload("res://data/reactions/fish_stock.tres")
const PAN: Item = preload("res://data/items/saucepan.tres")
const WATER: Item = preload("res://data/items/boiling_water.tres")

var board: VesselContents
var pan: VesselContents
var cuts: int = 0
var water: float = 0.0
var seasoned: bool = false
var heating: bool = false
var quality: int = 1


func _init(fish_quality: int = 1) -> void:
	quality = fish_quality
	board = VesselContents.new(CUTS.requires[0], [CUTS], 1)
	board.add_item(ItemInstance.new(NetFishing.HERRING, quality))
	var broth: Reaction = STOCK.duplicate() as Reaction
	broth.consumes = [WATER, CUTS.result]
	pan = VesselContents.new(PAN, [broth], 2)


func prepared() -> bool:
	return cuts >= CUTS.amount


func cut() -> void:
	if not prepared() and board.add_element(CUTS.driving_element(), 3):
		cuts += 1


func pour(amount: float) -> void:
	if prepared() and water < 1.0:
		water = clampf(water + amount, 0.0, 1.0)
		if water >= 1.0:
			pan.add_item(ItemInstance.new(WATER))


func slide_in() -> void:
	if heating or water < 1.0:
		return
	var fillet: ItemInstance = board.get_contents()[0]
	board.remove_item(fillet)
	pan.add_item(fillet)
	pan.add_element(STOCK.driving_element())
	heating = true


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
	var dish: ItemInstance = pan.get_contents()[0]
	pan.remove_item(dish)
	heating = false
	return dish.quality


func snapshot() -> Dictionary:
	return {"cuts": cuts, "quality": quality, "water": water, "seasoned": seasoned,
			"heating": heating, "pot": pan.to_dict()}


func restore(data: Dictionary) -> void:
	for i: int in clampi(str(data.get("cuts", 0)).to_int(), 0, int(CUTS.amount)):
		cut()
	pour(str(data.get("water", 0.0)).to_float())
	seasoned = data.get("seasoned", false)
	if data.get("heating", false):
		slide_in()
		var saved: Dictionary = data.get("pot", {})
		if heating and not saved.is_empty():
			pan.restore(saved)
