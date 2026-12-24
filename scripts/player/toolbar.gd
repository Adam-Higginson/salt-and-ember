class_name Toolbar
extends Arms
## The 3D player's toolbar, as in Stardew Valley: a row of slots holding hand
## tools and items together, with one slot selected. The selected slot is what
## the player holds: an item there shows above their head, and Interact uses
## it. Picking something up puts it in the first free slot and selects it.
## See the Player section of docs/gdd/player.md.
##
## It extends [Arms] so every rule written for arms (counters, the pantry,
## the plate rack, the container panel) works with it unchanged:
## [method top] is the selected item, [method add] fills the first free slot,
## [method take_top] empties the selected slot, and [method is_full] means no
## slot is free. Arms' own stack is never used.
##
## The frying pan has a home of its own besides: [member off_hand], on the
## player's back. An empty pan goes there by itself, and comes off only to be
## put down on a counter ([method take_off_hand]).
##
## A scene can also put something in the player's hand for a while, in the
## knife's place ([method carry]): Nell's candle (#918).

## Emitted when the contents of any vessel on the toolbar change.
signal vessel_contents_changed

const SLOT_COUNT: int = 12
## The item whose home is on the player's back (see [member off_hand]).
const PAN_ID: StringName = &"frying_pan"

## The empty frying pan slung on the player's back, or null. Outside the
## slots: it is never the selected item, so nothing uses it until it's taken
## down (#207).
var off_hand: ItemInstance:
	get:
		return _off_hand

## The selected slot, from 0 to SLOT_COUNT - 1. Change it with select().
var selected_index: int:
	get:
		return _selected

var _selected: int = 0
var _off_hand: ItemInstance = null
## Each slot holds a tool, an item, or neither; never both.
var _tools: Array[HandTool] = []
var _slot_items: Array[ItemInstance] = []
## What a scene has put in the hand (see [method carry]), the slot it's in (-1
## for none), the tool that was there and the slot that was selected.
var _carried: HandTool = null
var _carried_slot: int = -1
var _stowed: HandTool = null
var _selected_before: int = 0


func _init() -> void:
	_tools.resize(SLOT_COUNT)
	_slot_items.resize(SLOT_COUNT)


## The items on the toolbar, in slot order.
func get_items() -> Array[ItemInstance]:
	var items: Array[ItemInstance] = []
	for item: ItemInstance in _slot_items:
		if item != null:
			items.append(item)
	return items


## How many items are on the toolbar. Tools don't count.
func size() -> int:
	return get_items().size()


## Whether no items are on the toolbar (there may still be tools).
func is_empty() -> bool:
	return size() == 0


## Whether every slot holds a tool or an item, so nothing more can be picked up.
func is_full() -> bool:
	return _free_slot() == -1


## The selected item: what the player holds. Null if the selected slot is
## empty or holds a tool.
func top() -> ItemInstance:
	return _slot_items[_selected]


## Puts [param item] in the first free slot and selects it. With no free slot,
## changes nothing and returns false. An empty frying pan goes on the back
## instead when that is free.
func add(item: ItemInstance) -> bool:
	if item == null:
		push_error("Toolbar: item is null")
		return false
	if _off_hand == null and _belongs_on_back(item):
		_off_hand = item
		_watch_vessel(item, true)
		changed.emit()
		return true
	var slot: int = _free_slot()
	if slot == -1:
		return false
	_slot_items[slot] = item
	_watch_vessel(item, true)
	_selected = slot
	changed.emit()
	return true


## Puts [param item] away in a free slot, never leaving it in the hand: an empty slot
## that isn't the one selected if there is one, or else the knife is selected instead.
## Returns whether there was room.
func put_by(item: ItemInstance) -> bool:
	var in_hand: int = _selected_before if is_carrying() else _selected
	var slot: int = -1
	for i: int in SLOT_COUNT:
		if _tools[i] == null and _slot_items[i] == null and (slot == -1 or slot == in_hand):
			slot = i
	if slot == -1:
		return false
	_slot_items[slot] = item
	_watch_vessel(item, true)
	if slot == in_hand:
		if is_carrying():
			_selected_before = maxi(_carried_slot, 0)
		else:
			_selected = maxi(_knife_slot(), 0)
	changed.emit()
	return true


## Whether [method add] would take [param item]: a free slot, or for an empty
## pan, a free back.
func has_room_for(item: ItemInstance) -> bool:
	if _off_hand == null and _belongs_on_back(item):
		return true
	return not is_full()


## Takes the pan off the back and returns it, or null if it isn't there.
func take_off_hand() -> ItemInstance:
	var item: ItemInstance = _off_hand
	if item == null:
		return null
	_watch_vessel(item, false)
	_off_hand = null
	changed.emit()
	return item


