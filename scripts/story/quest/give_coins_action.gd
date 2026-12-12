@tool
class_name GiveCoinsAction
extends QuestAction
## Puts coins in the player's purse ([code]Game.pockets[/code]): a reward, or
## a bag of coins to find. The purse chip shows the change.

## How many coins.
@export var amount: int = 1


func perform(_context: QuestContext) -> void:
	if amount > 0:
		Game.pockets.earn(amount)


func describe() -> String:
	return "give %d coins" % amount


func problems(_quest: Quest, _registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if amount < 1:
		found.append("GiveCoinsAction: amount must be at least 1")
	return found
