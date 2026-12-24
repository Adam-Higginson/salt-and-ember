@tool
class_name ShopWant
extends Resource
## One thing a [Shop] buys from you, as a row you fill in in the Inspector:
## which item, what it pays and when it's wanted. A shop's [member Shop.wants]
## is a list of these. The row shows while you're carrying one.

## The item's id: the name of a file in [code]data/items[/code] ([code]blackberries[/code]).
@export var item: StringName = &""
## What the shop pays for one, in coins. At least 1.
@export var pays: int = 1
## Only wanted while this holds: a flag or fact, or several joined by
## [code]and[/code]. Empty is always.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var requires: String = ""
## How many the player keeps back while [member keep_while] holds: the herring
## for tonight's supper can't be sold.
@export var keep: int = 0
## When [member keep] counts: a condition like [member requires]. Empty is always.
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var keep_while: String = ""
## The most it will ever buy, or 0 for as many as you bring. For something you can come by
## without end, which would otherwise be coins for ever.
@export var most: int = 0
## Only takes back what it sold: never more of these than the player bought here. For
## something they can also come by for nothing, which would otherwise be coins for ever.
@export var only_its_own: bool = false
