extends GameTestSuite

const Session = preload("res://scripts/cooking/recipe_session.gd")
const GARDEN = preload("res://data/cooking/garden.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const ONION: Item = preload("res://data/items/onion.tres")
const CHILLI: Item = preload("res://data/items/chilli.tres")


func _stock() -> Toolbar:
	var gear: Toolbar = auto_free(Toolbar.new())
	for ingredient: Item in GARDEN.ingredients:
		gear.add(ItemInstance.new(ingredient, 2))
	gear.add(ItemInstance.new(NetFishing.HERRING))
	return gear


func _prepare(session: Session, item: Item) -> void:
	assert_bool(session.place(item, &"board")).is_true()
	for step: int in session.remaining(item):
		session.slice(item)
	assert_bool(session.place(item, &"pot")).is_true()


func test_partial_cuts_and_invalid_placements_are_lossless() -> void:
	var gear := _stock()
	var pot := Session.new(GARDEN, gear)
	assert_bool(pot.place(CHILLI, &"pot")).is_false()
	assert_bool(gear.has_item(CHILLI.id)).is_true()
	assert_bool(pot.place(TOMATO, &"board")).is_true()
	pot.slice(TOMATO)
	pot.slice(TOMATO)
	assert_bool(pot.place(TOMATO, &"pot")).is_false()
	assert_bool(gear.has_item(TOMATO.id)).is_false()
	assert_bool(pot.place(TOMATO, &"tray")).is_true()
	_prepare(pot, ONION)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(pot.snapshot()))
	var again := Session.new(GARDEN, gear)
	again.restore(saved)
	assert_int(again.remaining(TOMATO)).is_equal(3)
	_prepare(again, TOMATO)
	again.pour(1)
	again.pan.tick(13)
	assert_bool(again.ready()).is_true()
	assert_bool(again.shortcut).is_true()
	assert_bool(gear.has_item(NetFishing.HERRING.id)).is_true()


func test_hot_start_plain_or_continue_after_loading() -> void:
	var gear := _stock()
	var pot := Session.new(GARDEN, gear)
	pot.pour(1)
	assert_bool(pot.ready()).is_false()
	pot.pan.tick(4.1)
	assert_bool(pot.ready()).is_false()
	assert_float(pot.progress()).is_zero()
	_prepare(pot, TOMATO)
	_prepare(pot, ONION)
	pot.pan.tick(3.0)
	var again := Session.new(GARDEN, gear)
	again.restore(pot.snapshot())
	again.pan.tick(5.1)
	assert_bool(again.golden()).is_true()
	again.lift()
	assert_bool(again.ready()).is_true()
	var plain: Dictionary = JSON.parse_string(JSON.stringify(again.snapshot()))
	for method: String in ["plain", "whole", "chopped"]:
		var resumed := Session.new(GARDEN, _stock())
		resumed.restore(plain)
		assert_bool(resumed.caught_gold).is_true()
		assert_str(String(resumed.preparation())).is_equal("tomato_soup")
		if method != "plain":
			if method == "whole":
				assert_bool(resumed.place(CHILLI, &"pot")).is_true()
			else:
				_prepare(resumed, CHILLI)
			assert_bool(resumed.ready()).is_false()
			resumed.pan.tick(6.1)
			assert_str(String(resumed.preparation())).is_equal("spicy_tomato_soup")
			assert_bool(resumed.shortcut).is_equal(method == "whole")
		assert_int(resumed.serve()).is_greater(0)
		assert_str(String(resumed.portion.preparation)).is_empty()
		assert_int(resumed.serve()).is_zero()
