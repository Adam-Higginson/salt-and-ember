@tool
class_name GiveCoinsAction
extends QuestAction
## Puts coins in the player's purse ([code]Game.pockets[/code]): a reward, or
## a bag of coins to find. The purse chip shows the change.

## How many coins.
@export var amount: int = 1


func perform(_context: QuestContext) -> void:
	if amount < 1:
		return
	# Looked up by name, not written as Game: the story checker loads this
	# script where the autoloads aren't there, and it must still compile.
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var game: Node = tree.root.get_node_or_null(^"Game") if tree != null else null
	if game == null:
		return
	var found: Variant = game.get("pockets")
	var purse: Pockets = found
	purse.earn(amount)


func describe() -> String:
	return "give %d Tideglass" % amount


func problems(_quest: Quest, _registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if amount < 1:
		found.append("GiveCoinsAction: amount must be at least 1")
	return found
