extends GameTestSuite
## Tests for what goes in the lost ship's pot (#1137): every mix is a dish, nothing is
## settled before the lid, and what's kept in a save comes back.


## Every mix the pile allows, in every order.
func test_everything_you_can_put_in_makes_a_dish() -> void:
	var mixes: Array[Array] = _mixes([])
	assert_array(mixes).is_not_empty()
	var made: Dictionary[StringName, bool] = {}
	for mix: Array in mixes:
		var soup: LampSoup = LampSoup.new()
		for food: StringName in mix:
			assert_bool(soup.put_in(food)).is_true()
		var dish: StringName = soup.cover()
		assert_bool(dish in LampSoup.DISHES).override_failure_message(
				"%s made \"%s\"" % [mix, dish]).is_true()
		made[dish] = true
	# And there's a way to each of them.
	assert_array(made.keys()).contains_exactly_in_any_order(LampSoup.DISHES)


func test_the_order_makes_no_difference() -> void:
	for mix: Array in _mixes([]):
		var foods: Array[StringName] = []
		foods.assign(mix)
		var sorted: Array[StringName] = foods.duplicate()
		sorted.sort()
		assert_str(String(LampSoup.dish_of(foods))).is_equal(String(LampSoup.dish_of(sorted)))


func test_each_dish_is_what_youd_expect() -> void:
	assert_str(String(LampSoup.dish_of([&"tomato", &"onion"]))).is_equal("tomato_soup")
	assert_str(String(LampSoup.dish_of([&"tomato", &"chilli"]))).is_equal("spicy_tomato_soup")
	assert_str(String(LampSoup.dish_of([&"onion", &"chilli", &"chilli"]))).is_equal("dragon_soup")
	assert_str(String(LampSoup.dish_of([&"chilli"]))).is_equal("chilli_water")
	assert_str(String(LampSoup.dish_of([&"onion", &"chilli"]))).is_equal("onion_broth")


func test_the_pot_takes_no_more_than_it_holds_or_there_is() -> void:
	var soup: LampSoup = LampSoup.new()
	assert_bool(soup.put_in(&"onion")).is_true()
	assert_bool(soup.put_in(&"onion")).is_false()
	while not soup.is_full():
		assert_bool(soup.put_in(&"chilli")).is_true()
	assert_bool(soup.put_in(&"tomato")).is_false()


func test_anything_comes_back_out_until_the_lid_goes_on() -> void:
	var soup: LampSoup = LampSoup.new()
	soup.put_in(&"onion")
	soup.put_in(&"tomato")
	assert_str(String(soup.take_back(&"onion"))).is_equal("onion")
	assert_int(soup.left(&"onion")).is_equal(LampSoup.PILE[&"onion"])
	assert_str(String(soup.take_back())).is_equal("tomato")
	assert_str(String(soup.take_back())).is_empty()
	# There's nothing in it to cook.
	assert_str(String(soup.cover())).is_empty()

	soup.put_in(&"chilli")
	soup.cover()
	assert_str(String(soup.take_back())).is_empty()
	assert_bool(soup.put_in(&"tomato")).is_false()


func test_a_save_brings_back_what_was_in_it() -> void:
	var soup: LampSoup = LampSoup.new()
	soup.put_in(&"tomato")
	soup.put_in(&"chilli")
	var half: LampSoup = _reloaded(soup)
	assert_array(half.inside()).is_equal(soup.inside())
	assert_bool(half.can_cover()).is_true()

	soup.cover()
	assert_str(String(_reloaded(soup).dish)).is_equal(String(soup.dish))
	# Nothing kept is an empty pot.
	soup.restore({})
	assert_array(soup.inside()).is_empty()
	assert_str(String(soup.dish)).is_empty()


# Through the file's own format, as a real save goes.
func _reloaded(soup: LampSoup) -> LampSoup:
	var data: Dictionary = JSON.parse_string(JSON.stringify(soup.to_dict()))
	var back: LampSoup = LampSoup.new()
	back.restore(data)
	return back


func _mixes(so_far: Array[StringName]) -> Array[Array]:
	var all: Array[Array] = []
	if not so_far.is_empty():
		all.append(so_far)
	if so_far.size() >= LampSoup.MOST:
		return all
	for food: StringName in LampSoup.PILE:
		if so_far.count(food) < LampSoup.PILE[food]:
			var more: Array[StringName] = so_far.duplicate()
			more.append(food)
			all.append_array(_mixes(more))
	return all
