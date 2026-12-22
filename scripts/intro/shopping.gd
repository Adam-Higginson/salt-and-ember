extends RefCounted
## What Nell sent you to buy for supper (#840), asked in one place: the note on
## screen, the journal, the kitchen and Nell herself all go by it.

const HERRING: StringName = &"shop.fishmonger.herring"
const SPICE: StringName = &"shop.general_store.spice_packet"


static func has_herring(state: DialogueState) -> bool:
	return state.is_set(HERRING)


## A voyage saved while cooking, from before Nell asked for spice, needn't go
## back out for it.
static func has_spice(state: DialogueState) -> bool:
	return state.is_set(SPICE) or state.is_set(&"home_supper_cut")


static func is_done(state: DialogueState) -> bool:
	return has_herring(state) and has_spice(state)


## What is still to buy comes to, in coins.
static func cost(state: DialogueState) -> int:
	var total: int = 0
	if not has_herring(state):
		total += _price(&"fishmonger", &"herring")
	if not has_spice(state):
		total += _price(&"general_store", &"spice_packet")
	return total


## The note on screen while there is something to buy, or "" once there isn't.
static func objective(state: DialogueState, coins: int) -> String:
	if is_done(state):
		return ""
	var things: String = "a herring from Tom and some spice from Jo"
	if has_herring(state):
		things = "some spice at Jo's store"
	elif has_spice(state):
		things = "a herring at Tom's counter on the promenade"
	# Only once Clem has owned up about the string.
	if state.is_set(&"home_string_told") and coins < cost(state):
		return "Find some coins, then buy %s." % things
	return "Buy %s." % things


static func _price(shop_id: StringName, item: StringName) -> int:
	var shop: Shop = Shop.load_shop(shop_id)
	var row: ShopStock = shop.row_for(item) if shop != null else null
	return row.price if row != null else 0
