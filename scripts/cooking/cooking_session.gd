@abstract
extends RefCounted
## A single physical meal. One board space, a vessel and a set of tray places.
## A selection is transient. Only placement transfers an ingredient.
const Setup = preload("res://scripts/cooking/station_setup.gd")
const SALT: Item = preload("res://data/items/sea_salt.tres")

var setup: Setup
var inventory: Toolbar
var solids: Array[Item] = []
var liquid: Item
var off_heat: bool = false
var shortcut: bool = false
var tip: String = ""
var on_board: Item
var salt_on: StringName = &""
var pan: VesselContents
var water: float = 0.0
var slow_water: float = 0.0
var gentle_turn: float = 0.0
var even_cut: bool = false
var fuel: float = 0.0
var draft: float = 0.0

var heating: bool = false
var stars: int = 0
var caught_gold: bool = false
var portion: ItemInstance


static func empty_flask(gear: Toolbar) -> int:
	for slot: int in Toolbar.SLOT_COUNT:
		var bottle: ItemInstance = gear.get_item(slot)
		if bottle != null and bottle.item.id == &"flask" and bottle.contents.get_contents().is_empty():
			return slot
	return -1


static func can_pack(gear: Toolbar) -> bool:
	return not gear.is_full() or empty_flask(gear) >= 0


func tending(delta: float, blowing: bool) -> float:
	if not heating or ready():
		return 1.0
	fuel = move_toward(fuel, 0.0, delta * 0.16)
	draft = move_toward(draft, 1.0 if blowing else 0.0, delta * (1.7 if blowing else 0.75))
	return 1.0 + fuel * 0.45 + draft * 0.65


func stir(radians: float, speed: float) -> void:
	if heating and speed > 0.35 and speed < 5.8:
		gentle_turn = minf(TAU, gentle_turn + absf(radians))


func careful() -> bool:
	return gentle_turn >= TAU - 0.01 and (slow_water >= 0.5 or even_cut)


func source_slot(item: Item) -> int:
	if inventory != null:
		for i: int in Toolbar.SLOT_COUNT:
			var entry: ItemInstance = inventory.get_item(i)
			if entry != null and entry.item == item:
				return i
	return -1


func golden() -> bool:
	return not pan.get_golden_moments().is_empty()


func progress() -> float:
	if ready():
		return 1.0
	var active: Array[ActiveReaction] = pan.get_active_reactions()
	return active[0].get_fraction() if not active.is_empty() else 0.0


func has_pieces() -> bool:
	return false


func has_herbs() -> bool:
	return false


func colour() -> Color:
	return Color("e68629")


func label(item: Item) -> String:
	return item.display_name


func guidance(_item: Item) -> String:
	return ""


func stage(item: Item) -> Item:
	return item


func strokes(_item: Item) -> int:
	return 0


func salted() -> bool:
	return salt_on == &"pot"


func taste() -> String:
	return dish_name()


func preparation() -> StringName:
	return &""


func dish_name() -> String:
	return "Pot"


func follow_up() -> String:
	return ""


func lift() -> void:
	pass


func snapshot() -> Dictionary:
	return {"slow_water": slow_water, "gentle_turn": gentle_turn, "even_cut": even_cut,
			"fuel": fuel, "draft": draft, "board_item": String(on_board.id) if on_board != null else "",
			"salt_on": String(salt_on), "water": water, "heating": heating, "off_heat": off_heat,
			"shortcut": shortcut, "tip": tip, "caught_gold": caught_gold, "pot": pan.to_dict()}


func restore(data: Dictionary) -> void:
	water = clampf(str(data.get("water", 0)).to_float(), 0, 1)
	slow_water = clampf(str(data.get("slow_water", 0)).to_float(), 0, water)
	gentle_turn = clampf(str(data.get("gentle_turn", 0)).to_float(), 0, TAU)
	even_cut = data.get("even_cut", false)
	fuel = clampf(str(data.get("fuel", 0)).to_float(), 0, 1)
	draft = clampf(str(data.get("draft", 0)).to_float(), 0, 1)
	heating = data.get("heating", false)
	off_heat = data.get("off_heat", false)
	shortcut = data.get("shortcut", false)
	tip = data.get("tip", "")
	caught_gold = data.get("caught_gold", false)
	salt_on = StringName(str(data.get("salt_on", "")))
	on_board = null
	for item: Item in solids:
		if item.id == StringName(str(data.get("board_item", ""))):
			on_board = item
	var pot: Dictionary = data.get("pot", {})
	pan.restore(pot)


@abstract func available(item: Item) -> bool
@abstract func accepts(item: Item, destination: StringName) -> bool
@abstract func place(item: Item, destination: StringName) -> bool
@abstract func can_slice(item: Item) -> bool
@abstract func slice(item: Item) -> void
@abstract func pour(amount: float, gentle: bool = false) -> void
@abstract func ready() -> bool
@abstract func serve() -> int