## Removes and returns the selected item, or null if none is selected. The
## slot stays selected, now empty, unless something is carried (see
## [method carry]): then that is selected again.
func take_top() -> ItemInstance:
	var item: ItemInstance = _slot_items[_selected]
	if item == null:
		return null
	_watch_vessel(item, false)
	_slot_items[_selected] = null
	_back_to_carried()
	changed.emit()
	return item


## Removes and returns the item in slot [param index], whichever slot is
## selected, or null if there's none there.
func take_item(index: int) -> ItemInstance:
	var item: ItemInstance = get_item(index)
	if item == null:
		return null
	_watch_vessel(item, false)
	_slot_items[index] = null
	_back_to_carried()
	changed.emit()
	return item


## Whether any slot holds an item of the kind with this [param id]
## (e.g. &"frying_pan"), selected or not. The pan on the back counts.
func has_item(id: StringName) -> bool:
	if _off_hand != null and _off_hand.item.id == id:
		return true
	for item: ItemInstance in _slot_items:
		if item != null and item.item.id == id:
			return true
	return false


## The toolbar has no stack to rotate; select a slot instead.
func rotate() -> void:
	pass


## The tool in slot [param index], or null.
func get_tool(index: int) -> HandTool:
	return _tools[index] if _is_valid(index) else null


## The item in slot [param index], or null.
func get_item(index: int) -> ItemInstance:
	return _slot_items[index] if _is_valid(index) else null


## Puts [param tool] in slot [param index], replacing any tool there. Pass
## null to empty it. Refused if the slot holds an item.
func set_tool(index: int, tool: HandTool) -> void:
	if not _is_valid(index):
		push_error("Toolbar: no slot %d" % index)
		return
	if _slot_items[index] != null:
		push_error("Toolbar: slot %d holds an item" % index)
		return
	if _tools[index] == tool:
		return
	_tools[index] = tool
	changed.emit()


## Puts [param tool] in the first free slot and selects it, unless it's on
## the toolbar already. Returns whether it's on the toolbar now: false only
## when every slot is taken.
func add_tool(tool: HandTool) -> bool:
	if tool == null:
		push_error("Toolbar: tool is null")
		return false
	if has_tool(tool.id):
		return true
	var slot: int = _free_slot()
	if slot == -1:
		return false
	_tools[slot] = tool
	if not is_carrying():
		_selected = slot
	changed.emit()
	return true


## Whether any slot holds the tool with this [param id] (e.g. &"chefs_knife").
func has_tool(id: StringName) -> bool:
	for tool: HandTool in _tools:
		if tool != null and tool.id == id:
			return true
	return _stowed != null and _stowed.id == id


## The tool in the selected slot, or null.
func selected_tool() -> HandTool:
	return _tools[_selected]


## Every tool on the toolbar, in slot order.
func get_tools() -> Array[HandTool]:
	var tools: Array[HandTool] = []
	for tool: HandTool in _tools:
		if tool != null:
			tools.append(tool)
	return tools


## Puts [param tool] in the hand for as long as a scene needs it there, in the
## knife's slot, or the first free one without a knife. Until
## [method put_down_carried], no other tool can be selected; items still can.
## It is never saved: a save made meanwhile holds what was there before.
func carry(tool: HandTool) -> void:
	if tool == null:
		push_error("Toolbar: tool is null")
		return
	if is_carrying():
		return
	_selected_before = _selected
	_carried = tool
	_carried_slot = _knife_slot()
	if _carried_slot == -1:
		_carried_slot = _free_slot()
	if _carried_slot != -1:
		_stowed = _tools[_carried_slot]
		_tools[_carried_slot] = tool
		_selected = _carried_slot
	else:
		# No room to show it, but still no hand for another tool.
		for i: int in SLOT_COUNT:
			if _can_select(i):
				_selected = i
				break
	changed.emit()


## Ends [method carry]: the knife is back in its slot, and the slot selected
## before is selected again.
func put_down_carried() -> void:
	if not is_carrying():
		return
	if _carried_slot != -1:
		_tools[_carried_slot] = _stowed
	_selected = _selected_before
	_forget_carried()
	changed.emit()


## Whether a scene has put something in the player's hand (see [method carry]).
func is_carrying() -> bool:
	return _carried != null


## Selects slot [param index]. Ignores numbers outside the toolbar, and other
## tools while something is carried (see [method carry]).
func select(index: int) -> void:
	if not _is_valid(index) or index == _selected or not _can_select(index):
		return
	_selected = index
	changed.emit()


