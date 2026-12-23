class_name Temptation
extends Resource
## One thing a creature will leave what it's doing for (#873): a kind of food,
## or one particular food. Part of an [Appetite].

## Any food of this kind.
@export var kind: Item.FoodKind = Item.FoodKind.NONE
## Or just this one food. It counts before any kind does, so a creature can have
## a favourite, or turn its nose up at one dish.
@export var food: Item = null
## How strongly it draws the creature: 2 is noticed from twice as far, and 0 is
## never touched.
@export_range(0.0, 5.0, 0.1) var pull: float = 1.0
## How long it keeps the creature busy, in seconds.
@export_range(0.5, 120.0, 0.5) var seconds: float = 20.0


func matches(item: Item) -> bool:
	if food != null:
		return item.id == food.id
	return kind != Item.FoodKind.NONE and kind in item.food_kinds
