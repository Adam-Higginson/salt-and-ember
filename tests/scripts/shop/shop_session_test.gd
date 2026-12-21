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

	assert_str(words).is_equal("A coin short for the Lamp Oil.")


func test_bread_and_spice_leave_enough_for_oil_in_either_order() -> void:
	for first: StringName in [&"loaf", &"spice_packet"]:
		_dialogue.reset()
		_dialogue.set_flag(&"home_spice_seen")
		_pockets.earn(7)
		var second: StringName = &"loaf" if first == &"spice_packet" else &"spice_packet"
		for item: StringName in [first, second]:
			assert_int(_session.buy(item)).is_equal(ShopSession.Result.BOUGHT)
			assert_int(_session.buy(item)).is_equal(ShopSession.Result.SOLD_OUT)
			assert_bool(_offer(item).affordable).is_false()
		assert_int(_pockets.coins).is_equal(3)
		assert_int(_session.buy(&"lamp_oil")).is_equal(ShopSession.Result.BOUGHT)
		assert_int(_pockets.coins).is_equal(0)


func test_unlimited_stock_never_runs_out() -> void:
	_pockets.earn(30)

	for i: int in 8:
		assert_int(_session.buy(&"lamp_oil")).is_equal(ShopSession.Result.BOUGHT)

	assert_int(_offer(&"lamp_oil").left).is_equal(-1)


func test_a_row_is_hidden_until_its_flag_holds() -> void:
	_pockets.earn(10)
	assert_object(_offer(&"spice_packet")).is_null()
	assert_int(_session.buy(&"spice_packet")).is_equal(ShopSession.Result.NOT_FOR_SALE)
	assert_int(_pockets.coins).is_equal(10)

	_dialogue.set_flag(&"home_spice_seen")

	assert_object(_offer(&"spice_packet")).is_not_null()
	assert_int(_session.buy(&"spice_packet")).is_equal(ShopSession.Result.BOUGHT)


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


func test_nell_covers_only_the_first_herring_even_with_an_empty_purse() -> void:
	var fish: ShopSession = ShopSession.new(Shop.load_shop(&"fishmonger"), _dialogue, _pockets)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	_dialogue.set_flag(&"home_family_supper")
	assert_bool(fish.offers()[0].affordable).is_true()
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	assert_int(_pockets.coins).is_equal(0)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	assert_int(fish.sold(&"herring")).is_equal(1)
	fish.close()


func test_an_early_herring_counts_without_a_second_free_fish() -> void:
	var fish: ShopSession = ShopSession.new(Shop.load_shop(&"fishmonger"), _dialogue, _pockets)
	_pockets.earn(1)
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.BOUGHT)
	_dialogue.set_flag(&"home_family_supper")
	assert_bool(fish.offers()[0].prepaid).is_false()
	assert_int(fish.buy(&"herring")).is_equal(ShopSession.Result.TOO_POOR)
	fish.close()
