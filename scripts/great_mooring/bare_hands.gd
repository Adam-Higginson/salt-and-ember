extends RefCounted
## Puts the launchers by while the player's hands are wanted for something else, and gives them
## back. There is one in each hand for as long as their slot is chosen.

# The slot they were in hand from, and the one chosen meanwhile.
var _launchers: int = -1
var _emptied: int = -1


## Chooses an empty slot. With none empty, the knife's will do: whoever asks puts the knife by.
func empty(player: Player3D) -> void:
	_launchers = -1
	var bar: Toolbar = player.toolbar
	if bar.selected_tool() == null or bar.selected_tool().id != Grapple.TOOL.id:
		return
	var from: int = bar.selected_index
	for i: int in Toolbar.SLOT_COUNT:
		if bar.get_tool(i) == null and bar.get_item(i) == null:
			bar.select(i)
			break
	if bar.selected_index == from:
		bar.select_knife()
	if bar.selected_index != from:
		_launchers = from
		_emptied = bar.selected_index


## Unless they have chosen something else since.
func give_back(player: Player3D) -> void:
	if _launchers >= 0 and player.toolbar.selected_index == _emptied:
		player.toolbar.select(_launchers)
	_launchers = -1
