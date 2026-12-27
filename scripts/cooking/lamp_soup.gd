class_name LampSoup
extends RefCounted
## What goes in the pot aboard the lost ship, and what comes out (#1137). Up to
## [constant MOST] things from a small pile go in, any can come back out, and
## nothing is decided until the lid goes on. Every mix is a dish: there is no
## spoiling it.
##
## Plain rules with no nodes: [SoupPot] shows them.

## Emitted when something goes in, comes out, or the lid goes on.
signal changed

const MOST: int = 3
## What there is to cook with. Enough of each to try any dish.
const PILE: Dictionary[StringName, int] = {&"tomato": 2, &"onion": 1, &"chilli": 3}
const TOMATO_SOUP: StringName = &"tomato_soup"
const SPICY_SOUP: StringName = &"spicy_tomato_soup"
const DRAGON_SOUP: StringName = &"dragon_soup"
const CHILLI_WATER: StringName = &"chilli_water"
const ONION_BROTH: StringName = &"onion_broth"
const DISHES: Array[StringName] = [TOMATO_SOUP, SPICY_SOUP, DRAGON_SOUP, CHILLI_WATER, ONION_BROTH]

## What it became when the lid went on, or "" before that.
var dish: StringName = &""

var _inside: Array[StringName] = []


## What's in the pot, in the order it went in.
func inside() -> Array[StringName]:
	return _inside.duplicate()


## How many of [param food] are still in the pile.
func left(food: StringName) -> int:
	var all: int = PILE.get(food, 0)
	return all - _inside.count(food)


func is_full() -> bool:
	return _inside.size() >= MOST


## Puts one [param food] from the pile in the pot. Returns whether it went in.
func put_in(food: StringName) -> bool:
	if dish != &"" or is_full() or left(food) <= 0:
		return false
	_inside.append(food)
	changed.emit()
	return true


## Takes [param food] back out, the last one in, or whatever went in last if it's "".
## Returns what came out, or "" if nothing did.
func take_back(food: StringName = &"") -> StringName:
	if dish != &"" or _inside.is_empty():
		return &""
	var at: int = _inside.size() - 1 if food == &"" else _inside.rfind(food)
	if at < 0:
		return &""
	var out: StringName = _inside[at]
	_inside.remove_at(at)
	changed.emit()
	return out


func can_cover() -> bool:
	return dish == &"" and not _inside.is_empty()


## Puts the lid on, which settles what it is. Returns the dish, or "" with nothing in.
func cover() -> StringName:
	if not can_cover():
		return &""
	dish = dish_of(_inside)
	changed.emit()
	return dish


## The dish [param foods] make, whatever order they went in, or "" for nothing at all.
static func dish_of(foods: Array[StringName]) -> StringName:
	if foods.is_empty():
		return &""
	var chillies: int = foods.count(&"chilli")
	if chillies == foods.size():
		return CHILLI_WATER
	if chillies >= 2:
		return DRAGON_SOUP
	if foods.has(&"tomato"):
		return SPICY_SOUP if chillies == 1 else TOMATO_SOUP
	return ONION_BROTH


## For a save. A dish still under the lid is kept as done.
func to_dict() -> Dictionary:
	if _inside.is_empty():
		return {}
	return {"inside": _inside.map(func(food: StringName) -> String: return String(food)),
			"done": dish != &""}


## Puts back what [method to_dict] gave, or starts again on {}. Anything that isn't in the
## pile is left out.
func restore(data: Dictionary) -> void:
	_inside.clear()
	dish = &""
	var kept: Array = data["inside"] if data.get("inside") is Array else []
	for food: Variant in kept:
		var id: StringName = StringName(str(food))
		if left(id) > 0 and not is_full():
			_inside.append(id)
	if data.get("done") == true:
		dish = dish_of(_inside)
	changed.emit()
