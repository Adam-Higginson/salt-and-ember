@tool
class_name ShopStock
extends Resource
## One thing a [Shop] sells, as a row you fill in in the Inspector: which item,
## what it costs, how many there are, when it's on the shelf, and what buying
## it does. A shop's [member Shop.stock] is a list of these.

## The item's id: the name of a file in [code]data/items[/code] ([code]loaf[/code]).
@export var item: StringName = &""
## What one costs, in coins. At least 1.
@export var price: int = 1
## While this holds, somebody with less than [member price] buys it for what they have,
## even nothing: for what the story can't go on without (the lamp for the wood, #1063).
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var short_while: String = ""
## A named customer has paid for the first sale while this condition holds.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var prepaid_when: String = ""
## How many the shop has to sell, ever. -1 sells without end; once a limited
## stock is gone the row greys out as sold out.
@export var stock_count: int = -1
## The quality (1 to 3) of what you are handed. Most things are 1; Tom picks
## out a better herring for the family stew.
@export_range(1, 3) var quality: int = ItemInstance.MIN_QUALITY
## The row is only on the shelf while this holds: a flag or fact, or several
## joined by [code]and[/code] ([code]home_spice_seen[/code]). Empty is always.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var requires: String = ""
## Worn, not carried: buying it never fills the toolbar. Its
## [member on_bought] sets the flag that puts it on the player, so it is saved.
@export var worn: bool = false
## The first of these is put by for somebody while this holds, and never reaches your hands
## ([code]not home_supper_herring[/code]: Nell's). [member on_bought] ticks it off.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var put_by_while: String = ""
## What the counter says then: "Put by for Nell."
@export var put_by_words: String = ""
## What buying one does, in order: set a flag, move a quest on, the lantern
## says something. The same actions a quest stage uses.
@export var on_bought: Array[QuestAction] = []
