extends GameTestSuite
## Tests for Toolbar: tools and items sharing twelve slots, the selected slot
## being what the player holds, and the Arms rules it keeps.

const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")
const CANDLE: HandTool = preload("res://data/tools/candle.tres")
const BOOK: HandTool = preload("res://data/tools/recipe_book.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const LETTUCE: Item = preload("res://data/items/lettuce.tres")
const PAN: Item = preload("res://data/items/frying_pan.tres")
const PLATE: Item = preload("res://data/items/plate.tres")
const HEATHER: Item = preload("res://data/items/heather.tres")

var _toolbar: Toolbar
var _changes: int = 0


func before_test() -> void:
	_toolbar = Toolbar.new()
	_toolbar.set_tool(0, KNIFE)
	_changes = 0
	_toolbar.changed.connect(func() -> void: _changes += 1)


func test_starts_with_the_first_slot_selected_and_nothing_held() -> void:
	assert_int(_toolbar.selected_index).is_equal(0)
	assert_object(_toolbar.selected_tool()).is_same(KNIFE)
	assert_object(_toolbar.top()).is_null()
	assert_bool(_toolbar.is_empty()).is_true()
	assert_bool(_toolbar.is_full()).is_false()


func test_picking_up_fills_the_first_free_slot_and_selects_it() -> void:
	var tomato: ItemInstance = ItemInstance.new(TOMATO)

	assert_bool(_toolbar.add(tomato)).is_true()

	# Slot 0 holds the knife, so the tomato goes in slot 1.
	assert_object(_toolbar.get_item(1)).is_same(tomato)
	assert_int(_toolbar.selected_index).is_equal(1)
	assert_object(_toolbar.top()).is_same(tomato)
	assert_int(_changes).is_equal(1)


func test_carries_several_items_and_holds_the_selected_one() -> void:
	var tomato: ItemInstance = ItemInstance.new(TOMATO)
	var lettuce: ItemInstance = ItemInstance.new(LETTUCE)
	_toolbar.add(tomato)
	_toolbar.add(lettuce)

	assert_int(_toolbar.size()).is_equal(2)
	assert_array(_toolbar.get_items()).contains_exactly([tomato, lettuce])
	assert_object(_toolbar.top()).is_same(lettuce)

	_toolbar.select(1)

	assert_object(_toolbar.top()).is_same(tomato)


func test_take_top_empties_the_selected_slot_and_keeps_it_selected() -> void:
	var tomato: ItemInstance = ItemInstance.new(TOMATO)
	_toolbar.add(tomato)

	assert_object(_toolbar.take_top()).is_same(tomato)

	assert_object(_toolbar.get_item(1)).is_null()
	assert_int(_toolbar.selected_index).is_equal(1)
	assert_object(_toolbar.take_top()).is_null()


func test_take_top_never_takes_a_tool() -> void:
	_toolbar.select(0)
	assert_object(_toolbar.take_top()).is_null()
	assert_object(_toolbar.get_tool(0)).is_same(KNIFE)


func test_a_freed_slot_is_filled_first() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.add(ItemInstance.new(PLATE))
	_toolbar.select(1)
	_toolbar.take_top()
	var lettuce: ItemInstance = ItemInstance.new(LETTUCE)

	_toolbar.add(lettuce)

	assert_object(_toolbar.get_item(1)).is_same(lettuce)


func test_full_when_every_slot_holds_something() -> void:
	for i: int in Toolbar.SLOT_COUNT - 1:
		assert_bool(_toolbar.add(ItemInstance.new(PLATE))).is_true()
	assert_bool(_toolbar.is_full()).is_true()

	var extra: ItemInstance = ItemInstance.new(LETTUCE)
	assert_bool(_toolbar.add(extra)).is_false()
	assert_array(_toolbar.get_items()).not_contains([extra])


func test_adding_null_is_an_error() -> void:
	await assert_error(func() -> void: _toolbar.add(null)).is_push_error(
		"Toolbar: item is null"
	)
	assert_bool(_toolbar.is_empty()).is_true()


func test_a_tool_cant_replace_an_item() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	await assert_error(func() -> void: _toolbar.set_tool(1, KNIFE)).is_push_error(
		"Toolbar: slot 1 holds an item"
	)
	assert_object(_toolbar.get_tool(1)).is_null()


func test_selection_wraps_both_ways() -> void:
	_toolbar.select_previous()
	assert_int(_toolbar.selected_index).is_equal(Toolbar.SLOT_COUNT - 1)
	_toolbar.select_next()
	assert_int(_toolbar.selected_index).is_equal(0)


func test_selecting_emits_changed_and_ignores_bad_slots() -> void:
	_toolbar.select(5)
	_toolbar.select(5)
	_toolbar.select(-1)
	_toolbar.select(Toolbar.SLOT_COUNT)
	assert_int(_toolbar.selected_index).is_equal(5)
	assert_int(_changes).is_equal(1)


func test_lists_its_tools() -> void:
	assert_array(_toolbar.get_tools()).contains_exactly([KNIFE])


func test_rotate_does_nothing() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.add(ItemInstance.new(LETTUCE))
	_toolbar.rotate()
	assert_object(_toolbar.top().item).is_same(LETTUCE)


func test_take_item_empties_any_slot_whatever_is_selected() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.add(ItemInstance.new(LETTUCE))
	_toolbar.select(0)
	_changes = 0

	var taken: ItemInstance = _toolbar.take_item(1)

	assert_object(taken.item).is_same(TOMATO)
	assert_object(_toolbar.get_item(1)).is_null()
	assert_object(_toolbar.get_item(2).item).is_same(LETTUCE)
	assert_int(_toolbar.selected_index).is_equal(0)
	assert_int(_changes).is_equal(1)


func test_take_item_from_an_empty_or_tool_slot_takes_nothing() -> void:
	assert_object(_toolbar.take_item(0)).is_null()
	assert_object(_toolbar.take_item(5)).is_null()
	assert_object(_toolbar.take_item(-1)).is_null()
	assert_object(_toolbar.get_tool(0)).is_same(KNIFE)
	assert_int(_changes).is_equal(0)


func test_has_item_finds_a_kind_of_item_in_any_slot() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.add(ItemInstance.new(LETTUCE))
	_toolbar.select(0)

	assert_bool(_toolbar.has_item(&"tomato")).is_true()
	assert_bool(_toolbar.has_item(&"lettuce")).is_true()
	assert_bool(_toolbar.has_item(&"frying_pan")).is_false()


func test_add_tool_puts_a_tool_in_the_first_free_slot_and_selects_it() -> void:
	_toolbar.set_tool(0, null)
	_toolbar.add(ItemInstance.new(TOMATO))

	assert_bool(_toolbar.add_tool(KNIFE)).is_true()

	assert_object(_toolbar.get_tool(1)).is_same(KNIFE)
	assert_int(_toolbar.selected_index).is_equal(1)
	assert_bool(_toolbar.has_tool(&"chefs_knife")).is_true()


func test_add_tool_never_adds_the_same_tool_twice() -> void:
	assert_bool(_toolbar.add_tool(KNIFE)).is_true()

	assert_array(_toolbar.get_tools()).has_size(1)


func test_add_tool_fails_when_every_slot_is_taken() -> void:
	_toolbar.set_tool(0, null)
	fill_toolbar(_toolbar)

	assert_bool(_toolbar.add_tool(KNIFE)).is_false()
	assert_bool(_toolbar.has_tool(&"chefs_knife")).is_false()


# --- Stacks (#1061) ----------------------------------------------------------

func test_the_same_things_share_a_slot_and_come_off_one_at_a_time() -> void:
	var first: ItemInstance = ItemInstance.new(TOMATO)
	var second: ItemInstance = ItemInstance.new(TOMATO)
	_toolbar.add(first)
	_toolbar.add(second)

	assert_int(_toolbar.count(1)).is_equal(2)
	assert_int(_toolbar.size()).is_equal(2)
	assert_object(_toolbar.top()).is_same(second)
	assert_object(_toolbar.take_top()).is_same(second)
	assert_object(_toolbar.top()).is_same(first)
	assert_object(_toolbar.take_top()).is_same(first)
	assert_object(_toolbar.top()).is_null()


func test_things_that_differ_keep_slots_of_their_own() -> void:
	_toolbar.add(ItemInstance.new(TOMATO, 1))
	_toolbar.add(ItemInstance.new(TOMATO, 2))
	_toolbar.add(ItemInstance.new(PLATE))
	_toolbar.add(ItemInstance.new(PLATE))
	_toolbar.add(ItemInstance.new(HEATHER))
	_toolbar.add(ItemInstance.new(HEATHER))

	for slot: int in range(1, 7):
		assert_int(_toolbar.count(slot)).is_equal(1)


func test_a_stack_has_room_when_every_slot_is_taken() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	fill_toolbar(_toolbar)

	assert_bool(_toolbar.has_room_for(ItemInstance.new(TOMATO))).is_true()
	assert_bool(_toolbar.has_room_for(ItemInstance.new(LETTUCE))).is_false()
	assert_bool(_toolbar.add(ItemInstance.new(TOMATO))).is_true()
	assert_int(_toolbar.count(1)).is_equal(2)


func test_putting_by_joins_a_stack_and_leaves_the_hand_alone() -> void:
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.select(0)

	_toolbar.put_by(ItemInstance.new(TOMATO))

	assert_int(_toolbar.count(1)).is_equal(2)
	assert_int(_toolbar.selected_index).is_equal(0)


func test_a_stack_is_saved_and_loaded_and_old_saves_still_load() -> void:
	for _i: int in 3:
		_toolbar.add(ItemInstance.new(TOMATO, 2))
	var loaded: Toolbar = Toolbar.new()

	loaded.restore(_toolbar.to_dict())

	assert_int(loaded.count(1)).is_equal(3)
	assert_int(loaded.get_item(1).quality).is_equal(2)
	loaded.restore({"slots": [{"item": {"id": "tomato", "quality": 1}}]})
	assert_int(loaded.count(0)).is_equal(1)
	assert_int(loaded.size()).is_equal(1)


# --- The pan on the back (#561) ----------------------------------------------

func test_an_empty_pan_goes_to_the_back_and_takes_no_slot() -> void:
	var pan: ItemInstance = ItemInstance.new(PAN)
	_toolbar.select(3)

	assert_bool(_toolbar.add(pan)).is_true()

	assert_object(_toolbar.off_hand).is_same(pan)
	assert_int(_toolbar.size()).is_equal(0)
	assert_int(_toolbar.selected_index).is_equal(3)
	assert_object(_toolbar.top()).is_null()
	assert_bool(_toolbar.has_item(&"frying_pan")).is_true()
	assert_int(_changes).is_greater(0)


func test_a_pan_with_food_in_it_goes_in_a_slot() -> void:
	var pan: ItemInstance = ItemInstance.new(PAN)
	pan.contents.add_item(ItemInstance.new(TOMATO))

	_toolbar.add(pan)

	assert_object(_toolbar.off_hand).is_null()
	assert_object(_toolbar.top()).is_same(pan)


func test_a_second_pan_goes_in_a_slot() -> void:
	_toolbar.add(ItemInstance.new(PAN))
	var second: ItemInstance = ItemInstance.new(PAN)

	_toolbar.add(second)

	assert_object(_toolbar.top()).is_same(second)


func test_a_pan_emptied_in_a_slot_returns_to_the_back() -> void:
	var pan: ItemInstance = ItemInstance.new(PAN)
	var food: ItemInstance = ItemInstance.new(TOMATO)
	pan.contents.add_item(food)
	_toolbar.add(pan)
	var slot: int = _toolbar.selected_index

	pan.contents.remove_item(food)

	assert_object(_toolbar.off_hand).is_same(pan)
	assert_object(_toolbar.get_item(slot)).is_null()


func test_an_emptied_pan_stays_put_while_the_back_is_taken() -> void:
	_toolbar.add(ItemInstance.new(PAN))
	var second: ItemInstance = ItemInstance.new(PAN)
	var food: ItemInstance = ItemInstance.new(TOMATO)
	second.contents.add_item(food)
	_toolbar.add(second)

	second.contents.remove_item(food)

	assert_object(_toolbar.top()).is_same(second)


func test_the_slung_pan_is_still_watched() -> void:
	var pan: ItemInstance = ItemInstance.new(PAN)
	_toolbar.add(pan)
	var heard: Array[int] = [0]
	_toolbar.vessel_contents_changed.connect(func() -> void: heard[0] += 1)

	pan.contents.add_item(ItemInstance.new(TOMATO))

	assert_int(heard[0]).is_greater(0)


func test_a_full_toolbar_still_has_room_for_an_empty_pan() -> void:
	fill_toolbar(_toolbar)
	var fish: ItemInstance = ItemInstance.new(PAN)
	fish.contents.add_item(ItemInstance.new(LETTUCE))

	assert_bool(_toolbar.has_room_for(fish)).is_false()
	assert_bool(_toolbar.add(fish)).is_false()
	assert_bool(_toolbar.has_room_for(ItemInstance.new(PAN))).is_true()
	assert_bool(_toolbar.add(ItemInstance.new(PAN))).is_true()


func test_taking_the_pan_down_empties_the_back() -> void:
	var pan: ItemInstance = ItemInstance.new(PAN)
	_toolbar.add(pan)

	assert_object(_toolbar.take_off_hand()).is_same(pan)

	assert_object(_toolbar.off_hand).is_null()
	assert_bool(_toolbar.has_item(&"frying_pan")).is_false()
	assert_object(_toolbar.take_off_hand()).is_null()


func test_what_a_scene_puts_in_the_hand_takes_the_knifes_place() -> void:
	_toolbar.set_tool(1, BOOK)
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.select(1)

	_toolbar.carry(CANDLE)

	assert_object(_toolbar.selected_tool()).is_same(CANDLE)
	assert_object(_toolbar.get_tool(0)).is_same(CANDLE)
	# Still owned, so nothing hands out a second one.
	assert_bool(_toolbar.has_tool(KNIFE.id)).is_true()

	_toolbar.put_down_carried()

	assert_object(_toolbar.get_tool(0)).is_same(KNIFE)
	assert_int(_toolbar.selected_index).is_equal(1)
	assert_bool(_toolbar.is_carrying()).is_false()


func test_nothing_else_can_be_selected_while_carrying() -> void:
	_toolbar.set_tool(1, BOOK)
	_toolbar.add(ItemInstance.new(TOMATO))
	_toolbar.carry(CANDLE)

	for index: int in Toolbar.SLOT_COUNT:
		_toolbar.select(index)
		assert_object(_toolbar.selected_tool()).is_same(CANDLE)
	_toolbar.select_next()
	assert_object(_toolbar.selected_tool()).is_same(CANDLE)
	_toolbar.select_previous()
	assert_object(_toolbar.selected_tool()).is_same(CANDLE)


func test_something_picked_up_while_carrying_is_put_away_not_held() -> void:
	_toolbar.carry(CANDLE)

	assert_bool(_toolbar.add(ItemInstance.new(TOMATO))).is_true()

	assert_object(_toolbar.selected_tool()).is_same(CANDLE)
	assert_object(_toolbar.top()).is_null()


func test_a_save_while_carrying_holds_the_knife_and_not_the_candle() -> void:
	_toolbar.set_tool(1, BOOK)
	_toolbar.select(1)
	_toolbar.carry(CANDLE)

	var loaded: Toolbar = Toolbar.new()
	loaded.restore(_toolbar.to_dict())

	assert_object(loaded.get_tool(0)).is_same(KNIFE)
	assert_int(loaded.selected_index).is_equal(1)
	assert_bool(loaded.has_tool(CANDLE.id)).is_false()
	assert_bool(loaded.is_carrying()).is_false()


func test_a_full_toolbar_without_a_knife_still_has_no_hand_for_a_tool() -> void:
	_toolbar.set_tool(0, BOOK)
	fill_toolbar(_toolbar)
	_toolbar.select(0)

	_toolbar.carry(CANDLE)
	_toolbar.select(0)
	assert_object(_toolbar.selected_tool()).is_null()

	_toolbar.put_down_carried()
	assert_object(_toolbar.selected_tool()).is_same(BOOK)
