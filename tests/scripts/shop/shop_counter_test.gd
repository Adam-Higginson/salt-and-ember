extends GameTestSuite
## Tests for the home island's general store scene: the counter opens the
## window, and buying through the window's own buttons works.

const SCENE: String = "res://scenes/prototype/shops/home_shops.tscn"

var _dialogue: DialogueState
var _pockets: Pockets
var _player: Player3D
var _counter: ShopCounter


func before_test() -> void:
	_dialogue = DialogueState.new()
	_pockets = Pockets.new()
	_player = new_player_3d_on_floor()
	var shops: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	_counter = shops.get_node("Counter3D") as ShopCounter
	_counter.dialogue = _dialogue
	_counter.pockets = _pockets
	var chip: PurseChip = PurseChip.new()
	chip.name = "PurseChip"
	chip.pockets = _pockets
	shops.add_child(chip)
	_player.get_parent().add_child(shops)
	scene_runner(_player.get_parent())


func after_test() -> void:
	# The window pauses the game while it's open.
	if _counter.is_open():
		_counter.panel().close()
	get_tree().paused = false
	await get_tree().process_frame


func _buy_button(item: StringName) -> Button:
	return _counter.panel().find_child(String(item), true, false) as Button


func test_interacting_opens_the_window_and_pauses_the_game() -> void:
	assert_bool(_counter.visit(_player)).is_true()

	assert_bool(_counter.is_open()).is_true()
	assert_bool(get_tree().paused).is_true()

	_counter.panel().close()
	assert_bool(get_tree().paused).is_false()


func test_the_first_visit_greets_and_a_conversation_less_scene_just_opens() -> void:
	# No Conversation in this scene, so the shop opens at once.
	_counter.visit(_player)

	assert_bool(_counter.is_open()).is_true()


func test_a_shop_with_no_shop_does_nothing() -> void:
	_counter.shop = null

	assert_bool(_counter.visit(_player)).is_false()
	assert_bool(_counter.is_open()).is_false()


func test_pressing_buy_spends_coins_and_hands_over_the_item() -> void:
	_pockets.earn(5)
	_counter.visit(_player)

	_buy_button(&"lamp_oil").pressed.emit()

	assert_int(_pockets.coins).is_equal(2)
	assert_bool(_player.toolbar.has_item(&"lamp_oil")).is_true()
	assert_str(_counter.panel().message_text()).is_equal("Bought Lamp Oil.")


func test_pressing_buy_with_a_short_purse_refuses_politely() -> void:
	_pockets.earn(1)
	_counter.visit(_player)

	_buy_button(&"lamp_oil").pressed.emit()

	assert_int(_pockets.coins).is_equal(1)
	assert_bool(_player.toolbar.has_item(&"lamp_oil")).is_false()
	assert_str(_counter.panel().message_text()).contains("short")


func test_a_row_hidden_by_its_flag_has_no_button() -> void:
	_counter.visit(_player)
	assert_object(_buy_button(&"spice_packet")).is_null()
	_counter.panel().close()

	_dialogue.set_flag(&"home_spice_seen")
	_counter.visit(_player)

	assert_object(_buy_button(&"spice_packet")).is_not_null()


func test_the_purse_chip_steps_aside_while_the_window_is_open() -> void:
	var chip: PurseChip = _counter.get_parent().get_node("PurseChip") as PurseChip
	_counter.visit(_player)
	assert_bool(chip.visible).is_false()

	_counter.panel().close()

	assert_bool(chip.visible).is_true()


func test_restocking_keeps_one_picture_listener_and_a_focusable_buy_button() -> void:
	_pockets.earn(8)
	_counter.visit(_player)
	var panel: ShopPanel = _counter.panel()
	_pockets.earn(1)
	await get_tree().process_frame
	assert_int(panel._icons.icon_made.get_connections().size()).is_equal(1)
	var button: Button = _buy_button(&"lamp_oil")
	assert_bool(button.is_visible_in_tree()).is_true()
	assert_bool(button.get_parent().get_child(0) is InventorySlot).is_true()
	assert_bool(button.has_focus()).is_true()


func test_a_purse_change_leaves_the_exit_selected() -> void:
	_counter.visit(_player)
	var leave: Button = _counter.panel()._leave
	leave.grab_focus()
	_pockets.earn(1)
	await get_tree().process_frame
	assert_bool(leave.has_focus()).is_true()


func test_buying_the_last_loaf_and_reopening_both_offer_a_live_row() -> void:
	_pockets.earn(8)
	_counter.visit(_player)
	_buy_button(&"loaf").grab_focus()
	_buy_button(&"loaf").pressed.emit()
	await get_tree().process_frame
	assert_bool(_buy_button(&"loaf").disabled).is_true()
	assert_bool(_buy_button(&"lamp_oil").has_focus()).is_true()
	_counter.panel().close()
	_counter.visit(_player)
	await get_tree().process_frame
	assert_bool(_buy_button(&"lamp_oil").has_focus()).is_true()


func test_a_purse_change_preserves_the_selected_buy_button() -> void:
	_counter.visit(_player)
	_buy_button(&"loaf").grab_focus()
	_pockets.earn(1)
	await get_tree().process_frame
	assert_bool(_buy_button(&"loaf").has_focus()).is_true()
