extends GameTestSuite
## Tests for a shop's counter (#843), on the home island's general store: the
## real things are picked up, bought, sold or put back, by mouse and by pad, and
## the gaps they leave are remembered.

const SCENE: String = "res://scenes/prototype/shops/home_shops.tscn"

var _dialogue: DialogueState
var _pockets: Pockets
var _player: Player3D
var _counter: ShopCounter


func before_test() -> void:
	InputGlyphs.reset()
	_dialogue = DialogueState.new()
	_pockets = Pockets.new()
	_player = new_player_3d_on_floor()
	_counter = _new_counter()
	scene_runner(_player.get_parent())


func after_test() -> void:
	_counter.display.close()
	get_tree().paused = false
	await get_tree().process_frame


func _new_counter() -> ShopCounter:
	var shops: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	var counter: ShopCounter = shops.get_node("Counter3D") as ShopCounter
	counter.dialogue = _dialogue
	counter.pockets = _pockets
	var chip: PurseChip = PurseChip.new()
	chip.name = "PurseChip"
	chip.pockets = _pockets
	shops.add_child(chip)
	_player.get_parent().add_child(shops)
	return counter


func _on_counter() -> Array[StringName]:
	var found: Array[StringName] = []
	for good: ShopGood in _counter.display._goods:
		found.append(good.item)
	return found


# Moves along the counter to an item and picks it up.
func _pick_up(item: StringName) -> ShopGood:
	for i: int in _counter.display._goods.size():
		if (_counter.display._selected as ShopGood).item == item:
			break
		_counter.display.move_selection(Vector2.RIGHT)
	var good: ShopGood = _counter.display._selected as ShopGood
	assert_str(String(good.item)).is_equal(String(item))
	_counter.display.confirm()
	return good


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_counter.display._input(event)


func test_the_goods_are_real_things_looked_at_from_the_customers_side() -> void:
	var before: Camera3D = get_viewport().get_camera_3d()
	assert_bool(_counter.visit(_player)).is_true()

	assert_bool(_counter.is_open()).is_true()
	assert_object(_player.get_viewport().get_camera_3d()).is_same(_counter.view())
	for item: StringName in [&"loaf", &"lamp_oil"]:
		assert_array(_on_counter()).contains([item])
	assert_bool(_player.controls_enabled).is_false()
	# Everything on it is in the picture.
	var screen: Rect2 = _counter.get_viewport().get_visible_rect()
	for good: ShopGood in _counter.display._goods:
		assert_bool(screen.has_point(_counter.view().unproject_position(good.middle()))).is_true()

	_counter.display.close()
	assert_bool(_counter.is_open()).is_false()
	assert_bool(_player.controls_enabled).is_true()
	if before != null:
		assert_object(get_viewport().get_camera_3d()).is_same(before)


func test_a_counter_with_no_shop_does_nothing() -> void:
	_counter.shop = null

	assert_bool(_counter.visit(_player)).is_false()
	assert_bool(_counter.is_open()).is_false()


func test_another_pad_picked_up_just_after_a_buy_leaves_the_buttons_away() -> void:
	_pockets.earn(_counter.shop.row_for(&"lamp_oil").price)
	_counter.visit(_player)
	_pick_up(&"lamp_oil")
	_counter.display.trade()

	_counter.display.refresh_glyphs()

	assert_bool(_counter.display._accept.visible).is_false()
	assert_bool(_counter.display._decline.visible).is_false()


func test_buying_takes_the_coins_and_the_thing_and_leaves_a_gap() -> void:
	var price: int = _counter.shop.row_for(&"lamp_oil").price
	_pockets.earn(price + 2)
	_counter.visit(_player)
	var oil: ShopGood = _pick_up(&"lamp_oil")

	assert_int(_counter.display.trade()).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(2)
	assert_bool(_player.toolbar.has_item(&"lamp_oil")).is_true()

	_counter.display._process(1.0)
	assert_bool(oil.visible).is_false()
	assert_array(_on_counter()).not_contains([&"lamp_oil"])
	assert_array(_on_counter()).contains([&"loaf"])
	_counter.display.close()
	assert_bool(oil.visible).is_false()