## Selects the next slot, wrapping from the last back to the first. Skips any
## that can't be selected now.
func select_next() -> void:
	_step(1)


## Selects the previous slot, wrapping from the first to the last.
## Skips any that can't be selected now.
func select_previous() -> void:
	_step(-1)


## Selects the first tool that cuts, if there is one.
func select_knife() -> void:
	var slot: int = _knife_slot()
	if slot != -1:
		select(slot)


## Everything on it as plain data, for a save: each slot's tool or item, the slot
## selected and the pan on your back.
func to_dict() -> Dictionary:
	var slots: Array[Dictionary] = []
	for i: int in SLOT_COUNT:
		var tool: HandTool = _stowed if is_carrying() and i == _carried_slot else _tools[i]
		if tool != null:
			slots.append({"tool": String(tool.id)})
		elif _slot_items[i] != null:
			slots.append({"item": _slot_items[i].to_dict()})
		else:
			slots.append({})
	return {
		"slots": slots,
		"selected": _selected_before if is_carrying() else _selected,
		"back": _off_hand.to_dict() if _off_hand != null else {},
	}


## Puts back what [param data] holds (see [method to_dict]) in place of
## everything here.
func restore(data: Dictionary) -> void:
	_forget_carried()
	for i: int in SLOT_COUNT:
		if _slot_items[i] != null:
			_watch_vessel(_slot_items[i], false)
		_slot_items[i] = null
		_tools[i] = null
	if _off_hand != null:
		_watch_vessel(_off_hand, false)
	_off_hand = _item_from(data.get("back"))
	var slots: Array = data["slots"] if data.get("slots") is Array else []
	for i: int in mini(slots.size(), SLOT_COUNT):
		if not slots[i] is Dictionary:
			continue
		var slot: Dictionary = slots[i]
		_slot_items[i] = _item_from(slot.get("item"))
		if _slot_items[i] == null and slot.has("tool"):
			_tools[i] = Catalog.load_default().find_tool(StringName(str(slot["tool"])))
	_selected = clampi(str(data.get("selected", 0)).to_int(), 0, SLOT_COUNT - 1)
	changed.emit()


func _item_from(data: Variant) -> ItemInstance:
	if not data is Dictionary:
		return null
	var saved: Dictionary = data
	var item: ItemInstance = ItemInstance.from_dict(saved)
	if item != null:
		_watch_vessel(item, true)
	return item


func _step(by: int) -> void:
	for i: int in range(1, SLOT_COUNT):
		var slot: int = posmod(_selected + by * i, SLOT_COUNT)
		if _can_select(slot):
			select(slot)
			return


# While something is carried, there's no hand for another tool.
func _can_select(index: int) -> bool:
	return not is_carrying() or index == _carried_slot or _tools[index] == null


# Once the item in hand has gone, what's carried is what's held again.
func _back_to_carried() -> void:
	if is_carrying() and _carried_slot != -1 and top() == null:
		_selected = _carried_slot


func _forget_carried() -> void:
	_carried = null
	_carried_slot = -1
	_stowed = null


# The first slot with a tool that cuts, or -1.
func _knife_slot() -> int:
	for i: int in SLOT_COUNT:
		if _tools[i] != null and _tools[i].element != null and _tools[i].element.id == &"cut":
			return i
	return -1


# The first slot with neither a tool nor an item, or -1.
func _free_slot() -> int:
	for i: int in SLOT_COUNT:
		if _tools[i] == null and _slot_items[i] == null:
			return i
	return -1


# A pan emptied while it's in a slot goes back where it lives, if that's free.
func _sling_if_emptied(item: ItemInstance) -> void:
	var slot: int = _slot_items.find(item)
	if slot == -1 or _off_hand != null or not _belongs_on_back(item):
		return
	_slot_items[slot] = null
	_off_hand = item
	changed.emit()


func _belongs_on_back(item: ItemInstance) -> bool:
	return item.item.id == PAN_ID and item.is_vessel() \
			and item.contents.get_contents().is_empty()


func _is_valid(index: int) -> bool:
	return index >= 0 and index < SLOT_COUNT


func _watch_vessel(item: ItemInstance, watching: bool) -> void:
	if not item.is_vessel():
		return
	var change: Signal = item.contents.contents_changed
	var heard: Callable = _on_vessel_changed.bind(item)
	if watching and not change.is_connected(heard):
		change.connect(heard)
	elif not watching and change.is_connected(heard):
		change.disconnect(heard)


func _on_vessel_changed(item: ItemInstance) -> void:
	_sling_if_emptied(item)
	vessel_contents_changed.emit()
