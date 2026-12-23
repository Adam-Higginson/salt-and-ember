extends GameTestSuite
## Tests for Shop.problems: the validator the story checker runs on every file
## in data/shops, and the shipped shop being clean.

var _registry: StoryRegistry


func before_test() -> void:
	_registry = StoryRegistry.load_default()


func _row(item: StringName, price: int = 2) -> ShopStock:
	var row: ShopStock = ShopStock.new()
	row.item = item
	row.price = price
	return row


func _shop(rows: Array[ShopStock]) -> Shop:
	var shop: Shop = Shop.new()
	shop.id = &"corner"
	shop.stock = rows
	return shop


func _says(found: PackedStringArray, text: String) -> bool:
	for line: String in found:
		if line.contains(text):
			return true
	return false


func test_the_general_store_has_no_problems() -> void:
	var shop: Shop = load("res://data/shops/general_store.tres") as Shop

	assert_array(shop.problems(_registry)).is_empty()


func test_every_shop_file_is_clean_and_named_by_its_file() -> void:
	for shop: Shop in Shop.load_all():
		assert_array(shop.problems(_registry)).is_empty()


func test_a_good_shop_has_none() -> void:
	assert_array(_shop([_row(&"loaf")]).problems(_registry)).is_empty()


func test_an_id_that_is_not_the_files_name() -> void:
	var shop: Shop = _shop([_row(&"loaf")])
	shop.take_over_path("res://data/shops/bakery.tres")

	assert_bool(_says(shop.problems(_registry), "must be the file's name")).is_true()


func test_a_badly_spelt_id() -> void:
	var shop: Shop = _shop([_row(&"loaf")])
	shop.id = &"Corner Shop"

	assert_bool(_says(shop.problems(_registry), "lower case with underscores")).is_true()


func test_a_shop_with_no_stock() -> void:
	assert_bool(_says(_shop([]).problems(_registry), "sells nothing")).is_true()


func test_an_item_with_no_file() -> void:
	var found: PackedStringArray = _shop([_row(&"moon_cheese")]).problems(_registry)

	assert_bool(_says(found, "no item file data/items/moon_cheese.tres")).is_true()


func test_a_price_under_one_coin() -> void:
	assert_bool(_says(_shop([_row(&"loaf", 0)]).problems(_registry), "price")).is_true()


func test_a_stock_count_of_zero() -> void:
	var row: ShopStock = _row(&"loaf")
	row.stock_count = 0

	assert_bool(_says(_shop([row]).problems(_registry), "stock_count")).is_true()


func test_two_rows_for_one_item() -> void:
	var found: PackedStringArray = _shop([_row(&"loaf"), _row(&"loaf")]).problems(_registry)

	assert_bool(_says(found, "two rows sell this item")).is_true()


func test_a_condition_that_cannot_be_read() -> void:
	var row: ShopStock = _row(&"loaf")
	row.requires = "home_asked >>> 3"

	assert_bool(_says(_shop([row]).problems(_registry), "requires")).is_true()


func test_a_flag_that_is_not_in_the_registry() -> void:
	var row: ShopStock = _row(&"loaf")
	row.requires = "home_not_a_real_flag"

	assert_bool(_says(_shop([row]).problems(_registry), "home_not_a_real_flag")).is_true()


func test_an_action_that_sets_an_unregistered_flag() -> void:
	var row: ShopStock = _row(&"loaf")
	var set_flag: SetFlagAction = SetFlagAction.new()
	set_flag.flag = &"home_made_up"
	row.on_bought = [set_flag]

	assert_bool(_says(_shop([row]).problems(_registry), "on_bought")).is_true()


func test_something_worn_that_nothing_puts_on() -> void:
	var row: ShopStock = _row(&"lamp")
	row.worn = true
	assert_bool(_says(_shop([row]).problems(_registry), "worn")).is_true()


func test_a_greeting_with_no_file() -> void:
	var shop: Shop = _shop([_row(&"loaf")])
	shop.greeting = &"no_such_talk"

	assert_bool(_says(shop.problems(_registry), "no file data/dialogue/no_such_talk.dlg")).is_true()


func test_an_errand_that_could_never_play_or_never_end() -> void:
	var shop: Shop = _shop([_row(&"loaf")])
	shop.errand = &"no_such_talk"
	assert_bool(_says(shop.problems(_registry), "no file data/dialogue/no_such_talk.dlg")).is_true()
	assert_bool(_says(shop.problems(_registry), "never plays")).is_true()
	shop.errand_when = PackedStringArray([" "])
	assert_bool(_says(shop.problems(_registry), "never end")).is_true()
	shop.errand_when = PackedStringArray(["no_such_flag_anywhere"])
	assert_bool(_says(shop.problems(_registry), "errand_when")).is_true()


func test_an_empty_stock_slot() -> void:
	var rows: Array[ShopStock] = [_row(&"loaf"), null]

	assert_bool(_says(_shop(rows).problems(_registry), "stock slot is empty")).is_true()


func test_the_story_checker_runs_the_shops() -> void:
	var check: StoryCheck = StoryCheck.new()
	check.check_shops()

	assert_array(check.lines(StoryCheck.Severity.ERROR)).is_empty()


func test_an_item_with_no_3d_model() -> void:
	# Water has none: it's drawn as liquid.
	assert_bool(_says(_shop([_row(&"boiling_water")]).problems(_registry), "no 3D model")).is_true()
