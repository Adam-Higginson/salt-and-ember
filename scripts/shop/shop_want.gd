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
