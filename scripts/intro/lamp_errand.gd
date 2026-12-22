extends RefCounted
## The lamp for Shrine Wood (#849), asked in one place: the note on screen, the
## gate, the player's belt and Clem all go by it.

const SHOP: StringName = &"general_store"
const ITEM: StringName = &"lamp"
## Owning it, and Clem having lit it at the gate. Flags, so both are saved.
const OWNED: StringName = &"home_lamp"
const LIT: StringName = &"home_lamp_lit"


static func has_lamp(state: DialogueState) -> bool:
	return state.is_set(OWNED)


static func price() -> int:
	var shop: Shop = Shop.load_shop(SHOP)
	var row: ShopStock = shop.row_for(ITEM) if shop != null else null
	return row.price if row != null else 0


## The note on screen while there is a lamp to buy.
static func objective(coins: int) -> String:
	var short: int = price() - coins
	if short <= 0:
		return "Buy a lamp from Jo's store."
	return "Buy a lamp from Jo's store. You need %d more %s." % [
			short, "coin" if short == 1 else "coins"]
