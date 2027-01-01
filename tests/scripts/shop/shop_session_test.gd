extends GameTestSuite
## Tests for ShopSession: the buying, the stock and the shelf of one shop.

const STORE: String = "res://data/shops/general_store.tres"

var _dialogue: DialogueState
var _pockets: Pockets
var _shop: Shop
var _session: ShopSession


func before_test() -> void:
	_dialogue = DialogueState.new()
	_pockets = Pockets.new()
	_shop = load(STORE) as Shop
	_session = ShopSession.new(_shop, _dialogue, _pockets)


func after_test() -> void:
	_session.close()


func test_buying_spends_the_price_and_counts_the_sale() -> void:
	_pockets.earn(5)

	var result: ShopSession.Result = _session.buy(&"lamp_oil")

	assert_int(result).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(2)
	assert_int(_session.sold(&"lamp_oil")).is_equal(1)
	assert_int(_dialogue.value(&"shop.general_store.lamp_oil")).is_equal(1)


func test_something_worn_goes_on_you_and_not_in_your_hands() -> void:
	var player: Player3D = (load("res://scenes/prototype/player.tscn") as PackedScene) \
			.instantiate() as Player3D
	auto_free(player)
	add_child(player)
	_session.player = player
	var beside: int = get_child_count()
	_pockets.earn(_shop.row_for(&"lamp").price)

	assert_int(_session.buy(&"lamp")).is_equal(ShopSession.Result.BOUGHT)

	assert_bool(_dialogue.is_set(&"home_lamp")).is_true()
	assert_bool(player.toolbar.has_item(&"lamp")).is_false()
	assert_int(get_child_count()).is_equal(beside)


func test_buying_with_too_few_coins_changes_nothing() -> void:
	_pockets.earn(2)

	var result: ShopSession.Result = _session.buy(&"lamp_oil")

	assert_int(result).is_equal(ShopSession.Result.TOO_POOR)
	assert_int(_pockets.coins).is_equal(2)
	assert_int(_session.sold(&"lamp_oil")).is_equal(0)
	assert_bool(_dialogue.is_set(&"home_oil")).is_false()


func test_an_empty_purse_never_goes_negative() -> void:
	for item: StringName in [&"lamp_oil", &"loaf"]:
		assert_int(_session.buy(item)).is_equal(ShopSession.Result.TOO_POOR)

	assert_int(_pockets.coins).is_equal(0)


func test_the_refusal_says_how_short_you_are() -> void:
	_pockets.earn(2)

	var words: String = _session.describe(ShopSession.Result.TOO_POOR, &"lamp_oil")

	assert_str(words).is_equal("1 Tideglass short for the Lamp Oil.")


func test_one_of_each_is_all_there_is_whatever_the_order() -> void:
	var cost: int = 0
	for item: StringName in [&"loaf", &"lamp", &"lamp_oil"]:
		cost += _shop.row_for(item).price
	for first: StringName in [&"loaf", &"lamp"]:
		_dialogue.reset()
		_pockets.earn(cost)
		var second: StringName = &"loaf" if first == &"lamp" else &"lamp"
		for item: StringName in [first, second, &"lamp_oil"]:
			assert_int(_session.buy(item)).is_equal(ShopSession.Result.BOUGHT)
			assert_int(_session.buy(item)).is_equal(ShopSession.Result.SOLD_OUT)
			assert_bool(_offer(item).affordable).is_false()
		assert_int(_pockets.coins).is_equal(0)


func test_somebody_short_pays_what_they_have_only_while_the_row_says() -> void:
	var row: ShopStock = ShopStock.new()
	row.item = &"herring"
	row.price = 5
	row.stock_count = -1
	row.short_while = "home_family_supper"
	var fish: ShopSession = ShopSession.new(_shop_of(row), _dialogue, _pockets)
	_pockets.earn(2)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	_dialogue.set_flag(&"home_family_supper")
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(0)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	_pockets.earn(8)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(3)
	fish.close()


