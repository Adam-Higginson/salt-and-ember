extends NightKeeperSuite
## Saving in Nell's house in the storm (#880): you come back to the start of the
## part you were in, with what you had then, and can finish it.

const NightFlask = preload("res://scripts/night/night_flask.gd")


func test_a_save_in_the_cellar_starts_the_cellar_again() -> void:
	await open_house(&"cellar")
	assert_bool(await play_until(can_save, 15.0)).is_true()
	assert_str(keeper().saving_note()).is_not_empty()
	Kitchen.pocket(player(), Kitchen.MILK)
	await save_the_night_and_return()
	assert_bool(await play_until(can_save, 15.0)).is_true()
	assert_str(String(night()._beat)).is_equal("cellar")
	assert_bool(player().toolbar.has_item(&"milk")).is_false()
	assert_object(asking()).is_not_null()


func test_the_chocolate_can_be_made_after_loading() -> void:
	await open_house(&"mugs", ["milk", "chocolate"])
	assert_bool(await play_until(func() -> bool:
		return can_save() and asking() != null, 15.0)).is_true()
	assert_bool(player().toolbar.has_item(&"milk")).is_true()
	assert_bool(player().toolbar.has_item(&"chocolate")).is_true()
	# The candle is down on the table, so there's a hand for the milk (#995), and it's in
	# no save (#918).
	assert_bool(player().toolbar.is_carrying()).is_false()
	assert_str(str(player().toolbar.to_dict())).not_contains("candle")
	await save_the_night_and_return()
	assert_bool(await play_until(func() -> bool:
		return can_save() and asking() != null, 15.0)).is_true()
	assert_bool(player().toolbar.is_carrying()).is_false()
	for i: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player().toolbar.get_item(i)
		if held != null and held.item == Kitchen.MILK:
			player().toolbar.select(i)
	asking().interacted.emit(player())
	assert_bool(await play_until(func() -> bool:
		return not player().toolbar.has_item(&"milk") and in_control(), 15.0)).is_true()
	for i: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player().toolbar.get_item(i)
		if held != null and held.item.id == &"chocolate":
			player().toolbar.select(i)
	asking().interacted.emit(player())
	assert_bool(await play_until(func() -> bool:
		return Game.dialogue.is_set(&"home_hot_chocolate") and asking() != null, 40.0)).is_true()
	asking().interacted.emit(player())
	# Three mugs, and what's left goes in the flask (#950).
	Input.action_press(&"interact")
	var poured: bool = await play_until(func() -> bool:
		return Game.dialogue.is_set(NightFlask.POURED), 60.0)
	Input.action_release(&"interact")
	assert_bool(poured).is_true()


func test_the_milk_and_chocolate_come_in_either_order() -> void:
	await open_house(&"cellar")
	assert_bool(await play_until(func() -> bool:
		return can_save() and asking() != null, 15.0)).is_true()
	asking().interacted.emit(player())
	assert_bool(await play_until(in_control, 25.0)).is_true()
	player().global_position = house().to_global(Vector3(-3.25, -2.57, -2.0))
	player().reset_motion()
	assert_bool(await play_until(func() -> bool:
		return _offered("Take the chocolate") != null, 20.0)).is_true()
	assert_object(_offered("Take the milk")).is_not_null()
	_offered("Take the chocolate").interacted.emit(player())
	assert_bool(player().toolbar.has_item(&"chocolate")).is_true()
	assert_bool(player().toolbar.has_item(&"milk")).is_false()
	await get_tree().physics_frame
	_offered("Take the milk").interacted.emit(player())
	assert_bool(player().toolbar.has_item(&"milk")).is_true()
	# Both in the bag, the night goes on.
	assert_object(asking()).is_null()


func _offered(words: String) -> Interactable3D:
	for node: Node in house().find_children("*", "Area3D", true, false):
		var spot: Interactable3D = node as Interactable3D
		if spot != null and not spot.is_queued_for_deletion() and spot.describe_interact.is_valid() \
				and spot.interact_prompt(player()) == words:
			return spot
	return null
