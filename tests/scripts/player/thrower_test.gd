extends GameTestSuite
## Tests for what the throwing arm leaves in hand: the knife once the food has
## gone, and an empty slot when that's what you chose.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const LETTUCE: Item = preload("res://data/items/lettuce.tres")
const HERRING: Item = preload("res://data/items/herring.tres")

var _runner: GdUnitSceneRunner = null
var _thrower: Thrower = null
var _toolbar: Toolbar = null


func before_test() -> void:
	_runner = scene_runner(BEACH)
	_thrower = _runner.find_child("Thrower") as Thrower
	_toolbar = _thrower.player.toolbar
	_toolbar.restore({})
	_toolbar.set_tool(0, KNIFE)
	await physics_ticks(_runner, 5)


func test_an_empty_slot_between_full_ones_can_be_chosen_from_either_side() -> void:
	for item: Item in [TOMATO, HERRING, LETTUCE]:
		_toolbar.add(ItemInstance.new(item))
	_toolbar.take_item(2)

	_toolbar.select(1)
	await physics_ticks(_runner, 5)
	_toolbar.select_next()
	await physics_ticks(_runner, 5)
	assert_int(_toolbar.selected_index).is_equal(2)

	_toolbar.select(3)
	await physics_ticks(_runner, 5)
	_toolbar.select_previous()
	await physics_ticks(_runner, 5)
	assert_int(_toolbar.selected_index).is_equal(2)


func test_throwing_the_last_of_the_food_draws_the_knife() -> void:
	_toolbar.add(ItemInstance.new(HERRING))
	await physics_ticks(_runner, 5)

	assert_object(_thrower.throw()).is_not_null()
	await physics_ticks(_runner, 5)

	assert_object(_toolbar.selected_tool()).is_same(KNIFE)