func test_unlimited_stock_never_runs_out() -> void:
	var row: ShopStock = ShopStock.new()
	row.item = &"lamp_oil"
	row.price = 1
	row.stock_count = -1
	var endless: ShopSession = ShopSession.new(_shop_of(row), _dialogue, _pockets)
	_pockets.earn(8)

	for i: int in 8:
		assert_int(endless.buy(&"lamp_oil")).is_equal(ShopSession.Result.BOUGHT)

	assert_int(_find(endless, &"lamp_oil").left).is_equal(-1)
	endless.close()


func test_a_row_is_hidden_until_its_flag_holds() -> void:
	_pockets.earn(10)
	assert_object(_offer(&"spice_packet")).is_null()
	assert_int(_session.buy(&"spice_packet")).is_equal(ShopSession.Result.NOT_FOR_SALE)
	assert_int(_pockets.coins).is_equal(10)

	_dialogue.set_flag(&"home_spice_seen")

	assert_object(_offer(&"spice_packet")).is_not_null()
	assert_int(_session.buy(&"spice_packet")).is_equal(ShopSession.Result.BOUGHT)
	# Nell has hers, and a second would be good for nothing.
	assert_object(_offer(&"spice_packet")).is_null()


func test_an_unknown_item_is_not_for_sale() -> void:
	_pockets.earn(10)

	assert_int(_session.buy(&"moon")).is_equal(ShopSession.Result.NOT_FOR_SALE)
	assert_int(_pockets.coins).is_equal(10)


func test_buying_runs_the_rows_actions_once_per_purchase() -> void:
	_pockets.earn(10)
	var changes: Array[StringName] = []
	_dialogue.flag_changed.connect(func(flag: StringName, _v: int) -> void: changes.append(flag))

	_session.buy(&"lamp_oil")

	assert_bool(_dialogue.is_set(&"home_oil")).is_true()
	assert_bool(_dialogue.is_set(&"home_spent_coin")).is_true()
	assert_int(changes.count(&"home_oil")).is_equal(1)
	# A refused purchase runs nothing.
	_pockets.reset()
	_dialogue.set_flag(&"home_loaf", 0)
	_session.buy(&"loaf")
	assert_bool(_dialogue.is_set(&"home_loaf")).is_false()


func test_a_purchase_survives_a_save_and_a_restore() -> void:
	_pockets.earn(7)
	_session.buy(&"loaf")
	_session.buy(&"lamp_oil")
	var data: Dictionary = SaveGame.capture(null, 1.0, _dialogue, PlayerLook.Body.BOY, _pockets)

	var dialogue: DialogueState = DialogueState.new()
	var pockets: Pockets = Pockets.new()
	SaveGame.restore(data, null, null, dialogue, pockets)
	var later: ShopSession = ShopSession.new(_shop, dialogue, pockets)

	assert_int(pockets.coins).is_equal(2)
	assert_int(later.sold(&"loaf")).is_equal(1)
	assert_int(later.sold(&"lamp_oil")).is_equal(1)
	assert_bool(dialogue.is_set(&"home_oil")).is_true()
	assert_bool(_find(later, &"loaf").sold_out()).is_true()
	later.close()


func test_the_session_tells_its_panel_when_things_change() -> void:
	var count: Array[int] = [0]
	_session.changed.connect(func() -> void: count[0] += 1)

	_pockets.earn(3)

	assert_int(count[0]).is_greater(0)


func test_what_you_buy_goes_to_your_hands() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_session.player = player
	_pockets.earn(5)

	_session.buy(&"loaf")

	assert_bool(player.toolbar.has_item(&"loaf")).is_true()


func _offer(item_id: StringName) -> ShopSession.Offer:
	return _find(_session, item_id)