func test_a_short_purse_leaves_the_thing_in_hand_to_put_back() -> void:
	var short: int = _counter.shop.row_for(&"lamp_oil").price - 1
	_pockets.earn(short)
	_counter.visit(_player)
	var oil: ShopGood = _pick_up(&"lamp_oil")
	var stood: Transform3D = oil.global_transform
	_counter.display._process(1.0)
	assert_bool(oil.global_transform.is_equal_approx(stood)).is_false()

	assert_int(_counter.display.trade()).is_equal(ShopSession.Result.TOO_POOR)
	assert_int(_pockets.coins).is_equal(short)
	assert_str(_counter.display._actions.text).contains("short")

	_press(&"ui_cancel")
	_counter.display._process(1.0)
	assert_bool(oil.visible).is_true()
	assert_bool(oil.global_transform.is_equal_approx(stood)).is_true()
	assert_bool(_counter.is_open()).is_true()


func test_leaving_with_something_in_hand_puts_it_back() -> void:
	_pockets.earn(5)
	_counter.visit(_player)
	var loaf: ShopGood = _pick_up(&"loaf")
	var stood: Transform3D = loaf.global_transform
	_counter.display._process(0.1)

	_counter.display.close()

	assert_bool(loaf.global_transform.is_equal_approx(stood)).is_true()
	assert_bool(loaf.visible).is_true()
	assert_int(_pockets.coins).is_equal(5)


func test_something_comes_onto_the_counter_when_its_flag_is_set() -> void:
	_counter.visit(_player)
	assert_array(_on_counter()).not_contains([&"spice_packet"])
	_counter.display.close()

	_dialogue.set_flag(&"home_spice_seen")
	_counter.visit(_player)

	assert_array(_on_counter()).contains([&"spice_packet"])


func test_what_you_carry_that_she_wants_is_on_the_counter_to_sell() -> void:
	_counter.visit(_player)
	assert_array(_on_counter()).not_contains([&"blackberries"])
	_counter.display.close()
	var berries: Item = load("res://data/items/blackberries.tres") as Item
	for i: int in 2:
		_player.toolbar.add(ItemInstance.new(berries))
	_counter.visit(_player)
	# Yours only come out to sell, and then nothing of the shop's is in reach.
	assert_array(_on_counter()).not_contains([&"blackberries"])
	_counter.display.set_selling(true)
	assert_array(_on_counter()).contains_exactly([&"blackberries"])
	var pays: int = _counter.shop.want_for(&"blackberries").pays

	# One at a time: the next punnet takes the place of the one sold.
	for sold: int in range(1, 3):
		_pick_up(&"blackberries")
		assert_int(_counter.display.trade()).is_equal(ShopSession.Result.SOLD)
		_counter.display._process(1.0)
		assert_int(_pockets.coins).is_equal(pays * sold)
	# With nothing left to sell, the shop's goods are back.
	assert_array(_on_counter()).not_contains([&"blackberries"])
	assert_array(_on_counter()).contains([&"loaf"])
	assert_bool(_player.toolbar.has_item(&"blackberries")).is_false()


func test_only_the_buy_button_buys_what_is_in_hand() -> void:
	_pockets.earn(50)
	_counter.visit(_player)
	_pick_up(&"lamp_oil")
	await await_idle_frame()

	_counter.display._process(1.0)
	# The right button is Interact elsewhere: it must do nothing here.
	_click(MOUSE_BUTTON_RIGHT, _counter.display._accept.get_global_rect().get_center())
	_click(MOUSE_BUTTON_LEFT, Vector2(2, 2))
	assert_int(_pockets.coins).is_equal(50)
	_click(MOUSE_BUTTON_LEFT, _counter.display._accept.get_global_rect().get_center())

	assert_int(_pockets.coins).is_less(50)
	assert_bool(_player.toolbar.has_item(&"lamp_oil")).is_true()


