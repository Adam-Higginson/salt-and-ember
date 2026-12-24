extends Node
## The flask the last of the hot chocolate goes in (#950). Once it's poured it
## goes in the player's bag, or waits until there is room for it there. If they
## come out of the first fight hurt, Clem reminds them of it once.

const FLASK: Item = preload("res://data/items/flask.tres")
const CHOCOLATE: Item = preload("res://data/items/hot_chocolate.tres")
const Voice = preload("res://scripts/night/night_voice.gd")
## 1 when it has been poured, 2 when it's in the bag.
const POURED: StringName = &"home_flask"
const IN_BAG: int = 2
const DRUNK: StringName = &"home_flask_drunk"

var _player: Player3D
# Something was being carried when the flask went in the bag, so the hand is seen to after.
var _is_hand_full: bool = false


## A flask with the chocolate in it.
static func full() -> ItemInstance:
	var flask: ItemInstance = ItemInstance.new(FLASK)
	flask.contents.add_item(ItemInstance.new(CHOCOLATE, ItemInstance.MAX_QUALITY))
	return flask


func setup(player: Player3D) -> void:
	_player = player
	(player.get_node(^"Eater") as Eater).healed.connect(func(_halves: int) -> void:
		if player.toolbar.top().item == FLASK:
			Game.dialogue.set_flag(DRUNK))


func _physics_process(_delta: float) -> void:
	# Not before a save has given back what they carried.
	if Game.dialogue.value(POURED) == 1 and _player.controls_enabled:
		hand_over()
	if _is_hand_full and not _player.toolbar.is_carrying():
		_is_hand_full = false
		_keep_out_of_hand()


## Puts it in the bag, with whatever they were holding still in their hand: never the
## flask itself, or Use would be for drinking when the next fight starts. Returns whether there was room.
func hand_over() -> bool:
	var held: int = _player.toolbar.selected_index
	if not _player.toolbar.add(full()):
		return false
	_player.toolbar.select(held)
	Game.dialogue.set_flag(POURED, IN_BAG)
	_is_hand_full = _player.toolbar.is_carrying()
	_keep_out_of_hand()
	return true


# An empty hand stays empty. With no other empty slot it's the knife.
func _keep_out_of_hand() -> void:
	var bag: Toolbar = _player.toolbar
	if bag.top() == null or bag.top().item != FLASK:
		return
	for slot: int in Toolbar.SLOT_COUNT:
		if bag.get_tool(slot) == null and bag.get_item(slot) == null:
			bag.select(slot)
			return
	bag.select_knife()


## Whether they're hurt, with the drink still on them.
func is_wanted() -> bool:
	var fighter: Duellist = _player.get_node(^"Duellist") as Duellist
	return not fighter.hearts.is_full() and _player.toolbar.get_items().any(
			func(held: ItemInstance) -> bool:
				return held.item == FLASK and not held.contents.get_contents().is_empty())