func _find(session: ShopSession, item_id: StringName) -> ShopSession.Offer:
	for offer: ShopSession.Offer in session.offers():
		if offer.row.item == item_id:
			return offer
	return null


func test_an_account_covers_only_the_first_even_with_an_empty_purse() -> void:
	var fish: ShopSession = ShopSession.new(_shop_of(_prepaid_herring()), _dialogue, _pockets)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	_dialogue.set_flag(&"home_family_supper")
	assert_bool(fish.offers()[0].affordable).is_true()
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(0)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	assert_int(fish.sold(&"herring")).is_equal(1)
	fish.close()


func test_one_bought_early_counts_without_a_second_free() -> void:
	var fish: ShopSession = ShopSession.new(_shop_of(_prepaid_herring()), _dialogue, _pockets)
	_pockets.earn(1)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	_dialogue.set_flag(&"home_family_supper")
	assert_bool(fish.offers()[0].prepaid).is_false()
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	fish.close()


# Nell sends you with an empty purse (#840): nothing on Tom's counter is free.
func test_nobody_pays_for_the_herring_but_you() -> void:
	var fish: ShopSession = ShopSession.new(Shop.load_shop(&"fishmonger"), _dialogue, _pockets)
	_dialogue.set_flag(&"home_family_supper")
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	_pockets.earn(_find(fish, &"herring").row.price)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(0)
	fish.close()


func test_the_store_buys_what_it_wants_and_only_what_you_carry() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_session.player = player
	assert_int(_session.sell(&"blackberries")).is_equal(ShopSession.Result.NOTHING_TO_SELL)
	assert_int(_pockets.coins).is_equal(0)
	for item: StringName in [&"blackberries", &"blackberries", &"spice_packet"]:
		player.toolbar.add(ItemInstance.new(load("res://data/items/%s.tres" % item) as Item))
	var pays: int = _shop.want_for(&"blackberries").pays

	assert_int(_session.sell(&"blackberries")).is_equal(ShopSession.Result.SOLD)
	assert_int(_pockets.coins).is_equal(pays)
	assert_bool(player.toolbar.has_item(&"blackberries")).is_true()
	assert_int(_session.sell(&"blackberries")).is_equal(ShopSession.Result.SOLD)
	assert_int(_session.sell(&"blackberries")).is_equal(ShopSession.Result.NOTHING_TO_SELL)
	assert_int(_session.sell(&"spice_packet")).is_not_equal(ShopSession.Result.SOLD)

	assert_int(_pockets.coins).is_equal(pays * 2)
	assert_bool(player.toolbar.has_item(&"spice_packet")).is_true()
	assert_int(_dialogue.value(Shop.bought_flag(_shop.id, &"blackberries"))).is_equal(2)


func test_what_you_still_need_yourself_cannot_be_sold() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_session.player = player
	var want: ShopWant = _shop.want_for(&"loaf").duplicate() as ShopWant
	want.keep = 1
	want.keep_while = "not home_supper_cut"
	_shop = _shop.duplicate() as Shop
	_shop.wants = [want]
	_session.shop = _shop
	for i: int in 2:
		player.toolbar.add(ItemInstance.new(load("res://data/items/loaf.tres") as Item))

	assert_int(_session.sell(&"loaf")).is_equal(ShopSession.Result.SOLD)
	assert_int(_session.sell(&"loaf")).is_equal(ShopSession.Result.NOTHING_TO_SELL)
	_dialogue.set_flag(&"home_supper_cut")
	assert_int(_session.sell(&"loaf")).is_equal(ShopSession.Result.SOLD)


func _prepaid_herring() -> ShopStock:
	var row: ShopStock = ShopStock.new()
	row.item = &"herring"
	row.price = 1
	row.stock_count = 3
	row.prepaid_when = "home_family_supper"
	return row


func _shop_of(row: ShopStock) -> Shop:
	var shop: Shop = Shop.new()
	shop.id = &"fishmonger"
	shop.stock = [row]
	return shop