func _click(button: MouseButton, at: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	_counter.display._input(event)


func test_your_own_things_leave_the_counter_with_you() -> void:
	_player.toolbar.add(ItemInstance.new(load("res://data/items/blackberries.tres") as Item))
	_counter.visit(_player)
	_counter.display.set_selling(true)
	assert_array(_on_counter()).contains([&"blackberries"])

	_counter.display.close()

	assert_bool(_counter.goods_for(&"blackberries", true)[0].visible).is_false()
	assert_bool(_player.toolbar.has_item(&"blackberries")).is_true()


func test_what_was_bought_is_still_gone_after_loading() -> void:
	_pockets.earn(5)
	_counter.visit(_player)
	_pick_up(&"loaf")
	_counter.display.trade()
	_counter.display.close()
	var saved: Dictionary = _dialogue.to_dict()

	_dialogue.restore({})
	assert_bool(_counter.goods_for(&"loaf", false)[0].visible).is_true()
	# A save from before gaps were kept has the sale alone.
	_dialogue.restore(saved)
	_dialogue.clear(Shop.gaps_flag(&"general_store", &"loaf"))
	_dialogue.restore(_dialogue.to_dict())

	assert_bool(_counter.goods_for(&"loaf", false)[0].visible).is_false()


func test_an_empty_counter_with_nobody_there_can_still_be_left() -> void:
	_pockets.earn(100)
	_counter.visit(_player)
	for item: StringName in _on_counter():
		_pick_up(item)
		_counter.display.trade()
		_counter.display._process(1.0)
	assert_array(_on_counter()).is_empty()
	_counter.display.move_selection(Vector2.RIGHT)
	assert_bool(_counter.is_open()).is_true()

	_press(&"ui_cancel")

	assert_bool(_counter.is_open()).is_false()


func test_the_mouse_points_at_things_and_picks_them_up() -> void:
	_counter.visit(_player)
	for good: ShopGood in _counter.display._goods.duplicate():
		var move: InputEventMouseMotion = InputEventMouseMotion.new()
		move.position = _counter.view().unproject_position(good.middle())
		_counter.display._input(move)
		assert_object(_counter.display._selected).is_same(good)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = _counter.view().unproject_position(_counter.display._goods[0].middle())
	_counter.display._input(click)

	assert_bool(_counter.display._inspecting).is_true()


func test_the_pads_stick_moves_one_along_and_its_button_backs_out() -> void:
	_counter.visit(_player)
	var first: Node3D = _counter.display._selected
	var tilt: InputEventJoypadMotion = InputEventJoypadMotion.new()
	tilt.axis = JOY_AXIS_LEFT_X
	tilt.axis_value = 1.0
	InputGlyphs.note(tilt)
	_counter.display._input(tilt)
	_counter.display._input(tilt)
	# Held over, it moves once.
	assert_object(_counter.display._selected).is_not_same(first)
	assert_str(InputGlyphs.spoken(_counter.display._actions.text)).contains("X ")
	var back: InputEventJoypadButton = InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	_counter.display._input(back)

	assert_bool(_counter.is_open()).is_false()


func test_the_purse_is_on_the_counters_screen_and_its_chip_steps_aside() -> void:
	var chip: PurseChip = _counter.get_parent().get_node("PurseChip") as PurseChip
	_pockets.earn(4)
	_counter.visit(_player)
	assert_bool(chip.visible).is_false()
	assert_str(_counter.display._purse.text).contains("4 Tideglass")
	_pockets.earn(3)
	assert_str(_counter.display._purse.text).contains("7 Tideglass")

	_counter.display.close()

	assert_bool(chip.visible).is_true()


func test_a_counter_says_what_it_has_no_place_for() -> void:
	assert_array(_counter._get_configuration_warnings()).is_empty()
	_counter.goods_for(&"loaf", false)[0].free()
	_counter.goods_for(&"blackberries", true)[0].from_player = false

	var said: String = "\n".join(_counter._get_configuration_warnings())

	assert_str(said).contains("'loaf'")
	assert_str(said).contains("It buys 'blackberries'")
	assert_str(said).contains("doesn't sell 'blackberries'")
