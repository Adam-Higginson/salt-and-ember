extends GameTestSuite
## What a save holds of the things in your hands and round about (#878) comes back
## the same after a trip through the file, where numbers turn into decimals.

const SAUCEPAN: Item = preload("res://data/items/saucepan.tres")
const PLATE: Item = preload("res://data/items/plate.tres")
const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")


func after_test() -> void:
	Kept.forget(self)


func test_a_pan_comes_back_part_cooked_and_still_finishes() -> void:
	var fire: Element = Catalog.load_default().find_element(&"fire")
	var pan: ItemInstance = ItemInstance.new(SAUCEPAN)
	pan.contents.add_item(_item(&"herring_fillet", 3))
	pan.contents.add_item(_item(&"thyme", 2))
	pan.contents.add_element(fire)
	var before: Dictionary = _through_a_file(pan.to_dict())
	var again: ItemInstance = ItemInstance.from_dict(before)
	assert_dict(_through_a_file(again.to_dict())).is_equal(before)
	assert_bool(again.contents.has_element(fire)).is_true()


func test_every_recipe_can_be_saved_halfway() -> void:
	var tried: int = 0
	for reaction: Reaction in Catalog.load_default().reactions:
		if reaction.requires.is_empty() or reaction.amount <= 0.0:
			continue
		var only: Array[Reaction] = [reaction]
		var pan: VesselContents = VesselContents.new(reaction.requires[0], only, 10)
		for item: Item in reaction.requires.slice(1) + reaction.consumes:
			pan.add_item(ItemInstance.new(item, 2))
		for element: Element in reaction.elements:
			pan.add_element(element)
		pan.tick(reaction.amount * 0.5)
		if pan.get_active_reactions().is_empty():
			continue
		tried += 1
		var kept: Dictionary = _through_a_file(pan.to_dict())
		var again: VesselContents = VesselContents.new(reaction.requires[0], only, 10)
		again.restore(kept)
		assert_dict(_through_a_file(again.to_dict())).override_failure_message(
				"%s changed" % reaction.id).is_equal(kept)
	assert_int(tried).is_greater(0)


func test_the_toolbar_keeps_each_thing_in_its_place() -> void:
	var toolbar: Toolbar = Toolbar.new()
	toolbar.add(_item(&"bread", 2))
	var plate: ItemInstance = ItemInstance.new(PLATE)
	plate.contents.add_item(_item(&"sliced_tomato", 3))
	toolbar.add(plate)
	toolbar.set_tool(5, KNIFE)
	toolbar.select(5)
	var kept: Dictionary = _through_a_file(toolbar.to_dict())
	var again: Toolbar = Toolbar.new()
	again.add(_item(&"onion", 1))
	again.restore(kept)
	assert_dict(_through_a_file(again.to_dict())).is_equal(kept)
	assert_object(again.selected_tool()).is_same(KNIFE)
	assert_int(again.get_item(1).contents.get_contents()[0].quality).is_equal(3)


func test_nobody_comes_back_already_beaten() -> void:
	var hearts: Hearts = Hearts.new(3)
	hearts.restore(0)
	assert_int(hearts.halves).is_equal(1)
	hearts.restore(99)
	assert_int(hearts.halves).is_equal(6)


func test_something_that_is_no_longer_in_the_game_is_left_out() -> void:
	assert_object(ItemInstance.from_dict({"id": "never_was", "quality": 2})).is_null()
	var toolbar: Toolbar = Toolbar.new()
	toolbar.restore({"slots": [{"item": {"id": "never_was"}}, 7, {"tool": "nor_this"}]})
	assert_bool(toolbar.is_empty()).is_true()


func test_a_prop_set_out_later_gets_what_was_kept_and_keeps_it_until_then() -> void:
	var place: Node = auto_free(Node.new())
	add_child(place)
	Kept.restore(place, {"Pot": {"count": 4}})
	# Saved again before it's set out: still there.
	assert_dict(Kept.capture(place)).is_equal({"Pot": {"count": 4}})
	var pot: Pot = Pot.new()
	pot.name = "Pot"
	place.add_child(pot)
	await get_tree().process_frame
	assert_int(pot.count).is_equal(4)
	pot.count = 5
	assert_dict(Kept.capture(place)).is_equal({"Pot": {"count": 5}})


func _item(id: StringName, quality: int) -> ItemInstance:
	return ItemInstance.from_dict({"id": String(id), "quality": quality})


func _through_a_file(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


class Pot:
	extends Node

	var count: int = 0

	func _ready() -> void:
		Kept.join(self)

	func to_dict() -> Dictionary:
		return {"count": count}

	func restore(data: Dictionary) -> void:
		count = str(data.get("count", 0)).to_int()
